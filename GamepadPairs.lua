local _, ns = ...

-- Gamepad pairs made by Charades itself. A pair is a Charades binding such as SHIFT-PADRTRIGGER:
-- the button the game's gamepad options name as Shift (GamePadEmulateShift), held with RT.
-- WoW Forever keeps that setting but does not act on it: the game never sends SHIFT-PADRTRIGGER,
-- only PADRTRIGGER. So a frame watches the gamepad's buttons (passing every one on), and while
-- a modifier's button is held, the other button of each pair with it is bound to what the pair
-- does (an override binding). When the modifier is let go the button does its own thing again.
-- Override bindings cannot change in combat: there the runner makes the pairs (CombatPairs.lua),
-- with a short delay. The other order works for the wheel only: RT held first (it already did
-- its own thing in the game), then Shift's button opens the wheel. RT is not switched over: its
-- release must reach the binding that got its press, or the game would count it held for good.
-- The wheel then hears of the release from the gamepad (Wheel.lua, pad.CheckRelease), without
-- the secure click, so chat and protected commands wait in the sequence panel. In a client where the game does act on the setting, it sends
-- SHIFT-PADRTRIGGER, which comes before the plain button, so these bindings do not get in the way.

local P = {}
ns.GamepadPairs = P

local G = ns.Gamepad

-- The order of modifiers in a binding's name (ALT-CTRL-SHIFT-PAD1)
local ORDER = { "ALT", "CTRL", "SHIFT" }
-- How often, while a button is held, the gamepad is asked whether it still is: the release does
-- not always come as an event (in WoW Forever it did not). A button counts as let go once the
-- gamepad has said so for RELEASE_GRACE: a trigger eased off may count as up for the gamepad a
-- moment before its binding sees it let go, and the binding must stay until then.
local POLL_SECONDS = 0.05
local RELEASE_GRACE = 0.15

-- The modifiers held, as the start of a binding's name ("CTRL-SHIFT-"): those whose button
-- (buttonOf(modifier)) is in held
function P.Prefix(held, buttonOf)
    local prefix = ""
    for _, modifier in ipairs(ORDER) do
        local button = buttonOf(modifier)
        if button and held[button] then
            prefix = prefix .. modifier .. "-"
        end
    end
    return prefix
end

-- What the buttons should be bound to now: button -> target. entries are the pairs
-- ({ prefix, button, target }); held the buttons held; applied what is bound now. A button bound
-- for a pair stays bound while it is held, even when its modifier is let go first: its press and
-- release must reach the same binding (letting go of the wheel button chooses). While the
-- wheel reads the gamepad (reading), no new button is bound: its own buttons are bound then.
-- A button already held is not switched over mid-press: its release would go elsewhere, and the
-- binding that got its press would never hear it let go.
function P.Wanted(entries, prefix, held, applied, reading)
    local wanted = {}
    if prefix ~= "" and not reading then
        for _, entry in ipairs(entries) do
            local switching = held[entry.button] and applied[entry.button] ~= entry.target
            if entry.prefix == prefix and not switching then
                wanted[entry.button] = entry.target
            end
        end
    end
    for button, target in pairs(applied) do
        if held[button] and wanted[button] == nil then
            wanted[button] = target
        end
    end
    return wanted
end

-- The bindings to make pairs of: the Charades commands
local function Commands()
    local list = { "CHARADES_TOGGLE", "CHARADES_WHEEL", "CHARADES_CONTINUE", "CHARADES_CANCEL" }
    for index = 1, ns.FAVORITE_BINDINGS do
        table.insert(list, "CHARADES_FAV" .. index)
    end
    return list
end

-- The pairs bound now. The target is what the key does: a click of a secure button when
-- Secure.lua points it at one ("CharadesSecureWheel:WheelPad"), else the command.
function P.Entries()
    local entries = {}
    for _, command in ipairs(Commands()) do
        for _, key in ipairs({ GetBindingKey(command) }) do
            local button = G.PadButton(key)
            local prefix = button and string.match(key, "^(.+%-)[^%-]+$")
            if prefix and not G.IsModifierButton(button) then
                table.insert(entries, { prefix = prefix, button = button, target = ns.SecureKeyTarget(key) or command })
            end
        end
    end
    return entries
end

local owner, watch
-- held: button -> true; upSince: button -> when the gamepad first said it is up
local held, applied, upSince = {}, {}, {}
-- From the start of combat to its end. InCombatLockdown is still false while the game tells
-- that combat starts, and other handlers then (the wheel closing) would bind the pairs again.
local fighting = false

local WHEEL_TARGETS = { ["CharadesSecureWheel:WheelPad"] = true, CHARADES_WHEEL = true }
local function OpensWheel(entry)
    return WHEEL_TARGETS[entry.target] == true
end

local function Same(a, b)
    for key, value in pairs(a) do
        if b[key] ~= value then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then
            return false
        end
    end
    return true
end

local function Apply(wanted)
    if Same(wanted, applied) then
        return
    end
    ClearOverrideBindings(owner)
    for button, target in pairs(wanted) do
        local name, click = string.match(target, "^([^:]+):(.+)$")
        if name then
            SetOverrideBindingClick(owner, true, button, name, click)
        else
            SetOverrideBinding(owner, true, button, target)
        end
    end
    applied = wanted
end

function P.Refresh()
    if not owner or fighting or InCombatLockdown() then
        return
    end
    local prefix = P.Prefix(held, G.ModifierButton)
    Apply(P.Wanted(prefix ~= "" and P.Entries() or {}, prefix, held, applied, G.IsReading()))
end

local function WheelOpen()
    return G.IsReading() or (CharadesWheel ~= nil and CharadesWheel:IsShown())
end

local function Pressed(button)
    held[button], upSince[button] = true, nil
    P.Refresh()
    -- The modifier pressed second, with the wheel's other button already held: open the wheel
    -- now (its press went to the game before; its release goes there too, see the top)
    if G.ModifierOf(button) and not InCombatLockdown() and not WheelOpen() then
        local prefix = P.Prefix(held, G.ModifierButton)
        for _, entry in ipairs(P.Entries()) do
            -- (still counted held a moment after its release: the gamepad must say it is down)
            if entry.prefix == prefix and OpensWheel(entry) and held[entry.button] and applied[entry.button] == nil
                and G.ButtonDown(entry.button) ~= false then
                Charades_Wheel("down", true)
                return
            end
        end
    end
end

local function Released(button)
    held[button], upSince[button] = nil, nil
    P.Refresh()
end

-- The gamepad's word on the held buttons; true when one counts as let go now
local function Poll(now)
    local changed = false
    for button in pairs(held) do
        -- nil: the gamepad cannot tell; then only the release event lets go
        local down = G.ButtonDown(button)
        if down == false then
            upSince[button] = upSince[button] or now
            if now - upSince[button] >= RELEASE_GRACE then
                held[button], upSince[button] = nil, nil
                changed = true
            end
        elseif down then
            upSince[button] = nil
        end
    end
    return changed
end

-- The buttons bound for pairs now (for /charades gamepad and the tests)
function P.Applied()
    return applied
end

-- Watches only: every button goes on to the game. Neither can be set in combat (a /reload in
-- combat): until it ends, the frame stays hidden, or it would keep the buttons from the game.
local function Watch()
    watch:SetPropagateKeyboardInput(true)
    watch:EnableGamePadButton(true)
    watch:Show()
end

local function Create()
    owner = CreateFrame("Frame", "CharadesPadPairs", UIParent)
    if not owner.EnableGamePadButton then
        return
    end
    watch = owner
    watch:Hide()
    watch:SetScript("OnGamePadButtonDown", function(_, button)
        Pressed(button)
    end)
    watch:SetScript("OnGamePadButtonUp", function(_, button)
        Released(button)
    end)
    local waited = 0
    watch:SetScript("OnUpdate", function(_, elapsed)
        if not next(held) then
            return
        end
        waited = waited + elapsed
        if waited < POLL_SECONDS then
            return
        end
        waited = 0
        if Poll(GetTime()) then
            P.Refresh()
        end
    end)
    -- The bindings must be gone before combat locks them; after it, the buttons still held count
    ns.OnCombatStart(function()
        fighting = true
        if next(applied) then
            ClearOverrideBindings(owner)
            applied = {}
        end
    end)
    watch:RegisterEvent("PLAYER_REGEN_ENABLED")
    watch:SetScript("OnEvent", function()
        fighting = false
        if not watch:IsShown() then
            Watch()
        end
        P.Refresh()
    end)
    if not InCombatLockdown() then
        Watch()
    end
end

Create()
