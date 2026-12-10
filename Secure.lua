local _, ns = ...

-- Chat text (/s, /y, /e, plain text) and Blizzard's secure commands (/cast, /target, ...) are
-- protected: an addon may not send them, only a click or key press on a secure button may, the
-- same way a macro does. Charades puts such a button where the click or key press lands:
--   CharadesSecureOverlay  over the menu or quick-menu item under the mouse
--   CharadesSecureWheel    on the wheel key (Wheel.lua)
--   CharadesSecureWheelClicks  over the whole wheel while it is open, for the mouse's clicks
--   CharadesSecureKeys     on the keys bound to favorites
-- The same click also opens the game's windows for shortcuts (/click on the game's own button),
-- since our code opening them taints the game's panels.
-- Secure buttons cannot be moved, shown or changed in combat, so in combat they step aside and
-- the action runs without its protected steps.

local MARKER = "/charadessent"

local token = 0
local sentToken -- the last marker the secure macro reached
local sentMarker -- the same as written (the combat runner's markers are not numbers)
local combatCallbacks = {}
local peaceCallbacks = {}

local function SetMacro(button, macro)
    button:SetAttribute("type", macro and "macro" or nil)
    -- Clients that act on key release through a separate attribute
    button:SetAttribute("typerelease", macro and "macro" or nil)
    button:SetAttribute("macrotext", macro)
end

-- decide(button, mouseButton) returns the plan for this click: { action = ..., run = true } or
-- any table finish understands; nil does nothing.
-- finish(button, mouseButton, plan, secureVariant) runs after the secure part. When the click
-- used the action, secureVariant is { run = ..., sent = ... }: the use of the action started here
-- (the variants of its steps at the very start were decided here and their chat text sent), or
-- ns.CONTINUED when the click continued a waiting sequence; pass it on to ns.RunAction.
-- onPress(button, mouseButton), optional, runs on the press (the action itself runs on release).
function ns.CreateSecureButton(name, decide, finish, onPress)
    local button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    -- Key bindings deliver a press and a release; acting only on the release works with every
    -- setting of "cast on key down"
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)

    button:SetScript("PreClick", function(self, mouseButton, down)
        self.plan, self.token = false, false
        if InCombatLockdown() then
            return
        end
        if down and onPress then
            onPress(self, mouseButton)
        end
        local plan = (not down) and decide(self, mouseButton) or false
        local macro
        if plan and plan.run then
            if plan.continue or ns.ContinuesOnUse(plan.action) then
                -- The sequence of this action runs: this click continues it
                plan.continue = true
                macro = ns.ContinueMacro()
            else
                -- Decide the steps at the very start now, so the macro and the sequence use the
                -- same variants; the modifier keys held now count for the whole action
                plan.started = ns.NewRun(plan.action)
                macro = ns.StartMacro(plan.started)
            end
        end
        if macro then
            token = token + 1
            self.token = token
            -- The last line tells us the macro really ran
            macro = macro .. "\n" .. MARKER .. " " .. token
        end
        SetMacro(self, macro or nil)
        self.plan = plan
    end)

    button:SetScript("PostClick", function(self, mouseButton, down)
        local plan = self.plan
        self.plan = false
        if down or not plan then
            return
        end
        local failed = self.token and sentToken ~= self.token
        if failed then
            ns.Print("the game did not run the step (chat text or a window); it waits in the sequence panel.")
        end
        local secureVariant
        if plan.run and plan.continue then
            secureVariant = failed and ns.CONTINUE_FAILED or ns.CONTINUED
        elseif plan.run then
            secureVariant = { run = plan.started, sent = not failed }
        end
        finish(self, mouseButton, plan, secureVariant)
    end)

    return button
end

-- Runs fn when combat ends, before the secure buttons take their keys back
function ns.OnCombatEnd(fn)
    table.insert(peaceCallbacks, fn)
end

-- The last marker a secure macro reached, as written (CombatCore.lua)
function ns.SentMarker()
    return sentMarker
end

-- Runs fn just before combat lockdown starts, while secure frames can still be changed
function ns.OnCombatStart(fn)
    table.insert(combatCallbacks, fn)
end

-- Overlay over menu items --------------------------------------------------------------------

local overlay

local function HideOverlay()
    if not overlay or InCombatLockdown() then
        return
    end
    if overlay.owner and overlay.owner.UnlockHighlight then
        overlay.owner:UnlockHighlight()
    end
    overlay.owner, overlay.onClick = false, false
    overlay:ClearAllPoints()
    overlay:Hide()
end

local function CreateOverlay()
    overlay = ns.CreateSecureButton("CharadesSecureOverlay",
        function(self, mouseButton)
            if not (self.owner and type(self.owner.action) == "string") then
                return nil
            end
            if mouseButton ~= "LeftButton" and mouseButton ~= "RightButton" then
                return nil
            end
            -- owner.isContinue: the Continue button of the sequence panel
            return { action = self.owner.action, run = mouseButton == "LeftButton", continue = self.owner.isContinue == true or nil }
        end,
        function(self, mouseButton, _, secureVariant)
            local owner, onClick = self.owner, self.onClick
            if owner and onClick then
                onClick(owner, mouseButton, secureVariant)
            end
        end)
    overlay.owner, overlay.onClick = false, false
    overlay:Hide()
    -- The item underneath keeps its tooltip and highlight
    overlay:SetScript("OnEnter", function(self)
        local owner = self.owner
        local onEnter = owner and owner:GetScript("OnEnter")
        if onEnter then
            onEnter(owner)
        end
    end)
    overlay:SetScript("OnLeave", function(self)
        local owner = self.owner
        HideOverlay()
        local onLeave = owner and owner:GetScript("OnLeave")
        if onLeave then
            onLeave(owner)
        end
    end)
end

-- Called when the mouse enters an item whose action is owner.action. If the action has
-- protected steps or opens windows (ns.WantsSecureClick), a secure button covers the item and
-- takes the click; onClick(owner, mouseButton, secureVariant) then does what the item's own
-- click would.
function ns.CoverWithSecureButton(owner, onClick)
    if InCombatLockdown() then
        return
    end
    if not overlay then
        CreateOverlay()
    end
    if not (type(owner.action) == "string" and ns.WantsSecureClick(owner.action)) then
        if overlay.owner == owner then
            HideOverlay()
        end
        return
    end
    if overlay.owner == owner and overlay:IsShown() then
        overlay.onClick = onClick
        return
    end
    HideOverlay()
    overlay.owner, overlay.onClick = owner, onClick
    if not owner.charadesOverlayHooked then
        owner.charadesOverlayHooked = true
        owner:HookScript("OnHide", function(self)
            if overlay.owner == self then
                HideOverlay()
            end
        end)
    end
    overlay:SetFrameStrata(owner:GetFrameStrata())
    overlay:SetFrameLevel(owner:GetFrameLevel() + 10)
    overlay:SetAllPoints(owner)
    overlay:Show()
    if owner.LockHighlight then
        owner:LockHighlight()
    end
end

ns.OnCombatStart(function()
    HideOverlay()
end)

-- Favorite keys ------------------------------------------------------------------------------

local keys
local appliedKeys = {}
local keysPending = false

local function SameKeys(a, b)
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

-- Keys of favorites with protected steps or windows to open click the secure button; the
-- others keep their normal binding. The wheel key always clicks the wheel's secure button (Wheel.lua): press and
-- release must reach the same binding, so it cannot be switched over while the key is held.
function ns.UpdateSecureKeys()
    if not keys or not ns.data then
        return
    end
    if InCombatLockdown() then
        keysPending = true
        return
    end
    keysPending = false
    local wanted = {}
    for index = 1, ns.FAVORITE_BINDINGS do
        local action = ns.data.favorites[index]
        if action and ns.WantsSecureClick(action) then
            local key1, key2 = GetBindingKey("CHARADES_FAV" .. index)
            if key1 then
                wanted[key1] = "CharadesSecureKeys:Fav" .. index
            end
            if key2 then
                wanted[key2] = "CharadesSecureKeys:Fav" .. index
            end
        end
    end
    -- The Continue key sends chat text waiting in the sequence
    local continue1, continue2 = GetBindingKey("CHARADES_CONTINUE")
    if continue1 then
        wanted[continue1] = "CharadesSecureKeys:Continue"
    end
    if continue2 then
        wanted[continue2] = "CharadesSecureKeys:Continue"
    end
    if CharadesSecureWheel then
        -- A gamepad button opens the wheel for the stick (Wheel.lua)
        for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
            wanted[key] = ns.Gamepad.PadButton(key) and "CharadesSecureWheel:WheelPad" or "CharadesSecureWheel:WheelKey"
        end
    end
    -- Changing override bindings fires UPDATE_BINDINGS, which calls this again
    if SameKeys(wanted, appliedKeys) then
        return
    end
    ClearOverrideBindings(keys)
    for key, target in pairs(wanted) do
        local buttonName, clickButton = string.match(target, "^([^:]+):(.+)$")
        SetOverrideBindingClick(keys, false, key, buttonName, clickButton)
    end
    appliedKeys = wanted
    -- The gamepad pairs bind the same targets (after combat this may run after their refresh)
    if ns.GamepadPairs then
        ns.GamepadPairs.Refresh()
    end
end

-- What Charades points a key at now ("CharadesSecureWheel:WheelPad"), or nil: then the key
-- does its normal binding (GamepadPairs.lua binds pairs the same way)
function ns.SecureKeyTarget(key)
    return appliedKeys[key]
end

local function CreateKeys()
    keys = ns.CreateSecureButton("CharadesSecureKeys",
        function(_, mouseButton)
            if mouseButton == "Continue" then
                return { run = true, continue = true }
            end
            local index = tonumber(string.match(mouseButton or "", "^Fav(%d+)$"))
            local action = index and ns.data and ns.data.favorites[index]
            if action then
                return { action = action, run = true }
            end
            return nil
        end,
        function(_, _, plan, secureVariant)
            if plan.continue then
                ns.ContinueSequence(secureVariant == ns.CONTINUED)
            else
                ns.RunAction(plan.action, secureVariant)
            end
        end)
    keys:Hide()
end

ns.OnCombatStart(function()
    if keys and next(appliedKeys) then
        ClearOverrideBindings(keys)
        appliedKeys = {}
        keysPending = true
    end
    -- In combat the wheel key runs its plain binding, which cannot tell a gamepad button from a
    -- key: a gamepad button clicks an ordinary button of the wheel instead (set now, while
    -- bindings can still change; after combat UpdateSecureKeys puts the secure ones back)
    if keys and CharadesWheelPad then
        for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
            if ns.Gamepad.PadButton(key) then
                SetOverrideBindingClick(keys, false, key, "CharadesWheelPad", "LeftButton")
                keysPending = true
            end
        end
    end
end)

-- Setup --------------------------------------------------------------------------------------

function ns.CreateSecureButtons()
    SLASH_CHARADESSENT1 = MARKER
    SlashCmdList.CHARADESSENT = function(message)
        sentToken = tonumber(message)
        sentMarker = message
    end

    CreateKeys()

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("UPDATE_BINDINGS")
    events:RegisterEvent("PLAYER_LOGIN")
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            for _, fn in ipairs(combatCallbacks) do
                fn()
            end
            ns.RefreshSequence(true)
        elseif event == "PLAYER_REGEN_ENABLED" then
            for _, fn in ipairs(peaceCallbacks) do
                fn()
            end
            if keysPending then
                ns.UpdateSecureKeys()
            end
            ns.RefreshSequence(false)
        else
            ns.UpdateSecureKeys()
        end
    end)
end
