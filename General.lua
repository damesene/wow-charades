local _, ns = ...

-- "General" page under Options > AddOns > Charades, in two columns:
--   left:  Appearance, Menu & minimap, Wheel
--   right: Recent, Sequence panel, Profile & data
-- Each section has a short description; choices are dropdowns, on/off settings checkboxes.

local COLUMN_LEFT, COLUMN_RIGHT = 16, 330
local COLUMN_WIDTH = 296
local LABEL_WIDTH = 104 -- labels of dropdowns and fields; the control starts after it

local page
local checks = {}
local refreshers = {}

local function CreateHeader(x, y, text, description)
    local header = page:CreateFontString(nil, "OVERLAY")
    header:SetFontObject(ns.fonts.gold)
    header:SetPoint("TOPLEFT", x, y)
    header:SetText(text)
    if description then
        local note = page:CreateFontString(nil, "OVERLAY")
        note:SetFontObject(ns.fonts.small)
        note:SetPoint("TOPLEFT", x, y - 16)
        note:SetWidth(COLUMN_WIDTH)
        note:SetJustifyH("LEFT")
        note:SetText(description)
    end
end

local function CreateCheck(x, y, text, get, set, tooltipLines)
    local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetPoint("TOPLEFT", x - 4, y)
    local label = page:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(ns.fonts.buttonHighlight)
    label:SetPoint("LEFT", check, "RIGHT", 2, 0)
    label:SetText(text)
    check:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    if tooltipLines then
        ns.AddTooltip(check, text, tooltipLines)
    end
    check.get = get
    check.label = label
    table.insert(checks, check)
    return check
end

-- The label of a dropdown or field, in the fixed label width
local function CreateFieldLabel(x, y, text)
    local label = page:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(ns.fonts.buttonHighlight)
    label:SetPoint("TOPLEFT", x, y - 4)
    label:SetWidth(LABEL_WIDTH)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function CreateButton(text, width, onClick, tooltipLines)
    local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetNormalFontObject(ns.fonts.button)
    button:SetHighlightFontObject(ns.fonts.buttonHighlight)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    if tooltipLines then
        ns.AddTooltip(button, text, tooltipLines)
    end
    return button
end

-- Dropdown: shows the chosen value; a click opens the list of choices under it, a click on one
-- picks it, a click anywhere else or Escape closes the list. Own frames instead of the game's
-- UIDropDownMenu, which taints other addons' secure actions and differs between clients.
-- options: { { key = ..., text = ... }, ... }; options.columns: a long list in that many columns
local dropdownCatcher
local openDropdown

local function CloseDropdown()
    if openDropdown then
        openDropdown.list:Hide()
        openDropdown = nil
    end
    if dropdownCatcher then
        dropdownCatcher:Hide()
    end
end

local function CreateDropdown(width, options, get, set, tooltipLines)
    if not dropdownCatcher then
        dropdownCatcher = CreateFrame("Button", nil, UIParent)
        dropdownCatcher:SetAllPoints(UIParent)
        dropdownCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
        dropdownCatcher:SetFrameLevel(1)
        dropdownCatcher:RegisterForClicks("AnyUp")
        dropdownCatcher:SetScript("OnClick", CloseDropdown)
        dropdownCatcher:Hide()
    end

    local dropdown = CreateFrame("Button", nil, page, "BackdropTemplate")
    dropdown:SetSize(width, 22)
    dropdown:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    dropdown:SetBackdropColor(0.06, 0.06, 0.06, 0.95)
    dropdown:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    local highlight = dropdown:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.08)
    dropdown.text = dropdown:CreateFontString(nil, "OVERLAY")
    dropdown.text:SetFontObject(ns.fonts.buttonHighlight)
    dropdown.text:SetPoint("LEFT", 8, 0)
    dropdown.text:SetPoint("RIGHT", -22, 0)
    dropdown.text:SetJustifyH("LEFT")
    dropdown.text:SetWordWrap(false)
    local arrow = dropdown:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    arrow:SetSize(18, 18)
    arrow:SetPoint("RIGHT", -2, 0)

    -- A frame of its own on top of the screen, only anchored under the dropdown: inside the
    -- options window it would stay in the window's layer, under the click catcher
    local list = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetFrameLevel(100)
    list:SetClampedToScreen(true)
    list:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 0, -2)
    local columns = options.columns or 1
    local perColumn = math.ceil(#options / columns)
    list:SetSize(width * columns, perColumn * 20 + 8)
    list:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    list:SetBackdropColor(0.04, 0.04, 0.04, 0.97)
    list:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    list:EnableMouse(true)
    list:Hide()
    dropdown.list = list
    dropdown.rows = {}

    local function Refresh()
        local current = get()
        for _, option in ipairs(options) do
            if option.key == current then
                dropdown.text:SetText(option.text)
            end
        end
        for _, row in ipairs(dropdown.rows) do
            row.check:SetShown(row.key == current)
        end
    end
    dropdown.Refresh = Refresh

    for index, option in ipairs(options) do
        local row = CreateFrame("Button", nil, list)
        row:SetSize(width - 8, 20)
        local column, place = math.floor((index - 1) / perColumn), (index - 1) % perColumn
        row:SetPoint("TOPLEFT", 4 + column * width, -4 - place * 20)
        local rowHighlight = row:CreateTexture(nil, "HIGHLIGHT")
        rowHighlight:SetAllPoints()
        rowHighlight:SetColorTexture(1, 1, 1, 0.12)
        row.check = row:CreateTexture(nil, "ARTWORK")
        row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        row.check:SetSize(16, 16)
        row.check:SetPoint("LEFT", 2, 0)
        row.label = row:CreateFontString(nil, "OVERLAY")
        row.label:SetFontObject(ns.fonts.buttonHighlight)
        row.label:SetPoint("LEFT", 22, 0)
        row.label:SetText(option.text)
        row.key = option.key
        row:SetScript("OnClick", function(self)
            CloseDropdown()
            set(self.key)
            Refresh()
        end)
        dropdown.rows[index] = row
    end

    dropdown:SetScript("OnClick", function(self)
        if openDropdown == self then
            CloseDropdown()
            return
        end
        CloseDropdown()
        Refresh()
        openDropdown = self
        dropdownCatcher:Show()
        list:Show()
        if list.Raise then
            list:Raise()
        end
    end)
    if tooltipLines then
        ns.AddTooltip(dropdown, function(self) return self.text:GetText() end, tooltipLines)
    end
    table.insert(refreshers, Refresh)
    return dropdown
end

local function Setting(key)
    return function() return ns.db[key] end, function(value) ns.db[key] = value end
end

-- A dropdown in a labelled row
local function CreateDropdownRow(x, y, text, width, options, get, set, tooltipLines)
    CreateFieldLabel(x, y, text)
    local dropdown = CreateDropdown(width, options, get, set, tooltipLines)
    dropdown:SetPoint("TOPLEFT", x + LABEL_WIDTH + 6, y)
    return dropdown
end

local function CreateAppearanceSection(x)
    CreateHeader(x, -48, "Appearance", "How the wheel and the sequence panel look.")
    local themeOptions = {}
    for _, key in ipairs(ns.THEME_ORDER) do
        table.insert(themeOptions, { key = key, text = ns.THEMES[key].name })
    end
    page.themeDropdown = CreateDropdownRow(x, -84, "Theme", 104, themeOptions,
        function() return ns.Theme() == ns.THEMES[ns.db.theme] and ns.db.theme or "MODERN" end, ns.SetTheme, {
            "Classic: dark slate boxes with a thin border and a blue accent.",
            "Blizzard: the game's tooltip frames.",
            "Modern: flat boxes without borders, light text and a blue accent.",
        })
    local preview = CreateButton("Preview", 72, function() ns.PreviewWheel() end, {
        "Opens the wheel in the middle of the screen to see the theme and the wheel style. Click anywhere or press Escape to close it.",
    })
    preview:SetPoint("LEFT", page.themeDropdown, "RIGHT", 6, 0)
    page.previewButton = preview
    page.wheelStyleDropdown = CreateDropdownRow(x, -110, "Wheel style", 104, {
        { key = "RING", text = "Ring" },
        { key = "BOXES", text = "Boxes" },
    }, function() return ns.db.wheelStyle == "BOXES" and "BOXES" or "RING" end, function(key)
        ns.SetWheelStyle(key)
    end, {
        "Ring (default): a round wheel, categories around the middle and items in arcs of up to 8 outside them.",
        "Boxes: categories and items as boxes around the middle.",
        "Both take their colours from the theme.",
    })
    local sizes = {}
    for percent = 85, 150, 5 do
        table.insert(sizes, { key = percent, text = percent .. " %" })
    end
    page.wheelSizeDropdown = CreateDropdownRow(x, -136, "Wheel size", 104, sizes, function()
        return math.floor(ns.WheelScale() * 100 + 0.5)
    end, function(percent)
        ns.db.wheelScale = percent / 100
    end, {
        "How big the wheel is (100 % is the usual size). Icons and text keep their size (Text size changes them): a bigger ring gives labels more room.",
        "Ring: the whole ring grows or shrinks. Boxes: the boxes stand further apart or closer.",
        "Preview shows it.",
    })
    local textSizes = {}
    for percent = 80, 150, 10 do
        table.insert(textSizes, { key = percent, text = percent .. " %" })
    end
    page.wheelTextSizeDropdown = CreateDropdownRow(x, -162, "Text size", 104, textSizes, function()
        return math.floor(ns.WheelTextScale() * 100 + 0.5)
    end, function(percent)
        ns.db.wheelTextScale = percent / 100
    end, {
        "How big the wheel's text and icons are (100 % is the usual size).",
        "They always stay inside their place: a label too long for it ends in \"...\", and an icon is only as big as its place in the ring allows. Together with a bigger wheel size they get more room.",
        "Preview shows it.",
    })
    CreateCheck(x, -188, "Show icons", function() return ns.db.showIcons end, function(value)
        ns.db.showIcons = value
        ns.RefreshAll()
    end, { "Icons next to items and categories in the menu, the wheel and the options." })
end

local function CreateMenuSection(x)
    CreateHeader(x, -226, "Menu & minimap", "The Charades window and the minimap button.")
    CreateCheck(x, -262, "Hide minimap button", function() return ns.db.hideMinimapButton end, function(value)
        ns.db.hideMinimapButton = value
        ns.ApplyMinimapVisibility()
    end, { "The menu is still available with /charades, the Addon Compartment and key bindings." })
    CreateCheck(x, -288, "Hide menu after using an item", Setting("hideAfterUse"))
end

local function CreateWheelSection(x)
    CreateHeader(x, -326, "Wheel", "Hold its key, point at an item, use it.")
    page.useDropdown = CreateDropdownRow(x, -362, "Use an item", 130, {
        { key = "RELEASE", text = "Release the key" },
        { key = "CLICK", text = "Left click" },
    }, function() return ns.db.wheelConfirmClick and "CLICK" or "RELEASE" end, function(key)
        ns.db.wheelConfirmClick = key == "CLICK"
    end, {
        "Release the key: point at an item and let go of the wheel key.",
        "Left click: hold the key and click an item. Releasing the key closes the wheel without doing anything.",
    })
    page.pickDropdown = CreateDropdownRow(x, -388, "Pick by", 130, {
        { key = "PLACE", text = "Place" },
        { key = "DIRECTION", text = "Direction" },
    }, function() return ns.db.wheelPick == "DIRECTION" and "DIRECTION" or "PLACE" end, function(key)
        ns.db.wheelPick = key
    end, {
        "Place: point at a category to open it, then further out at one of its actions. Past the categories only the direction counts.",
        "Direction: only the direction from the middle counts, as with a gamepad. Point at a category and left click to show its actions around the whole circle, then point at one. A category of one action is used as it is; a click in the middle goes back to the categories.",
    })
    page.showFavoritesCheck = CreateCheck(x, -416, "Show Favorites", function() return ns.db.wheelShowFavorites ~= false end, function(value)
        ns.db.wheelShowFavorites = value
        for _, refresh in ipairs(refreshers) do
            refresh()
        end
        -- The editor shows which categories the wheel has room for
        ns.RefreshAll()
    end, {
        "On: Favorites has its own place at the top of the wheel, also when empty.",
        "Off: no Favorites in the wheel; its place is free for a category or Recent, and the ring has room for one more category.",
        "Favorites stay in the menu, the quick menu and their key bindings either way.",
    })
    -- Indented under Show Favorites: it only matters while Favorites is in the wheel
    page.openFavoritesCheck = CreateCheck(x + 26, -442, "Open on Favorites", function() return ns.db.wheelOpenFavorites ~= false end, function(value)
        ns.db.wheelOpenFavorites = value
    end, {
        "On: the wheel opens with Favorites under the cursor and its items ready; a short flick picks one. Picking by direction: with Favorites' actions around the circle.",
        "Off: the cursor starts in the middle of the wheel and nothing is open.",
    })
    table.insert(refreshers, function()
        local on = ns.db.wheelShowFavorites ~= false
        page.openFavoritesCheck:SetEnabled(on)
        page.openFavoritesCheck:SetAlpha(on and 1 or 0.45)
        page.openFavoritesCheck.label:SetAlpha(on and 1 or 0.45)
    end)
    -- (saved as wheelRightClickCancels: true closes, false goes back)
    page.rightDropdown = CreateDropdownRow(x, -470, "Right button", 130, {
        { key = "CLOSE", text = "Close the wheel" },
        { key = "BACK", text = "Back" },
    }, function() return ns.db.wheelRightClickCancels == false and "BACK" or "CLOSE" end, function(key)
        ns.db.wheelRightClickCancels = key ~= "BACK"
    end, {
        "Close the wheel: a right click closes it wherever the cursor is, also over an item.",
        "Back: a right click closes the open category, so another one can be reached by direction alone (it stays closed until the cursor goes to the middle or another category opens). Picking by direction: back to the categories. It never closes the wheel, as the gamepad's back.",
        "Escape always closes the wheel. Back is the default for new players; the setting saved before stays as it was.",
    })
    page.modifierIconsCheck = CreateCheck(x, -498, "Arrange and Options icons", function() return ns.db.wheelModifierIcons ~= false end, function(value)
        ns.db.wheelModifierIcons = value
        for _, refresh in ipairs(refreshers) do
            refresh()
        end
    end, {
        "On: holding the key below in the open wheel shows two icons in the middle, Arrange and Options.",
        "Off: holding it does nothing.",
    })
    -- Indented under the checkbox: the key belongs to the icons
    page.modifierDropdown = CreateDropdownRow(x + 26, -524, "Hold this key", 80, {
        { key = "SHIFT", text = "Shift" },
        { key = "CTRL", text = "Ctrl" },
        { key = "ALT", text = "Alt" },
    }, function() return ns.db.wheelModifier or "SHIFT" end, function(key) ns.db.wheelModifier = key end, {
        "While you hold it in the open wheel, the middle shows two icons: Arrange (drag the categories) and Options (this addon's settings).",
        "Click one, or release the wheel key right on it.",
        "Pick one your wheel key does not use, for example Ctrl if the wheel is on Shift-F.",
    })
    -- The key choice only matters while the icons are on
    table.insert(refreshers, function()
        local on = ns.db.wheelModifierIcons ~= false
        page.modifierDropdown:SetEnabled(on)
        page.modifierDropdown:SetAlpha(on and 1 or 0.45)
    end)
end

local function CreateRecentSection(x)
    CreateHeader(x, -48, "Recent", "The items you used last, next to Favorites.")
    page.recentCheck = CreateCheck(x, -84, "Show recently used items", function() return ns.db.showRecent end, function(value)
        ns.db.showRecent = value
        ns.RefreshAll()
    end, { "A Recent section next to Favorites in the menu, the wheel and the quick menu.", "Off: nothing is remembered." })

    CreateFieldLabel(x, -112, "Number of items")
    local recentInput = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    recentInput:SetSize(32, 20)
    recentInput:SetAutoFocus(false)
    recentInput:SetNumeric(true)
    recentInput:SetMaxLetters(2)
    recentInput:SetJustifyH("CENTER")
    recentInput:SetFontObject(ns.fonts.buttonHighlight)
    recentInput:SetPoint("TOPLEFT", x + LABEL_WIDTH + 12, -112)
    page.recentInput = recentInput
    local function UpdateRecentCount()
        recentInput:SetText(tostring(ns.db.recentCount or 0))
    end
    local function SetRecentCount(count)
        ns.db.recentCount = math.max(1, math.min(ns.RECENT_MAX, count))
        -- Fewer slots drop the oldest; more slots fill up as you use items
        local recent = ns.data.recent or {}
        for index = #recent, ns.db.recentCount + 1, -1 do
            recent[index] = nil
        end
        UpdateRecentCount()
        ns.RefreshAll()
    end
    -- A typed number counts on Enter or when the field loses focus
    recentInput:SetScript("OnEnterPressed", function(self)
        local typed = tonumber(self:GetText())
        if typed then
            SetRecentCount(typed)
        else
            UpdateRecentCount()
        end
        self:ClearFocus()
    end)
    recentInput:SetScript("OnEditFocusLost", function(self)
        local typed = tonumber(self:GetText())
        if typed and typed ~= ns.db.recentCount then
            SetRecentCount(typed)
        else
            UpdateRecentCount()
        end
    end)
    recentInput:SetScript("OnEscapePressed", function(self)
        UpdateRecentCount()
        self:ClearFocus()
    end)
    local recentHint = { "How many recently used items Recent shows (1 to " .. ns.RECENT_MAX .. ")." }
    local fewer = CreateButton("-", 24, function() SetRecentCount((ns.db.recentCount or 1) - 1) end, recentHint)
    fewer:SetPoint("LEFT", recentInput, "RIGHT", 8, 0)
    page.recentFewer = fewer
    local more = CreateButton("+", 24, function() SetRecentCount((ns.db.recentCount or 1) + 1) end, recentHint)
    more:SetPoint("LEFT", fewer, "RIGHT", 4, 0)
    page.recentMore = more
    table.insert(refreshers, UpdateRecentCount)

    local clear = CreateButton("Clear recent", 110, function()
        ns.ClearRecent()
        ns.RefreshAll()
    end, { "Forgets the recently used items of the active profile." })
    clear:SetPoint("TOPLEFT", x, -140)
    page.recentClear = clear
end

local function CreateSequenceSection(x)
    CreateHeader(x, -178, "Sequence panel", "A running action step by step, and the steps that wait for you.")
    page.sequencePanelDropdown = CreateDropdownRow(x, -214, "Show it", 130, {
        { key = "NEEDED", text = "When needed" },
        { key = "RUNNING", text = "While running" },
        { key = "ALWAYS", text = "Always" },
    }, function() return ns.db.sequencePanel or "NEEDED" end, function(key)
        ns.db.sequencePanel = key
        ns.RefreshSequencePanel()
    end, {
        "When needed: from the start of an action that has a step waiting for you (chat text after a pause, or /queue).",
        "While running: whenever an action runs. Always: always, as one line when nothing runs.",
        "Move it while arranging the wheel.",
    })
    local soundGet, soundSet = Setting("sequenceSound")
    page.sequenceSoundCheck = CreateCheck(x, -242, "Soft sound when a step waits", soundGet, soundSet)
end

local function CreateProfileSection(x)
    CreateHeader(x, -280, "Profile & data", "Export, import and restore work on the active profile.")
    page.profileDropdown = CreateDropdownRow(x, -316, "Profile", 140, {
        { key = "SHARED", text = "Shared (account)" },
        { key = "CHARACTER", text = "This character" },
    }, function() return ns.IsUsingOwnProfile() and "CHARACTER" or "SHARED" end, function(key)
        ns.SetUseOwnProfile(key == "CHARACTER")
    end, {
        "Shared: every character uses the same categories, items and favorites.",
        "This character: its own. The first time, the shared setup is copied; the shared one is kept.",
    })
    local export = CreateButton("Export", 96, function() ns.ShowExport() end, {
        "Show the items, categories and favorites of the active profile as JSON, ready to copy.",
    })
    export:SetPoint("TOPLEFT", x, -346)
    local import = CreateButton("Import", 96, function() ns.ShowImport() end, {
        "Replace the active profile with an export. Only import from people you trust: items can run commands.",
    })
    import:SetPoint("LEFT", export, "RIGHT", 6, 0)
    local reset = CreateButton("Restore items and favorites", 200, function() StaticPopup_Show("CHARADES_RESET") end, {
        "Restores all categories, items and favorites of the active profile to defaults. Settings on this page are not changed.",
    })
    reset:SetPoint("TOPLEFT", x, -374)
end

local function CreateWhatsNewSection(x)
    CreateHeader(x, -412, "What's new", "News after an update.")
    local get, set = Setting("showWhatsNew")
    page.whatsNewCheck = CreateCheck(x, -448, "Show what's new after an update", get, set, {
        "A small popup once after an update says in a few lines what is new.",
        "What's new at the bottom of the options and /charades whatsnew open the notes either way.",
    })
end

-- The same widgets for another options page (GamepadOptions.lua): build(widgets) runs with
-- frame as the page the widgets go on. Showing that page should call widgets.Refresh, hiding
-- it widgets.CloseDropdown.
local function RefreshWidgets()
    for _, check in ipairs(checks) do
        check:SetChecked(check.get())
    end
    for _, refresh in ipairs(refreshers) do
        refresh()
    end
end

function ns.BuildOptionsPage(frame, build)
    local generalPage = page
    page = frame
    build({
        Header = CreateHeader,
        Check = CreateCheck,
        FieldLabel = CreateFieldLabel,
        Button = CreateButton,
        DropdownRow = CreateDropdownRow,
        Dropdown = CreateDropdown,
        AddRefresher = function(refresh) table.insert(refreshers, refresh) end,
        Refresh = RefreshWidgets,
        CloseDropdown = CloseDropdown,
        LABEL_WIDTH = LABEL_WIDTH,
        COLUMN_WIDTH = COLUMN_WIDTH,
    })
    page = generalPage
end

function ns.CreateGeneralPage(parentCategory)
    page = CreateFrame("Frame", "CharadesGeneral")
    page:Hide()

    local title = page:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(ns.fonts.title)
    title:SetPoint("TOPLEFT", COLUMN_LEFT, -14)
    title:SetText("Charades: General")

    CreateAppearanceSection(COLUMN_LEFT)
    CreateMenuSection(COLUMN_LEFT)
    CreateWheelSection(COLUMN_LEFT)
    CreateRecentSection(COLUMN_RIGHT)
    CreateSequenceSection(COLUMN_RIGHT)
    CreateProfileSection(COLUMN_RIGHT)
    CreateWhatsNewSection(COLUMN_RIGHT)

    page:SetScript("OnHide", CloseDropdown)
    page:SetScript("OnShow", RefreshWidgets)

    if Settings.RegisterCanvasLayoutSubcategory then
        Settings.RegisterCanvasLayoutSubcategory(parentCategory, page, "General")
    else
        local category = Settings.RegisterCanvasLayoutCategory(page, "Charades General")
        Settings.RegisterAddOnCategory(category)
    end
    ns.generalPage = page
    ns.AddWhatsNewToOptions(page)
end
