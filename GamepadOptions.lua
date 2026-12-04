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
end

local function StopCapture()
    if not capturing then
        return
    end
    local button = capturing
    capturing = nil
    button:EnableGamePadButton(false)
    button:EnableKeyboard(false)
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
        if capturing == self then
            self:SetText("Press a gamepad button...")
        elseif key == "gamepadEnter" and (ns.db[key] or "AUTO") == "AUTO" then
            self:SetText(G.ButtonName(G.EnterButton()) .. " (automatic)")
        else
            self:SetText(G.ButtonName(ns.db[key] or default))
        end
    end
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            StopCapture()
            ns.db[key] = default
            Refresh()
            return
        end
        if capturing == self then
            StopCapture()
            return
        end
        -- Taking the keyboard and the gamepad is not allowed in combat
        if InCombatLockdown() or not self.EnableGamePadButton then
            return
        end
        StopCapture()
        capturing = self
        self:EnableKeyboard(true)
        self:SetPropagateKeyboardInput(false)
        self:EnableGamePadButton(true)
        self:Refresh()
    end)
    button:SetScript("OnGamePadButtonDown", function(self, pressed)
        -- A button set as Shift, Ctrl or Alt in the game's options is no choice here: the wheel
        -- would not see it pressed alone
        if capturing == self and not G.IsModifierButton(pressed) then
            ns.db[key] = pressed
            StopCapture()
        end
    end)
    -- Any key ends the waiting (Escape is the one the hint names): the keyboard is not kept
    button:SetScript("OnKeyDown", function(self)
        if capturing == self then
            StopCapture()
        end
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

        widgets.Header(LEFT, -70, "Wheel",
            "Bind the wheel to a gamepad button on the Key Bindings page. Hold it, point with the stick, let go.")
        widgets.DropdownRow(LEFT, -106, "Stick", 130, {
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
        widgets.DropdownRow(LEFT, -132, "Dead zone", 130, zones, function()
            return math.floor(G.DeadZone() * 100 / 5 + 0.5) * 5
        end, function(percent)
            ns.db.gamepadDeadZone = percent / 100
        end, {
            "How far the stick must be pushed before it points at anything.",
            "Raise it when the wheel picks something with the stick at rest.",
        })
        CreateCaptureRow(widgets, -160, "Enter", "gamepadEnter", "AUTO", {
            "Pointing at a category: shows its items. Pointing at an item (or a category of one action): uses it.",
            "With the stick in the middle: back to the categories.",
            "Automatic: the trigger the wheel is not bound to.",
            "Click and press a gamepad button to change it; right-click for the default.",
        })
        CreateCaptureRow(widgets, -188, "Back", "gamepadBack", "PAD2", {
            "From a category's items back to the categories. It never closes the wheel: letting go of the wheel button does.",
            "Click and press a gamepad button to change it; right-click for the default.",
        })

        conflict = page:CreateFontString(nil, "OVERLAY")
        conflict:SetFontObject(ns.fonts.small)
        conflict:SetPoint("TOPLEFT", LEFT, -218)
        conflict:SetWidth(600)
        conflict:SetJustifyH("LEFT")
        conflict:SetTextColor(1, 0.5, 0.25)

        local notes = page:CreateFontString(nil, "OVERLAY")
        notes:SetFontObject(ns.fonts.small)
        notes:SetPoint("TOPLEFT", LEFT, -240)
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
