local _, ns = ...

-- "Gamepad" page under Options > AddOns > Charades: how the wheel works with a gamepad. The
-- page is always there; without a gamepad in use it says the settings wait for one. Its rows
-- wait for a gamepad button on a full-screen frame: the wheel's button (or pair, the same
-- binding as on the Key Bindings page), enter and back, and the game's own gamepad modifiers
-- (Shift, Ctrl, Alt), which count for all of WoW.

local G = ns.Gamepad
local page
local warning
local conflict
local status -- what the last change did
local restoreButton
local captureButtons = {}
local capturing -- { row, kind, key }: the row waiting for a gamepad button press
local hintPreview -- the button hints as they would show, with the buttons chosen here

local LEFT, RIGHT = 16, 330
local ROW_BUTTON_WIDTH = 180

local function Refresh()
    warning:SetShown(not G.IsActive())
    if not G.IsSupported() then
        warning:SetText("This client has no gamepad support: these settings have no effect here.")
    else
        warning:SetText("No gamepad in use: these settings take effect only with a gamepad. Turn on gamepad support in the game's options (Controls) and connect one.")
    end
    for _, button in ipairs(captureButtons) do
        button:Refresh()
    end
    restoreButton:SetEnabled(G.CanRestoreModifiers())
    local enter, back = G.EnterButton(), G.BackButton()
    local wheelButtons = G.WheelButtons()
    local wheelKey = ns.GamepadKeyOf("CHARADES_WHEEL")
    local problem
    if enter == back then
        problem = "Enter and back are the same button: it works as enter only."
    elseif wheelButtons[enter] or wheelButtons[back] then
        problem = "The wheel is bound to the same button as enter or back: that button only opens the wheel."
    elseif G.IsModifierButton(enter) or G.IsModifierButton(back) then
        problem = "Enter or back is one of the game's gamepad modifiers (right): choose another one."
    elseif wheelKey and G.IsModifierButton(G.PadButton(wheelKey)) then
        problem = "The wheel's button is one of the gamepad modifiers (right): alone it does not open the wheel. Choose another one or a pair."
    elseif G.MissingWheelModifier() then
        local modifier, key = G.MissingWheelModifier()
        problem = "The wheel is bound to " .. key .. ", but no gamepad button is " .. G.ModifierTitle(modifier)
            .. " (right): the gamepad cannot press it."
    end
    conflict:SetText(problem or "")
    conflict:SetShown(problem ~= nil)
    -- An example: pointing at an item of a category
    local Hints = ns.GamepadHints
    Hints.Show(hintPreview, Hints.Slots({ phase = "items", pointed = 1, selectedAction = "/wave", actionLabel = "Wave",
        confirmClick = ns.db.wheelConfirmClick }, Hints.Buttons()))
    hintPreview:SetAlpha(ns.db.gamepadHints ~= false and 1 or 0.4)
end

local function SetStatus(text, isError)
    status:SetText(text or "")
    if isError then
        status:SetTextColor(1, 0.35, 0.35)
    else
        status:SetTextColor(0.5, 1, 0.5)
    end
end

local catcher -- full-screen frame that receives the gamepad button
local WAIT_HINT = "Press a gamepad button.\nEsc or a click cancels."

local function StopCapture()
    if not capturing then
        return
    end
    capturing = nil
    catcher:Hide()
    Refresh()
end

-- Changes one of the game's modifiers, after a question when it costs something
StaticPopupDialogs["CHARADES_GAMEPAD_MODIFIER"] = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        data.apply()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local function ChangeModifier(modifier, button)
    local function Apply()
        local ok, why = G.SetModifier(modifier, button)
        if ok then
            SetStatus(G.ModifierTitle(modifier) .. " is now " .. (button and G.ButtonName(button) or "no button") .. ".")
        else
            SetStatus(why, true)
        end
        if page:IsShown() then
            Refresh()
        end
    end
    local costs = G.ModifierChangeCosts(modifier, button)
    if #costs == 0 then
        Apply()
        return
    end
    StaticPopup_Show("CHARADES_GAMEPAD_MODIFIER", "Make " .. (button and G.ButtonName(button) or "no button") .. " the game's "
        .. G.ModifierTitle(modifier) .. "?\n\n" .. table.concat(costs, "\n"), nil, { apply = Apply })
end

-- The recommended layout, after a question saying what it changes and costs
StaticPopupDialogs["CHARADES_GAMEPAD_RECOMMENDED"] = {
    text = "%s",
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        data.apply()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local function SetRecommended()
    if InCombatLockdown() then
        SetStatus("Not in combat.", true)
        return
    end
    local plan = G.RecommendedPlan()
    if #plan.changes == 0 then
        SetStatus(#plan.costs > 0 and table.concat(plan.costs, " ") or "The recommended layout is set already.", #plan.costs > 0)
        return
    end
    local text = "Set the recommended gamepad layout?\n\n" .. table.concat(plan.changes, "\n")
    if #plan.costs > 0 then
        text = text .. "\n\n" .. table.concat(plan.costs, "\n")
    end
    StaticPopup_Show("CHARADES_GAMEPAD_RECOMMENDED", text, nil, { apply = function()
        local ok, why = G.ApplyRecommended(plan)
        SetStatus(ok and "The recommended layout is set." or why, not ok)
        if page:IsShown() then
            Refresh()
        end
    end })
end

-- A pressed gamepad button for the row waiting. Enter and back are plain buttons; the wheel's
-- may be a pair (a modifier held, then another button); a modifier row takes any button.
local function Take(pressed)
    if not capturing then
        return
    end
    local kind, key = capturing.kind, capturing.key
    local modifier = G.ModifierOf(pressed)
    if kind == "modifier" then
        StopCapture()
        if G.ModifierButton(key) ~= pressed then
            ChangeModifier(key, pressed)
        end
        return
    end
    if modifier then
        -- Never alone: the game sends it as Shift, Ctrl or Alt, not as a button
        catcher.hint:SetText(G.ButtonName(pressed) .. " is the game's " .. G.ModifierTitle(modifier)
            .. (kind == "wheel" and ": keep holding it and press another button for a pair." or ": choose another button."))
        return
    end
    StopCapture()
    if kind == "wheel" then
        SetStatus(ns.BindGamepadKey("CHARADES_WHEEL", ns.ModifierPrefix() .. pressed))
        ns.UpdateSecureKeys()
    else
        ns.db[key] = pressed
    end
    Refresh()
end

-- The capture happens on a separate top-level frame, as on the Key Bindings page: inside the
-- Options panel the presses are taken by the panel itself and never reach a row button.
local function CreateCatcher()
    catcher = CreateFrame("Button", "CharadesPadCatcher", UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:EnableMouse(true)
    catcher:EnableKeyboard(true)
    catcher:Hide()

    local shade = catcher:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.45)

    local box = CreateFrame("Frame", nil, catcher, "BackdropTemplate")
    box:SetSize(420, 110)
    box:SetPoint("CENTER")
    ns.ApplyDialogBackdrop(box)

    catcher.title = box:CreateFontString(nil, "OVERLAY")
    catcher.title:SetFontObject(ns.fonts.title)
    catcher.title:SetPoint("TOP", 0, -20)

    catcher.hint = box:CreateFontString(nil, "OVERLAY")
    catcher.hint:SetFontObject(ns.fonts.buttonHighlight)
    catcher.hint:SetPoint("TOP", 0, -50)
    catcher.hint:SetWidth(380)

    if catcher.EnableGamePadButton then
        catcher:EnableGamePadButton(true)
        catcher:SetScript("OnGamePadButtonDown", function(_, pressed)
            G.NoteButton(pressed, true)
            Take(pressed)
        end)
        catcher:SetScript("OnGamePadButtonUp", function(_, released)
            G.NoteButton(released, false)
        end)
        -- Presses before the frame showed never reached it: start from nothing held
        catcher:SetScript("OnShow", G.ForgetButtons)
    end
    -- Some clients send gamepad buttons as keys ("PADRSHOULDER"): taken the same way. Any other
    -- key ends the waiting (Escape is the one the hint names).
    catcher:SetScript("OnKeyDown", function(_, pressed)
        if not capturing then
            return
        end
        if G.PadButton(pressed) == pressed then
            G.NoteButton(pressed, true)
            Take(pressed)
        else
            StopCapture()
        end
    end)
    catcher:SetScript("OnMouseDown", StopCapture)
end

local function StartCapture(row, kind, key, text)
    -- Taking the keyboard and the gamepad, and the game's settings, are not for combat
    if InCombatLockdown() then
        SetStatus("Not in combat.", true)
        return
    end
    if not catcher then
        CreateCatcher()
    end
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus then
        focus:ClearFocus()
    end
    capturing = { row = row, kind = kind, key = key }
    catcher.title:SetText(text)
    catcher.hint:SetText(kind == "wheel" and "Press a gamepad button, or hold a modifier (right) and press another.\nEsc or a click cancels."
        or WAIT_HINT)
    catcher:Show()
    catcher:SetPropagateKeyboardInput(false)
    SetStatus("")
    Refresh()
end

-- A row with a button showing a gamepad button: click it, then press a gamepad button; Escape
-- cancels. kind: "button" (setting key, right-click for default), "wheel" (the wheel's binding,
-- right-click takes it away) or "modifier" (the game's modifier key, right-click: no button).
-- shown() gives the button's text.
local function CreateCaptureRow(widgets, x, y, text, kind, key, default, shown, tooltipLines)
    widgets.FieldLabel(x, y, text)
    local button = widgets.Button(text, ROW_BUTTON_WIDTH, nil, tooltipLines)
    button:SetPoint("TOPLEFT", x + widgets.LABEL_WIDTH + 6, y)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    function button.Refresh(self)
        if capturing and capturing.row == self then
            self:SetText("Press a gamepad button...")
        else
            self:SetText(shown())
        end
    end
    button:SetScript("OnClick", function(self, mouseButton)
        StopCapture()
        if mouseButton == "RightButton" then
            if InCombatLockdown() then
                SetStatus("Not in combat.", true)
            elseif kind == "button" then
                ns.db[key] = default
            elseif kind == "wheel" then
                SetStatus(ns.UnbindGamepadKey("CHARADES_WHEEL"))
                ns.UpdateSecureKeys()
            elseif G.ModifierButton(key) then
                ChangeModifier(key, nil)
            end
            Refresh()
            return
        end
        StartCapture(self, kind, key, text .. (kind == "modifier" and " (the game's gamepad modifier)" or " button"))
    end)
    table.insert(captureButtons, button)
    return button
end

local function ButtonText(key, default)
    return function()
        if key == "gamepadEnter" and (ns.db[key] or "AUTO") == "AUTO" then
            return G.ButtonName(G.EnterButton()) .. " (automatic)"
        end
        return G.ButtonName(ns.db[key] or default)
    end
end

function ns.CreateGamepadPage(parentCategory)
    page = CreateFrame("Frame", "CharadesGamepad")
    page:Hide()

    ns.BuildOptionsPage(page, function(widgets)
        local title = page:CreateFontString(nil, "OVERLAY")
        title:SetFontObject(ns.fonts.title)
        title:SetPoint("TOPLEFT", LEFT, -14)
        title:SetText("Charades: Gamepad")

        local recommended = widgets.Button("Recommended layout", ROW_BUTTON_WIDTH, function()
            StopCapture()
            SetRecommended()
        end, {
            "Sets a layout for both hands (you are asked first, with what it changes):",
            "Wheel button: LT+LB, held by the left hand.",
            "Stick: right stick, the right thumb points.",
            "Enter: RB (right shoulder), the right index finger.",
            "Back: right stick press.",
            "LT+LB is a pair: when Left trigger is none of the game's gamepad modifiers (right), it becomes the first one without a button.",
        })
        recommended:SetPoint("TOPLEFT", RIGHT + widgets.LABEL_WIDTH + 6, -12)

        warning = page:CreateFontString(nil, "OVERLAY")
        warning:SetFontObject(ns.fonts.small)
        warning:SetPoint("TOPLEFT", LEFT, -40)
        warning:SetWidth(600)
        warning:SetJustifyH("LEFT")
        warning:SetTextColor(1, 0.5, 0.25)

        -- Left: the wheel. (The notes under the headers take two lines: the rows start below.)
        widgets.Header(LEFT, -70, "Wheel", "Hold the wheel button, point with the stick, let go.")
        CreateCaptureRow(widgets, LEFT, -120, "Wheel button", "wheel", nil, nil, function()
            local key = ns.GamepadKeyOf("CHARADES_WHEEL")
            return key and ns.GamepadHints.ShortName(key) or "|cff888888Not bound|r"
        end, {
            "The gamepad button that opens the wheel (the same binding as on the Key Bindings page).",
            "Click and press a gamepad button. For two buttons together (LT+RT): hold one of the game's gamepad modifiers (right) and press the other.",
            "Right-click: no gamepad button.",
        })
        widgets.DropdownRow(LEFT, -148, "Stick", 130, {
            { key = "RIGHT", text = "Right stick" },
            { key = "LEFT", text = "Left stick" },
        }, function() return ns.db.gamepadStick == "LEFT" and "LEFT" or "RIGHT" end, function(value)
            ns.db.gamepadStick = value
        end, {
            "The stick that points in the wheel. Only its direction counts: push it toward a category or an item.",
            "While the wheel is open, this stick does not move the camera (or the character); the other one does, so you can walk while choosing (not in combat: there neither moves).",
        })
        local zones = {}
        for percent = 5, 50, 5 do
            table.insert(zones, { key = percent, text = percent .. " %" })
        end
        widgets.DropdownRow(LEFT, -174, "Dead zone", 130, zones, function()
            return math.floor(G.DeadZone() * 100 / 5 + 0.5) * 5
        end, function(percent)
            ns.db.gamepadDeadZone = percent / 100
        end, {
            "How far the stick must be pushed before it points at anything (10 % by default).",
            "Raise it when the wheel picks something with the stick at rest.",
        })
        widgets.DropdownRow(LEFT, -200, "Direction", 130, ns.GamepadIndicator.Options(), function()
            return ns.GamepadIndicator.Kind() and ns.GamepadIndicator.Kind().key or ns.GamepadIndicator.OFF
        end, function(value)
            ns.db.gamepadIndicator = value
        end, {
            "Shows where the stick points in the wheel, round its middle. Only the direction: it does not move further out the more the stick is pushed.",
            "With the mouse it shows the cursor's direction from the middle the same way.",
            "Hidden while the stick rests.",
        })
        CreateCaptureRow(widgets, LEFT, -228, "Enter", "button", "gamepadEnter", "AUTO", ButtonText("gamepadEnter", "AUTO"), {
            "Pointing at a category: shows its items. Pointing at an item (or a category of one action): uses it.",
            "With the stick in the middle: back to the categories.",
            "Automatic: the trigger the wheel is not bound to (or the next button that is no modifier).",
            "Click and press a gamepad button to change it; right-click for the default.",
        })
        CreateCaptureRow(widgets, LEFT, -256, "Back", "button", "gamepadBack", "PAD2", ButtonText("gamepadBack", "PAD2"), {
            "From a category's items back to the categories. It never closes the wheel: letting go of the wheel button does.",
            "Click and press a gamepad button to change it; right-click for the default.",
        })

        -- Right: the game's own modifiers
        -- WoW Forever keeps the setting but does not act on it: Charades makes the pairs itself
        -- (GamepadPairs.lua), so there the rows mean that
        local forever = ns.Flavor() == "forever"
        widgets.Header(RIGHT, -70, "Game's gamepad modifiers", forever
            and "WoW Forever does not use it: Charades makes the pairs (in combat with a short delay, below)."
            or "The game's own setting: it counts for all of WoW and every character.")
        for index, modifier in ipairs(G.MODIFIERS) do
            local title = G.ModifierTitle(modifier)
            CreateCaptureRow(widgets, RIGHT, -120 - (index - 1) * 28, title, "modifier", modifier, nil, function()
                local button = G.ModifierButton(modifier)
                return button and G.ButtonName(button) or "|cff888888None|r"
            end, {
                forever and ("The gamepad button Charades uses as " .. title .. " for its pairs (held with another button). The game's other buttons do not change.")
                    or ("The gamepad button the game uses as " .. title .. ": held, it changes what the other buttons do, and alone it does nothing else."),
                "Held with another button it makes a pair, for the wheel too (the Wheel button row).",
                "Click and press a gamepad button; right-click: no button. Before a change that costs something (a button's own action, the wheel's pair) you are asked.",
            })
        end
        restoreButton = widgets.Button("Restore previous", 140, function()
            if InCombatLockdown() then
                SetStatus("Not in combat.", true)
            elseif G.RestoreModifiers() then
                SetStatus("The game's gamepad modifiers are back as they were.")
            end
            Refresh()
        end, {
            "Puts Shift, Ctrl and Alt back as they were before the first change here.",
        })
        restoreButton:SetPoint("TOPLEFT", RIGHT + widgets.LABEL_WIDTH + 6, -208)

        -- WoW Forever: the pairs in combat (CombatPairs.lua) and how often the runner looks
        if forever then
            local paces = {}
            for _, pace in ipairs(ns.CombatPairs.PACES) do
                local text = pace == 0 and "Off" or ("Every " .. pace .. " s")
                if pace > 0 and pace < ns.CombatPairs.GAME_PACE then
                    text = text .. " (test)"
                end
                table.insert(paces, { key = pace, text = text })
            end
            widgets.DropdownRow(RIGHT, -240, "Pairs in combat", 130, paces, ns.CombatPairs.Pace, function(pace)
                ns.db.gamepadPairsPace = pace
            end, {
                "In combat Charades cannot bind a pair's button the moment the modifier's button is pressed. It looks at the gamepad at a steady pace instead: the pair works from that long after you press the modifier (and a pair's button just let go keeps the pair up to two such steps). Press the modifier first; the other order does not open the wheel in combat.",
                "Every 0.2 s is the game's own pace. Every 0.1 s makes the game check the state of every addon (and its own action bars) that often while the combat lasts: a little more work for the game. Not yet tried in game: should the action bars or another addon misbehave in combat, go back to 0.2 s.",
                "Off: in combat the buttons keep only their own actions.",
                "Takes effect at the next combat.",
            })
        end

        widgets.Check(LEFT, -290, "Button hints under the wheel", function() return ns.db.gamepadHints ~= false end, function(value)
            ns.db.gamepadHints = value
            Refresh()
        end, {
            "Under the gamepad wheel: your buttons and what each does right now (dimmed when it does nothing).",
            "Handy while learning the wheel; turn it off once you know it.",
        })
        hintPreview = ns.GamepadHints.Create(page)
        hintPreview:SetPoint("TOPLEFT", LEFT + 26, -318)

        status = page:CreateFontString(nil, "OVERLAY")
        status:SetFontObject(ns.fonts.small)
        status:SetPoint("TOPLEFT", LEFT, -358)
        status:SetWidth(600)
        status:SetJustifyH("LEFT")

        conflict = page:CreateFontString(nil, "OVERLAY")
        conflict:SetFontObject(ns.fonts.small)
        conflict:SetPoint("TOPLEFT", LEFT, -376)
        conflict:SetWidth(600)
        conflict:SetJustifyH("LEFT")
        conflict:SetTextColor(1, 0.5, 0.25)

        local notes = page:CreateFontString(nil, "OVERLAY")
        notes:SetFontObject(ns.fonts.small)
        notes:SetPoint("TOPLEFT", LEFT, -398)
        notes:SetWidth(600)
        notes:SetJustifyH("LEFT")
        notes:SetText("Letting go of the wheel button uses what the stick points at, or closes the wheel when it points nowhere. "
            .. "With \"Use an item: Left click\" on the General page, the enter button uses an item and letting go only closes. "
            .. "In combat, chat text and secure commands wait until combat ends, as with the mouse.\n\n"
            .. "Two buttons together (LT+RT): one of them must be one of the game's gamepad modifiers (right). The wheel opens with both "
            .. "and closes when you let go of the other one; enter and back work with the modifier still held.")

        page:SetScript("OnShow", function()
            widgets.Refresh()
            Refresh()
        end)
        page:SetScript("OnHide", function()
            StopCapture()
            widgets.CloseDropdown()
        end)
    end)

    -- Combat starts while waiting for a button: stop, so the keyboard is not kept in combat
    ns.OnCombatStart(StopCapture)

    -- The warning follows a gamepad being connected or turned on while the page is open
    local events = CreateFrame("Frame")
    for _, event in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED" }) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function()
        if page:IsShown() then
            Refresh()
        end
    end)

    if Settings.RegisterCanvasLayoutSubcategory then
        Settings.RegisterCanvasLayoutSubcategory(parentCategory, page, "Gamepad")
    else
        local category = Settings.RegisterCanvasLayoutCategory(page, "Charades Gamepad")
        Settings.RegisterAddOnCategory(category)
    end
    ns.gamepadPage = page
end
