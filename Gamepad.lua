local _, ns = ...

-- Gamepad input for the wheel: whether a gamepad is in use, the stick that points in the wheel
-- and the buttons used in it (Wheel.lua decides what they do).
--
-- While the wheel is open, a frame takes the events of both sticks, so they move neither the
-- character nor the camera (the game acts on stick events no frame took). After the wheel
-- closes, the sticks stay taken until the wheel's stick is back in the middle, or the camera
-- would jump with a stick still pushed.
--
-- Out of combat the enter and back buttons are override bindings that click the wheel's secure
-- button (a click can send chat text). In combat bindings cannot change: a frame shown with the
-- wheel takes the gamepad buttons instead and hands them to the wheel.
--
-- What the stick picks is decided by pure functions (StickClock, PickNearest: no frames and no
-- game state), so the same rules can later run in secure code in combat
-- (docs/combat-wheel-plan.md).

local G = {}
ns.Gamepad = G

local HOLD_TIMEOUT = 0.6 -- seconds a released stick stays taken at most
G.HYSTERESIS = 6 -- degrees: a pick changes only when the stick is clearly nearer another one

-- The buttons the options have names for; any other button the game reports keeps its own
-- name (PADPADDLE1, ...)
G.BUTTON_NAMES = {
    PADLTRIGGER = "Left trigger", PADRTRIGGER = "Right trigger",
    PADLSHOULDER = "Left shoulder", PADRSHOULDER = "Right shoulder",
    PAD1 = "Bottom button (A / Cross)", PAD2 = "Right button (B / Circle)",
    PAD3 = "Left button (X / Square)", PAD4 = "Top button (Y / Triangle)",
    PADLSTICK = "Left stick press", PADRSTICK = "Right stick press",
    PADDUP = "D-pad up", PADDDOWN = "D-pad down", PADDLEFT = "D-pad left", PADDRIGHT = "D-pad right",
    PADBACK = "Back / Share", PADFORWARD = "Start / Options",
}

function G.ButtonName(button)
    return button and (G.BUTTON_NAMES[button] or button) or "none"
end

-- The button part of a binding ("SHIFT-PADRTRIGGER" is PADRTRIGGER), or nil for a key that
-- is no gamepad button
function G.PadButton(key)
    local button = key and string.match(key, "([^%-]+)$")
    if button and string.find(button, "^PAD") then
        return button
    end
    return nil
end

-- A button the game's gamepad options use as Shift, Ctrl or Alt: when binding, it is a
-- modifier held for the next button, not a button of its own
function G.IsModifierButton(button)
    if not GetCVar then
        return false
    end
    for _, modifier in ipairs({ "Shift", "Ctrl", "Alt" }) do
        if GetCVar("GamePadEmulate" .. modifier) == button then
            return true
        end
    end
    return false
end

-- The gamepad buttons the wheel is bound to (Key Bindings page)
function G.WheelButtons()
    local found = {}
    for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
        local button = G.PadButton(key)
        if button then
            found[button] = true
        end
    end
    return found
end

-- Settings (Gamepad options page) ----------------------------------------------------------

-- The raw stick the wheel follows: "Left" or "Right"
function G.Stick()
    return ns.db and ns.db.gamepadStick == "LEFT" and "Left" or "Right"
end

function G.DeadZone()
    local value = tonumber(ns.db and ns.db.gamepadDeadZone) or 0.25
    -- The range the Gamepad page offers
    return math.max(0.1, math.min(0.5, value))
end

-- The enter button: the one chosen, or by default the trigger the wheel is not bound to; when
-- the game uses that one as Shift, Ctrl or Alt, the next free button of the same hand
function G.EnterButton()
    local chosen = ns.db and ns.db.gamepadEnter
    if chosen and chosen ~= "AUTO" then
        return chosen
    end
    local wheelButtons = G.WheelButtons()
    local candidates = wheelButtons.PADLTRIGGER and { "PADRTRIGGER", "PADRSHOULDER", "PADLSHOULDER", "PAD1" }
        or { "PADLTRIGGER", "PADLSHOULDER", "PADRSHOULDER", "PAD1" }
    for _, button in ipairs(candidates) do
        if not wheelButtons[button] and not G.IsModifierButton(button) then
            return button
        end
    end
    return candidates[1]
end

function G.BackButton()
    return ns.db and ns.db.gamepadBack or "PAD2"
end

-- True when the game has gamepad support turned on and a gamepad is connected
function G.IsActive()
    if not (C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()) then
        return false
    end
    return C_GamePad.GetActiveDeviceID() ~= nil
end

-- The active gamepad's mapped state (sticks, buttons), or nil
local function DeviceState()
    if not (C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceMappedState) then
        return nil
    end
    local device = C_GamePad.GetActiveDeviceID()
    return device and C_GamePad.GetDeviceMappedState(device) or nil
end

-- Whether a gamepad button of the wheel is held now. For the plain wheel binding, which cannot
-- tell a gamepad button from a key: with the wheel on gamepad buttons only it is one; else the
-- gamepad is asked.
function G.IsWheelButtonDown()
    if not G.IsActive() then
        return false
    end
    local keys = { GetBindingKey("CHARADES_WHEEL") }
    local onlyPad = #keys > 0
    for _, key in ipairs(keys) do
        if not G.PadButton(key) then
            onlyPad = false
        end
    end
    if onlyPad then
        return true
    end
    local state = DeviceState()
    if not (state and state.buttons and C_GamePad.ButtonBindingToIndex) then
        return false
    end
    for button in pairs(G.WheelButtons()) do
        local index = C_GamePad.ButtonBindingToIndex(button)
        if index and state.buttons[index + 1] then
            return true
        end
    end
    return false
end

-- Whether the gamepad reports a button of the wheel held: true or false, nil when it cannot tell
function G.WheelButtonHeld()
    local state = G.IsActive() and DeviceState()
    if not (state and state.buttons and C_GamePad.ButtonBindingToIndex) then
        return nil
    end
    local any = false
    for button in pairs(G.WheelButtons()) do
        local index = C_GamePad.ButtonBindingToIndex(button)
        if index then
            any = true
            if state.buttons[index + 1] then
                return true
            end
        end
    end
    if any then
        return false
    end
    return nil
end

-- "/charades gamepad debug": what reaches the wheel, printed to chat
G.debug = false

function G.Debug(text)
    if G.debug then
        ns.Print("gamepad: " .. text)
    end
end

-- The pure rules ---------------------------------------------------------------------------

-- The stick's direction as clock degrees (0 up, clockwise), or nil inside the dead zone
function G.StickClock(x, y, length, deadZone)
    if not length or length <= deadZone then
        return nil
    end
    return math.deg(math.atan2(x, y)) % 360
end

local function Distance(a, b)
    local difference = math.abs(a - b) % 360
    return difference > 180 and 360 - difference or difference
end
G.Distance = Distance

-- The index of the centre (clock degrees; missing entries are skipped) nearest to clock, or
-- nil when clock is nil or the nearest is further than reach. The previous pick stays until
-- another one is nearer by more than hysteresis, so the pick does not flicker on a border.
function G.PickNearest(clock, centers, previous, reach, hysteresis)
    if not clock then
        return nil
    end
    local best, bestDistance
    for index, center in pairs(centers) do
        local distance = Distance(clock, center)
        if not bestDistance or distance < bestDistance or (distance == bestDistance and index < best) then
            best, bestDistance = index, distance
        end
    end
    if not best then
        return nil
    end
    local previousCenter = previous and centers[previous]
    if previousCenter and previous ~= best then
        local previousDistance = Distance(clock, previousCenter)
        if previousDistance <= reach + hysteresis and previousDistance - bestDistance <= hysteresis then
            return previous
        end
    end
    if bestDistance > reach then
        return nil
    end
    return best
end

-- What a gamepad button does in the wheel. kind: "enter", "back" or "release" (the wheel
-- button let go). state: phase ("categories" or "items"), pointed (the category pointed at),
-- pointedAction (its action when it is a category of one action), selectedAction (the item
-- pointed at in the items), confirmClick (General page: the enter button uses an item,
-- letting go only closes). Returns a plan for the wheel, or nil for nothing:
--   { close = true, run = true/false, action = ... }  close the wheel, maybe using action
--   { enter = index }                                  show the items of category index
--   { back = true }                                    back to the categories
function G.Plan(kind, state)
    local items = state.phase == "items"
    if kind == "release" then
        local action = items and state.selectedAction or (not items and state.pointedAction) or nil
        local run = not state.confirmClick and action ~= nil
        return { close = true, run = run, action = run and action or nil }
    elseif kind == "enter" then
        if items then
            if state.selectedAction then
                return { close = true, run = true, action = state.selectedAction }
            end
            return { back = true }
        end
        if state.pointedAction then
            return { close = true, run = true, action = state.pointedAction }
        end
        if state.pointed then
            return { enter = state.pointed }
        end
    elseif kind == "back" and items then
        return { back = true }
    end
    return nil
end

-- Item k of count around the whole circle: the first at the top, then clockwise
function G.CircleClock(k, count)
    return (k - 1) * 360 / count
end

-- Frames -----------------------------------------------------------------------------------

local blocker -- takes the stick events
local buttons -- in combat: takes the gamepad buttons while the wheel is open
local reading = false -- the wheel is open and reads the stick
local holdUntil -- after the wheel closed: take the sticks until then, or until the stick rests
local stickX, stickY, stickLength = 0, 0, 0
local onButton -- the wheel's handler: onButton("enter" | "back" | "release")

-- Whether the blocker passes the event it is handling on to the game. Decided per event:
-- sticks are kept (from the character and camera), buttons go on to their bindings (the wheel
-- button's release, enter, back). The flag cannot change in combat: there it stays at "keep",
-- and the buttons frame takes the buttons instead.
local function PassOn(frame, pass)
    if not InCombatLockdown() then
        frame:SetPropagateKeyboardInput(pass)
    end
end

local function OnStick(self, stick, x, y, length)
    PassOn(self, false)
    if stick ~= G.Stick() then
        return
    end
    stickX, stickY, stickLength = x or 0, y or 0, length or 0
    if not reading and stickLength <= G.DeadZone() then
        holdUntil = nil
        blocker:Hide()
    end
end

-- Made at load: propagation flags cannot be set in combat, and the wheel can open in combat
local function CreateFrames()
    local frame = CreateFrame("Frame", nil, UIParent)
    if not frame.EnableGamePadStick then
        return -- a client without gamepad support
    end
    blocker = frame
    -- Above everything, so it gets the stick events first; showing and hiding works in combat
    blocker:SetFrameStrata("TOOLTIP")
    -- Keeps what it gets unless it says otherwise (PassOn): a frame taking the sticks this way
    -- would take the gamepad buttons too, so it takes them as well and passes each one on
    blocker:SetPropagateKeyboardInput(false)
    blocker:EnableGamePadStick(true)
    blocker:SetScript("OnGamePadStick", OnStick)
    if blocker.EnableGamePadButton then
        blocker:EnableGamePadButton(true)
        blocker:SetScript("OnGamePadButtonDown", function(self) PassOn(self, true) end)
        blocker:SetScript("OnGamePadButtonUp", function(self) PassOn(self, true) end)
    end
    blocker:SetScript("OnUpdate", function(self)
        if not reading and holdUntil and GetTime() >= holdUntil then
            holdUntil = nil
            self:Hide()
        end
    end)
    blocker:Hide()

    buttons = CreateFrame("Frame", nil, UIParent)
    buttons:SetFrameStrata("TOOLTIP")
    buttons:SetPropagateKeyboardInput(false)
    buttons:EnableGamePadButton(true)
    buttons:SetScript("OnGamePadButtonDown", function(_, button)
        -- On the press: in combat nothing secure runs, so there is no reason to wait for the
        -- release the way the out-of-combat bindings do
        if not onButton then
            return
        end
        if button == G.EnterButton() then
            onButton("enter")
        elseif button == G.BackButton() then
            onButton("back")
        end
    end)
    buttons:SetScript("OnGamePadButtonUp", function(_, button)
        if onButton and G.WheelButtons()[button] then
            onButton("release")
        end
    end)
    buttons:Hide()

    -- Combat starts right after a button was passed on: keep the sticks in combat too (the last
    -- moment the flag can change)
    ns.OnCombatStart(function()
        pcall(blocker.SetPropagateKeyboardInput, blocker, false)
    end)

    -- For the debug output: every gamepad button the game reports, passed on untouched
    local watcher = CreateFrame("Frame", nil, UIParent)
    watcher:SetPropagateKeyboardInput(true)
    watcher:EnableGamePadButton(true)
    watcher:SetScript("OnGamePadButtonDown", function(_, button) G.Debug("button down " .. tostring(button)) end)
    watcher:SetScript("OnGamePadButtonUp", function(_, button) G.Debug("button up " .. tostring(button)) end)
    watcher:Hide()
    G.watcher = watcher
end

function G.SetDebug(on)
    G.debug = on
    if G.watcher and not InCombatLockdown() then
        G.watcher:SetShown(on)
    end
end

-- False in a client without gamepad support
function G.IsSupported()
    return blocker ~= nil
end

-- The wheel opened with the gamepad: read the stick; in combat also take the buttons.
-- handler(kind) gets "enter", "back" and (in combat) "release".
function G.StartReading(handler)
    if not blocker or not G.IsActive() then
        return false
    end
    -- Keeping the sticks from the first event on (a button passed on last time set it to pass)
    PassOn(blocker, false)
    -- Where the stick is now: it may already be pushed, and the event may only come on a change
    stickX, stickY, stickLength = 0, 0, 0
    local state = DeviceState()
    if state and state.sticks and C_GamePad.StickIndexToConfigName then
        for index, stick in ipairs(state.sticks) do
            if C_GamePad.StickIndexToConfigName(index - 1) == G.Stick() then
                stickX, stickY, stickLength = stick.x or 0, stick.y or 0, stick.len or 0
            end
        end
    end
    reading, holdUntil, onButton = true, nil, handler
    blocker:Show()
    if InCombatLockdown() then
        buttons:Show()
    end
    return true
end

-- The wheel closed: stop reading; a stick still pushed stays taken until it rests
function G.StopReading()
    if not reading then
        return
    end
    reading, onButton = false, nil
    buttons:Hide()
    if stickLength > G.DeadZone() then
        holdUntil = GetTime() + HOLD_TIMEOUT
    else
        blocker:Hide()
    end
end

function G.IsReading()
    return reading
end

-- The stick as last reported: x, y (up is positive y), length 0..1
function G.StickState()
    return stickX, stickY, stickLength
end

-- Out of combat: the enter and back buttons click the wheel's secure button while it is open.
-- The bindings belong to owner and go with ClearOverrideBindings(owner).
function G.BindButtons(owner, buttonName)
    if InCombatLockdown() then
        return
    end
    local wheelButtons = G.WheelButtons()
    local enter, back = G.EnterButton(), G.BackButton()
    if not wheelButtons[enter] then
        SetOverrideBindingClick(owner, true, enter, buttonName, "PadEnter")
    end
    if back ~= enter and not wheelButtons[back] then
        SetOverrideBindingClick(owner, true, back, buttonName, "PadBack")
    end
end

-- /charades gamepad: what the game reports, for finding out why something does not work
function G.Describe()
    local lines = {}
    local function Add(text)
        table.insert(lines, text)
    end
    Add("gamepad support in this client: " .. (C_GamePad and "yes" or "no") .. (blocker and "" or " (no stick events)"))
    if C_GamePad then
        Add("turned on in the game options: " .. ((C_GamePad.IsEnabled and C_GamePad.IsEnabled()) and "yes" or "no"))
        local device = C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()
        Add("gamepad in use: " .. (device and ("yes (device " .. tostring(device) .. ")") or "no"))
        local state = DeviceState()
        if state and state.sticks then
            for index, stick in ipairs(state.sticks) do
                local name = C_GamePad.StickIndexToConfigName and C_GamePad.StickIndexToConfigName(index - 1) or index
                Add(string.format("stick %s: x %.2f, y %.2f, length %.2f", tostring(name), stick.x or 0, stick.y or 0, stick.len or 0))
            end
        end
    end
    local wheelKeys = { GetBindingKey("CHARADES_WHEEL") }
    Add("wheel bound to: " .. (#wheelKeys > 0 and table.concat(wheelKeys, ", ") or "nothing"))
    -- The usual reasons the wheel does not open from the gamepad, said plainly
    local padKeys = 0
    for _, key in ipairs(wheelKeys) do
        local button = G.PadButton(key)
        if button then
            padKeys = padKeys + 1
            if G.IsModifierButton(button) and button == key then
                Add("  " .. key .. " is Shift, Ctrl or Alt in the game's gamepad options: alone it never reaches a binding.")
            end
        end
    end
    if padKeys == 0 then
        Add("  no gamepad button: bind one to the wheel on the Key Bindings page (Key 2 keeps the mouse button).")
    end
    if GetCVar then
        local modifiers = {}
        for _, name in ipairs({ "Shift", "Ctrl", "Alt" }) do
            local value = GetCVar("GamePadEmulate" .. name)
            table.insert(modifiers, name .. " " .. ((value and value ~= "" and value ~= "none") and value or "none"))
        end
        Add("game's gamepad modifiers: " .. table.concat(modifiers, ", "))
    end
    Add("stick: " .. G.Stick() .. ", dead zone " .. math.floor(G.DeadZone() * 100 + 0.5) .. " %")
    local chosen = ns.db and ns.db.gamepadEnter
    Add("enter: " .. G.ButtonName(G.EnterButton()) .. ((not chosen or chosen == "AUTO") and " (automatic)" or " (chosen)")
        .. ", back: " .. G.ButtonName(G.BackButton()))
    return lines
end

CreateFrames()
