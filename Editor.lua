local _, ns = ...

-- The options page: builds and draws it. What clicks and typing do is in EditorLogic.lua, the
-- widgets in EditorWidgets.lua, dragging rows in EditorDrag.lua.
local W = ns.EditorWidgets
local CreateTextButton, CreateIconButton, CreateIconPickerButton, ShowIconPreview, ClosePalette, AddColorSwatch, CreateInput, CreateLabel, ClampOffset
    = W.CreateTextButton, W.CreateIconButton, W.CreateIconPickerButton, W.ShowIconPreview, W.ClosePalette, W.AddColorSwatch, W.CreateInput, W.CreateLabel, W.ClampOffset
local Logic, Drag = ns.EditorLogic, ns.EditorDrag
local state, FAVORITES = Logic.state, Logic.FAVORITES

local LEFT_X, LEFT_WIDTH = 16, 200
local RIGHT_X, RIGHT_WIDTH = 232, 390
local CATEGORY_ROWS, CATEGORY_ROW_HEIGHT = 12, 22
local ITEM_ROWS, ITEM_ROW_HEIGHT = 12, 24
local LIST_TOP = -64
local CATEGORY_LIST_TOP = -90 -- below the Arrange in wheel button
local FORM_TOP = LIST_TOP - ITEM_ROWS * ITEM_ROW_HEIGHT - 8 -- both columns' forms start here

local editor

-- Building -----------------------------------------------------------------

local function CreateSelectableRow(width, height)
    local row = CreateFrame("Button", nil, editor)
    row:SetSize(width, height)

    local selected = row:CreateTexture(nil, "BACKGROUND")
    selected:SetAllPoints()
    selected:SetColorTexture(0.2, 0.45, 1, 0.35)
    row.selected = selected

    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.08)
    return row
end

-- A line on a row's top edge with a small caption on it (captionX from the middle); it takes no
-- room in the list. ShowRowDivider shows or hides it.
local function CreateRowDivider(row, captionX)
    row.divider = row:CreateTexture(nil, "ARTWORK")
    row.divider:SetHeight(1)
    row.divider:SetPoint("TOPLEFT", 0, 2)
    row.divider:SetPoint("TOPRIGHT", 0, 2)
    row.divider:Hide()
    row.dividerLabel = row:CreateFontString(nil, "OVERLAY")
    row.dividerLabel:SetDrawLayer("OVERLAY", 2)
    row.dividerLabel:SetFontObject(ns.fonts.small)
    row.dividerLabel:SetPoint("CENTER", row, "TOP", captionX, 2)
    row.dividerLabel:Hide()
    row.dividerBack = row:CreateTexture(nil, "OVERLAY")
    row.dividerBack:SetDrawLayer("OVERLAY", 1)
    row.dividerBack:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    row.dividerBack:SetPoint("TOPLEFT", row.dividerLabel, "TOPLEFT", -4, 1)
    row.dividerBack:SetPoint("BOTTOMRIGHT", row.dividerLabel, "BOTTOMRIGHT", 4, -1)
    row.dividerBack:Hide()
end

local function ShowRowDivider(row, caption)
    row.divider:SetShown(caption ~= nil)
    row.dividerLabel:SetShown(caption ~= nil)
    row.dividerBack:SetShown(caption ~= nil)
    row.dividerLabel:SetText(caption or "")
end

-- What the wheel leaves out (a category it has no room for, Favorites turned off) is faded
local FADED_ALPHA = 0.4

local function CreateCategoryRows()
    editor.categoryRows = {}
    for rowIndex = 1, CATEGORY_ROWS do
        local row = CreateSelectableRow(LEFT_WIDTH, CATEGORY_ROW_HEIGHT - 2)
        row:SetPoint("TOPLEFT", LEFT_X, CATEGORY_LIST_TOP - (rowIndex - 1) * CATEGORY_ROW_HEIGHT)

        local star = row:CreateTexture(nil, "ARTWORK")
        star:SetTexture(ns.STAR_TEXTURE)
        star:SetSize(12, 12)
        star:SetPoint("LEFT", 4, 0)
        row.star = star

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ns.ICON_SIZE, ns.ICON_SIZE)
        icon:SetPoint("LEFT", 20, 0)
        row.icon = icon

        local text = CreateLabel(row, "", ns.fonts.header)
        text:SetWordWrap(false)
        row.label = text

        -- Above the first category the wheel has no room for
        CreateRowDivider(row, 0)

        -- Move and delete right in the row, like the items on the right
        local function ForRow(fn)
            return function(self)
                Logic.ForCategory(self:GetParent().categoryIndex, fn)
            end
        end
        row.up = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up", 22, ForRow(function() Logic.MoveCategory(-1) end))
        row.up:SetPoint("RIGHT", -52, 0)
        ns.AddTooltip(row.up, "Move up")
        row.down = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", 22, ForRow(function() Logic.MoveCategory(1) end))
        row.down:SetPoint("RIGHT", -28, 0)
        ns.AddTooltip(row.down, "Move down")
        row.delete = CreateIconButton(row, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", 18, ForRow(Logic.DeleteCategory))
        row.delete:SetPoint("RIGHT", -4, 0)
        ns.AddTooltip(row.delete, "Delete category")

        row:SetScript("OnClick", function(self)
            Logic.SelectCategory(self.categoryIndex)
        end)
        local dropTarget = row:CreateTexture(nil, "BORDER")
        dropTarget:SetAllPoints()
        dropTarget:SetColorTexture(1, 0.82, 0, 0.3)
        dropTarget:Hide()
        row.dropTarget = dropTarget

        Drag.EnableRow(row, "category")
        editor.categoryRows[rowIndex] = row
    end
end

local function CreateItemRows()
    editor.itemRows = {}
    for rowIndex = 1, ITEM_ROWS do
        local row = CreateSelectableRow(RIGHT_WIDTH, ITEM_ROW_HEIGHT - 2)
        row:SetPoint("TOPLEFT", RIGHT_X, LIST_TOP - (rowIndex - 1) * ITEM_ROW_HEIGHT)

        local favorite = CreateIconButton(row, ns.STAR_TEXTURE, 16, function(self) Logic.OnRowFavorite(self:GetParent()) end)
        favorite:SetPoint("LEFT", 4, 0)
        ns.AddTooltip(favorite, "Favorite", { "Add to or remove from favorites" })
        row.favorite = favorite

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ns.ICON_SIZE, ns.ICON_SIZE)
        icon:SetPoint("LEFT", 24, 0)
        row.icon = icon

        row.label = CreateLabel(row, "", ns.fonts.buttonHighlight)
        row.label:SetWordWrap(false)

        -- A line on the row's top edge where a new wheel column starts (or the wheel ends)
        CreateRowDivider(row, 60)

        row.action = CreateLabel(row, "")
        row.action:SetPoint("LEFT", 190, 0)
        row.action:SetWidth(120)
        row.action:SetWordWrap(false)

        local up = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up", 22, function(self) Logic.OnRowMove(self:GetParent(), -1) end)
        up:SetPoint("RIGHT", -52, 0)
        local down = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", 22, function(self) Logic.OnRowMove(self:GetParent(), 1) end)
        down:SetPoint("RIGHT", -28, 0)
        local delete = CreateIconButton(row, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", 18, function(self) Logic.OnRowDelete(self:GetParent()) end)
        delete:SetPoint("RIGHT", -4, 0)
        row.deleteButton = delete
        ns.AddTooltip(delete, function()
            return state.category == FAVORITES and "Remove from favorites" or "Delete item"
        end)

        row:SetScript("OnClick", Logic.OnRowSelect)
        Drag.EnableRow(row, "item")
        editor.itemRows[rowIndex] = row
    end
end

-- The "?" next to the Action field: a short tooltip; a click opens the Edit action window with the
-- whole guide (ActionGuide.lua)
local ACTION_HELP = {
    "|cffffd200/dance|r emote, |cffffd200/command|r any command, |cffffd200Hello!|r said aloud",
    "|cffffd200;|r steps one after another, |cffffd200|||r a random variant, |cffffd200[combat]|r conditions",
    "Click for the full guide, with what your action would do.",
}

local function HasSettingsApi()
    return Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory and Settings.OpenToCategory
end

function ns.CreateEditor()
    if not HasSettingsApi() then
        ns.Print("this client has no AddOns options panel, editing is unavailable.")
        return
    end

    -- Page inside Options > AddOns; the settings panel parents, sizes and shows it
    editor = CreateFrame("Frame", "CharadesEditor")
    editor:Hide()
    Logic.Attach(editor)

    local title = CreateLabel(editor, "Charades " .. ns.AddonVersion(), ns.fonts.title)
    title:SetPoint("TOPLEFT", LEFT_X, -14)
    editor.title = title
    editor.profileInfo = CreateLabel(editor, "")
    editor.profileInfo:SetPoint("LEFT", title, "RIGHT", 12, -1)

    local category = Settings.RegisterCanvasLayoutCategory(editor, "Charades")
    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
    ns.CreateGeneralPage(category)
    ns.CreateKeyBindingsPage(category)
    ns.CreateGamepadPage(category)

    editor:SetScript("OnShow", function()
        Logic.SetStatus("")
        ns.RefreshEditor()
    end)
    editor:SetScript("OnHide", function()
        -- Closing the options keeps what was typed (what waits for a dialog or the Edit action
        -- window is saved by the timer once it is closed)
        Logic.SaveWaiting()
        ClosePalette()
        Drag.Cancel()
        ns.CloseIconPicker()
        -- (the places dropdown's list is a frame of its own on top of the screen)
        if editor.closeDropdown then
            editor.closeDropdown()
        end
    end)
    -- What's new at the bottom of the options, next to Close, on every Charades page (hooked
    -- after the page's own scripts, which SetScript would otherwise replace)
    ns.AddWhatsNewToOptions(editor)

    Drag.CreateVisuals(editor)

    -- Left column: categories
    -- At the top, where it is easy to find
    editor.arrangeButton = CreateTextButton(editor, "Arrange in wheel", LEFT_WIDTH, function() ns.ArrangeWheel() end)
    editor.arrangeButton:SetPoint("TOPLEFT", LEFT_X, -40)
    ns.AddTooltip(editor.arrangeButton, "Arrange in wheel", {
        "Opens the wheel to drag the categories along the ring, for example all to the left.",
        "Favorites moves too; Recent stays beside it. Reset layout puts Favorites at the top and spreads the categories evenly again.",
    })

    CreateLabel(editor, "Categories", ns.fonts.gold):SetPoint("TOPLEFT", LEFT_X, -70)
    -- Built-in categories back to their original items; the player's own ones stay
    local restoreBuiltIn = CreateTextButton(editor, "Restore", 70, Logic.RestoreBuiltIn)
    restoreBuiltIn:SetPoint("TOPRIGHT", editor, "TOPLEFT", LEFT_X + LEFT_WIDTH, -66)
    ns.AddTooltip(restoreBuiltIn, "Restore built-in categories", function()
        local titles = {}
        for _, default in ipairs(ns.DefaultCategories) do
            table.insert(titles, default.title)
        end
        return {
            "Puts the built-in categories (" .. table.concat(titles, ", ") .. ") back to their original items, and brings back the ones you deleted.",
            "Your own categories and your favorites stay as they are.",
        }
    end)
    editor.restoreBuiltInButton = restoreBuiltIn
    CreateCategoryRows()

    -- The category form lines up with the item form on the right
    local formTop = FORM_TOP
    CreateLabel(editor, "Category name"):SetPoint("TOPLEFT", LEFT_X, formTop)
    editor.categoryIconButton = CreateIconPickerButton(editor)
    editor.categoryIconButton:SetPoint("TOPLEFT", LEFT_X, formTop - 14)
    editor.categoryIconButton:SetScript("OnClick", function(self, mouseButton)
        local category = Logic.SelectedCategory()
        if not category then
            Logic.SetStatus("Favorites use the star; select a category to set its icon.", true)
            return
        end
        if mouseButton == "RightButton" then
            category.icon = false
            ns.RefreshAll()
            return
        end
        ns.OpenIconPicker(self, function(icon)
            category.icon = icon
            ns.RefreshAll()
        end)
    end)
    ns.AddTooltip(editor.categoryIconButton, "Category icon", { "Left-click: choose an icon for the selected category", "Right-click: remove icon" })
    AddColorSwatch(editor.categoryIconButton, function(color)
        local category = Logic.SelectedCategory()
        if not category then
            Logic.SetStatus("Select a category to set its colour.", true)
            return
        end
        category.iconColor = color
        ns.RefreshAll()
    end)

    -- The selected category's name saves itself; with Favorites selected, Enter creates a category
    editor.categoryInput = CreateInput(editor, LEFT_WIDTH - 36, 40, function()
        if Logic.SelectedCategory() then
            Logic.SaveCategoryName()
        else
            Logic.AddCategory()
        end
    end, "Name of the category")
    editor.categoryInput:SetPoint("TOPLEFT", LEFT_X + 36, formTop - 16)
    editor.categoryInput:HookScript("OnTextChanged", function(_, userInput)
        Logic.OnCategoryNameTyped(userInput)
    end)
    editor.categoryInput:HookScript("OnEditFocusLost", Logic.OnCategoryNameLeft)

    -- New, above the name field (as New item is above the Action field)
    local newButton = CreateTextButton(editor, "New", 70, Logic.AddCategory)
    newButton:SetHeight(20)
    newButton:SetPoint("BOTTOMRIGHT", editor.categoryInput, "TOPRIGHT", 0, 2)
    ns.AddTooltip(newButton, "New category", { "Creates a category and selects it: type its name, it is saved as you go." })
    editor.newCategoryButton = newButton
    editor.categoryButtons = {}

    -- Slots (the code says places): the ring's for the categories, then the selected category's
    -- around the whole circle (the gamepad wheel, and the wheel picking by direction)
    local categorySlots = { { key = "AUTO", text = "Auto" } }
    for count = 2, ns.WheelRing.MAX_INNER_SLOTS do
        table.insert(categorySlots, { key = count, text = count .. " slots" })
    end
    local actionSlots = { { key = "AUTO", text = "Auto" }, columns = 3 }
    for count = 2, ns.WheelRing.MAX_CIRCLE do
        table.insert(actionSlots, { key = count, text = count .. " slots" })
    end
    ns.BuildOptionsPage(editor, function(widgets)
        editor.categoryPlacesDropdown = widgets.Dropdown(96, categorySlots, Logic.CategoryPlaces, Logic.SetCategoryPlaces)
        editor.placesDropdown = widgets.Dropdown(96, actionSlots, Logic.WheelPlaces, Logic.SetWheelPlaces)
        editor.closeDropdown = widgets.CloseDropdown
    end)
    CreateLabel(editor, "Category slots"):SetPoint("TOPLEFT", LEFT_X, formTop - 44)
    editor.categoryPlacesDropdown:SetPoint("TOPLEFT", LEFT_X, formTop - 58)
    ns.AddTooltip(editor.categoryPlacesDropdown, "Category slots", {
        "How many slots the ring has for categories, counting Favorites and Recent.",
        "Fewer slots are bigger and easier to hit. Categories past the last slot are not in the wheel.",
        "Auto: one slot per category.",
        "Ring style only.",
    })
    CreateLabel(editor, "Action slots"):SetPoint("TOPLEFT", LEFT_X, formTop - 88)
    editor.placesDropdown:SetPoint("TOPLEFT", LEFT_X, formTop - 102)
    ns.AddTooltip(editor.placesDropdown, "Action slots", {
        "How many slots this category's actions get around the circle (gamepad wheel, Pick by: Direction).",
        "Auto: one slot per action.",
        "A number keeps actions in place: a new one takes the next free slot. Actions past the last slot are not shown around the circle.",
    })
    local forAll = CreateTextButton(editor, "Set for all", 98, function()
        Logic.SetWheelPlacesForAll()
    end)
    forAll:SetPoint("LEFT", editor.placesDropdown, "RIGHT", 6, 0)
    ns.AddTooltip(forAll, "Set for all", { "The same action slots for every category and Favorites." })
    editor.placesForAllButton = forAll


    -- Right column: items of the selected category (or favorites)
    editor.listTitle = CreateLabel(editor, "", ns.fonts.gold)
    editor.listTitle:SetPoint("TOPLEFT", RIGHT_X, -44)
    -- What the wheel leaves out of the list, on a line of its own above the title (beside it, a long
    -- note ran under the hint and the Restore button on the right)
    editor.listNote = CreateLabel(editor, "")
    editor.listNote:SetPoint("BOTTOMLEFT", editor.listTitle, "TOPLEFT", 0, 4)
    editor.listNote:SetWidth(RIGHT_WIDTH)
    editor.listNote:SetJustifyH("LEFT")
    editor.listNote:SetWordWrap(false)
    editor.listNote:SetTextColor(1, 0.6, 0.2)
    -- Restore sits with the items it brings back; only built-in categories have it
    editor.resetCategoryButton = CreateTextButton(editor, "Restore", 70, Logic.ResetSelectedCategory)
    editor.resetCategoryButton:SetPoint("TOPRIGHT", editor, "TOPLEFT", RIGHT_X + RIGHT_WIDTH, -40)
    ns.AddTooltip(editor.resetCategoryButton, "Restore", { "Restores this built-in category to its original items. Other categories and favorites are not changed." })
    editor.scrollInfo = CreateLabel(editor, "")
    CreateItemRows()

    -- Scroll bar right of the item list
    local bar = CreateFrame("Frame", nil, editor)
    bar:SetSize(8, ITEM_ROWS * ITEM_ROW_HEIGHT - 2)
    bar:SetPoint("TOPLEFT", RIGHT_X + RIGHT_WIDTH + 4, LIST_TOP)
    bar:EnableMouse(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.45)
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetWidth(8)
    local thumbTexture = thumb:CreateTexture(nil, "ARTWORK")
    thumbTexture:SetAllPoints()
    thumbTexture:SetColorTexture(1, 0.82, 0, 0.6)
    local thumbHighlight = thumb:CreateTexture(nil, "HIGHLIGHT")
    thumbHighlight:SetAllPoints()
    thumbHighlight:SetColorTexture(1, 1, 1, 0.25)
    bar.thumb = thumb
    editor.itemScrollBar = bar
    local function ScrollItemsTo(row)
        state.itemOffset = math.floor(row + 0.5)
        ns.RefreshEditor()
    end
    thumb:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        self.dragStartY = cursorY / self:GetEffectiveScale()
        self.dragStartOffset = state.itemOffset
        self:SetScript("OnUpdate", function()
            local _, y = GetCursorPosition()
            y = y / self:GetEffectiveScale()
            local travel = bar:GetHeight() - self:GetHeight()
            local hidden = #Logic.CurrentList() - ITEM_ROWS
            if travel > 0 and hidden > 0 then
                ScrollItemsTo(self.dragStartOffset + (self.dragStartY - y) / travel * hidden)
            end
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    thumb:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    bar:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        cursorY = cursorY / self:GetEffectiveScale()
        if cursorY > (thumb:GetTop() or 0) then
            ScrollItemsTo(state.itemOffset - ITEM_ROWS)
        elseif cursorY < (thumb:GetBottom() or 0) then
            ScrollItemsTo(state.itemOffset + ITEM_ROWS)
        end
    end)

    local formTop = FORM_TOP
    editor.labelCaption = CreateLabel(editor, "Button label")
    editor.labelCaption:SetPoint("TOPLEFT", RIGHT_X + 30, formTop)
    editor.itemIconButton = CreateIconPickerButton(editor)
    editor.itemIconButton:SetPoint("TOPLEFT", RIGHT_X, formTop - 14)
    editor.itemIconButton:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            Logic.RemoveItemIcon()
            return
        end
        ns.OpenIconPicker(self, Logic.PickItemIcon)
    end)
    ns.AddTooltip(editor.itemIconButton, "Icon (optional)", { "Left-click: choose icon", "Right-click: no icon" })
    AddColorSwatch(editor.itemIconButton, Logic.PickItemColor)
    ShowIconPreview(editor.itemIconButton, nil)

    -- (255: room for any label an item may have, links and colours too, so selecting an item never
    -- cuts its name)
    editor.labelInput = CreateInput(editor, 150, 255, Logic.AddOrSaveItem, "Shown on the button")
    editor.labelInput:SetPoint("TOPLEFT", RIGHT_X + 36, formTop - 16)
    -- New item: an empty form; it becomes an item as soon as it has an action
    editor.clearButton = CreateTextButton(editor, "New item", 120, Logic.NewItem)
    editor.clearButton:SetPoint("TOPLEFT", RIGHT_X + 196, formTop - 15)
    ns.AddTooltip(editor.clearButton, "New item", { "Empties the form for a new item: it is created as soon as it has an action." })

    editor.actionCaption = CreateLabel(editor, "Action: emote, command, text or sequence")
    editor.actionCaption:SetPoint("TOPLEFT", RIGHT_X, formTop - 42)
    -- A small "?" with everything an action can be
    local help = ns.CreateHelpIcon(editor, "What an action can be", ACTION_HELP)
    help:SetPoint("LEFT", editor.actionCaption, "RIGHT", 6, 0)
    editor.actionHelp = help
    editor.actionInput = CreateInput(editor, RIGHT_WIDTH - 38, ns.MAX_ACTION, Logic.AddOrSaveItem, "e.g. /dance, Hello there!, /bow; /wait 1; Well met")
    editor.actionInput:SetPoint("TOPLEFT", RIGHT_X + 6, formTop - 58)
    -- An icon button that opens the action in a larger field, one step per line
    local expand = CreateFrame("Button", nil, editor, "BackdropTemplate")
    expand:SetSize(22, 22)
    expand:SetPoint("LEFT", editor.actionInput, "RIGHT", 6, 0)
    expand:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    expand:SetBackdropColor(0.15, 0.12, 0.02, 0.9)
    expand:SetBackdropBorderColor(1, 0.82, 0, 1)
    local expandIcon = expand:CreateTexture(nil, "ARTWORK")
    expandIcon:SetSize(16, 16)
    expandIcon:SetPoint("CENTER")
    expandIcon:SetTexture(ns.IconPath("@expand"))
    local expandHighlight = expand:CreateTexture(nil, "HIGHLIGHT")
    expandHighlight:SetAllPoints()
    expandHighlight:SetColorTexture(1, 1, 1, 0.15)
    expand:SetScript("OnClick", function() Logic.OpenActionEditor() end)
    ns.AddTooltip(expand, "Edit action", { "One step per line, what the action would do now, and the guide with examples." })
    editor.expandButton = expand
    -- The "?" opens the same window, for its guide
    help:SetScript("OnClick", function() Logic.OpenActionEditor({ guide = true }) end)
    editor.helpButton = help

    editor.autosaver = Logic.autosaver -- (for the tests)
    -- Revert: the selected item as it was when selected (on only when something changed)
    editor.revertButton = CreateTextButton(editor, "Revert", 100, Logic.RevertItem)
    ns.AddTooltip(editor.revertButton, "Revert", { "Puts back what you changed since you selected it (a favorite: all its items).", "Changes are saved as you go." })
    -- Typing saves shortly after (a new form becomes an item); leaving the field saves at once
    for _, input in ipairs({ editor.labelInput, editor.actionInput }) do
        input:HookScript("OnTextChanged", function(_, userInput)
            Logic.OnFormTyped(userInput)
        end)
        input:HookScript("OnEditFocusLost", Logic.OnFormFieldLeft)
    end
    editor.revertButton:SetPoint("TOPLEFT", RIGHT_X, formTop - 84)

    editor.status = CreateLabel(editor, "")
    editor.status:SetPoint("TOPLEFT", RIGHT_X, formTop - 112)
    editor.status:SetWidth(RIGHT_WIDTH)

    local pagesHint = CreateLabel(editor, "More settings (menu, wheel, profiles, icons, export and import) and key bindings are on the pages under Charades on the left.")
    pagesHint:SetPoint("TOPLEFT", RIGHT_X, formTop - 140)
    pagesHint:SetWidth(RIGHT_WIDTH)

    -- Mouse wheel scrolling for both lists
    editor:EnableMouseWheel(true)
    editor:SetScript("OnMouseWheel", function(self, delta)
        local cursorX = GetCursorPosition() / self:GetEffectiveScale()
        if cursorX < self:GetLeft() + RIGHT_X - 10 then
            state.categoryOffset = state.categoryOffset - delta
        else
            state.itemOffset = state.itemOffset - delta
        end
        ns.RefreshEditor()
    end)

    ns.editor = editor
end

function ns.RefreshEditor()
    if not editor or not editor:IsShown() then
        return
    end
    local categories = ns.data.categories

    Logic.FollowProfile()

    editor.profileInfo:SetText(ns.IsUsingOwnProfile() and ("character profile: " .. (UnitName("player") or "")) or "shared profile")

    -- Left list: favorites row first, then categories
    state.categoryOffset = ClampOffset(state.categoryOffset, #categories + 1, CATEGORY_ROWS)
    for rowIndex, row in ipairs(editor.categoryRows) do
        local index = state.categoryOffset + rowIndex - 1
        -- Favorites cannot be moved or deleted
        local movable = index ~= FAVORITES and categories[index] ~= nil
        row.up:SetShown(movable)
        row.down:SetShown(movable)
        row.delete:SetShown(movable)
        -- Faded: not in the wheel (Favorites turned off, or no room for the category)
        local faded = false
        local caption
        if index == FAVORITES then
            row.categoryIndex = FAVORITES
            row.star:Show()
            row.label:SetFontObject(ns.fonts.gold)
            row.label:SetText("Favorites  |cff999999(" .. #ns.data.favorites .. ")|r")
            ns.SetIcon(row.icon, nil)
            row.selected:SetShown(state.category == FAVORITES)
            faded = not ns.WheelShowsFavorites()
            row:Show()
        elseif categories[index] then
            row.categoryIndex = index
            row.star:Hide()
            row.label:SetFontObject(ns.fonts.header)
            row.label:SetText(categories[index].title .. "  |cff999999(" .. #categories[index].items .. ")|r")
            ns.SetIcon(row.icon, categories[index].icon, categories[index].iconColor)
            row.selected:SetShown(state.category == index)
            -- The wheel has no room for it, nor for the ones below
            faded = index > ns.WheelCategoryLimit()
            if index == ns.WheelCategoryLimit() + 1 then
                caption = "|cffff9933not in the wheel|r"
                row.divider:SetColorTexture(1, 0.6, 0.2, 0.8)
            end
            row:Show()
        else
            row:Hide()
        end
        ShowRowDivider(row, caption)
        if faded then
            row.label:SetTextColor(0.5, 0.5, 0.5)
        end
        row.label:SetAlpha(faded and FADED_ALPHA + 0.3 or 1)
        row.icon:SetAlpha(faded and FADED_ALPHA or 1)
        row.star:SetAlpha(faded and FADED_ALPHA or 1)
        row.star:SetDesaturated(faded)
    end

    -- Label positions depend only on the "show icons" setting
    for _, row in ipairs(editor.categoryRows) do
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", ns.TextOffset(20), 0)
        -- Room for the move and delete buttons
        row.label:SetPoint("RIGHT", -78, 0)
    end

    local isFavorites = state.category == FAVORITES
    Logic.FollowSelection()
    ShowIconPreview(editor.categoryIconButton, Logic.SelectedCategory() and Logic.SelectedCategory().icon, Logic.SelectedCategory() and Logic.SelectedCategory().iconColor)
    editor.categoryIconButton.swatch:SetShown(not isFavorites)
    editor.categoryIconButton:SetEnabled(not isFavorites)
    for _, button in ipairs(editor.categoryButtons) do
        button:SetEnabled(not isFavorites)
    end
    editor.placesDropdown.Refresh()
    editor.categoryPlacesDropdown.Refresh()
    -- (only the ring has category places)
    local ring = ns.db.wheelStyle ~= "BOXES"
    editor.categoryPlacesDropdown:SetEnabled(ring)
    editor.categoryPlacesDropdown:SetAlpha(ring and 1 or 0.45)
    local selectedCategory = Logic.SelectedCategory()
    local restorable = selectedCategory ~= nil and ns.FindDefaultCategory(selectedCategory.defaultId) ~= nil
    editor.resetCategoryButton:SetShown(restorable)
    -- The list hint goes left of Restore when it is there
    editor.scrollInfo:ClearAllPoints()
    if restorable then
        editor.scrollInfo:SetPoint("RIGHT", editor.resetCategoryButton, "LEFT", -8, 0)
    else
        editor.scrollInfo:SetPoint("TOPRIGHT", editor, "TOPLEFT", RIGHT_X + RIGHT_WIDTH, -46)
    end

    -- Right list
    local list = Logic.CurrentList()
    state.itemOffset = ClampOffset(state.itemOffset, #list, ITEM_ROWS)
    -- 1. The wheel's limits: too many items, or a category the wheel has no room for
    local title = isFavorites and "Favorites (order in menu, wheel and key bindings)" or selectedCategory.title
    local note
    if isFavorites and not ns.WheelShowsFavorites() then
        title = "Favorites"
        note = "Not in the wheel: Show Favorites is off on the General page"
    end
    if not isFavorites then
        if state.category > ns.WheelCategoryLimit() then
            note = "Not in the wheel: it has room for " .. ns.WheelCategoryLimit() .. " categories"
        elseif #list > ns.WHEEL_MAX_ITEMS then
            note = "The wheel shows the first " .. ns.WHEEL_MAX_ITEMS
        end
    end
    -- The places around the circle set: the most it shows (the arcs of picking by place show all)
    local circlePlaces = tonumber(isFavorites and ns.data.favoritesWheelSlots or (selectedCategory and selectedCategory.wheelSlots))
    if circlePlaces and circlePlaces >= #list then
        circlePlaces = nil
    end
    if circlePlaces and not note then
        note = "Around the circle the first " .. circlePlaces .. " (Action slots)"
    end
    editor.listTitle:SetText(title)
    editor.listNote:SetText(note or "")
    if #list > ITEM_ROWS then
        editor.scrollInfo:SetText((state.itemOffset + 1) .. "-" .. math.min(#list, state.itemOffset + ITEM_ROWS) .. " of " .. #list)
    else
        editor.scrollInfo:SetText(#list > 1 and "Drag rows to reorder" or "")
    end
    -- 5. The scroll bar: thumb size shows the visible part, its place where it is
    local hiddenRows = #list - ITEM_ROWS
    if hiddenRows <= 0 then
        editor.itemScrollBar:Hide()
    else
        editor.itemScrollBar:Show()
        local trackHeight = ITEM_ROWS * ITEM_ROW_HEIGHT - 2
        local thumbHeight = math.max(20, trackHeight * ITEM_ROWS / #list)
        editor.itemScrollBar.thumb:SetHeight(thumbHeight)
        editor.itemScrollBar.thumb:ClearAllPoints()
        editor.itemScrollBar.thumb:SetPoint("TOP", editor.itemScrollBar, "TOP", 0, -(trackHeight - thumbHeight) * state.itemOffset / hiddenRows)
    end

    for rowIndex, row in ipairs(editor.itemRows) do
        local index = state.itemOffset + rowIndex
        local entry = list[index]
        if entry then
            row.index = index
            local action = isFavorites and entry or entry.action
            local label = isFavorites and ns.LabelFor(entry) or entry.label
            if isFavorites and index <= ns.FAVORITE_BINDINGS then
                label = index .. ". " .. label
            end
            row.label:SetText(label)
            row.label:ClearAllPoints()
            row.label:SetPoint("LEFT", ns.TextOffset(24), 0)
            row.label:SetWidth(186 - ns.TextOffset(24))
            row.action:SetText(action)
            ns.SetIcon(row.icon, isFavorites and ns.IconFor(entry) or entry.icon, isFavorites and ns.IconColorFor(entry) or entry.iconColor)
            row.favorite:SetShown(not isFavorites)
            if not isFavorites then
                local on = ns.IsFavorite(action)
                row.favorite:GetNormalTexture():SetDesaturated(not on)
                row.favorite:GetNormalTexture():SetAlpha(on and 1 or 0.35)
            end
            row.selected:SetShown((not isFavorites and state.item == index) or (isFavorites and state.favSel ~= nil and state.favSel.action == entry))
            -- Where the wheel starts a new column, and what it cannot show
            local column = ns.WHEEL_COLUMN_SIZE
            local caption
            if index == ns.WHEEL_MAX_ITEMS + 1 then
                caption = "|cffff9933not in the wheel|r"
                row.divider:SetColorTexture(1, 0.6, 0.2, 0.8)
            elseif circlePlaces and index == circlePlaces + 1 then
                caption = "|cffff9933not around the circle|r"
                row.divider:SetColorTexture(1, 0.6, 0.2, 0.8)
            elseif index > 1 and index <= ns.WHEEL_MAX_ITEMS and (index - 1) % column == 0 then
                caption = "|cffffd200wheel column " .. ((index - 1) / column + 1) .. "|r"
                row.divider:SetColorTexture(1, 0.82, 0, 0.6)
            end
            ShowRowDivider(row, caption)
            if index > ns.WHEEL_MAX_ITEMS then
                row.label:SetTextColor(0.5, 0.5, 0.5)
            else
                row.label:SetTextColor(1, 1, 1)
            end
            row:Show()
        else
            row.index = nil
            row:Hide()
        end
    end

    if #list == 0 then
        Logic.SetStatus(isFavorites and "Nothing yet. Use the star next to an item in a category to add it." or "This category is empty: click New item and type an action.")
    end

    -- The form: a category's items, or in Favorites the selected favorite (no New item there; a
    -- favorite without an item has only its action)
    local formShown = not isFavorites or state.favSel ~= nil
    local valuesShown = formShown and not (state.favSel and #Logic.FavoriteItems(state.favSel.action) == 0)
    for _, widget in ipairs({ editor.actionInput, editor.actionCaption, editor.revertButton, editor.actionHelp, editor.expandButton }) do
        widget:SetShown(formShown)
    end
    for _, widget in ipairs({ editor.itemIconButton, editor.labelInput, editor.labelCaption, editor.itemIconButton.swatch }) do
        widget:SetShown(valuesShown)
    end
    editor.clearButton:SetShown(not isFavorites)
    if not valuesShown then
        ns.CloseIconPicker(editor.itemIconButton)
        ClosePalette()
    end
    -- (Favorites has no icon of its own: a category's picker goes)
    if isFavorites then
        ns.CloseIconPicker(editor.categoryIconButton)
    end
    Logic.UpdateRevert()

end

-- Whether our code may open or close the game's options window. With the gamepad UI on (WoW
-- Forever's "Enable Gamepad UI"), the options opened or closed by our code run tainted, and
-- the game then blocks its gamepad action bars until a reload (SetPreferredGamepadInteractTarget
-- when the window closes): there only the player opens and closes it.
function ns.CanOpenOptions()
    return not (InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled())
end

ns.OPTIONS_PATH = "Options (Esc) > AddOns > Charades"

-- Opens the Charades page in Options > AddOns
function ns.OpenEditor()
    if not ns.settingsCategory then
        return
    end
    if InCombatLockdown() then
        ns.Print("options cannot be opened in combat.")
        return
    end
    if not ns.CanOpenOptions() then
        ns.Print("with the gamepad UI on, open the options yourself: " .. ns.OPTIONS_PATH .. ".")
        return
    end
    if ns.panel then
        ns.panel:Hide()
    end
    local category = ns.settingsCategory
    local id = category.GetID and category:GetID() or category.ID
    Settings.OpenToCategory(id)
    -- Some clients open the options on their general page the first time; asking again
    -- selects the Charades page
    Settings.OpenToCategory(id)
end
