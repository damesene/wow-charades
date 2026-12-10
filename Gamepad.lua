local _, ns = ...

-- Gamepad input for the wheel: whether a gamepad is in use, the stick that points in the wheel
-- and the buttons used in it (Wheel.lua decides what they do).
--
-- While the wheel is open, a frame takes the events of the wheel's stick (and of what the game
-- makes of it: the camera for the right stick, walking for the left), so it does not move the
-- camera or the character too (the game acts on stick events no frame took); the other stick
-- goes on, so you can walk while choosing. In combat that frame cannot change what it passes
-- on; there two other frames keep just the wheel's stick another way (Twins below), so the other
-- stick still walks in combat. After the wheel closes, the wheel's stick stays taken until it is
-- back in the middle, or the camera would jump with the stick still pushed.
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

-- The modifiers of a binding, as the game writes them: "CTRL-PADRSHOULDER" gives { "CTRL" }
function G.Modifiers(key)
    local list = {}
    for modifier in string.gmatch(string.match(key or "", "^(.*)%-[^%-]+$") or "", "[^%-]+") do
        table.insert(list, modifier)
    end
    return list
end

local MODIFIER_CVARS = { SHIFT = "Shift", CTRL = "Ctrl", ALT = "Alt" }

-- The gamepad button the game's gamepad options use as this modifier ("CTRL"), or nil
function G.ModifierButton(modifier)
    local name = MODIFIER_CVARS[modifier]
    local value = name and GetCVar and GetCVar("GamePadEmulate" .. name)
    if value and string.find(value, "^PAD") then
        return value
    end
    return nil
end

-- The game's gamepad modifiers (its CVars GamePadEmulateShift, ...), which the Gamepad page can
-- change. They are the game's own: they count for all of WoW, not only for Charades.
G.MODIFIERS = { "SHIFT", "CTRL", "ALT" }
G.NO_MODIFIER_BUTTON = "NONE"

function G.ModifierTitle(modifier)
    return MODIFIER_CVARS[modifier] or modifier
end

-- The modifier a gamepad button gives in the game, or nil
function G.ModifierOf(button)
    for _, modifier in ipairs(G.MODIFIERS) do
        if button and G.ModifierButton(modifier) == button then
            return modifier
        end
    end
    return nil
end

-- Gamepad buttons held while a binding is chosen. A frame that takes the gamepad's buttons (as
-- the capture frames do) takes the game's modifier buttons too, so the game never counts them as
-- held: IsShiftKeyDown stays false with the button set as Shift down. The capture frames note
-- presses and releases here, and the binding gets the modifiers from both.
local heldButtons = {}

function G.NoteButton(button, down)
    if button then
        heldButtons[button] = down and true or nil
    end
end

function G.ForgetButtons()
    heldButtons = {}
end

-- Whether the button the game uses as this modifier ("SHIFT") is held, as noted, unless the
-- gamepad says it is up now (WoW Forever sends no release events)
function G.ModifierHeld(modifier)
    local button = G.ModifierButton(modifier)
    return button ~= nil and heldButtons[button] == true and G.ButtonDown(button) ~= false
end

local function ActionName(action)
    return _G["BINDING_NAME_" .. action] or action
end

-- What making button the modifier (nil: no button) would cost, in plain lines for a question
-- before the change; empty when nothing is lost
function G.ModifierChangeCosts(modifier, button)
    local lines = {}
    local title = G.ModifierTitle(modifier)
    if button then
        local had = G.ModifierOf(button)
        if had and had ~= modifier then
            table.insert(lines, G.ButtonName(button) .. " is " .. G.ModifierTitle(had) .. " now: it becomes " .. title
                .. ", and " .. G.ModifierTitle(had) .. " gets no button.")
        end
        local action = GetBindingAction(button)
        if not had and action and action ~= "" then
            -- WoW Forever does not use the setting: the button keeps its action there, and held it
            -- also makes Charades' pairs
            table.insert(lines, G.ButtonName(button) .. " does \"" .. ActionName(action) .. "\" in the game: "
                .. (ns.Flavor() == "forever" and ("it still will, and held it also makes the pairs with " .. title .. ".")
                    or ("as " .. title .. " it will not do that any more.")))
        end
        -- The wheel's pair with the modifier the button loses
        if had and had ~= modifier then
            for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
                for _, needed in ipairs(G.Modifiers(key)) do
                    if needed == had and G.PadButton(key) then
                        table.insert(lines, "The wheel is on " .. key .. ": without a gamepad " .. G.ModifierTitle(had)
                            .. " the gamepad cannot press it.")
                    end
                end
            end
        end
    end
    local old = G.ModifierButton(modifier)
    for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
        local main = G.PadButton(key)
        if main and main == button then
            table.insert(lines, "The wheel is on " .. key .. ": as " .. title .. " that button could not open it any more.")
        end
        if main and old and not button then
            for _, needed in ipairs(G.Modifiers(key)) do
                if needed == modifier then
                    table.insert(lines, "The wheel is on " .. key .. ": without a gamepad " .. title .. " the gamepad cannot press it.")
                end
            end
        end
    end
    return lines
end

local function ModifierCVar(modifier)
    return "GamePadEmulate" .. MODIFIER_CVARS[modifier]
end

local function SetModifierCVar(modifier, value)
    return pcall(SetCVar, ModifierCVar(modifier), value)
end

-- Makes button the game's modifier (nil: no button). A button gives one modifier only: one
-- that had it before gets no button. The values before the first change are kept for
-- G.RestoreModifiers. Returns true, or false and why.
function G.SetModifier(modifier, button)
    if InCombatLockdown() then
        return false, "The game's gamepad modifiers cannot be changed in combat."
    end
    if not ns.db.gamepadModifiersBefore then
        local before = {}
        for _, name in ipairs(G.MODIFIERS) do
            before[name] = GetCVar(ModifierCVar(name)) or G.NO_MODIFIER_BUTTON
        end
        ns.db.gamepadModifiersBefore = before
    end
    for _, other in ipairs(G.MODIFIERS) do
        if other ~= modifier and button and G.ModifierButton(other) == button then
            SetModifierCVar(other, G.NO_MODIFIER_BUTTON)
        end
    end
    SetModifierCVar(modifier, button or G.NO_MODIFIER_BUTTON)
    -- The game may keep addons from changing it: then it says so, with the command that works
    if G.ModifierButton(modifier) ~= button then
        return false, "The game did not take the change. Type this in chat instead: /console " .. ModifierCVar(modifier)
            .. " " .. (button or G.NO_MODIFIER_BUTTON)
    end
    return true
end

function G.CanRestoreModifiers()
    return ns.db ~= nil and ns.db.gamepadModifiersBefore ~= nil
end

-- Puts the game's gamepad modifiers back as they were before the first change here
function G.RestoreModifiers()
    if InCombatLockdown() or not G.CanRestoreModifiers() then
        return false
    end
    for _, modifier in ipairs(G.MODIFIERS) do
        SetModifierCVar(modifier, ns.db.gamepadModifiersBefore[modifier] or G.NO_MODIFIER_BUTTON)
    end
    ns.db.gamepadModifiersBefore = nil
    return true
end

-- A gamepad combination the wheel is bound to whose modifier no gamepad button gives (the
-- game's gamepad options changed since): the gamepad cannot press it. The first such
-- modifier, or nil.
function G.MissingWheelModifier()
    for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
        if G.PadButton(key) then
            for _, modifier in ipairs(G.Modifiers(key)) do
                if not G.ModifierButton(modifier) then
                    return modifier, key
                end
            end
        end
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

-- The recommended layout (a button on the Gamepad page, never set on its own): the left hand
-- holds the wheel open (LT+LB), the right thumb points (right stick) and goes back (its press),
-- the right index finger enters (RB). LT+LB is a pair, so LT must be one of the game's modifiers.
G.RECOMMENDED = { trigger = "PADLTRIGGER", wheel = "PADLSHOULDER", stick = "RIGHT", enter = "PADRSHOULDER", back = "PADRSTICK" }

-- What the recommended layout would change now: { changes = lines, costs = lines, and what to
-- set: modifier (LT becomes it), wheelKey, stick, enter, back }. No changes: it is set already.
function G.RecommendedPlan()
    local R = G.RECOMMENDED
    local plan = { changes = {}, costs = {} }
    local modifier = G.ModifierOf(R.trigger)
    if G.IsModifierButton(R.wheel) then
        -- Two modifiers held make no pair
        table.insert(plan.costs, "The wheel button stays: Left shoulder is one of the game's gamepad modifiers (right).")
        modifier = false
    elseif not modifier then
        for _, free in ipairs(G.MODIFIERS) do
            if not G.ModifierButton(free) then
                modifier = free
                break
            end
        end
        if modifier then
            plan.modifier = modifier
            table.insert(plan.changes, "Left trigger becomes the game's gamepad " .. G.ModifierTitle(modifier) .. " (for the pair LT+LB).")
            for _, line in ipairs(G.ModifierChangeCosts(modifier, R.trigger)) do
                table.insert(plan.costs, line)
            end
        end
    end
    if modifier then
        local key = modifier .. "-" .. R.wheel
        local current = ns.GamepadKeyOf("CHARADES_WHEEL")
        if current ~= key then
            plan.wheelKey = key
            table.insert(plan.changes, "Wheel button: LT+LB.")
            local action = GetBindingAction(key)
            if action and action ~= "" and action ~= "CHARADES_WHEEL" then
                table.insert(plan.costs, "LT+LB does \"" .. ActionName(action) .. "\" in the game: it will open the wheel instead.")
            end
            if current then
                table.insert(plan.costs, "The wheel's gamepad button " .. ns.GamepadHints.ShortName(current) .. " gives way to LT+LB.")
            end
        end
    elseif modifier == nil then
        table.insert(plan.costs, "The wheel button stays: LT+LB needs Left trigger as the game's Shift, Ctrl or Alt, and all three have other buttons (right).")
    end
    if ns.db.gamepadStick ~= R.stick then
        plan.stick = R.stick
        table.insert(plan.changes, "Stick: right stick.")
    end
    for _, part in ipairs({ { "enter", "gamepadEnter", "Enter" }, { "back", "gamepadBack", "Back" } }) do
        local which, setting, title = part[1], part[2], part[3]
        local button = R[which]
        if ns.db[setting] ~= button then
            if G.IsModifierButton(button) then
                table.insert(plan.costs, title .. " stays: " .. G.ButtonName(button) .. " is one of the game's gamepad modifiers (right).")
            else
                plan[which] = button
                table.insert(plan.changes, title .. ": " .. G.ButtonName(button) .. ".")
            end
        end
    end
    -- One of them staying on the button the other would take: that one stays too
    local enter, back = plan.enter or G.EnterButton(), plan.back or G.BackButton()
    if enter == back and (plan.enter or plan.back) then
        local which, title = plan.enter and "enter" or "back", plan.enter and "Enter" or "Back"
        for index, line in ipairs(plan.changes) do
            if line == title .. ": " .. G.ButtonName(plan[which]) .. "." then
                table.remove(plan.changes, index)
                break
            end
        end
        table.insert(plan.costs, title .. " stays: " .. G.ButtonName(plan[which]) .. " is " .. (which == "enter" and "Back" or "Enter") .. " now.")
        plan[which] = nil
    end
    return plan
end

-- Sets what the plan says. Returns true, or false and why.
function G.ApplyRecommended(plan)
    if InCombatLockdown() then
        return false, "Not in combat."
    end
    if plan.modifier then
        local ok, why = G.SetModifier(plan.modifier, G.RECOMMENDED.trigger)
        if not ok then
            return false, why
        end
    end
    if plan.wheelKey then
        ns.BindGamepadKey("CHARADES_WHEEL", plan.wheelKey)
        ns.UpdateSecureKeys()
    end
    if plan.stick then
        ns.db.gamepadStick = plan.stick
    end
    if plan.enter then
        ns.db.gamepadEnter = plan.enter
    end
    if plan.back then
        ns.db.gamepadBack = plan.back
    end
    return true
end

-- Settings (Gamepad options page) ----------------------------------------------------------

-- The raw stick the wheel follows: "Left" or "Right"
function G.Stick()
    return ns.db and ns.db.gamepadStick == "LEFT" and "Left" or "Right"
end

function G.DeadZone()
    local value = tonumber(ns.db and ns.db.gamepadDeadZone) or 0.1
    -- The range the Gamepad page offers
    return math.max(0.05, math.min(0.5, value))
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

-- Whether the gamepad reports this button held: true or false, nil when it cannot tell
function G.ButtonDown(button)
    local state = DeviceState()
    local index = state and state.buttons and C_GamePad.ButtonBindingToIndex and C_GamePad.ButtonBindingToIndex(button)
    if not index then
        return nil
    end
    return state.buttons[index + 1] == true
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

local buttons -- in combat: takes the gamepad buttons while the wheel is open
local dispatcher, swallow -- the wheel's stick kept by its twins (see Twins below)
local reading = false -- the wheel is open and reads the stick
local holdUntil -- after the wheel closed: take the sticks until then, or until the stick rests
local stickX, stickY, stickLength = 0, 0, 0
local onButton -- the wheel's handler: onButton("enter" | "back" | "release")
local CombatButtonDown, CombatButtonUp

-- The wheel's stick moved: where it points; after the wheel closed, a stick back at rest frees
-- the sticks again
local function ReadStick(stick, x, y, length)
    if stick ~= G.Stick() then
        return
    end
    stickX, stickY, stickLength = x or 0, y or 0, length or 0
    if not reading and stickLength <= G.DeadZone() then
        holdUntil = nil
        dispatcher:Hide()
    end
end

-- Twins ------------------------------------------------------------------------------------
-- A frame cannot change whether it passes input on in combat, so a frame deciding that per event
-- would keep both sticks and the buttons there. ConsolePort's way instead, in and out of combat
-- alike (ConsolePort/Controller/Radial.lua, its
-- authors' observation, not documented): for each stick the game first sends a raw event
-- (Left, Right, Gyro) and then its twin (Movement, Camera, Look), and only acts on the twin. A
-- frame that keeps input (its flag set once, at load) is shown on the raw event of the wheel's
-- stick and hidden as soon as the twin has reached it: it takes just that twin. Showing and
-- hiding work in combat. The other stick, and the buttons, reach the game (tried in game in WoW
-- Forever).

local TWIN = { Left = "Movement", Right = "Camera", Gyro = "Look" }
local RAW_ORDER = { "Left", "Right", "Gyro" }
-- The raw sticks whose twins the wheel's stick keeps (the gyro turns the camera too)
local KEPT_RAW = { Right = { Right = true, Gyro = true }, Left = { Left = true } }
local seen, pending, armed = {}, {}, nil

function G.KeptRaw()
    return KEPT_RAW[G.Stick()] or KEPT_RAW.Right
end

-- Take the twin of raw stick now: show the swallow frame, unless a twin of another stick still
-- has to pass first (twins come in the raw order); then wait for that one
local function Take(stick)
    pending[TWIN[stick]] = true
    local waitFor
    local kept = G.KeptRaw()
    for _, raw in ipairs(RAW_ORDER) do
        if raw == stick then
            break
        end
        if seen[raw] and not kept[raw] then
            waitFor = TWIN[raw]
        end
    end
    if waitFor then
        armed = waitFor
    else
        swallow:Show()
    end
end

local function OnDispatch(_, stick, x, y, length)
    if TWIN[stick] then
        seen[stick] = true
        if G.KeptRaw()[stick] and (length or 0) > 0 then
            Take(stick)
        end
        ReadStick(stick, x, y, length)
    elseif stick == armed then
        -- The twin we waited for has passed: the next one is ours
        armed = nil
        swallow:Show()
    end
end

local function OnSwallow(self, stick, ...)
    if TWIN[stick] then
        -- (a raw event while it is shown: the dispatcher's, it would not get it now)
        return OnDispatch(self, stick, ...)
    end
    pending[stick] = nil
    if not next(pending) then
        self:Hide()
    end
end

-- The wheel's buttons in combat. On the press: in combat nothing secure runs, so there is no
-- reason to wait for the release the way the out-of-combat bindings do.
function CombatButtonDown(button)
    if not onButton then
        return
    end
    if button == G.EnterButton() then
        onButton("enter")
    elseif button == G.BackButton() then
        onButton("back")
    end
end

function CombatButtonUp(button)
    if onButton and G.WheelButtons()[button] then
        onButton("release")
    end
end

-- Made at load: propagation flags cannot be set in combat, and the wheel can open in combat
local function CreateFrames()
    dispatcher = CreateFrame("Frame", nil, UIParent)
    if not dispatcher.EnableGamePadStick then
        dispatcher = nil
        return -- a client without gamepad support
    end
    -- Sees every stick event and passes it on; the swallow frame above it takes the twins of the
    -- wheel's stick (Twins above). Their flags are set here, once.
    dispatcher:SetPropagateKeyboardInput(true)
    dispatcher:EnableGamePadStick(true)
    dispatcher:SetScript("OnGamePadStick", OnDispatch)
    dispatcher:SetScript("OnUpdate", function(self)
        -- The end of a frame: the next one starts afresh
        wipe(seen)
        armed = nil
        if swallow:IsShown() then
            wipe(pending)
            swallow:Hide()
        end
        if not reading and holdUntil and GetTime() >= holdUntil then
            holdUntil = nil
            self:Hide()
        end
    end)
    dispatcher:Hide()
    swallow = CreateFrame("Frame", nil, UIParent)
    swallow:SetFrameStrata("TOOLTIP")
    swallow:SetPropagateKeyboardInput(false)
    swallow:EnableGamePadStick(true)
    swallow:SetScript("OnGamePadStick", OnSwallow)
    -- The end of a frame, on its own too: the dispatcher may hide in the same frame that showed
    -- it (the stick came to rest after the wheel closed), and its OnUpdate then never runs. Left
    -- shown, this frame would keep every stick and every button from the game.
    swallow:SetScript("OnUpdate", function(self)
        wipe(pending)
        self:Hide()
    end)
    swallow:Hide()

    buttons = CreateFrame("Frame", nil, UIParent)
    buttons:SetFrameStrata("TOOLTIP")
    buttons:SetPropagateKeyboardInput(false)
    buttons:EnableGamePadButton(true)
    buttons:SetScript("OnGamePadButtonDown", function(_, button)
        CombatButtonDown(button)
    end)
    buttons:SetScript("OnGamePadButtonUp", function(_, button)
        CombatButtonUp(button)
    end)
    -- It keeps every gamepad button from the game: never longer than the wheel reads (should
    -- the wheel fail between StartReading and showing, it would never call StopReading)
    buttons:SetScript("OnUpdate", function(self)
        if not reading then
            self:Hide()
        end
    end)
    buttons:Hide()

    -- For the debug output: every gamepad button the game reports, passed on untouched
    local watcher = CreateFrame("Frame", nil, UIParent)
    pcall(watcher.SetPropagateKeyboardInput, watcher, true)
    watcher:EnableGamePadButton(true)
    watcher:SetScript("OnGamePadButtonDown", function(_, button) G.Debug("button down " .. tostring(button)) end)
    watcher:SetScript("OnGamePadButtonUp", function(_, button) G.Debug("button up " .. tostring(button)) end)
    watcher:Hide()
    G.watcher = watcher
    G.frames = { buttons = buttons, dispatcher = dispatcher, swallow = swallow }
end

function G.SetDebug(on)
    G.debug = on
    if G.watcher and not InCombatLockdown() then
        -- (set at load, which a /reload in combat does not allow)
        G.watcher:SetPropagateKeyboardInput(true)
        G.watcher:SetShown(on)
    end
end

-- False in a client without gamepad support
function G.IsSupported()
    return dispatcher ~= nil
end

-- The wheel opened with the gamepad: read the stick; in combat also take the buttons, unless
-- secureButtons (the secure wheel in combat has them bound to itself, CombatWheel.lua).
-- handler(kind) gets "enter", "back" and (in combat) "release".
function G.StartReading(handler, secureButtons)
    if not dispatcher or not G.IsActive() then
        return false
    end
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
    dispatcher:Show()
    if InCombatLockdown() and not secureButtons then
        buttons:Show()
    end
    -- Pairs bound before the wheel opened give way to the wheel's own buttons (GamepadPairs.lua)
    ns.GamepadPairs.Refresh()
    return true
end

-- The wheel closed: stop reading; a stick still pushed stays taken until it rests
function G.StopReading()
    if not reading then
        return
    end
    reading, onButton = false, nil
    buttons:Hide()
    ns.GamepadPairs.Refresh()
    if stickLength > G.DeadZone() then
        holdUntil = GetTime() + HOLD_TIMEOUT
    else
        dispatcher:Hide()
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
-- With the wheel on a combination (RT+RB: the game's Ctrl and RB) the modifier is still held
-- while the wheel is open, and the game then sees CTRL-PAD1 rather than PAD1: enter and back
-- are bound with the wheel's modifiers too. The bindings belong to owner and go with
-- ClearOverrideBindings(owner).
-- The keys of the enter and back buttons while the wheel is open: a list of { key, "enter" or
-- "back" } (the secure wheel in combat binds them itself, CombatWheel.lua)
function G.WheelButtonKeys()
    local list = {}
    local wheelButtons = G.WheelButtons()
    local enter, back = G.EnterButton(), G.BackButton()
    local prefixes = { [""] = true }
    for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
        if G.PadButton(key) then
            prefixes[string.match(key, "^(.*%-)[^%-]+$") or ""] = true
        end
    end
    for prefix in pairs(prefixes) do
        if not wheelButtons[enter] then
            table.insert(list, { prefix .. enter, "enter" })
        end
        if back ~= enter and not wheelButtons[back] then
            table.insert(list, { prefix .. back, "back" })
        end
    end
    return list
end

function G.BindButtons(owner, buttonName)
    if InCombatLockdown() then
        return
    end
    for _, entry in ipairs(G.WheelButtonKeys()) do
        SetOverrideBindingClick(owner, true, entry[1], buttonName, entry[2] == "enter" and "PadEnter" or "PadBack")
    end
end

-- The index of the wheel's stick in the gamepad's state (GetGamePadState().sticks), or nil
function G.StickIndex()
    if not (C_GamePad and C_GamePad.StickIndexToConfigName) then
        return nil
    end
    for index = 0, 7 do
        local name = C_GamePad.StickIndexToConfigName(index)
        if not name then
            return nil
        end
        if name == G.Stick() then
            return index + 1
        end
    end
    return nil
end

-- /charades gamepad: what the game reports, for finding out why something does not work
function G.Describe()
    local lines = {}
    local function Add(text)
        table.insert(lines, text)
    end
    Add("gamepad support in this client: " .. (C_GamePad and "yes" or "no") .. (dispatcher and "" or " (no stick events)"))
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
            -- What the game does with the key now, overrides included: ours is a CLICK of
            -- CharadesSecureWheel; anything else means another addon's binding comes first
            local action = GetBindingAction(key, true)
            Add("  " .. key .. " does now: " .. ((action and action ~= "") and action or "nothing"))
            if G.IsModifierButton(button) and button == key then
                Add("  " .. key .. " is Shift, Ctrl or Alt for the gamepad: alone it does not open the wheel (choose another button or a pair).")
            end
        end
    end
    if padKeys == 0 then
        Add("  no gamepad button: bind one to the wheel on the Key Bindings page (Key 2 keeps the mouse button).")
    end
    local missing, missingKey = G.MissingWheelModifier()
    if missing then
        Add("  " .. missingKey .. " needs " .. missing .. ", and no gamepad button is " .. missing .. " in the game's gamepad options.")
    end
    if GetCVar then
        local modifiers = {}
        for _, modifier in ipairs(G.MODIFIERS) do
            table.insert(modifiers, G.ModifierTitle(modifier) .. " " .. (G.ModifierButton(modifier) or "none"))
        end
        Add("game's gamepad modifiers: " .. table.concat(modifiers, ", ")
            .. (ns.Flavor() == "forever" and " (WoW Forever does not use them: Charades makes the pairs; in combat "
                .. (ns.CombatPairs.Pace() > 0 and ("every " .. ns.CombatPairs.Pace() .. " s") or "off") .. ")" or ""))
    end
    Add("stick: " .. G.Stick() .. ", dead zone " .. math.floor(G.DeadZone() * 100 + 0.5) .. " %")
    -- When the gamepad does nothing: whether a frame of Charades takes its input now
    if dispatcher then
        local shown = {}
        for _, name in ipairs({ "buttons", "dispatcher", "swallow" }) do
            if G.frames[name]:IsShown() then
                table.insert(shown, name)
            end
        end
        Add("wheel reads the gamepad: " .. (reading and "yes" or "no") .. "; frames shown: "
            .. (#shown > 0 and table.concat(shown, ", ") or "none"))
    end
    local chosen = ns.db and ns.db.gamepadEnter
    Add("enter: " .. G.ButtonName(G.EnterButton()) .. ((not chosen or chosen == "AUTO") and " (automatic)" or " (chosen)")
        .. ", back: " .. G.ButtonName(G.BackButton()))
    return lines
end

CreateFrames()
