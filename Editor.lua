local _, ns = ...

local LEFT_X, LEFT_WIDTH = 16, 200
local RIGHT_X, RIGHT_WIDTH = 232, 390
local CATEGORY_ROWS, CATEGORY_ROW_HEIGHT = 12, 22
local ITEM_ROWS, ITEM_ROW_HEIGHT = 12, 24
local LIST_TOP = -64
local CATEGORY_LIST_TOP = -90 -- below the Arrange in wheel button
local FORM_TOP = LIST_TOP - ITEM_ROWS * ITEM_ROW_HEIGHT - 8 -- both columns' forms start here
local FAVORITES = 0 -- pseudo category index shown at the top of the list

local editor
local state = {
    category = FAVORITES,
    item = nil,
    icon = nil, -- icon chosen in the item form

    categoryOffset = 0,
    itemOffset = 0,
}

local function SetStatus(message, isError)
    editor.status:SetText(message or "")
    if isError then
        editor.status:SetTextColor(1, 0.35, 0.35)
    else
        editor.status:SetTextColor(0.5, 1, 0.5)
    end
end

local function SelectedCategory()
    if state.category == FAVORITES then
        return nil
    end
    return ns.data.categories[state.category]
end

-- Right list: favorites (actions) or the selected category's items
local function CurrentList()
    local category = SelectedCategory()
    if category then
        return category.items
    end
    return ns.data.favorites
end

local function CreateTextButton(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetNormalFontObject(ns.fonts.button)
    button:SetHighlightFontObject(ns.fonts.buttonHighlight)
    button:SetDisabledFontObject(ns.fonts.small)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function CreateIconButton(parent, texture, size, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    button:SetNormalTexture(texture)
    button:SetHighlightTexture(texture)
    button:GetHighlightTexture():SetAlpha(0.4)
    button:SetScript("OnClick", onClick)
    return button
end

-- Square button that previews an icon; empty slot shows a faded question mark
local function CreateIconPickerButton(parent)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(24, 24)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    button:SetBackdropColor(0, 0, 0, 0.6)
    button:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.texture = button:CreateTexture(nil, "ARTWORK")
    button.texture:SetPoint("TOPLEFT", 2, -2)
    button.texture:SetPoint("BOTTOMRIGHT", -2, 2)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.2)
    return button
end

local function ShowIconPreview(button, icon, color)
    local path = ns.IconPath(icon)
    if path then
        ns.SetIcon(button.texture, icon, color, true)
        button.texture:SetDesaturated(false)
        button.texture:SetAlpha(1)
    else
        ns.SetIcon(button.texture, nil)
        button.texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        button.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        button.texture:SetDesaturated(true)
        button.texture:SetAlpha(0.3)
        button.texture:Show()
    end
    if button.swatch then
        local r, g, b = ns.IconTint(icon, color)
        if r then
            button.swatch.fill:SetColorTexture(r, g, b, 1)
        elseif color == "none" then
            -- No tile: an empty, dark swatch
            button.swatch.fill:SetColorTexture(0, 0, 0, 0.3)
        else
            button.swatch.fill:SetColorTexture(0.25, 0.25, 0.25, 1)
        end
        button.swatch.picked:SetShown(color ~= nil)
    end
end

-- Colour palette: a small frame of swatches on top of the screen, with "Default" (the icon's own
-- colour). Values are tile colours ("rrggbb"), like the bundled icons' own ones.
-- The first row: the bundled icons' own colours (one icon of each family stands for it), so a
-- colour can be set back exactly; then two rows more, picked so no two look alike on a tile:
-- orange, pink, olive, rose, brown, sky blue; lime, aqua, indigo, magenta, grey, charcoal
local FAMILY_ICONS = { "wave", "alarm", "eat", "dance", "drama", "fight" }
local MORE_COLORS = {
    "9a3a0a", "6e2048", "8a7a14", "a06a8a", "4a3522", "2b6b8a",
    "5a8a14", "178a7a", "3a2a8a", "8a1a7a", "8a8a8a", "1e1e1e",
}

local function Palette()
    local colors = {}
    for _, name in ipairs(FAMILY_ICONS) do
        local own = ns.ICON_COLORS[name]
        table.insert(colors, string.format("%02x%02x%02x", math.floor(own[1] * 255 + 0.5), math.floor(own[2] * 255 + 0.5), math.floor(own[3] * 255 + 0.5)))
    end
    for _, color in ipairs(MORE_COLORS) do
        table.insert(colors, color)
    end
    return colors
end
local palette, paletteCatcher

local function ClosePalette()
    if palette then
        palette:Hide()
        paletteCatcher:Hide()
    end
end

-- onPick("rrggbb") or onPick(nil) for the icon's own colour
local function OpenPalette(anchor, onPick)
    if not palette then
        paletteCatcher = CreateFrame("Button", nil, UIParent)
        paletteCatcher:SetAllPoints(UIParent)
        paletteCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
        paletteCatcher:SetFrameLevel(1)
        paletteCatcher:RegisterForClicks("AnyUp")
        paletteCatcher:SetScript("OnClick", ClosePalette)
        paletteCatcher:Hide()
        palette = CreateFrame("Frame", "CharadesColorPalette", UIParent, "BackdropTemplate")
        palette:SetFrameStrata("FULLSCREEN_DIALOG")
        palette:SetFrameLevel(100)
        palette:SetClampedToScreen(true)
        palette:SetSize(6 * 24 + 12, 3 * 24 + 40)
        palette:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        palette:SetBackdropColor(0.04, 0.04, 0.04, 0.97)
        palette:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        palette:EnableMouse(true)
        palette.swatches = {}
        for index, color in ipairs(Palette()) do
            local swatch = CreateFrame("Button", nil, palette)
            swatch:SetSize(20, 20)
            swatch:SetPoint("TOPLEFT", 6 + ((index - 1) % 6) * 24, -6 - math.floor((index - 1) / 6) * 24)
            local fill = swatch:CreateTexture(nil, "ARTWORK")
            fill:SetAllPoints()
            fill:SetColorTexture(ns.ParseColor(color))
            local glow = swatch:CreateTexture(nil, "HIGHLIGHT")
            glow:SetAllPoints()
            glow:SetColorTexture(1, 1, 1, 0.3)
            swatch.color = color
            swatch:SetScript("OnClick", function(self)
                ClosePalette()
                if palette.onPick then
                    palette.onPick(self.color)
                end
            end)
            palette.swatches[index] = swatch
        end
        local default = CreateTextButton(palette, "Default", 70, function()
            ClosePalette()
            if palette.onPick then
                palette.onPick(nil)
            end
        end)
        default:SetPoint("BOTTOMLEFT", 6, 6)
        ns.AddTooltip(default, "Default", { "The icon's own colour." })
        palette.defaultButton = default
        local none = CreateTextButton(palette, "None", 70, function()
            ClosePalette()
            if palette.onPick then
                palette.onPick("none")
            end
        end)
        none:SetPoint("LEFT", default, "RIGHT", 4, 0)
        ns.AddTooltip(none, "None", { "Only the symbol, without any tile behind it." })
        palette.noneButton = none
    end
    palette.onPick = onPick
    palette:ClearAllPoints()
    palette:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    paletteCatcher:Show()
    palette:Show()
end

-- A narrow colour strip right of an icon button: shows the icon's colour, click to change it
local function AddColorSwatch(button, onPick)
    local swatch = CreateFrame("Button", nil, button:GetParent(), "BackdropTemplate")
    swatch:SetSize(9, 24)
    swatch:SetPoint("LEFT", button, "RIGHT", 1, 0)
    swatch:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    swatch:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    swatch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    swatch.fill = swatch:CreateTexture(nil, "ARTWORK")
    swatch.fill:SetPoint("TOPLEFT", 1, -1)
    swatch.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    -- A small white mark when a colour was picked (not the icon's own)
    swatch.picked = swatch:CreateTexture(nil, "OVERLAY")
    swatch.picked:SetSize(3, 3)
    swatch.picked:SetPoint("BOTTOM", 0, 3)
    swatch.picked:SetColorTexture(1, 1, 1, 0.9)
    swatch.picked:Hide()
    local highlight = swatch:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.2)
    swatch:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            onPick(nil)
        else
            OpenPalette(self, onPick)
        end
    end)
    ns.AddTooltip(swatch, "Icon colour", { "Left-click: choose a colour for the icon's tile", "Right-click: the icon's own colour" })
    button.swatch = swatch
    return swatch
end

-- placeholder: grey example text shown while the field is empty and not being typed in
local function CreateInput(parent, width, maxLetters, onEnter, placeholder)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetSize(width, 20)
    input:SetAutoFocus(false)
    input:SetFontObject(ns.fonts.buttonHighlight)
    input:SetMaxLetters(maxLetters)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if onEnter then
            onEnter()
        end
    end)
    if placeholder then
        local hint = input:CreateFontString(nil, "OVERLAY")
        hint:SetFontObject(ns.fonts.small)
        hint:SetPoint("LEFT", 2, 0)
        hint:SetPoint("RIGHT", -4, 0)
        hint:SetJustifyH("LEFT")
        hint:SetWordWrap(false)
        hint:SetText(placeholder)
        input.placeholder = hint
        local function Update(self)
            hint:SetShown((self:GetText() or "") == "" and not self:HasFocus())
        end
        input:HookScript("OnTextChanged", Update)
        input:HookScript("OnEditFocusGained", function() hint:Hide() end)
        input:HookScript("OnEditFocusLost", Update)
    end
    return input
end

local function CreateLabel(parent, text, font)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(font or ns.fonts.small)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function ClampOffset(offset, total, visible)
    return math.max(0, math.min(offset, math.max(0, total - visible)))
end

local function ConfirmDialog(name, text, onAccept)
    StaticPopupDialogs[name] = {
        text = text,
        button1 = YES,
        button2 = NO,
        OnAccept = function(_, data) onAccept(data) end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
end

-- Category actions ---------------------------------------------------------

-- New: the typed name, or "New category" when the field still shows the selected one's name
local function AddCategory()
    local title = strtrim(editor.categoryInput:GetText() or "")
    local selected = SelectedCategory()
    if title == "" or (selected and title == selected.title) then
        title = "New category"
    end
    table.insert(ns.data.categories, { title = title, items = {} })
    state.category = #ns.data.categories
    state.item = nil
    editor.categoryInput:SetText(title)
    SetStatus("Category \"" .. title .. "\" created. Change its name above and press Enter to rename it.")
    ns.RefreshAll()
end

local function RenameCategory()
    local category = SelectedCategory()
    local title = strtrim(editor.categoryInput:GetText() or "")
    if not category then
        SetStatus("Favorites cannot be renamed, select a category.", true)
        return
    end
    if title == "" then
        SetStatus("Type the new name in the Category name field.", true)
        return
    end
    category.title = title
    SetStatus("Category renamed.")
    ns.RefreshAll()
end

local function MoveCategory(delta)
    if state.category ~= FAVORITES then
        state.category = ns.MoveItem(ns.data.categories, state.category, delta)
        ns.RefreshAll()
    end
end

ConfirmDialog("CHARADES_DELETE_CATEGORY", "Delete category \"%s\" with all its items?", function(index)
    table.remove(ns.data.categories, index)
    state.category = FAVORITES
    state.item = nil
    ns.RefreshAll()
end)

ConfirmDialog("CHARADES_RESET_CATEGORY", "Restore category \"%s\" to its default? Your changes in it will be lost; other categories and favorites stay.", function(index)
    if ns.ResetCategory(index) then
        state.item = nil
        ns.RefreshAll()
        ns.Print("category restored to default.")
    end
end)

ConfirmDialog("CHARADES_RESTORE_BUILTIN", "Restore the built-in categories to their original items and bring back the deleted ones? Your own categories and favorites stay as they are.", function()
    ns.RestoreBuiltInCategories()
    state.item = nil
    ns.RefreshAll()
end)

ConfirmDialog("CHARADES_RESET", "Restore the active profile to defaults? Custom categories will be deleted and favorites reset.", function()
    state.category = FAVORITES
    state.item = nil
    ns.ResetToDefaults()
    ns.Print("defaults restored.")
end)

local function DeleteCategory()
    local category = SelectedCategory()
    if not category then
        SetStatus("Favorites cannot be deleted.", true)
        return
    end
    StaticPopup_Show("CHARADES_DELETE_CATEGORY", category.title, nil, state.category)
end

local function ResetSelectedCategory()
    local category = SelectedCategory()
    if not category or not ns.FindDefaultCategory(category.defaultId) then
        SetStatus("Only built-in categories have a default.", true)
        return
    end
    StaticPopup_Show("CHARADES_RESET_CATEGORY", category.title, nil, state.category)
end

-- Item actions -------------------------------------------------------------

local function ReadItemForm()
    local action = strtrim(editor.actionInput:GetText() or "")
    if action == "" then
        SetStatus("Enter a command, emote or text.", true)
        return nil
    end
    local label = strtrim(editor.labelInput:GetText() or "")
    if label == "" then
        label = ns.DefaultLabel(action)
    end
    return action, label
end

local function ContainsAction(items, action, exceptIndex)
    for index, item in ipairs(items) do
        if item.action == action and index ~= exceptIndex then
            return true
        end
    end
    return false
end

local function ClearItemForm()
    state.item = nil
    state.icon = nil
    state.iconColor = nil
    state.itemEntry = nil
    editor.labelInput:SetText("")
    editor.actionInput:SetText("")
    ShowIconPreview(editor.itemIconButton, nil)
end

local function AddItem()
    local category = SelectedCategory()
    if not category then
        SetStatus("Add favorites with the star next to an item in a category.", true)
        return
    end
    local action, label = ReadItemForm()
    if not action then
        return
    end
    if ContainsAction(category.items, action) then
        SetStatus("This action is already in the category.", true)
        return
    end
    table.insert(category.items, { label = label, action = action, icon = state.icon or false, iconColor = state.iconColor })
    ClearItemForm()
    SetStatus("Added: " .. label)
    ns.RefreshAll()
end

local SaveItem

-- The form's one button: Save when an item is selected, Add otherwise
local function AddOrSaveItem()
    if state.item then
        SaveItem()
    else
        AddItem()
    end
end

function SaveItem()
    local category = SelectedCategory()
    if not category or not state.item then
        SetStatus("Click an item in the list first.", true)
        return
    end
    local action, label = ReadItemForm()
    if not action then
        return
    end
    if ContainsAction(category.items, action, state.item) then
        SetStatus("This action is already in the category.", true)
        return
    end
    local item = category.items[state.item]
    -- Keep the favorite when the action changes
    if item.action ~= action then
        for index, favorite in ipairs(ns.data.favorites) do
            if favorite == item.action then
                ns.data.favorites[index] = action
            end
        end
    end
    item.action = action
    item.label = label
    item.icon = state.icon or false
    item.iconColor = state.iconColor
    ClearItemForm()
    SetStatus("Changes saved.")
    ns.RefreshAll()
end

local function OnRowSelect(row)
    local category = SelectedCategory()
    if not category or not row.index then
        return
    end
    state.item = row.index
    local item = category.items[row.index]
    state.itemEntry = item
    editor.labelInput:SetText(item.label)
    editor.actionInput:SetText(item.action)
    state.icon = item.icon or nil
    state.iconColor = item.iconColor
    ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
    SetStatus("Edit the name or action and click Save.")
    ns.RefreshEditor()
end

local function OnRowMove(row, delta)
    local newIndex = ns.MoveItem(CurrentList(), row.index, delta)
    if state.item == row.index then
        state.item = newIndex
    end
    ns.RefreshAll()
end

local function OnRowDelete(row)
    local category = SelectedCategory()
    if category then
        table.remove(category.items, row.index)
    else
        table.remove(ns.data.favorites, row.index)
    end
    ClearItemForm()
    ns.RefreshAll()
end

local function OnRowFavorite(row)
    local category = SelectedCategory()
    if category then
        ns.ToggleFavorite(category.items[row.index].action)
        ns.RefreshAll()
    end
end

-- Emote picker (optional helper, the action field still accepts anything) ---

local PICKER_ROWS = 14
local picker
local pickerOffset = 0
local pickerMatches = {}

local function RefreshPicker()
    local query = ns.Fold(strtrim(picker.search:GetText() or ""))
    pickerMatches = {}
    for _, emote in ipairs(ns.GetEmoteList()) do
        if query == "" or string.find(emote.command, query, 1, true) or string.find(string.lower(emote.token), query, 1, true) then
            table.insert(pickerMatches, emote)
        end
    end
    pickerOffset = ClampOffset(pickerOffset, #pickerMatches, PICKER_ROWS)
    for index, row in ipairs(picker.rows) do
        local emote = pickerMatches[pickerOffset + index]
        if emote then
            row.emote = emote
            row.label:SetText(emote.command)
            row:Show()
        else
            row:Hide()
        end
    end
    picker.count:SetText(#pickerMatches .. " emotes (mouse wheel)")
end

local function PickEmote(emote)
    editor.actionInput:SetText(emote.command)
    if strtrim(editor.labelInput:GetText() or "") == "" then
        editor.labelInput:SetText(string.sub(emote.command, 2))
    end
    picker:Hide()
    SetStatus("Emote selected, adjust the name and click Add or Save.")
end

local function CreatePicker()
    picker = CreateFrame("Frame", "CharadesEmotePicker", UIParent, "BackdropTemplate")
    picker:SetSize(240, 120 + PICKER_ROWS * 20)
    picker:SetFrameStrata("FULLSCREEN_DIALOG")
    ns.ApplyDialogBackdrop(picker)
    ns.MakeMovable(picker)
    picker:Hide()
    table.insert(UISpecialFrames, "CharadesEmotePicker")

    CreateLabel(picker, "Choose emote", ns.fonts.title):SetPoint("TOP", 0, -16)
    local close = CreateFrame("Button", nil, picker, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    picker.search = CreateInput(picker, 196, 30)
    picker.search:SetPoint("TOPLEFT", 24, -44)
    picker.search:SetScript("OnTextChanged", function()
        pickerOffset = 0
        RefreshPicker()
    end)
    picker.search:SetScript("OnEnterPressed", function()
        if pickerMatches[1] then
            PickEmote(pickerMatches[1])
        end
    end)

    picker.rows = {}
    for index = 1, PICKER_ROWS do
        local row = CreateFrame("Button", nil, picker)
        row:SetSize(200, 18)
        row:SetPoint("TOPLEFT", 20, -72 - (index - 1) * 20)
        local highlight = row:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.1)
        row.label = CreateLabel(row, "", ns.fonts.buttonHighlight)
        row.label:SetPoint("LEFT", 4, 0)
        row:SetScript("OnClick", function(self) PickEmote(self.emote) end)
        picker.rows[index] = row
    end

    picker.count = CreateLabel(picker, "")
    picker.count:SetPoint("BOTTOMLEFT", 22, 18)

    picker:EnableMouseWheel(true)
    picker:SetScript("OnMouseWheel", function(_, delta)
        pickerOffset = pickerOffset - delta * 3
        RefreshPicker()
    end)
end

local function TogglePicker()
    if not picker then
        CreatePicker()
    end
    if picker:IsShown() then
        picker:Hide()
        return
    end
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", editor.pickerButton, "TOPRIGHT", 8, 0)
    picker.search:SetText("")
    pickerOffset = 0
    picker:Show()
    RefreshPicker()
    picker.search:SetFocus()
end

-- Drag and drop -----------------------------------------------------------
-- Drag rows to reorder items, favorites or categories. Drop an item onto a category
-- on the left to move it there, or onto Favorites to add it to favorites.

local drag
local AUTO_SCROLL_INTERVAL = 0.12

local function CursorInEditorSpace()
    local scale = editor:GetEffectiveScale()
    local x, y = GetCursorPosition()
    return x / scale, y / scale
end

local function IsOverRow(row, x, y)
    return row:IsShown() and x >= row:GetLeft() and x <= row:GetRight() and y >= row:GetBottom() - 1 and y <= row:GetTop() + 1
end

local function ClearDropHighlights()
    editor.dropLine:Hide()
    for _, row in ipairs(editor.categoryRows) do
        row.dropTarget:Hide()
    end
end

-- Returns the insertion index (1..#list + 1) for the cursor within a column of rows.
-- rowIndexOf(row) gives the list index shown by that row, or nil for rows that cannot be targets.
local function FindInsertion(rows, x, y, rowIndexOf, listLength)
    local first, last
    for _, row in ipairs(rows) do
        local index = row:IsShown() and rowIndexOf(row)
        if index then
            first = first or row
            last = row
            if x >= row:GetLeft() - 10 and x <= row:GetRight() + 10 then
                local top, bottom = row:GetTop(), row:GetBottom()
                if y <= top + 1 and y >= bottom - 1 then
                    if y > (top + bottom) / 2 then
                        return index, row, "TOP", 0
                    end
                    return index + 1, row, "BOTTOM", 0
                end
            end
        end
    end
    if not first or x < first:GetLeft() - 10 or x > first:GetRight() + 10 then
        return nil
    end
    if y > first:GetTop() then
        return rowIndexOf(first), first, "TOP", -1
    end
    if y < last:GetBottom() then
        return math.min(rowIndexOf(last) + 1, listLength + 1), last, "BOTTOM", 1
    end
    return nil
end

local function ShowDropLine(row, edge)
    editor.dropLine:ClearAllPoints()
    editor.dropLine:SetPoint("LEFT", row, edge .. "LEFT", 0, 0)
    editor.dropLine:SetPoint("RIGHT", row, edge .. "RIGHT", 0, 0)
    editor.dropLine:Show()
end

local function AutoScroll(direction, isCategory)
    if direction == 0 or GetTime() - (drag.lastScroll or 0) < AUTO_SCROLL_INTERVAL then
        return
    end
    drag.lastScroll = GetTime()
    if isCategory then
        state.categoryOffset = state.categoryOffset + direction
    else
        state.itemOffset = state.itemOffset + direction
    end
    ns.RefreshEditor()
end

local function OnDragUpdate()
    local x, y = CursorInEditorSpace()
    local uiScale = UIParent:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    editor.dragGhost:ClearAllPoints()
    editor.dragGhost:SetPoint("LEFT", UIParent, "BOTTOMLEFT", cursorX / uiScale + 14, cursorY / uiScale)

    ClearDropHighlights()
    drag.target = nil

    if drag.kind == "item" then
        -- Dropping onto a category row on the left
        for _, row in ipairs(editor.categoryRows) do
            if IsOverRow(row, x, y) then
                local index = row.categoryIndex
                local valid = drag.fromCategory ~= FAVORITES and index ~= drag.fromCategory
                if valid then
                    row.dropTarget:Show()
                    drag.target = { type = "category", index = index }
                end
                return
            end
        end
        local list = drag.list
        local insertAt, row, edge, scroll = FindInsertion(editor.itemRows, x, y, function(r) return r.index end, #list)
        if insertAt then
            ShowDropLine(row, edge)
            drag.target = { type = "insert", index = insertAt }
            AutoScroll(scroll, false)
        end
    else
        local categories = ns.data.categories
        local insertAt, row, edge, scroll = FindInsertion(editor.categoryRows, x, y, function(r)
            -- The Favorites row stays on top; dropping on it means "first position"
            if r.categoryIndex == FAVORITES then
                return 1
            end
            return r.categoryIndex
        end, #categories)
        if insertAt then
            if row.categoryIndex == FAVORITES then
                edge = "BOTTOM"
            end
            ShowDropLine(row, edge)
            drag.target = { type = "insert", index = math.max(1, insertAt) }
            AutoScroll(scroll, true)
        end
    end
end

local function MoveWithin(list, from, to)
    if to > from then
        to = to - 1
    end
    if to == from then
        return
    end
    local entry = table.remove(list, from)
    table.insert(list, to, entry)
end

local function IndexOf(list, value)
    for index, entry in ipairs(list) do
        if entry == value then
            return index
        end
    end
    return nil
end

local function FinishDrag()
    if not drag then
        return
    end
    local finished = drag
    drag = nil
    editor:SetScript("OnUpdate", nil)
    editor.dragGhost:Hide()
    ClearDropHighlights()

    local target = finished.target
    if not target then
        ns.RefreshEditor()
        return
    end

    if finished.kind == "category" then
        local selected = SelectedCategory()
        MoveWithin(ns.data.categories, finished.from, target.index)
        state.category = selected and IndexOf(ns.data.categories, selected) or state.category
    elseif target.type == "insert" then
        local selected = state.item and finished.list[state.item]
        MoveWithin(finished.list, finished.from, target.index)
        state.item = selected and IndexOf(finished.list, selected) or nil
    elseif target.index == FAVORITES then
        local action = finished.entry.action
        if ns.IsFavorite(action) then
            SetStatus("\"" .. finished.entry.label .. "\" is already a favorite.", true)
        else
            table.insert(ns.data.favorites, action)
            SetStatus("\"" .. finished.entry.label .. "\" added to favorites.")
        end
    else
        local destination = ns.data.categories[target.index]
        for _, item in ipairs(destination.items) do
            if item.action == finished.entry.action then
                SetStatus("\"" .. destination.title .. "\" already contains this action.", true)
                ns.RefreshEditor()
                return
            end
        end
        table.remove(finished.list, finished.from)
        table.insert(destination.items, finished.entry)
        ClearItemForm()
        SetStatus("Moved \"" .. finished.entry.label .. "\" to \"" .. destination.title .. "\".")
    end
    ns.RefreshAll()
end

local function StartDrag(row, kind)
    if drag then
        return
    end
    if kind == "category" then
        if not row.categoryIndex or row.categoryIndex == FAVORITES then
            return
        end
        drag = { kind = "category", from = row.categoryIndex }
        editor.dragGhost.label:SetText(ns.data.categories[row.categoryIndex].title)
    else
        if not row.index then
            return
        end
        local list = CurrentList()
        local entry = list[row.index]
        local isFavorites = state.category == FAVORITES
        drag = {
            kind = "item",
            list = list,
            from = row.index,
            fromCategory = state.category,
            entry = not isFavorites and entry or nil,
        }
        editor.dragGhost.label:SetText(isFavorites and ns.LabelFor(entry) or entry.label)
    end
    editor.dragGhost:Show()
    editor:SetScript("OnUpdate", OnDragUpdate)
end

local function EnableRowDrag(row, kind)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function(self) StartDrag(self, kind) end)
    row:SetScript("OnDragStop", FinishDrag)
end

local function CreateDragVisuals()
    local line = editor:CreateTexture(nil, "OVERLAY")
    line:SetHeight(2)
    line:SetColorTexture(1, 0.82, 0, 1)
    line:Hide()
    editor.dropLine = line

    local ghost = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    ghost:SetSize(170, 22)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    ghost:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    ghost:SetBackdropBorderColor(1, 0.82, 0, 1)
    ghost.label = ghost:CreateFontString(nil, "OVERLAY")
    ghost.label:SetFontObject(ns.fonts.buttonHighlight)
    ghost.label:SetPoint("LEFT", 8, 0)
    ghost.label:SetPoint("RIGHT", -8, 0)
    ghost.label:SetWordWrap(false)
    ghost:Hide()
    editor.dragGhost = ghost
end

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
                state.category = self:GetParent().categoryIndex
                state.itemOffset = 0
                ClearItemForm()
                fn()
            end
        end
        row.up = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up", 22, ForRow(function() MoveCategory(-1) end))
        row.up:SetPoint("RIGHT", -52, 0)
        ns.AddTooltip(row.up, "Move up")
        row.down = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", 22, ForRow(function() MoveCategory(1) end))
        row.down:SetPoint("RIGHT", -28, 0)
        ns.AddTooltip(row.down, "Move down")
        row.delete = CreateIconButton(row, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", 18, ForRow(DeleteCategory))
        row.delete:SetPoint("RIGHT", -4, 0)
        ns.AddTooltip(row.delete, "Delete category")

        row:SetScript("OnClick", function(self)
            state.category = self.categoryIndex
            state.itemOffset = 0
            ClearItemForm()
            SetStatus("")
            -- Its name is ready to be changed
            local category = ns.data.categories[self.categoryIndex]
            editor.categoryInput:SetText(category and category.title or "")
            ns.RefreshEditor()
        end)
        local dropTarget = row:CreateTexture(nil, "BORDER")
        dropTarget:SetAllPoints()
        dropTarget:SetColorTexture(1, 0.82, 0, 0.3)
        dropTarget:Hide()
        row.dropTarget = dropTarget

        EnableRowDrag(row, "category")
        editor.categoryRows[rowIndex] = row
    end
end

local function CreateItemRows()
    editor.itemRows = {}
    for rowIndex = 1, ITEM_ROWS do
        local row = CreateSelectableRow(RIGHT_WIDTH, ITEM_ROW_HEIGHT - 2)
        row:SetPoint("TOPLEFT", RIGHT_X, LIST_TOP - (rowIndex - 1) * ITEM_ROW_HEIGHT)

        local favorite = CreateIconButton(row, ns.STAR_TEXTURE, 16, function(self) OnRowFavorite(self:GetParent()) end)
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

        local up = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up", 22, function(self) OnRowMove(self:GetParent(), -1) end)
        up:SetPoint("RIGHT", -52, 0)
        local down = CreateIconButton(row, "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up", 22, function(self) OnRowMove(self:GetParent(), 1) end)
        down:SetPoint("RIGHT", -28, 0)
        local delete = CreateIconButton(row, "Interface\\Buttons\\UI-GroupLoot-Pass-Up", 18, function(self) OnRowDelete(self:GetParent()) end)
        delete:SetPoint("RIGHT", -4, 0)
        ns.AddTooltip(delete, function()
            return state.category == FAVORITES and "Remove from favorites" or "Delete item"
        end)

        row:SetScript("OnClick", OnRowSelect)
        EnableRowDrag(row, "item")
        editor.itemRows[rowIndex] = row
    end
end

local ACTION_HELP = {
    "|cffffd200/dance|r  emote with animation",
    "|cffffd200/command|r  any command, including other addons",
    "|cffffd200/e waves|r  custom text emote (/s and /y too)",
    "|cffffd200Hello!|r  text without a slash is said aloud",
    "|cffffd200/bow; /wait 1; Hello|r  sequence, steps separated by ;",
    "Steps are 2 s apart by default, /wait N changes the pause.",
    "|cffffd200/dance; Hi || Hello|r  a step's variants, one picked at random",
    "|cffffd200(/bow; Hi) || (/wave; Hello)|r  whole sequences as variants",
    "|cffffd200/queue (/bow; Hi) || (/wave)|r  the picked one waits for you",
    "Use \\|| or \\( for a || or ( inside the text.",
    "|cffffd200/e waves at %t|r  %t is your target's name",
    "|cffffd200[exists] /e waves at %t || /wave|r  macro conditions pick a variant; the one without is the fallback",
    "|cffffd200[combat] (/oom; /p OOM!) || /sit|r  conditions for a whole sequence",
    "|cffffd200[mod:alt] /e hugs %t || /wave|r  Alt held when you use it",
    "|cffffd200[drawn] /e salutes with a blade || /salute|r  a weapon in your hand; [item:6256] that item equipped",
    "Checked when the step's turn comes. Units by game name (@focus, @party2), not by a character's name.",
    "Use \\[ for a [ at the start of text.",
    "|cffffd200/queue /e Nice to meet you|r  waits until you continue",
    "Chat text after a pause waits too: Continue in the sequence panel.",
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

    editor:SetScript("OnShow", function()
        SetStatus("")
        ns.RefreshEditor()
    end)
    editor:SetScript("OnHide", function()
        ClosePalette()
        if drag then
            drag.target = nil
            FinishDrag()
        end
        if picker then
            picker:Hide()
        end
        ns.CloseIconPicker()
    end)
    -- What's new at the bottom of the options, next to Close, on every Charades page (hooked
    -- after the page's own scripts, which SetScript would otherwise replace)
    ns.AddWhatsNewToOptions(editor)

    CreateDragVisuals()

    -- Left column: categories
    -- At the top, where it is easy to find
    editor.arrangeButton = CreateTextButton(editor, "Arrange in wheel", LEFT_WIDTH, function() ns.ArrangeWheel() end)
    editor.arrangeButton:SetPoint("TOPLEFT", LEFT_X, -40)
    ns.AddTooltip(editor.arrangeButton, "Arrange in wheel", {
        "Opens the wheel to drag the categories along the ring, for example all to the left.",
        "Favorites (and Recent) stay at the top. Reset layout spreads them evenly again.",
    })

    CreateLabel(editor, "Categories", ns.fonts.gold):SetPoint("TOPLEFT", LEFT_X, -70)
    -- Built-in categories back to their original items; the player's own ones stay
    local restoreBuiltIn = CreateTextButton(editor, "Restore", 70, function()
        StaticPopup_Show("CHARADES_RESTORE_BUILTIN")
    end)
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
        local category = SelectedCategory()
        if not category then
            SetStatus("Favorites use the star; select a category to set its icon.", true)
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
        local category = SelectedCategory()
        if not category then
            SetStatus("Select a category to set its colour.", true)
            return
        end
        category.iconColor = color
        ns.RefreshAll()
    end)

    -- Enter renames the selected category, or creates one when Favorites is selected
    editor.categoryInput = CreateInput(editor, LEFT_WIDTH - 36, 40, function()
        if SelectedCategory() then
            RenameCategory()
        else
            AddCategory()
        end
    end, "Name of the category")
    editor.categoryInput:SetPoint("TOPLEFT", LEFT_X + 36, formTop - 16)

    local newButton = CreateTextButton(editor, "New", 98, AddCategory)
    ns.AddTooltip(newButton, "New category", { "Creates a category with the name typed above, or \"New category\" if the field shows the selected one." })
    newButton:SetPoint("TOPLEFT", LEFT_X, formTop - 42)
    local renameButton = CreateTextButton(editor, "Rename", 98, RenameCategory)
    renameButton:SetPoint("LEFT", newButton, "RIGHT", 4, 0)

    editor.categoryButtons = { renameButton }


    -- Right column: items of the selected category (or favorites)
    editor.listTitle = CreateLabel(editor, "", ns.fonts.gold)
    editor.listTitle:SetPoint("TOPLEFT", RIGHT_X, -44)
    -- Restore sits with the items it brings back; only built-in categories have it
    editor.resetCategoryButton = CreateTextButton(editor, "Restore", 70, ResetSelectedCategory)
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
            local hidden = #CurrentList() - ITEM_ROWS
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
            state.icon = nil
            ShowIconPreview(self, nil)
            return
        end
        ns.OpenIconPicker(self, function(icon)
            state.icon = icon or nil
            ShowIconPreview(self, state.icon, state.iconColor)
            SetStatus(state.item and "Icon selected, click Save." or "Icon selected, click Add.")
        end)
    end)
    ns.AddTooltip(editor.itemIconButton, "Icon (optional)", { "Left-click: choose icon", "Right-click: no icon", "Saved with Add or Save." })
    AddColorSwatch(editor.itemIconButton, function(color)
        state.iconColor = color
        ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
        SetStatus(state.item and "Colour selected, click Save." or "Colour selected, click Add.")
    end)
    ShowIconPreview(editor.itemIconButton, nil)

    editor.labelInput = CreateInput(editor, 150, 40, AddOrSaveItem, "Shown on the button")
    editor.labelInput:SetPoint("TOPLEFT", RIGHT_X + 36, formTop - 16)
    editor.pickerButton = CreateTextButton(editor, "Choose emote", 120, TogglePicker)
    editor.pickerButton:SetPoint("TOPLEFT", RIGHT_X + 196, formTop - 15)
    ns.AddTooltip(editor.pickerButton, "Choose emote", { "List of all emotes the client knows. Optional: the Action field accepts anything." })

    editor.actionCaption = CreateLabel(editor, "Action: emote, command, text or sequence")
    editor.actionCaption:SetPoint("TOPLEFT", RIGHT_X, formTop - 42)
    -- A small "?" with everything an action can be
    local help = ns.CreateHelpIcon(editor, "What an action can be", ACTION_HELP)
    help:SetPoint("LEFT", editor.actionCaption, "RIGHT", 6, 0)
    editor.actionHelp = help
    editor.actionInput = CreateInput(editor, RIGHT_WIDTH - 38, ns.MAX_ACTION, AddOrSaveItem, "e.g. /dance, Hello there!, /bow; /wait 1; Well met")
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
    expand:SetScript("OnClick", function()
        ns.ShowActionEditor(editor.actionInput:GetText(), function(action)
            editor.actionInput:SetText(action)
            if ns.CharacterCount(action) > ns.MAX_ACTION then
                SetStatus("The action is longer than " .. ns.MAX_ACTION .. " characters; the end was cut off.", true)
            end
        end)
    end)
    ns.AddTooltip(expand, "Open in a larger field", { "One step per line, for long sequences." })
    editor.expandButton = expand
    ns.AddTooltip(editor.actionInput, "What an action can be", ACTION_HELP)

    editor.addButton = CreateTextButton(editor, "Add", 100, AddOrSaveItem)
    editor.addButton:SetPoint("TOPLEFT", RIGHT_X, formTop - 84)
    editor.clearButton = CreateTextButton(editor, "New item", 110, function()
        ClearItemForm()
        SetStatus("")
        ns.RefreshEditor()
    end)
    editor.clearButton:SetPoint("LEFT", editor.addButton, "RIGHT", 4, 0)
    ns.AddTooltip(editor.clearButton, "New item", { "Empties the form, to add a new item instead of changing the selected one." })

    -- Runs what is typed in the Action field, without saving it
    local function TryAction(button, mouseButton, secureVariant)
        local action = strtrim(editor.actionInput:GetText() or "")
        if action == "" then
            SetStatus("Enter a command, emote or text to try.", true)
            return
        end
        ns.RunAction(action, secureVariant, true)
    end
    editor.tryButton = CreateTextButton(editor, "Try", 60, function(self, mouseButton)
        TryAction(self, mouseButton)
    end)
    editor.tryButton:SetPoint("LEFT", editor.clearButton, "RIGHT", 4, 0)
    ns.AddTooltip(editor.tryButton, "Try", { "Runs the action as typed, without saving it." })
    local function CoverTryButton(self)
        self.action = strtrim(editor.actionInput:GetText() or "")
        ns.CoverWithSecureButton(self, function(owner, mouseButton, secureVariant)
            if mouseButton == "LeftButton" then
                TryAction(owner, mouseButton, secureVariant)
            end
        end)
    end
    editor.tryButton:HookScript("OnEnter", CoverTryButton)
    -- Typing while the mouse rests on the button
    editor.actionInput:HookScript("OnTextChanged", function()
        if editor.tryButton:IsMouseOver() then
            CoverTryButton(editor.tryButton)
        end
    end)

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

    -- The profile may have been switched on the General page: start from Favorites again
    if editor.shownData ~= ns.data then
        editor.shownData = ns.data
        state.category = FAVORITES
        state.categoryOffset = 0
        state.itemOffset = 0
        state.item = nil
        state.icon = nil
        editor.labelInput:SetText("")
        editor.actionInput:SetText("")
    end

    if state.category ~= FAVORITES and not categories[state.category] then
        state.category = FAVORITES
    end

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
    -- The selected item may have moved (the wheel's arranging reorders items): follow it, or
    -- drop the selection when it is gone
    local selectedList = SelectedCategory() and SelectedCategory().items
    if state.item and state.itemEntry and selectedList and selectedList[state.item] ~= state.itemEntry then
        local moved
        for index, item in ipairs(selectedList) do
            if item == state.itemEntry then
                moved = index
            end
        end
        if moved then
            state.item = moved
        else
            ClearItemForm()
        end
    end
    ShowIconPreview(editor.categoryIconButton, SelectedCategory() and SelectedCategory().icon, SelectedCategory() and SelectedCategory().iconColor)
    editor.categoryIconButton.swatch:SetShown(not isFavorites)
    editor.categoryIconButton:SetEnabled(not isFavorites)
    for _, button in ipairs(editor.categoryButtons) do
        button:SetEnabled(not isFavorites)
    end
    local selectedCategory = SelectedCategory()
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
    local list = CurrentList()
    state.itemOffset = ClampOffset(state.itemOffset, #list, ITEM_ROWS)
    -- 1. The wheel's limits: too many items, or a category the wheel has no room for
    local title = isFavorites and "Favorites (order in menu, wheel and key bindings)" or selectedCategory.title
    if isFavorites and not ns.WheelShowsFavorites() then
        title = "Favorites  |cffff9933(not in the wheel: Show Favorites is off on the General page)|r"
    end
    if not isFavorites then
        if state.category > ns.WheelCategoryLimit() then
            title = title .. "  |cffff9933(not in the wheel: it has room for " .. ns.WheelCategoryLimit() .. " categories)|r"
        elseif #list > ns.WHEEL_MAX_ITEMS then
            title = title .. "  |cffff9933(the wheel shows the first " .. ns.WHEEL_MAX_ITEMS .. ")|r"
        end
    end
    editor.listTitle:SetText(title)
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
            row.selected:SetShown(not isFavorites and state.item == index)
            -- Where the wheel starts a new column, and what it cannot show
            local column = ns.WHEEL_COLUMN_SIZE
            local caption
            if index == ns.WHEEL_MAX_ITEMS + 1 then
                caption = "|cffff9933not in the wheel|r"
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
        SetStatus(isFavorites and "Nothing yet. Use the star next to an item in a category to add it." or "This category is empty, add an item with the form below.")
    end

    -- The add/edit form only applies to categories
    for _, widget in ipairs({ editor.itemIconButton, editor.labelInput, editor.actionInput, editor.labelCaption, editor.actionCaption, editor.pickerButton, editor.addButton, editor.clearButton, editor.tryButton, editor.actionHelp, editor.expandButton, editor.itemIconButton.swatch }) do
        widget:SetShown(not isFavorites)
    end
    if isFavorites then
        if picker then
            picker:Hide()
        end
        ns.CloseIconPicker()
    end
    editor.addButton:SetText(state.item and "Save" or "Add")

end

-- Opens the Charades page in Options > AddOns
function ns.OpenEditor()
    if not ns.settingsCategory then
        return
    end
    if InCombatLockdown() then
        ns.Print("options cannot be opened in combat.")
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
