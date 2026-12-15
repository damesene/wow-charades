local _, ns = ...

-- The wheel in combat, with the mouse: the secure wheel.
--
-- In combat only secure code may decide what a press sends, and it cannot read the wheel's
-- frames. So the wheel key points at the combat runner (CombatCore.lua), and the runner decides
-- what the wheel picks from the cursor and the wheel's layout (loaded when combat starts), with
-- the same rules as the wheel out of combat (Wheel.lua's OnUpdate):
--   - pointing at a category opens it; in the ring a category under the open arc's items opens
--     only when the cursor rests on it (on its way to an item it would switch by mistake)
--   - the middle closes it; a flick out of the middle opens the category in that direction
--   - past the categories only the direction counts: the open category's item pointed at, or a
--     category of one action in that direction
-- Picking by direction (the General page), the wheel follows the gamepad's rules ("dir"): the
-- cursor's direction from the middle is the stick, a left click the enter button.
-- The secure code looks at the cursor whenever it moves: a tiny protected frame ("probe") sits
-- on the cursor and the game's hover driver hides it when the cursor leaves it, which runs a
-- snippet that looks and puts it back. Moving faster than the quick speed loses the probe (the
-- driver waits for the cursor to enter a frame first), which is the quick-flick rule; a state
-- driver of the game's (the only clock secure code has) looks five times a second as well and
-- puts the probe back. The wheel the player sees runs the very same snippet ("_point") on the
-- state the secure wheel has, every frame, for the selection; which category is open it takes
-- from the secure wheel, so what it shows is what the release uses.
--
-- What the secure wheel needs of the screen: an invisible protected frame ("anchor") it puts
-- centred on the wheel when the wheel opens (at the cursor, as Wheel.lua opens it); the cursor's
-- place on it (GetMousePosition) is the offset from the wheel's middle. A protected full-screen
-- button takes the mouse clicks while the wheel is open, and Escape closes it.
--
-- The runner's attributes the Lua side reads (Wheel.lua through the functions below, and
-- CombatCore.lua): "wstate" (open/closed), "wmode" (mouse, pad, or dir: the mouse picking by
-- direction), "wopen" (the open category, 0 none), "wshut" (the category closed with Back, 0 none), "wphase" and "wpadopen" (gamepad and dir),
-- "wpadprev" (their last pick), "wtaken" (a wheel taken over at combat start), "ownkeys"
-- (CombatCore's key=button list).

local W = {}
ns.CombatWheel = W

local Core = ns.CombatCore
local FIELD, SIZE = "\031", 8000 -- the anchor is far bigger than any screen: the cursor is always on it
-- The probe's size before Load sets it (two quick steps across, see there), and its smallest
local PROBE_SIZE = 2

-- The fields of the wheel's head (attribute "wheel"), in order: Load writes them and PARSE
-- reads them by these names, so a field is added here (and converted in PARSE). They become
-- locals of PARSE: not "w", "head", "b" or another name PARSE uses.
local HEAD = {
    "style", "hub", "reach", "selectFrom", "openAt", "ox", "oy", "halfW", "halfH", "itemW", "tol", "still",
    "count", "way", "slots", "innerW", "bands", "bandItems", "r1", "depth", "gap", "widths", "deadZone",
    "padReach", "stick", "padKeys", "itemH", "quickStep", "hysteresis", "direction", "slack",
}

-- The secure frames (made with the runner, see Create)
local anchor, catcher, pulse, probe

-- The snippets ----------------------------------------------------------------------------------

-- Reads the wheel's layout (attributes "wheel" and "wnode<i>") into WHEEL
local PARSE = [=[
WSERIAL = self:GetAttribute("wserial")
WHEEL = nil
local head = self:GetAttribute("wheel")
if not head or head == "" then
    return
end
local w = newtable()
local ]=] .. table.concat(HEAD, ", ") .. [=[ = strsplit("\031", head)
w.itemH = tonumber(itemH) or 0
w.quickStep, w.hysteresis = tonumber(quickStep) or 12, tonumber(hysteresis) or 0
w.direction, w.slack = direction == "1", tonumber(slack) or 0
w.deadZone, w.padReach, w.stick, w.padKeys = tonumber(deadZone) or 0.1, tonumber(padReach) or 180, tonumber(stick), padKeys or ""
w.ring = style == "ring"
w.hub, w.reach, w.selectFrom = tonumber(hub), tonumber(reach), tonumber(selectFrom)
w.openAt = tonumber(openAt)
if w.openAt == 0 then
    w.openAt = nil
end
w.offsetX, w.offsetY = tonumber(ox), tonumber(oy)
w.halfW, w.halfH, w.itemW, w.tolerance, w.still = tonumber(halfW), tonumber(halfH), tonumber(itemW), tonumber(tol), tonumber(still)
w.count = tonumber(count)
w.wayFrom, w.slots, w.innerW = tonumber(way), tonumber(slots), tonumber(innerW)
w.bands, w.bandItems = tonumber(bands), tonumber(bandItems)
w.r1, w.depth, w.gap = tonumber(r1), tonumber(depth), tonumber(gap)
w.widths = newtable()
local b = 0
for width in gmatch(widths or "", "[^,]+") do
    b = b + 1
    w.widths[b] = tonumber(width)
end
w.nodes = newtable()
for i = 1, w.count do
    local node = newtable()
    local direct, slot, clock, x, y, angle, n, fan, list, padClock, itemReach = strsplit("\031", self:GetAttribute("wnode" .. i) or "")
    node.padClock, node.itemReach = tonumber(padClock) or -1, tonumber(itemReach) or 180
    node.direct, node.slot, node.clock = tonumber(direct) or 0, tonumber(slot) or 0, tonumber(clock) or 0
    node.x, node.y, node.angle = tonumber(x) or 0, tonumber(y) or 0, tonumber(angle) or 0
    node.count, node.fan = tonumber(n) or 0, tonumber(fan) or 0
    node.items = newtable()
    local k = 0
    for entry in gmatch(list or "", "[^;]+") do
        local plan, ix, iy, ia, pc, dc = strsplit(":", entry)
        local item = newtable()
        item.plan, item.x, item.y, item.angle = tonumber(plan) or 0, tonumber(ix) or 0, tonumber(iy) or 0, tonumber(ia) or 0
        item.padClock, item.dirClock = tonumber(pc) or -1, tonumber(dc) or -1
        k = k + 1
        node.items[k] = item
    end
    w.nodes[i] = node
end
WHEEL = w
]=]

-- Where the cursor points (dx, dy from the wheel's middle; rested: it has not moved since the
-- last look; quick: it moves fast, on its way past): updates OPEN (the open category, nil for none) and SEL (0 nothing, -1 the open
-- category itself, which is one action, k its item k). The rules of Wheel.lua's OnUpdate.
local POINT = [=[
local dx, dy, rested, quick = ...
local w = WHEEL
if not w then
    return
end
local clock = math.deg(math.atan2(dx, dy)) % 360
local d = math.sqrt(dx * dx + dy * dy)
local angle = math.deg(math.atan2(dy, dx))
local node = nil
if w.ring then
    if d >= w.hub and d < w.reach then
        local slot = math.floor((clock + w.innerW / 2) / w.innerW) % w.slots
        for i = 1, w.count do
            if not node and w.nodes[i].slot == slot then
                node = i
            end
        end
    end
else
    for i = 1, w.count do
        local n = w.nodes[i]
        if not node and math.abs(dx - n.x) <= w.halfW and math.abs(dy - n.y) <= w.halfH then
            node = i
        end
    end
end
-- A category closed with Back (the right button, "SHUT") stays closed while the cursor is on it
-- or points its way past the categories; any category opening, or the middle, ends that
if node and node == SHUT then
    SEL = 0
    return
end
if node then
    if node ~= OPEN then
        local onTheWay = nil
        if w.ring and OPEN and w.nodes[OPEN].count > 0 and d > w.wayFrom then
            local relative = (clock - w.nodes[OPEN].clock + 180) % 360 - 180
            onTheWay = math.abs(relative) <= w.nodes[OPEN].fan
        end
        -- A quick flick across a category does not open it (with nothing open there is
        -- nothing to keep); under the open arc's items it opens only after resting
        if rested or (not onTheWay and (not quick or not OPEN)) then
            OPEN, SHUT = node, nil
        end
    end
    SEL = 0
    if node == OPEN and w.nodes[OPEN].direct > 0 then
        SEL = -1
    end
    return
end
if d < w.hub then
    OPEN, SHUT = nil, nil
    SEL = 0
    return
end
-- Past the categories (and the free places between them) only the direction counts
SEL = 0
if d < w.selectFrom then
    return
end
-- The category in that direction: in the ring the one in that place, in Boxes the nearest
local toward = nil
if w.ring then
    local slot = math.floor((clock + w.innerW / 2) / w.innerW) % w.slots
    for i = 1, w.count do
        if not toward and w.nodes[i].slot == slot then
            toward = i
        end
    end
else
    local bestAway = nil
    for i = 1, w.count do
        local away = math.abs(angle - w.nodes[i].angle) % 360
        if away > 180 then
            away = 360 - away
        end
        if not bestAway or away < bestAway then
            toward, bestAway = i, away
        end
    end
end
if not OPEN and toward and toward == SHUT then
    return
end
-- With nothing open, or a category with no items to keep (one action, or empty), the one in
-- that direction opens (a quick flick out of the middle skips the categories)
if toward and toward ~= OPEN and (not OPEN or w.nodes[OPEN].count == 0) then
    OPEN, SHUT = toward, nil
end
if not OPEN then
    return
end
local open = w.nodes[OPEN]
if open.direct > 0 then
    -- one action: selected as far out as the cursor points its way
    if toward == OPEN then
        SEL = -1
    end
    return
end
local count = open.count
if count > 0 and w.ring then
    local bands = math.min(w.bands, math.ceil(count / w.bandItems))
    local band = bands
    for b = bands - 1, 1, -1 do
        local outer = w.r1 + (b - 1) * (w.depth + w.gap) + w.depth
        if d < outer + w.gap / 2 then
            band = b
        end
    end
    -- the arc at that distance, else one inside it (Ring.ItemNear); only when none has an item
    -- there and no category of one action is there (below), the item just past an arc's end
    local relative = (clock - open.clock + 180) % 360 - 180
    for pass = 0, 1 do
        if pass == 1 and SEL == 0 and toward and w.nodes[toward].direct > 0 then
            OPEN, SHUT = toward, nil
            SEL = -1
            return
        end
        local slack = pass * w.slack
        for b = band, 1, -1 do
            if SEL == 0 then
                local first = (b - 1) * w.bandItems
                local inBand = math.min(w.bandItems, count - first)
                if inBand > 0 then
                    local at = relative / w.widths[b] + (inBand + 1) / 2
                    if at >= 0.5 - slack and at < inBand + 0.5 + slack then
                        SEL = first + math.max(1, math.min(inBand, math.floor(at + 0.5)))
                    end
                end
            end
        end
    end
elseif count > 0 then
    local best, bestDistance = 0, nil
    for k = 1, count do
        local item = open.items[k]
        local ix, iy = item.x - dx, item.y - dy
        local distance = ix * ix + iy * iy
        if not bestDistance or distance < bestDistance then
            best, bestDistance = k, distance
        end
    end
    if best > 0 and bestDistance > w.itemW * w.itemW then
        local away = math.abs(angle - open.items[best].angle) % 360
        if away > 180 then
            away = 360 - away
        end
        if away > w.tolerance then
            best = 0
        end
    end
    SEL = best
end
-- pointing away from the open category's items, at a category of one action: that action
if SEL == 0 and toward and w.nodes[toward].direct > 0 then
    OPEN, SHUT = toward, nil
    SEL = -1
end
]=]

-- What a click at dx, dy is on: the plan id of the item of the open category right under it, or
-- of a category of one action under it; in the ring past the categories, of what pointing there
-- selects (SEL, from the look the release just took); 0 for nothing. The rules of Wheel.lua's
-- ItemUnderMouse.
local UNDER = [=[
local dx, dy = ...
local w = WHEEL
local clock = math.deg(math.atan2(dx, dy)) % 360
local d = math.sqrt(dx * dx + dy * dy)
local open = OPEN and w.nodes[OPEN]
if w.ring then
    if d >= w.selectFrom then
        -- past the categories only the direction counts: what pointing there selects (the
        -- release looked just now)
        if open and SEL == -1 then
            return open.direct
        elseif open and SEL > 0 and open.items[SEL] then
            return open.items[SEL].plan
        end
        return 0
    end
    if open and open.count > 0 and d >= w.r1 - w.gap then
        -- in the gap just inside: an item of the open category (its first arc)
        local inBand = math.min(w.bandItems, open.count)
        local place = math.floor(((clock - open.clock + 180) % 360 - 180) / w.widths[1] + (inBand + 1) / 2 + 0.5)
        if place >= 1 and place <= inBand then
            return open.items[place].plan
        end
    end
    if d >= w.hub then
        local slot = math.floor((clock + w.innerW / 2) / w.innerW) % w.slots
        for i = 1, w.count do
            if w.nodes[i].slot == slot then
                return w.nodes[i].direct
            end
        end
    end
    return 0
end
if open and open.count > 0 then
    for k = 1, open.count do
        local item = open.items[k]
        if math.abs(dx - item.x) <= w.itemW / 2 and math.abs(dy - item.y) <= w.itemH / 2 then
            return item.plan
        end
    end
end
for i = 1, w.count do
    local n = w.nodes[i]
    if math.abs(dx - n.x) <= w.halfW and math.abs(dy - n.y) <= w.halfH then
        return n.direct
    end
end
return 0
]=]

-- The gamepad wheel: where the stick (x, y up, length 0..1) points. In the categories (PHASE
-- "categories") POINTED is the category nearest to its direction, within reach (SEL -1 when it
-- is one action); in a category's items (PHASE "items", PADOPEN) SEL is the nearest item around
-- the circle. The rules of Gamepad.lua's PickNearest, with its hysteresis: the pick before
-- (prev, as the clock last left it) stays until another one is clearly nearer.
local PAD_POINT = [=[
local x, y, len, prev = ...
POINTED, SEL = nil, 0
local w = WHEEL
if not w or not len or len <= w.deadZone then
    return
end
local clock = math.deg(math.atan2(x, y)) % 360
local items = PHASE == "items"
local count, reach = 0, w.padReach
if items then
    count = PADOPEN and w.nodes[PADOPEN] and w.nodes[PADOPEN].count or 0
    -- (half a place when the category has free places around the circle: they pick nothing)
    reach = PADOPEN and w.nodes[PADOPEN] and w.nodes[PADOPEN].itemReach or 180
else
    count = w.count
end
local best, bestAway, prevAway = nil, nil, nil
for i = 1, count do
    local center = -1
    if items then
        -- where the wheel shows it around the circle (Boxes: on an ellipse, with or without the
        -- gamepad's button hints under the wheel)
        local item = w.nodes[PADOPEN].items[i]
        center = MODE == "dir" and item.dirClock or item.padClock
        -- (-1: no clock given, evenly apart; -2: not around the circle, past the category's places)
        if center == -1 then
            center = (i - 1) * 360 / count
        end
    else
        center = w.nodes[i].padClock
    end
    if center >= 0 then
        local away = math.abs(clock - center) % 360
        if away > 180 then
            away = 360 - away
        end
        if not bestAway or away < bestAway then
            best, bestAway = i, away
        end
        if i == prev then
            prevAway = away
        end
    end
end
if not best then
    return
end
if prevAway and prev ~= best and prevAway <= reach + w.hysteresis and prevAway - bestAway <= w.hysteresis then
    best, bestAway = prev, prevAway
elseif bestAway > reach then
    return
end
if items then
    SEL = best
else
    POINTED = best
    if w.nodes[best].direct > 0 then
        SEL = -1
    end
end
]=]

-- A press of one of the wheel's buttons: the wheel key or the gamepad's wheel button opens the
-- wheel (at the cursor for the mouse; for the gamepad its enter and back buttons are bound to
-- the runner while it is open); enter and back count only when pressed while it is open
local DOWN = [=[
local button = ...
if WTAKEN ~= self:GetAttribute("wtaken") then
    self:RunAttribute("_wtake")
end
if button == "WheelPadEnter" or button == "WheelPadBack" then
    if self:GetAttribute("wstate") == "open" then
        PRESSED[button] = 1
    end
    return
end
if (button ~= "WheelKey" and button ~= "WheelPad") or self:GetAttribute("wstate") == "open" then
    return
end
if WSERIAL ~= self:GetAttribute("wserial") then
    self:RunAttribute("_wparse")
end
if not WHEEL then
    return
end
PRESSED = newtable()
-- (each opening counted: the pairs tick forgets what it saw of the buttons while the last one
-- was open, CombatPairs.lua)
WOPENS = (WOPENS or 0) + 1
OPEN, SEL, POINTED, STILLX, STILLY, LASTX, LASTY, ARMX, ARMY = WHEEL.openAt, 0, nil, nil, nil, nil, nil, nil, nil
SHUT = nil
self:SetAttribute("wshut", 0)
if button == "WheelPad" or WHEEL.direction then
    -- The gamepad's rules: with the stick, or ("dir") with the cursor's direction from the
    -- wheel's middle, which is at the cursor; its clicks are the enter and back buttons
    MODE = button == "WheelPad" and "pad" or "dir"
    PHASE, PADOPEN, PREV = "categories", nil, nil
    self:SetAttribute("wpadprev", 0)
    if WHEEL.openAt then
        PHASE, PADOPEN = "items", WHEEL.openAt
    end
    if MODE == "pad" then
        for key, which in gmatch(WHEEL.padKeys, "([^;=]+)=([^;]+)") do
            self:SetBindingClick(true, key, self, which)
        end
    else
        local anchor = self:GetFrameRef("wanchor")
        anchor:ClearAllPoints()
        anchor:SetPoint("CENTER", "$cursor", 0, 0)
        self:GetFrameRef("wcatcher"):Show()
    end
    self:SetAttribute("wphase", PHASE)
    self:SetAttribute("wpadopen", PADOPEN or 0)
else
    MODE = "mouse"
    local anchor = self:GetFrameRef("wanchor")
    anchor:ClearAllPoints()
    anchor:SetPoint("CENTER", "$cursor", -(WHEEL.offsetX or 0), -(WHEEL.offsetY or 0))
    self:GetFrameRef("wcatcher"):Show()
    MOVED = nil
    -- the probe goes on the cursor below, which is this far from the wheel's middle
    ARMX, ARMY = WHEEL.offsetX or 0, WHEEL.offsetY or 0
end
self:SetBindingClick(true, "ESCAPE", self, "WheelEscape")
self:SetAttribute("wopen", OPEN or 0)
self:SetAttribute("wmode", MODE)
self:SetAttribute("wstate", "open")
if MODE == "mouse" then
    self:RunAttribute("_warm")
end
]=]

-- The mouse's movement, frame by frame: an invisible protected frame ("probe") a few units
-- wide sits on the cursor, registered with the game's auto-hide (SecureHoverDriver.lua, which
-- looks every frame and hides a frame the cursor left). Its hiding is the news that the cursor
-- moved (its OnHide runs "_wsample" with "move"); it is then put on the cursor again.
local ARM = [=[
local probe = self:GetFrameRef("wprobe")
probe:ClearAllPoints()
probe:SetPoint("CENTER", "$cursor", 0, 0)
probe:Show()
probe:RegisterAutoHide(0)
]=]

-- Combat started with the wheel open (Load set "wtaken"): its state, from the attributes
local TAKE = [=[
WTAKEN = self:GetAttribute("wtaken")
if self:GetAttribute("wstate") ~= "open" then
    return
end
if WSERIAL ~= self:GetAttribute("wserial") then
    self:RunAttribute("_wparse")
end
MODE = self:GetAttribute("wmode")
PRESSED = newtable()
OPEN = tonumber(self:GetAttribute("wopen"))
if OPEN == 0 then
    OPEN = nil
end
SHUT = tonumber(self:GetAttribute("wshut"))
if SHUT == 0 then
    SHUT = nil
end
PHASE, PADOPEN, PREV = self:GetAttribute("wphase"), tonumber(self:GetAttribute("wpadopen")), nil
if PADOPEN == 0 then
    PADOPEN = nil
end
SEL, POINTED, STILLX, STILLY, LASTX, LASTY, MOVED, ARMX, ARMY = 0, nil, nil, nil, nil, nil, nil, nil, nil
if MODE == "mouse" then
    self:RunAttribute("_warm")
end
]=]

-- The gamepad's stick now, through the pad rules; picking by direction with the mouse ("dir"),
-- the cursor's direction from the middle as the stick (length 1; 0 in the middle)
local PAD_SAMPLE = [=[
if MODE == "dir" then
    local fx, fy = self:GetFrameRef("wanchor"):GetMousePosition()
    if fx then
        local size = self:GetAttribute("wsize")
        local dx, dy = (fx - 0.5) * size, (fy - 0.5) * size
        local d = math.sqrt(dx * dx + dy * dy)
        if d >= WHEEL.hub then
            self:RunAttribute("_padpoint", dx / d, dy / d, 1, PREV)
        else
            self:RunAttribute("_padpoint", 0, 0, 0, PREV)
        end
    else
        POINTED, SEL = nil, 0
    end
else
    local state = GetGamePadState()
    local stick = state and state.sticks and WHEEL.stick and state.sticks[WHEEL.stick]
    if stick then
        self:RunAttribute("_padpoint", stick.x, stick.y, stick.len, PREV)
    else
        POINTED, SEL = nil, 0
    end
end
if PHASE == "items" then
    PREV = SEL > 0 and SEL or nil
else
    PREV = POINTED
end
self:SetAttribute("wpadprev", PREV or 0)
]=]

-- A gamepad button let go while the wheel is open: the plan id of what it uses, or nil. The
-- rules of Gamepad.lua's Plan: letting go of the wheel button uses what is pointed at (with
-- click-to-confirm it only closes); enter enters the category pointed at, or uses the item or
-- the category of one action; back goes back to the categories. click: a mouse click as the
-- enter or back button (picking by direction), which needs no press while the wheel was open.
local PAD_RELEASE = [=[
local button, click = ...
if (button == "WheelPadEnter" or button == "WheelPadBack") and not PRESSED[button] and not click then
    return nil
end
PRESSED[button] = nil
self:RunAttribute("_padsample")
local items = PHASE == "items"
local id = nil
if items and SEL > 0 then
    id = WHEEL.nodes[PADOPEN].items[SEL].plan
elseif not items and SEL == -1 then
    id = WHEEL.nodes[POINTED].direct
end
if id == 0 then
    id = nil
end
if button == "WheelPad" then
    if self:GetAttribute("wconfirm") then
        id = nil
    end
    self:RunAttribute("_wclose")
    return id
end
if button == "WheelPadEnter" then
    if id then
        self:RunAttribute("_wclose")
        return id
    end
    if items then
        PHASE, PADOPEN = "categories", nil
    elseif POINTED then
        PHASE, PADOPEN = "items", POINTED
    end
elseif items then
    PHASE, PADOPEN = "categories", nil
end
PREV = nil
self:SetAttribute("wpadprev", 0)
self:SetAttribute("wphase", PHASE)
self:SetAttribute("wpadopen", PADOPEN or 0)
return nil
]=]

-- A look at the cursor. kind: "move" (the probe: the cursor moved this frame), "tick" (the
-- clock, five times a second: resting counts when it did not move since the last tick) or nil
-- (a press).
local SAMPLE = [=[
local kind = ...
if WTAKEN ~= self:GetAttribute("wtaken") then
    self:RunAttribute("_wtake")
end
if self:GetAttribute("wstate") ~= "open" or not WHEEL or MODE ~= "mouse" then
    return
end
local fx, fy = self:GetFrameRef("wanchor"):GetMousePosition()
if not fx then
    return
end
local size = self:GetAttribute("wsize")
local dx, dy = (fx - 0.5) * size, (fy - 0.5) * size
local rested, quick = nil, nil
if kind == "move" then
    -- The probe is a square a quick step either way from where it was put, so the cursor got
    -- out of it more than a quick step further only by moving fast. (Moving on that fast, it
    -- is off the new probe before the hover driver looks: nothing more until the next tick.)
    if ARMX and math.max(math.abs(dx - ARMX), math.abs(dy - ARMY)) > 2 * WHEEL.quickStep then
        quick = 1
    end
    MOVED = 1
elseif kind == "tick" then
    if not MOVED and STILLX and (dx - STILLX) ^ 2 + (dy - STILLY) ^ 2 <= WHEEL.still ^ 2 then
        rested = 1
    end
    MOVED = nil
    STILLX, STILLY = dx, dy
end
LASTX, LASTY = dx, dy
if kind then
    -- (the probe is put back here after this look)
    ARMX, ARMY = dx, dy
end
self:RunAttribute("_point", dx, dy, rested, quick)
if (OPEN or 0) ~= self:GetAttribute("wopen") then
    self:SetAttribute("wopen", OPEN or 0)
end
if (SHUT or 0) ~= self:GetAttribute("wshut") then
    self:SetAttribute("wshut", SHUT or 0)
end
]=]

local CLOSE_WHEEL = [=[
self:SetAttribute("wstate", "closed")
local probe = self:GetFrameRef("wprobe")
probe:UnregisterAutoHide()
probe:Hide()
self:GetFrameRef("wcatcher"):Hide()
-- The keys the open wheel took: back to what the runner bound them to (a favorite or Continue
-- on the gamepad's enter or back button), or to nothing
local taken = "ESCAPE=;"
if MODE == "pad" and WHEEL then
    taken = taken .. WHEEL.padKeys
end
for key in gmatch(taken, "([^;=]+)=") do
    self:RunAttribute("_ownkey", key)
end
self:SetAttribute("wstate", "closed")
]=]

-- A release or click while the wheel is open: the plan id of what it uses, or nil. The wheel
-- key's release closes the wheel (with click-to-confirm it only closes it); a click uses the
-- selected item and keeps the wheel open when there is none; the right button cancels when
-- the General page says so; Escape closes it.
local RELEASE = [=[
local button = ...
if WTAKEN ~= self:GetAttribute("wtaken") then
    self:RunAttribute("_wtake")
end
if self:GetAttribute("wstate") ~= "open" then
    return nil
end
if button == "WheelEscape" then
    self:RunAttribute("_wclose")
    return nil
end
if MODE == "pad" then
    if button == "WheelPad" or button == "WheelPadEnter" or button == "WheelPadBack" then
        return self:RunAttribute("_padrelease", button)
    end
    return nil
end
if MODE == "dir" then
    -- Picking by direction: the wheel key as the gamepad's wheel button, a left click as its
    -- enter button, the right button as its back button (unless it closes the wheel)
    if button == "WheelRight" and self:GetAttribute("wrightcancels") then
        self:RunAttribute("_wclose")
        return nil
    end
    local as = nil
    if button == "WheelKey" then
        as = "WheelPad"
    elseif button == "WheelClick" then
        as = "WheelPadEnter"
    elseif button == "WheelRight" then
        as = "WheelPadBack"
    end
    if as then
        return self:RunAttribute("_padrelease", as, 1)
    end
    return nil
end
if button ~= "WheelKey" and button ~= "WheelClick" and button ~= "WheelRight" then
    return nil
end
if button == "WheelRight" then
    if self:GetAttribute("wrightcancels") then
        self:RunAttribute("_wclose")
        return nil
    end
    -- Back (Wheel.lua aim.Back): the open category closes and stays closed; it never closes
    -- the wheel, as the gamepad's back
    self:RunAttribute("_wsample")
    if OPEN then
        SHUT, OPEN, SEL = OPEN, nil, 0
        self:SetAttribute("wopen", 0)
        self:SetAttribute("wshut", SHUT)
    end
    return nil
end
self:RunAttribute("_wsample")
local id = nil
if OPEN and SEL ~= 0 then
    local node = WHEEL.nodes[OPEN]
    if SEL == -1 then
        id = node.direct
    elseif node.items[SEL] then
        id = node.items[SEL].plan
    end
    if id == 0 then
        id = nil
    end
end
if button == "WheelKey" then
    if self:GetAttribute("wconfirm") then
        id = nil
    end
    self:RunAttribute("_wclose")
    return id
end
-- A click uses what is right under it; with click-to-confirm, a click anywhere else the
-- selected one
local under = LASTX and self:RunAttribute("_under", LASTX, LASTY) or 0
if under > 0 then
    id = under
elseif not self:GetAttribute("wconfirm") then
    id = nil
end
if id then
    self:RunAttribute("_wclose")
end
return id
]=]

-- The clock: the state driver sets "state-pulse" to 1 at each tick of the game's clock (five times
-- a second unless made faster); setting it back to 0 makes the next one a change again. With a
-- faster clock (CombatPairs.lua, another addon) only every "every"-th tick counts: resting and the
-- hysteresis count ticks (W.MatchGamePace). "everyserial" starts the count anew each combat.
local PULSE = [=[
if newstate == 1 then
    self:SetAttribute("state-pulse", 0)
    if PEVERY ~= self:GetAttribute("everyserial") then
        PEVERY, PTICKS = self:GetAttribute("everyserial"), 0
    end
    PTICKS = PTICKS + 1
    if PTICKS >= (self:GetAttribute("every") or 1) then
        PTICKS = 0
        self:GetFrameRef("runner"):RunAttribute("_wtick")
    end
end
]=]

-- Each tick of the clock: the mouse wheel looks at the cursor (and puts the probe back on it,
-- should it have lost it); the gamepad wheel at the stick, for the next pick's hysteresis
local TICK = [=[
if WTAKEN ~= self:GetAttribute("wtaken") then
    self:RunAttribute("_wtake")
end
if self:GetAttribute("wstate") ~= "open" or not WHEEL then
    return
end
if MODE ~= "mouse" then
    self:RunAttribute("_padsample")
    return
end
self:RunAttribute("_wsample", "tick")
-- Always put back: a probe the cursor was not over when it was placed never hides (the hover
-- driver waits for the cursor to enter it first)
self:RunAttribute("_warm")
]=]

-- The probe was hidden: the cursor moved (or the wheel closed)
local PROBE_HIDDEN = [=[
if control:GetAttribute("wstate") == "open" and MODE == "mouse" then
    control:RunAttribute("_wsample", "move")
    control:RunAttribute("_warm")
end
]=]

-- The full-screen button's clicks, as the runner's wheel buttons
local CATCHER_PREFIX = [=[
if button == "LeftButton" then
    button = "WheelClick"
elseif button == "RightButton" then
    button = "WheelRight"
else
    return false
end
]=]

W.SNIPPETS = {
    _wparse = PARSE, _point = POINT, _padpoint = PAD_POINT, _wdown = DOWN, _wsample = SAMPLE, _padsample = PAD_SAMPLE,
    _wclose = CLOSE_WHEEL, _wrelease = RELEASE, _padrelease = PAD_RELEASE, _wtake = TAKE, _under = UNDER, _warm = ARM, _wtick = TICK,
}
W.PULSE, W.PROBE_HIDDEN = PULSE, PROBE_HIDDEN

-- What the wheel shows: the same snippet, run here on the secure wheel's state -----------------

local display = { env = nil, point = nil, parse = nil, serial = nil }

local function Compile(body, env)
    local chunk = assert(loadstring("return function(self, ...) " .. body .. "\nend"))
    local fn = chunk()
    setfenv(fn, env)
    return fn
end

-- The runner's attributes, read the way a snippet reads them
local reader = {}
function reader:GetAttribute(name)
    return CharadesCombatRunner and CharadesCombatRunner:GetAttribute(name)
end

-- The snippets' environment here, with the wheel's layout as the runner has it now
local function Prepare()
    local runner = CharadesCombatRunner
    if not runner then
        return nil
    end
    if not display.env then
        display.env = { newtable = function() return {} end, math = math, strsplit = strsplit, gmatch = string.gmatch, tonumber = tonumber }
        display.point = Compile(POINT, display.env)
        display.padPoint = Compile(PAD_POINT, display.env)
        display.parse = Compile(PARSE, display.env)
    end
    if display.env.WSERIAL ~= runner:GetAttribute("wserial") then
        display.parse(reader)
    end
    return display.env
end

local probeWasOff -- the probe was not under the cursor in the frame before

-- Whether the cursor is on the probe. Should the game refuse the question in combat (not seen
-- in its sources, not tried), the probe counts as on it: the wheel then shows the runner's state.
local function ProbeUnderCursor()
    local ok, over = pcall(probe.IsMouseOver, probe)
    return not ok or over
end

-- What "_point" makes of this cursor offset from the secure wheel's state now, without quick or
-- rest (as a release looks): the open category and the selection, and the secure wheel's open
-- category. nil, 0 without a wheel.
function W.Pick(dx, dy)
    local env = Prepare()
    if not env then
        return nil, 0, nil
    end
    local open = tonumber(CharadesCombatRunner:GetAttribute("wopen")) or 0
    open = open > 0 and open or nil
    local shut = tonumber(CharadesCombatRunner:GetAttribute("wshut")) or 0
    env.OPEN, env.SEL, env.SHUT = open, 0, shut > 0 and shut or nil
    display.point(reader, dx, dy, nil, nil)
    return env.OPEN, env.SEL, open
end

-- The open category and the selection the wheel shows for this cursor offset
function W.Display(dx, dy)
    local picked, selected, open = W.Pick(dx, dy)
    -- Which category is open is the secure wheel's to say (its timing cannot be copied here):
    -- until it opens another, nothing of the other is selected. Except when it has lost the
    -- cursor (the probe not under it two frames running: one frame is the hover driver not
    -- having looked yet): then what a release would use now.
    local off = probe ~= nil and probe:IsShown() and not ProbeUnderCursor()
    local lost = off and probeWasOff
    probeWasOff = off
    if picked ~= open and not lost then
        return open, 0
    end
    return picked, selected
end

-- Whether the secure wheel is open
function W.IsOpen()
    local runner = CharadesCombatRunner
    return runner ~= nil and runner:GetAttribute("wstate") == "open"
end

-- The gamepad wheel's phase as the secure wheel has it: "categories" or "items", and the
-- category entered
function W.PadPhase()
    local runner = CharadesCombatRunner
    local entered = runner and tonumber(runner:GetAttribute("wpadopen")) or 0
    return runner and runner:GetAttribute("wphase") or "categories", entered > 0 and entered or nil
end

-- What the stick (x, y, length) points at, as "_padpoint" decides it: the category pointed at
-- and the selection
function W.PadDisplay(x, y, length)
    local env = Prepare()
    if not env then
        return nil, 0
    end
    env.PHASE, env.PADOPEN = W.PadPhase()
    local prev = tonumber(CharadesCombatRunner:GetAttribute("wpadprev")) or 0
    display.padPoint(reader, x, y, length, prev > 0 and prev or nil)
    return env.POINTED, env.SEL
end

-- Loading when combat starts ----------------------------------------------------------------------

local recent -- Recent as it was when combat started, while the secure wheel has it
local keys = {} -- the wheel's keys bound to the runner: key -> button

-- The wheel's tick at the game's own pace (0.2 s), should its clock be faster (CombatPairs.lua,
-- or another addon): it comes at every n-th tick then. Before combat locks the attribute.
function W.MatchGamePace()
    if not pulse or InCombatLockdown() then
        return
    end
    local pace = tonumber(SecureStateDriverManager and SecureStateDriverManager:GetAttribute("updatetime")) or 0.2
    pulse:SetAttribute("every", math.max(1, math.floor(0.2 / math.max(pace, 0.01) + 0.5)))
    pulse:SetAttribute("everyserial", (pulse:GetAttribute("everyserial") or 0) + 1)
end

-- Recent as the wheel shows it in combat; nil out of combat
function W.Recent()
    return recent
end

local function Number(value)
    return string.format("%.3f", value or 0)
end

-- The gamepad's enter and back keys while the wheel is open, as "key=WheelPadEnter;..."
local function PadKeys()
    local list = {}
    for _, entry in ipairs(ns.Gamepad.WheelButtonKeys()) do
        table.insert(list, entry[1] .. "=" .. (entry[2] == "enter" and "WheelPadEnter" or "WheelPadBack"))
    end
    return table.concat(list, ";")
end

-- The wheel's keys and what they click on the runner: a keyboard key opens the wheel for the
-- mouse, a gamepad button for the stick (when the client can tell the runner where it points)
local function WheelKeys()
    local list = {}
    local padWorks = ns.Gamepad.StickIndex() ~= nil
    for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
        if not ns.Gamepad.PadButton(key) then
            list[key] = "WheelKey"
        elseif padWorks then
            list[key] = "WheelPad"
        end
    end
    return list
end

-- The wheel's layout as attributes, its actions as plans (add: action -> plan id)
local function Load(add, runner)
    keys = WheelKeys()
    recent = nil
    W.taken = false
    runner:SetAttribute("wheel", nil)
    runner:SetAttribute("wstate", "closed")
    if not next(keys) or not anchor then
        return
    end
    recent = {}
    for _, action in ipairs(ns.RecentActions()) do
        table.insert(recent, action)
    end
    local data = ns.WheelCombatData()
    if not data then
        recent = nil
        return
    end
    local widths = {}
    for band, width in ipairs(data.itemWidths or {}) do
        widths[band] = Number(width)
    end
    local head = {
        style = data.ring and "ring" or "boxes", hub = Number(data.hub), reach = Number(data.reach),
        selectFrom = Number(data.selectFrom), openAt = data.openAt or 0, ox = Number(data.offsetX), oy = Number(data.offsetY),
        halfW = Number(data.nodeHalfWidth), halfH = Number(data.nodeHalfHeight), itemW = Number(data.itemWidth),
        tol = Number(data.tolerance), still = Number(data.stillReach), count = #data.nodes, way = Number(data.wayFrom),
        slots = data.slots or 0, innerW = Number(data.innerWidth), bands = data.bands or 0, bandItems = data.bandItems or 0,
        r1 = Number(data.bandRadius1), depth = Number(data.bandDepth), gap = Number(data.bandGap), widths = table.concat(widths, ","),
        deadZone = Number(data.deadZone), padReach = Number(data.padReach), stick = ns.Gamepad.StickIndex() or 0,
        padKeys = PadKeys(), itemH = Number(data.itemHeight), quickStep = Number(data.quickStep), hysteresis = Number(data.hysteresis),
        direction = data.direction and "1" or "0", slack = Number(data.endSlack),
    }
    local fields = {}
    for index, name in ipairs(HEAD) do
        fields[index] = assert(head[name], name)
    end
    runner:SetAttribute("wheel", table.concat(fields, FIELD))
    -- Two quick steps across: a move is seen once the cursor goes a quick step, and the probe is
    -- lost only when the cursor goes on faster than a quick step a frame (the quick speed)
    local probeSize = math.max(PROBE_SIZE, 2 * (data.quickStep or 0))
    probe:SetSize(probeSize, probeSize)
    for index, node in ipairs(data.nodes) do
        local items = {}
        for k, item in ipairs(node.items) do
            items[k] = (add(item.action) or 0) .. ":" .. Number(item.x) .. ":" .. Number(item.y) .. ":" .. Number(item.angle)
                .. ":" .. Number(item.padClock or -1) .. ":" .. Number(item.dirClock or -1)
        end
        runner:SetAttribute("wnode" .. index, table.concat({
            node.direct and add(node.direct) or 0, node.slot, Number(node.clock), Number(node.x), Number(node.y),
            Number(node.angle), node.count, Number(node.fan), table.concat(items, ";"), Number(node.padClock),
            Number(node.itemReach or 180),
        }, FIELD))
    end
    -- Combat started while the wheel was open with the mouse: the secure wheel goes on with it
    local taken = data.taken
    if taken then
        if taken.pad then
            runner:SetAttribute("wmode", taken.mouse and "dir" or "pad")
            runner:SetAttribute("wphase", taken.phase)
            runner:SetAttribute("wpadopen", taken.open or 0)
            runner:SetAttribute("wpadprev", 0)
            runner:SetAttribute("wshut", 0)
            if taken.mouse then
                anchor:ClearAllPoints()
                anchor:SetPoint("CENTER", UIParent, "BOTTOMLEFT", taken.x, taken.y)
            end
        else
            anchor:ClearAllPoints()
            anchor:SetPoint("CENTER", UIParent, "BOTTOMLEFT", taken.x, taken.y)
            runner:SetAttribute("wmode", "mouse")
            runner:SetAttribute("wopen", taken.open or 0)
            runner:SetAttribute("wshut", taken.shut or 0)
        end
        runner:SetAttribute("wstate", "open")
        runner:SetAttribute("wtaken", (runner:GetAttribute("wtaken") or 0) + 1)
    end
    W.taken = taken
    runner:SetAttribute("wsize", SIZE)
    runner:SetAttribute("wconfirm", ns.db.wheelConfirmClick and true or nil)
    runner:SetAttribute("wrightcancels", ns.db.wheelRightClickCancels and true or nil)
    runner:SetAttribute("wserial", (runner:GetAttribute("wserial") or 0) + 1)
end

local function Bind(runner)
    if not runner:GetAttribute("wheel") then
        return
    end
    anchor:Show()
    W.MatchGamePace()
    RegisterStateDriver(pulse, "pulse", "1")
    -- (added to "ownkeys": a key the runner takes for a while, a gamepad pair's, comes back to it)
    local own = { runner:GetAttribute("ownkeys") }
    for key, button in pairs(keys) do
        SetOverrideBindingClick(runner, true, key, runner:GetName(), button)
        table.insert(own, key .. "=" .. button)
    end
    runner:SetAttribute("ownkeys", table.concat(own, ";"))
    if W.taken then
        if W.taken.pad and not W.taken.mouse then
            for _, entry in ipairs(ns.Gamepad.WheelButtonKeys()) do
                SetOverrideBindingClick(runner, true, entry[1], runner:GetName(), entry[2] == "enter" and "WheelPadEnter" or "WheelPadBack")
            end
        else
            catcher:Show()
        end
        SetOverrideBindingClick(runner, true, "ESCAPE", runner:GetName(), "WheelEscape")
    end
end

-- After combat: the wheel opened in combat closes (the wheel key's release would reach the
-- wheel of out of combat, which did not open it)
local function Unload(runner)
    recent, probeWasOff = nil, nil
    if pulse then
        UnregisterStateDriver(pulse, "pulse")
    end
    -- Closed first: the probe's OnHide would otherwise look at the cursor and put it back
    runner:SetAttribute("wstate", "closed")
    if anchor then
        anchor:Hide()
        catcher:Hide()
        UnregisterAutoHide(probe)
        probe:Hide()
    end
    ns.ShowCombatWheel(false)
end

-- After a press: the wheel shows open or closed as the secure wheel has it
local function Sync(runner)
    local mode = runner:GetAttribute("wmode")
    ns.ShowCombatWheel(runner:GetAttribute("wstate") == "open", mode == "pad", mode == "dir")
end

local function Create(runner)
    anchor = CreateFrame("Frame", "CharadesCombatWheelAnchor", UIParent, "SecureHandlerBaseTemplate")
    anchor:SetSize(SIZE, SIZE)
    anchor:SetPoint("CENTER")
    anchor:EnableMouse(false)
    anchor:SetAlpha(0)
    anchor:Hide()
    catcher = CreateFrame("Button", "CharadesCombatWheelCatcher", UIParent, "SecureActionButtonTemplate")
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(100)
    catcher:RegisterForClicks("AnyUp", "AnyDown")
    catcher:SetAttribute("useOnKeyDown", false)
    catcher:Hide()
    probe = CreateFrame("Frame", "CharadesCombatWheelProbe", UIParent, "SecureHandlerBaseTemplate")
    probe:SetSize(PROBE_SIZE, PROBE_SIZE)
    probe:SetPoint("CENTER")
    probe:EnableMouse(false)
    probe:SetAlpha(0)
    probe:Hide()
    SecureHandlerWrapScript(probe, "OnHide", runner, PROBE_HIDDEN)
    runner:SetFrameRef("wprobe", probe)
    pulse = CreateFrame("Frame", "CharadesCombatPulse", UIParent, "SecureHandlerStateTemplate")
    pulse:SetAttribute("_onstate-pulse", PULSE)
    pulse:SetFrameRef("runner", runner)
    runner:SetFrameRef("wanchor", anchor)
    runner:SetFrameRef("wcatcher", catcher)
    return catcher, CATCHER_PREFIX
end

-- The out-of-combat wheel button (Wheel.lua's CharadesSecureWheel): when combat starts while
-- its key is held, the key's release may still go to it rather than to the runner; while the
-- secure wheel is open it acts for the runner then
local FORWARD = [=[
if control:GetAttribute("wstate") ~= "open" then
    return
end
if button == "PadEnter" then
    button = "WheelPadEnter"
elseif button == "PadBack" then
    button = "WheelPadBack"
elseif button ~= "WheelKey" and button ~= "WheelPad" then
    return
end
]=]

function W.Forward(button)
    Core.Forward(button, FORWARD)
end

Core.AddPart({ snippets = W.SNIPPETS, create = Create, load = Load, bind = Bind, unload = Unload, sync = Sync })
