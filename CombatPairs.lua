local _, ns = ...

-- Gamepad pairs in combat, where the game does not act on its gamepad modifiers (WoW Forever).
--
-- Out of combat GamepadPairs.lua binds a pair's other button while the modifier's button is held.
-- In combat Lua may not bind, and binding the modifier's button to the runner would take it from
-- the game (in WoW Forever LT and RT switch the action bars). So the runner watches instead: at
-- each tick of the game's state driver clock it asks the gamepad which buttons are held
-- (GetGamePadState, allowed in secure code) and, while a modifier's button is held, binds the
-- other button of each pair with it to what the pair does on the runner (the wheel, a favorite,
-- Continue, Cancel). When the modifier is let go the button gets its own binding back. The same
-- rules as out of combat (GamepadPairs.Wanted): the modifiers held must be the pair's exactly; a
-- button held is not switched over (its release must reach the binding that got its press); while
-- the wheel is open nothing changes (it has bound its own buttons). Unlike out of combat, the
-- other order (the pair's button held first) does not open the wheel: its press went to the game.
--
-- The clock ticks every 0.2 s by default, so a pair works from up to that long after the modifier
-- was pressed, and a button let go is switched at the second tick that sees it up (a trigger
-- eased off is up for the gamepad a moment before its binding hears it; GamepadPairs.lua waits
-- RELEASE_GRACE for the same; the game's clock also ticks at once on some events, an action bar
-- page change for one, so two ticks may be only a frame apart). Besides the runner's keys, a
-- pair may be Charades' menu toggle: it is bound as the game's binding, no runner needed.
--
-- The Gamepad page may make the game's clock faster for the combat (SecureStateDriverManager's
-- "updatetime"): it counts for every state driver of the game and of other addons, so it is set
-- only for the combat, and what was there before is put back.

local P = {}
ns.CombatPairs = P

local Core = ns.CombatCore
local G = ns.Gamepad

-- The game's state driver clock (SecureStateDriver.lua's STATE_DRIVER_UPDATE_THROTTLE)
P.GAME_PACE = 0.2
-- The paces the Gamepad page offers, in seconds; 0 is off (no pairs in combat)
-- (the faster one a whole number of the game's ticks: the wheel's clock keeps its pace by
-- skipping ticks, see W.MatchGamePace)
P.PACES = { 0, 0.2, 0.1 }

-- The modifiers in a binding's name, in the game's order (as GamepadPairs.Prefix)
local ORDER = { "ALT", "CTRL", "SHIFT" }

-- The pace chosen on the Gamepad page (one of PACES)
function P.Pace()
    local pace = tonumber(ns.db and ns.db.gamepadPairsPace)
    for _, offered in ipairs(P.PACES) do
        if pace == offered then
            return pace
        end
    end
    return P.GAME_PACE
end

-- Whether this client needs the runner to make the pairs: the game does not act on its gamepad
-- modifiers (WoW Forever), and the Gamepad page has not turned them off
function P.Wanted()
    return ns.Flavor() == "forever" and P.Pace() > 0
end

-- The pairs among the keys bound to the runner (key -> runner button): one record per pair,
-- "button\031index\031prefix\031click" (index: the button's in the gamepad's state, counted from
-- 1), and every modifier that has a button as "name\031index" (all count, as out of combat: with
-- one not in the pair held too, the pair does nothing). Keys whose modifiers have no button, or
-- whose button is a modifier's, are no pairs.
function P.Records(keys, buttonOf, indexOf)
    local pairsList, modifiers = {}, {}
    for key, click in pairs(keys) do
        local button = G.PadButton(key)
        local prefix = button and string.match(key, "^(.+%-)[^%-]+$")
        local index = button and indexOf(button)
        local whole = prefix ~= nil and index ~= nil and not G.IsModifierButton(button)
        for _, modifier in ipairs(G.Modifiers(key)) do
            if not buttonOf(modifier) or not indexOf(buttonOf(modifier)) then
                whole = false
            end
        end
        if whole then
            table.insert(pairsList, table.concat({ button, index, prefix, click }, "\031"))
        end
    end
    -- (in a fixed order: the tests compare them, and the runner reads the modifiers in order)
    table.sort(pairsList)
    for _, modifier in ipairs(ORDER) do
        local index = buttonOf(modifier) and indexOf(buttonOf(modifier))
        if index then
            table.insert(modifiers, modifier .. "\031" .. index)
        end
    end
    return pairsList, modifiers
end

-- The snippets ----------------------------------------------------------------------------------

-- Each tick: the modifiers held, and for each pair's button let go, the binding it should have.
-- A click target is a runner button; "!NAME" a binding of the game's (Charades' menu toggle).
-- A button counts as let go once the gamepad has said so at two ticks running: a trigger eased
-- off may be up for the gamepad a moment before its binding hears the release (as
-- GamepadPairs.lua's RELEASE_GRACE). PBOUND: what each button is bound to for a pair (false its
-- own binding, "?" not known: "_ownkey" says so when it gives a key back, the open wheel's for one).
-- PHELD: the buttons bound to open the wheel that were seen held during this opening of it
-- (WOPENS, counted by the wheel): the ticks since they were last seen held.
local PAIRS = [=[
if PSERIAL ~= self:GetAttribute("pserial") then
    PSERIAL = self:GetAttribute("pserial")
    PMODS, PBUTTONS, PBOUND, PUP, PMODN, PBUTTONN = newtable(), newtable(), newtable(), newtable(), 0, 0
    PHELD = newtable()
    for record in gmatch(self:GetAttribute("pmods") or "", "[^;]+") do
        local name, index = strsplit("\031", record)
        local modifier = newtable()
        modifier.name, modifier.index = name, tonumber(index)
        PMODN = PMODN + 1
        PMODS[PMODN] = modifier
    end
    local byKey = newtable()
    for record in gmatch(self:GetAttribute("ppairs") or "", "[^;]+") do
        local key, index, prefix, click = strsplit("\031", record)
        local button = byKey[key]
        if not button then
            button = newtable()
            button.key, button.index, button.clicks = key, tonumber(index), newtable()
            byKey[key] = button
            PBUTTONN = PBUTTONN + 1
            PBUTTONS[PBUTTONN] = button
            PUP[key] = 2
        end
        button.clicks[prefix] = click
    end
end
-- (no gamepad: nothing counts as held, the buttons get their own bindings back)
local state = GetGamePadState()
local held = state and state.buttons
-- How many ticks running each pair's button has been up (2 is enough), the wheel open or not
for i = 1, PBUTTONN do
    local button = PBUTTONS[i]
    if held and held[button.index] then
        PUP[button.key] = 0
    elseif PUP[button.key] < 2 then
        PUP[button.key] = PUP[button.key] + 1
    end
end
-- While the wheel is open it has bound its own buttons: nothing changes until it closes. Except
-- for the pairs bound to open the wheel (the code cannot tell which one opened it): WoW Forever's
-- gamepad UI may bind such a button to its own button meanwhile (a priority override of
-- UIParent), and then the release never reaches the runner. Binding it again while it is held
-- takes it back for the release; a release missed all the same (seen held while this opening of
-- the wheel lasts, then up three ticks, the wheel still open) closes the wheel without using
-- anything, as a tick is no key press. Three, not one or two: a trigger eased off reads as up
-- before its binding hears the release, and the game's clock may tick at once on events (a
-- modifier let go), so two ticks may be a frame apart. More would leave the wheel hanging for
-- too long (a second at five). A button never seen held during this opening says
-- nothing (another button opened the wheel, or a press shorter than a tick: then Escape, back
-- or the button pressed again ends it).
if self:GetAttribute("wstate") == "open" then
    if PWOPENS ~= WOPENS then
        PWOPENS, PHELD = WOPENS, newtable()
    end
    if self:GetAttribute("wmode") == "pad" then
        for i = 1, PBUTTONN do
            local key = PBUTTONS[i].key
            if PBOUND[key] == "WheelPad" then
                if PUP[key] == 0 then
                    PHELD[key] = 0
                    self:SetBindingClick(true, key, self, "WheelPad")
                elseif PHELD[key] then
                    PHELD[key] = PHELD[key] + 1
                    if PHELD[key] >= 3 then
                        PHELD[key] = nil
                        self:RunAttribute("_wclose")
                        return
                    end
                end
            end
        end
    end
    return
end
local prefix = ""
for i = 1, PMODN do
    if held and held[PMODS[i].index] then
        prefix = prefix .. PMODS[i].name .. "-"
    end
end
for i = 1, PBUTTONN do
    local button = PBUTTONS[i]
    local key = button.key
    if PUP[key] >= 2 then
        local want = button.clicks[prefix] or false
        if want ~= (PBOUND[key] or false) then
            if not want then
                self:RunAttribute("_ownkey", key)
            elseif strmatch(want, "^!") then
                self:SetBinding(true, key, strmatch(want, "^!(.+)"))
            else
                self:SetBindingClick(true, key, self, want)
            end
            PBOUND[key] = want
        end
    end
end
]=]

-- The clock: the game's state driver sets "state-ppulse" to 1 at each tick; set back to 0 the
-- next one is a change again
local PULSE = [=[
if newstate == 1 then
    self:SetAttribute("state-ppulse", 0)
    self:GetFrameRef("runner"):RunAttribute("_pairs")
end
]=]

P.SNIPPETS = { _pairs = PAIRS }
P.PULSE = PULSE

-- Loading when combat starts ----------------------------------------------------------------------

local pulse
local watching = false -- the pulse is registered for this combat
local previousPace -- the game clock's pace before this combat changed it; nil when unchanged

local function IndexOf(button)
    local index = C_GamePad and C_GamePad.ButtonBindingToIndex and C_GamePad.ButtonBindingToIndex(button)
    return index and index + 1 or nil
end

-- The keys bound to the runner now ("ownkeys": favorites, Continue, Cancel, the wheel's); and
-- Charades' menu toggle, which needs no runner (as a binding of the game's, "!NAME")
local function RunnerKeys(runner)
    local keys = {}
    for _, key in ipairs({ GetBindingKey("CHARADES_TOGGLE") }) do
        keys[key] = "!CHARADES_TOGGLE"
    end
    for key, button in string.gmatch(runner:GetAttribute("ownkeys") or "", "([^;=]+)=([^;]+)") do
        keys[key] = button
    end
    return keys
end

local function SetPace(pace)
    local manager = SecureStateDriverManager
    if not manager then
        return
    end
    if pace then
        -- (the pace before the first change is kept: a second one must not take ours for it)
        local current = previousPace or tonumber(manager:GetAttribute("updatetime")) or P.GAME_PACE
        -- another addon's pace as fast or faster stays
        if pace >= current then
            return false
        end
        previousPace = current
        manager:SetAttribute("updatetime", pace)
        return true
    elseif previousPace then
        manager:SetAttribute("updatetime", previousPace)
        previousPace = nil
    end
end

local function Bind(runner)
    runner:SetAttribute("ppairs", nil)
    runner:SetAttribute("pmods", nil)
    runner:SetAttribute("pserial", (runner:GetAttribute("pserial") or 0) + 1)
    if not P.Wanted() or not G.IsActive() then
        return
    end
    local pairsList, modifiers = P.Records(RunnerKeys(runner), G.ModifierButton, IndexOf)
    if #pairsList == 0 then
        return
    end
    runner:SetAttribute("ppairs", table.concat(pairsList, ";"))
    runner:SetAttribute("pmods", table.concat(modifiers, ";"))
    RegisterStateDriver(pulse, "ppulse", "1")
    watching = true
    if P.Pace() < P.GAME_PACE and SetPace(P.Pace()) then
        -- the wheel's clock goes on at the game's pace (its rest and hysteresis count ticks)
        ns.CombatWheel.MatchGamePace()
    end
end

-- After combat: the runner's bindings are cleared (CombatCore), the clock goes back
local function Unload()
    if watching then
        UnregisterStateDriver(pulse, "ppulse")
        watching = false
    end
    SetPace(nil)
end

local function Create(runner)
    pulse = CreateFrame("Frame", "CharadesCombatPairsPulse", UIParent, "SecureHandlerStateTemplate")
    pulse:SetAttribute("_onstate-ppulse", PULSE)
    pulse:SetFrameRef("runner", runner)
end

Core.AddPart({ snippets = P.SNIPPETS, create = Create, bind = Bind, unload = Unload })
