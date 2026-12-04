local _, ns = ...

-- "Gamepad" page under Options > AddOns > Charades: how the wheel works with a gamepad. The
-- page is always there; without a gamepad in use it says the settings wait for one. The wheel
-- button itself is bound on the Key Bindings page, like every other binding.

local G = ns.Gamepad
local page
local warning
local conflict
local captureButtons = {}
local capturing -- the button waiting for a gamepad button press
local hintPreview -- the button hints as they would show, with the buttons chosen here

local LEFT = 16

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
    local enter, back = G.EnterButton(), G.BackButton()
    local wheelButtons = G.WheelButtons()
    local problem
    if enter == back then
        problem = "Enter and back are the same button: it works as enter only."
    elseif wheelButtons[enter] or wheelButtons[back] then
        problem = "The wheel is bound to the same button as enter or back: that button only opens the wheel."
    elseif G.IsModifierButton(enter) or G.IsModifierButton(back) then
        problem = "The game uses the enter or back button as Shift, Ctrl or Alt (gamepad options): choose another one."
    end
    conflict:SetText(problem or "")
    conflict:SetShown(problem ~= nil)
    -- An example: pointing at an item of a category
    local Hints = ns.GamepadHints
    Hints.Show(hintPreview, Hints.Slots({ phase = "items", pointed = 1, selectedAction = "/wave", actionLabel = "Wave",
        confirmClick = ns.db.wheelConfirmClick }, Hints.Buttons()))
    hintPreview:SetAlpha(ns.db.gamepadHints ~= false and 1 or 0.4)
end

local catcher -- full-screen frame that receives the gamepad button

local function StopCapture()
    if not capturing then
        return
    end
    capturing = nil
    catcher:Hide()
    Refresh()
end

-- A button set as Shift, Ctrl or Alt in the game's options is no choice here: the wheel would
-- not see it pressed alone
local function Take(pressed)
    if capturing and not G.IsModifierButton(pressed) then
        ns.db[capturing.key] = pressed
        StopCapture()
    end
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

    local hint = box:CreateFontString(nil, "OVERLAY")
    hint:SetFontObject(ns.fonts.buttonHighlight)
    hint:SetPoint("TOP", 0, -50)
    hint:SetWidth(380)
    hint:SetText("Press a gamepad button.\nEsc or a click cancels.")

    if catcher.EnableGamePadButton then
        catcher:EnableGamePadButton(true)
        catcher:SetScript("OnGamePadButtonDown", function(_, pressed)
            Take(pressed)
        end)
    end
    -- Some clients send gamepad buttons as keys ("PADRSHOULDER"): taken the same way. Any other
    -- key ends the waiting (Escape is the one the hint names).
    catcher:SetScript("OnKeyDown", function(_, pressed)
        if not capturing then
            return
        end
        if G.PadButton(pressed) == pressed then
            Take(pressed)
        else
            StopCapture()
        end
    end)
    catcher:SetScript("OnMouseDown", StopCapture)
end

local function StartCapture(row, key, text)
    -- Taking the keyboard and the gamepad is not allowed in combat
    if InCombatLockdown() then
        return
    end
    if not catcher then
        CreateCatcher()
    end
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus then
        focus:ClearFocus()
    end
    capturing = { row = row, key = key }
    catcher.title:SetText(text)
    catcher:Show()
    catcher:SetPropagateKeyboardInput(false)
    Refresh()
end

-- A button showing the gamepad button chosen for setting key: click it, then press a gamepad
-- button; Escape cancels, a right click sets the default again
local function CreateCaptureRow(widgets, y, text, key, default, tooltipLines)
    widgets.FieldLabel(LEFT, y, text)
    local button = widgets.Button(text, 220, nil, tooltipLines)
    button:SetPoint("TOPLEFT", LEFT + widgets.LABEL_WIDTH + 6, y)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    function button.Refresh(self)
        if capturing and capturing.row == self then
            self:SetText("Press a gamepad button...")
        elseif key == "gamepadEnter" and (ns.db[key] or "AUTO") == "AUTO" then
            self:SetText(G.ButtonName(G.EnterButton()) .. " (automatic)")
        else
            self:SetText(G.ButtonName(ns.db[key] or default))
        end
    end
    button:SetScript("OnClick", function(self, mouseButton)
        StopCapture()
        if mouseButton == "RightButton" then
            ns.db[key] = default
            Refresh()
            return
        end
        StartCapture(self, key, text .. " button")
    end)
    table.insert(captureButtons, button)
    return button
end

function ns.CreateGamepadPage(parentCategory)
    page = CreateFrame("Frame", "CharadesGamepad")
    page:Hide()

    ns.BuildOptionsPage(page, function(widgets)
        local title = page:CreateFontString(nil, "OVERLAY")
        title:SetFontObject(ns.fonts.title)
        title:SetPoint("TOPLEFT", LEFT, -14)
        title:SetText("Charades: Gamepad")

        warning = page:CreateFontString(nil, "OVERLAY")
        warning:SetFontObject(ns.fonts.small)
        warning:SetPoint("TOPLEFT", LEFT, -40)
        warning:SetWidth(600)
        warning:SetJustifyH("LEFT")
        warning:SetTextColor(1, 0.5, 0.25)

        -- (the note under the header takes two lines in a narrow column: the rows start below it)
        widgets.Header(LEFT, -70, "Wheel",
            "Bind the wheel to a gamepad button on the Key Bindings page. Hold it, point with the stick, let go.")
        widgets.DropdownRow(LEFT, -120, "Stick", 130, {
            { key = "RIGHT", text = "Right stick" },
            { key = "LEFT", text = "Left stick" },
        }, function() return ns.db.gamepadStick == "LEFT" and "LEFT" or "RIGHT" end, function(value)
            ns.db.gamepadStick = value
        end, {
            "The stick that points in the wheel. Only its direction counts: push it toward a category or an item.",
            "While the wheel is open, neither stick moves the character or the camera.",
        })
        local zones = {}
        for percent = 10, 50, 5 do
            table.insert(zones, { key = percent, text = percent .. " %" })
        end
        widgets.DropdownRow(LEFT, -146, "Dead zone", 130, zones, function()
            return math.floor(G.DeadZone() * 100 / 5 + 0.5) * 5
        end, function(percent)
            ns.db.gamepadDeadZone = percent / 100
        end, {
            "How far the stick must be pushed before it points at anything.",
            "Raise it when the wheel picks something with the stick at rest.",
        })
        widgets.DropdownRow(LEFT, -172, "Direction", 130, ns.GamepadIndicator.Options(), function()
            return ns.GamepadIndicator.Kind() and ns.GamepadIndicator.Kind().key or ns.GamepadIndicator.OFF
        end, function(value)
            ns.db.gamepadIndicator = value
        end, {
            "Shows where the stick points in the wheel, round its middle. Only the direction: it does not move further out the more the stick is pushed.",
            "Hidden while the stick rests.",
        })
        CreateCaptureRow(widgets, -200, "Enter", "gamepadEnter", "AUTO", {
            "Pointing at a category: shows its items. Pointing at an item (or a category of one action): uses it.",
            "With the stick in the middle: back to the categories.",
            "Automatic: the trigger the wheel is not bound to.",
            "Click and press a gamepad button to change it; right-click for the default.",
        })
        CreateCaptureRow(widgets, -228, "Back", "gamepadBack", "PAD2", {
            "From a category's items back to the categories. It never closes the wheel: letting go of the wheel button does.",
            "Click and press a gamepad button to change it; right-click for the default.",
        })

        widgets.Check(LEFT, -258, "Button hints under the wheel", function() return ns.db.gamepadHints ~= false end, function(value)
            ns.db.gamepadHints = value
            Refresh()
        end, {
            "Under the gamepad wheel: your buttons and what each does right now (dimmed when it does nothing).",
            "Handy while learning the wheel; turn it off once you know it.",
        })
        hintPreview = ns.GamepadHints.Create(page)
        hintPreview:SetPoint("TOPLEFT", LEFT + 26, -286)

        conflict = page:CreateFontString(nil, "OVERLAY")
        conflict:SetFontObject(ns.fonts.small)
        conflict:SetPoint("TOPLEFT", LEFT, -326)
        conflict:SetWidth(600)
        conflict:SetJustifyH("LEFT")
        conflict:SetTextColor(1, 0.5, 0.25)

        local notes = page:CreateFontString(nil, "OVERLAY")
        notes:SetFontObject(ns.fonts.small)
        notes:SetPoint("TOPLEFT", LEFT, -348)
        notes:SetWidth(600)
        notes:SetJustifyH("LEFT")
        notes:SetText("Letting go of the wheel button uses what the stick points at, or closes the wheel when it points nowhere. "
            .. "With \"Use an item: Left click\" on the General page, the enter button uses an item and letting go only closes. "
            .. "In combat, chat text and secure commands wait until combat ends, as with the mouse.")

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
