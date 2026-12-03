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

-- The dialogs open now, by name: the category each asks about (true: all built-in ones). What is
-- typed in it waits for the answer (see Waiting, below).
local asked = {}

local function ConfirmDialog(name, text, onAccept)
    StaticPopupDialogs[name] = {
        text = text,
        button1 = YES,
        button2 = NO,
        -- (answered: what waited for it is free before the answer is acted on)
        OnAccept = function(_, data) asked[name] = nil; onAccept(data) end,
        OnHide = function() asked[name] = nil end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
end

-- Category actions ---------------------------------------------------------

local function IndexOf(list, value)
    for index, entry in ipairs(list) do
        if entry == value then
            return index
        end
    end
    return nil
end

-- With saving as you go, below: a change waiting for the selected item is saved now (false: it
-- was refused, the error stays), or the selection is dropped along with any waiting change
local FlushPending, DropSelection, DropSelectionIfGone, FavoriteStale, SameItemSet, FavoriteItems, FormDiffers
local saveAt -- when the change typed into the selected item is saved (see saving as you go)

-- A dialog about this category (true: all built-in ones), remembered while it is open
local function AskAbout(category, name, text, data)
    if StaticPopup_Show(name, text, nil, data) then
        asked[name] = category or true
    end
end

-- The selected category's name saves itself, like an item: shortly after typing stops, on
-- Enter, or when the field is left. An empty name keeps the old one.
local NAME_DELAY = 0.8
local nameSaveAt -- when the name typed for nameCategory is saved
local nameCategory -- the category whose name the field shows

local function SaveCategoryName(category, typed)
    nameSaveAt = nil
    category = category or nameCategory
    if not category or not IndexOf(ns.data.categories, category) then
        return
    end
    local title = strtrim(typed or editor.categoryInput:GetText() or "")
    if title == "" then
        SetStatus("A category needs a name: the old one is kept.", true)
        return
    end
    if title ~= category.title then
        category.title = title
        SetStatus("Saved.")
        ns.RefreshAll()
    end
end

-- The field shows this category's name from now on (a name still waiting is saved first)
local function ShowCategoryName(category)
    local waiting, typed = nameSaveAt and nameCategory, editor.categoryInput:GetText()
    nameSaveAt = nil
    -- (saved after the switch: the refresh it makes finds the field on the right one)
    nameCategory = category
    editor.categoryInput:SetText(category and category.title or "")
    if waiting then
        SaveCategoryName(waiting, typed)
        if waiting == category then
            editor.categoryInput:SetText(category.title)
        end
    end
end

-- New: a category named "New category" (or what is typed while Favorites is selected), selected,
-- its name ready to be typed over
local function AddCategory()
    if not FlushPending() then
        return
    end
    if nameSaveAt then
        SaveCategoryName()
    end
    local title = "New category"
    local typed = strtrim(editor.categoryInput:GetText() or "")
    if not SelectedCategory() and typed ~= "" then
        title = typed
    end
    local category = { title = title, items = {} }
    table.insert(ns.data.categories, category)
    state.category = #ns.data.categories
    DropSelection()
    ShowCategoryName(category)
    editor.categoryInput:SetFocus()
    editor.categoryInput:HighlightText()
    SetStatus("Category created: type its name, it is saved as you go.")
    ns.RefreshAll()
end

local function MoveCategory(delta)
    if state.category ~= FAVORITES then
        state.category = ns.MoveItem(ns.data.categories, state.category, delta)
        ns.RefreshAll()
    end
end

-- The dialogs get the category itself: the list may change while one is open
ConfirmDialog("CHARADES_DELETE_CATEGORY", "Delete category \"%s\" with all its items?", function(category)
    local index = IndexOf(ns.data.categories, category)
    if not index then
        return
    end
    -- Its selected item goes with it, unsaved (saving would move its favorite to a gone action),
    -- and so does a new item typed in it, and a selected favorite with items in it
    local favoriteIn = false
    if state.favSel then
        for _, found in ipairs(FavoriteItems(state.favSel.action)) do
            favoriteIn = favoriteIn or found.category == category
        end
    end
    if favoriteIn then
        local typed = saveAt ~= nil or FormDiffers()
        DropSelection()
        if typed then
            SetStatus("The favorite had items in the deleted category: what was typed was not saved.", true)
        end
    elseif state.itemCategory == category or (not state.itemEntry and not state.favSel and SelectedCategory() == category) then
        DropSelection()
    elseif not state.favSel then
        FlushPending()
    end
    table.remove(ns.data.categories, index)
    -- (a favorite's change after the category is gone: an action only it had is free now)
    if state.favSel then
        FlushPending()
    end
    -- (a favorite selected in Favorites stays, with what it holds; Favorites shows otherwise)
    if not state.favSel then
        state.category = FAVORITES
        DropSelection()
    end
    ns.RefreshAll()
end)

ConfirmDialog("CHARADES_RESET_CATEGORY", "Restore category \"%s\" to its default? Your changes in it will be lost; other categories and favorites stay.", function(category)
    local index = IndexOf(ns.data.categories, category)
    -- A new item typed in it would not be default: it goes with the rest of the changes
    local formIn = not state.itemEntry and SelectedCategory() == category
    if index and ns.ResetCategory(index) then
        if formIn then
            DropSelection()
        end
        -- Decided after it: a selection in the replaced category goes unsaved (saving would move
        -- its favorite to an action it may not have any more), one elsewhere is saved
        DropSelectionIfGone()
        FlushPending()
        ns.RefreshAll()
        ns.Print("category restored to default.")
    end
end)

ConfirmDialog("CHARADES_RESTORE_BUILTIN", "Restore the built-in categories to their original items and bring back the deleted ones? Your own categories and favorites stay as they are.", function()
    -- Decided after it, by what was really replaced: a selection there goes unsaved, one in a
    -- category that stayed is saved (so is a new item typed in one)
    local formCategory = not state.itemEntry and SelectedCategory()
    ns.RestoreBuiltInCategories()
    if formCategory and not IndexOf(ns.data.categories, formCategory) then
        DropSelection()
    end
    DropSelectionIfGone()
    FlushPending()
    ns.RefreshAll()
end)

ConfirmDialog("CHARADES_RESET", "Restore the active profile to defaults? Custom categories will be deleted and favorites reset.", function()
    state.category = FAVORITES
    DropSelection()
    ns.ResetToDefaults()
    ns.Print("defaults restored.")
end)

local function DeleteCategory()
    local category = SelectedCategory()
    if not category then
        SetStatus("Favorites cannot be deleted.", true)
        return
    end
    -- (the row's button saved what was typed and emptied the form; the category shows selected,
    -- and a new item typed while asked waits for the answer)
    ns.RefreshAll()
    AskAbout(category, "CHARADES_DELETE_CATEGORY", category.title, category)
end

local function ResetSelectedCategory()
    local category = SelectedCategory()
    if not category or not ns.FindDefaultCategory(category.defaultId) then
        SetStatus("Only built-in categories have a default.", true)
        return
    end
    AskAbout(category, "CHARADES_RESET_CATEGORY", category.title, category)
end

-- Item actions -------------------------------------------------------------


-- Saving as you go -----------------------------------------------------------------------
-- What is typed is saved by itself: a name or action shortly after typing stops (or on Enter, or
-- when the field is left), an icon, a colour or Done in the Edit action window at once. A selected
-- item takes the change; an empty form (New item) becomes a new item as soon as it has an action,
-- and is then the selected one. Revert puts the item back as it was when selected (or created).
-- An empty action is never saved, nor one already in the category.

local AUTOSAVE_DELAY = 0.8
-- A new item waits longer: half-typed ("/s"), it would be created as that (Enter or leaving the
-- field creates it at once)
local CREATE_DELAY = 2.5
local windowForNew -- the Edit action window is open for the new item's form (it waits for Done)
local SaveSelectedItem

local autosaver = CreateFrame("Frame")
autosaver:Hide()
-- What is typed waits, its time come or not, while a dialog asks about its category (the
-- answer decides: a deleted or restored one takes it along), and a new item while the Edit action
-- window is open for it (not created half-typed; Done creates it)
local function Waiting()
    if not state.itemEntry and not state.favSel and windowForNew then
        return true
    end
    -- (a favorite: while a dialog asks about a category of one of its items)
    if state.favSel and next(asked) then
        for _, found in ipairs(FavoriteItems(state.favSel.action)) do
            for _, about in pairs(asked) do
                if about == found.category or (about == true and found.category.defaultId) then
                    return true
                end
            end
        end
        return false
    end
    local category = state.itemCategory or (not state.itemEntry and SelectedCategory())
    for _, about in pairs(asked) do
        if category and (about == category or (about == true and category.defaultId)) then
            return true
        end
    end
    return false
end

autosaver:SetScript("OnUpdate", function(self)
    if saveAt and GetTime() >= saveAt and not Waiting() then
        SaveSelectedItem()
    end
    if nameSaveAt and GetTime() >= nameSaveAt then
        SaveCategoryName()
    end
    if not saveAt and not nameSaveAt then
        self:Hide()
    end
end)

local function SaveSoon()
    if state.itemEntry or state.favSel or SelectedCategory() then
        saveAt = GetTime() + ((state.itemEntry or state.favSel) and AUTOSAVE_DELAY or CREATE_DELAY)
        autosaver:Show()
    end
end

local function SameItem(a, b)
    return a.label == b.label and a.action == b.action and (a.icon or false) == (b.icon or false) and a.iconColor == b.iconColor
end

-- What the form holds (the label as typed, not filled in)
local function FormValues()
    return {
        label = strtrim(editor.labelInput:GetText() or ""),
        action = strtrim(editor.actionInput:GetText() or ""),
        icon = state.icon or false,
        iconColor = state.iconColor,
    }
end

-- Revert is on while the item, or what the form shows, differs from how it was when selected
local FavoriteDiffers
local function UpdateRevert()
    local item, original = state.itemEntry, state.original
    if state.favSel then
        editor.revertButton:SetEnabled(saveAt ~= nil or FavoriteDiffers() or FormDiffers())
        return
    end
    if not item then
        editor.revertButton:SetEnabled(false)
        return
    end
    local form = FormValues()
    if form.label == "" then
        form.label = item.label
    end
    editor.revertButton:SetEnabled(saveAt ~= nil or (original ~= nil and not SameItem(item, original)) or not SameItem(item, form))
end

-- Another item (in any category) with this action
local function OtherItemHas(item, action)
    for _, category in ipairs(ns.data.categories) do
        for _, other in ipairs(category.items) do
            if other ~= item and other.action == action then
                return true
            end
        end
    end
    return false
end

-- An item's values. A favorite is an action: when the item's action changes, its favorite goes
-- with it, unless another item still has the old action (then it stays that one's). It keeps its
-- place; when the new action is a favorite already, the old one just goes.
local function WriteItem(item, values)
    local favorite = IndexOf(ns.data.favorites, item.action)
    if item.action ~= values.action and favorite and not OtherItemHas(item, item.action) then
        if IndexOf(ns.data.favorites, values.action) then
            table.remove(ns.data.favorites, favorite)
        else
            ns.data.favorites[favorite] = values.action
        end
    end
    item.label, item.action, item.icon, item.iconColor = values.label, values.action, values.icon or false, values.iconColor
end

-- Why the selected item (or a new one) cannot take this action, or nil when it can
local function RefusedAction(action)
    local category, item = state.itemCategory or SelectedCategory(), state.itemEntry
    if action == "" then
        return "An item needs an action."
    end
    for _, other in ipairs(category and category.items or {}) do
        if other ~= item and other.action == action then
            return "This action is already in the category."
        end
    end
    return nil
end

-- The form selects this item from now on (just created, or chosen in the list)
local function Select(category, index)
    local item = category.items[index]
    state.item, state.itemEntry, state.itemCategory = index, item, category
    state.original = { label = item.label, action = item.action, icon = item.icon, iconColor = item.iconColor }
end

-- Editing a favorite ------------------------------------------------------------------------
-- A favorite is an action. Selected in Favorites, the form edits every item with that action, in
-- every category, and the favorite itself: a changed name, icon, colour or action goes to all of
-- them (what was not changed stays each item's own). A favorite without an item (it was deleted,
-- its category restored...) has only its action to change.

-- The items with this action, in the order the wheel looks for its name
function FavoriteItems(action)
    local found = {}
    for _, category in ipairs(ns.data.categories) do
        for _, item in ipairs(category.items) do
            if item.action == action then
                table.insert(found, { item = item, category = category })
            end
        end
    end
    return found
end

-- What the favorite shows: its first item's values (as the wheel shows them)
local function FavoriteValues(action)
    local first = FavoriteItems(action)[1]
    if first then
        local item = first.item
        return { label = item.label, action = item.action, icon = item.icon or false, iconColor = item.iconColor }
    end
    return { label = ns.DefaultLabel(action), action = action, icon = false }
end

-- Why the selected favorite cannot take this action, or nil when it can: another favorite has it,
-- or an item that is not the favorite's (in any category: its items would be tied to the
-- favorite from then on, and a pause while typing would do it)
local function FavoriteRefused(action)
    if action == "" then
        return "A favorite needs an action."
    end
    local own = state.favSel.action
    if action == own then
        return nil
    end
    if IndexOf(ns.data.favorites, action) then
        return "This action is already a favorite."
    end
    local other = FavoriteItems(action)[1]
    if other then
        return "This action is already in \"" .. other.category.title .. "\"."
    end
    return nil
end

-- Where the selected favorite's change goes, for the status
local function FavoriteTargets(action)
    local found = FavoriteItems(action)
    if #found == 0 then
        return "This favorite has no item: only its action can be changed."
    end
    local titles = {}
    for _, entry in ipairs(found) do
        table.insert(titles, entry.category.title)
    end
    return (#found == 1 and "Changes go to 1 item" or "Changes go to " .. #found .. " items") .. " (" .. table.concat(titles, ", ") .. ") and the favorite."
end

-- Rename the favorite entry, in its place (its key stays; every entry, should an import have
-- brought it twice)
local function RenameFavorite(old, new)
    for index, action in ipairs(ns.data.favorites) do
        if action == old then
            ns.data.favorites[index] = new
        end
    end
end

-- The fields that differ from what the form showed (sel.shown: taken when it was filled, so a
-- reorder that makes another item the first changes nothing) go to all its items, and the
-- favorite follows the action
local function WriteFavorite(values)
    local sel = state.favSel
    local shown = sel.shown
    for _, found in ipairs(FavoriteItems(sel.action)) do
        local item = found.item
        if values.label ~= shown.label then
            item.label = values.label
        end
        if state.iconTouched or (values.icon or false) ~= (shown.icon or false) then
            item.icon = values.icon or false
        end
        if state.colorTouched or values.iconColor ~= shown.iconColor then
            item.iconColor = values.iconColor
        end
        item.action = values.action
    end
    RenameFavorite(sel.action, values.action)
    sel.action = values.action
end

-- The selected favorite's items are not the ones it was selected with: some were replaced or
-- deleted (Revert would have nothing to go back to), or new ones came (a restore, an import: the
-- form does not show them)
function FavoriteStale()
    local sel = state.favSel
    if not sel then
        return false
    end
    -- (another profile)
    if sel.data ~= ns.data then
        return true
    end
    local present = {}
    for _, c in ipairs(ns.data.categories) do
        for _, item in ipairs(c.items) do
            present[item] = true
        end
    end
    for item in pairs(sel.original.items) do
        if not present[item] then
            return true
        end
    end
    for _, found in ipairs(FavoriteItems(sel.action)) do
        if not sel.original.items[found.item] then
            return true
        end
    end
    return false
end

-- The selected favorite and its items, changed from when it was selected
function FavoriteDiffers()
    local sel = state.favSel
    if sel.action ~= sel.original.action then
        return true
    end
    for item, before in pairs(sel.original.items) do
        if not SameItem(item, before) then
            return true
        end
    end
    return false
end

-- Two favorite selections over the same items
function SameItemSet(a, b)
    for item in pairs(a) do
        if not b[item] then
            return false
        end
    end
    for item in pairs(b) do
        if not a[item] then
            return false
        end
    end
    return true
end

-- Selected in Favorites: the form shows the favorite, Revert goes back to how its items were
local function SelectFavorite(action)
    ns.CloseIconPicker(editor.itemIconButton)
    ClosePalette()
    local items = {}
    for _, found in ipairs(FavoriteItems(action)) do
        local item = found.item
        items[item] = { label = item.label, action = item.action, icon = item.icon, iconColor = item.iconColor }
    end
    state.item, state.itemEntry, state.itemCategory = nil, nil, nil
    state.original = nil
    local values = FavoriteValues(action)
    state.favSel = { action = action, shown = values, data = ns.data, original = { action = action, items = items } }
    state.iconTouched, state.colorTouched = nil, nil
    editor.labelInput:SetText(values.label)
    editor.actionInput:SetText(action)
    state.icon = values.icon or nil
    state.iconColor = values.iconColor
    ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
end

local function SaveFavorite()
    local sel = state.favSel
    -- (gone, or its items are not the ones it was selected with: an import, another profile)
    if not IndexOf(ns.data.favorites, sel.action) or FavoriteStale() then
        DropSelection()
        ns.RefreshEditor()
        SetStatus("This favorite is not there any more, or its items changed: nothing was saved.", true)
        return false, "gone"
    end
    -- A dialog asks about a category of its items: the change waits for the answer
    if Waiting() then
        saveAt = GetTime()
        autosaver:Show()
        SetStatus("Waits: a dialog asks about a category of this favorite's items. Answer it first.", true)
        UpdateRevert()
        return false, "waiting"
    end
    local action = strtrim(editor.actionInput:GetText() or "")
    local empty = action == ""
    if empty then
        action = sel.action
    end
    local refused = not empty and FavoriteRefused(action)
    if refused then
        SetStatus(refused .. " Not saved (Revert brings the favorite back).", true)
        UpdateRevert()
        return false, "taken"
    end
    local shown = sel.shown
    local count = #FavoriteItems(sel.action)
    local noName = false
    local values
    if count == 0 then
        values = { label = shown.label, action = action, icon = false }
    else
        local label = strtrim(editor.labelInput:GetText() or "")
        if label == "" then
            -- (emptied: each item keeps its own; the field shows the name again once it is left)
            label = shown.label
            noName = true
        end
        values = { label = label, action = action, icon = state.icon or false, iconColor = state.iconColor }
    end
    local touched = count > 0 and (state.iconTouched or state.colorTouched)
    if SameItem(shown, values) and not touched then
        if empty then
            SetStatus("A favorite needs an action: the old one is kept.", true)
        elseif noName then
            SetStatus("A favorite's name cannot be empty: each item keeps its own.", true)
        end
        UpdateRevert()
        return not empty, empty and "empty" or nil
    end
    WriteFavorite(values)
    state.iconTouched, state.colorTouched = nil, nil
    sel.shown = { label = values.label, action = values.action, icon = values.icon or false, iconColor = values.iconColor }
    if count == 0 then
        sel.shown = FavoriteValues(sel.action)
    end
    local saved = count == 0 and "Saved." or count == 1 and "Saved: 1 item and the favorite." or "Saved: " .. count .. " items and the favorite."
    if noName then
        saved = saved .. " An empty name: each item keeps its own."
    end
    SetStatus(empty and "Saved; a favorite needs an action, the old one is kept." or saved, empty or noName)
    ns.RefreshAll()
    UpdateRevert()
    return not empty, empty and "empty" or nil
end

-- The favorite's items back as they were when it was selected, and the favorite with them
local function RevertFavorite()
    local sel = state.favSel
    if not IndexOf(ns.data.favorites, sel.action) or FavoriteStale() then
        DropSelection()
        ns.RefreshEditor()
        SetStatus("This favorite is not there any more, or its items changed: nothing was reverted.", true)
        return
    end
    -- (like saving: a dialog asks about a category of its items, the answer comes first)
    if Waiting() then
        SetStatus("Waits: a dialog asks about a category of this favorite's items. Answer it first.", true)
        return
    end
    saveAt = nil
    local original = sel.original
    -- The old action has become another favorite meanwhile: the action stays as it is now (going
    -- back would move the items to that favorite), the rest goes back
    local keepAction = false
    if sel.action ~= original.action then
        keepAction = IndexOf(ns.data.favorites, original.action) ~= nil
        -- (or an item that is not its own has the old action now: it would be tied to it)
        for _, found in ipairs(FavoriteItems(original.action)) do
            keepAction = keepAction or not original.items[found.item]
        end
    end
    for item, before in pairs(original.items) do
        item.label, item.icon, item.iconColor = before.label, before.icon, before.iconColor
        if keepAction then
            before.action = item.action
        else
            item.action = before.action
        end
    end
    if keepAction then
        original.action = sel.action
    else
        RenameFavorite(sel.action, original.action)
        sel.action = original.action
    end
    state.iconTouched, state.colorTouched = nil, nil
    local values = FavoriteValues(sel.action)
    sel.shown = values
    editor.labelInput:SetText(values.label)
    editor.actionInput:SetText(sel.action)
    state.icon = values.icon or nil
    state.iconColor = values.iconColor
    ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
    SetStatus(keepAction and "Reverted, but the action stays: the old one is another favorite's or item's now." or "Reverted.")
    ns.RefreshAll()
    UpdateRevert()
end

-- An empty form with an action becomes a new item (selected from then on). Nothing to create
-- yet (no action) is fine; false when the action is refused.
local function CreateItem()
    local category = SelectedCategory()
    if not category then
        return true
    end
    local form = FormValues()
    if form.action == "" then
        if form.label ~= "" or form.icon or form.iconColor then
            SetStatus("Type an action to create the item.")
        end
        return true
    end
    local refused = RefusedAction(form.action)
    if refused then
        SetStatus(refused .. " Not created.", true)
        return false
    end
    local label = form.label ~= "" and form.label or ns.DefaultLabel(form.action)
    table.insert(category.items, { label = label, action = form.action, icon = form.icon, iconColor = form.iconColor })
    Select(category, #category.items)
    SetStatus("Created: " .. label)
    ns.RefreshAll()
    UpdateRevert()
    return true
end

-- false when the change was refused (the status says why); the form keeps it, Revert is on
function SaveSelectedItem()
    saveAt = nil
    if state.favSel then
        return SaveFavorite()
    end
    local category, item = state.itemCategory, state.itemEntry
    if not item then
        return CreateItem()
    end
    if not category then
        return true
    end
    local action = strtrim(editor.actionInput:GetText() or "")
    local empty = action == ""
    if empty then
        -- Emptied (to be typed again): the name, icon and colour are saved, the action stays
        action = item.action
    end
    local refused = not empty and RefusedAction(action)
    if refused then
        SetStatus(refused .. " Not saved (Revert brings the item back).", true)
        UpdateRevert()
        return false, "taken"
    end
    local label = strtrim(editor.labelInput:GetText() or "")
    if label == "" then
        -- (both emptied to be typed again: the name stays too)
        label = empty and item.label or ns.DefaultLabel(action)
    end
    local values = { label = label, action = action, icon = state.icon or false, iconColor = state.iconColor }
    if SameItem(item, values) then
        if empty then
            SetStatus("An item needs an action: the old one is kept.", true)
        end
        UpdateRevert()
        return not empty, empty and "empty" or nil
    end
    WriteItem(item, values)
    SetStatus(empty and "Saved; an item needs an action, the old one is kept." or "Saved.", empty)
    ns.RefreshAll()
    UpdateRevert()
    return not empty, empty and "empty" or nil
end

-- The form holds something the selected item does not (typed, or refused before)
function FormDiffers()
    local item = state.itemEntry
    if state.favSel then
        local shown, form = state.favSel.shown, FormValues()
        if #FavoriteItems(state.favSel.action) == 0 then
            return form.action ~= shown.action
        end
        return form.action ~= shown.action or (form.label ~= "" and form.label ~= shown.label)
            or form.icon ~= (shown.icon or false) or form.iconColor ~= shown.iconColor
    end
    if not item then
        return false
    end
    local form = FormValues()
    return form.action ~= item.action or (form.label ~= "" and form.label ~= item.label)
        or form.icon ~= (item.icon or false) or form.iconColor ~= item.iconColor
end

-- Before the form shows something else: true when that may happen. Only an action already in the
-- category holds it back (what was typed would be lost); an emptied action just keeps the old one.
function FlushPending()
    if state.favSel then
        if saveAt or FormDiffers() then
            -- (a dialog asks about a category of its items: it waits, and holds the form, like a
            -- refused change, until the dialog is answered)
            local saved, why = SaveSelectedItem()
            return saved ~= false or why == "empty" or why == "gone", why
        end
        return true
    end
    -- A new item's form with an action: created now, and held when refused
    if not state.itemEntry then
        if saveAt or FormValues().action ~= "" then
            return SaveSelectedItem() ~= false
        end
        return true
    end
    if saveAt or FormDiffers() then
        local saved, why = SaveSelectedItem()
        return saved ~= false or why == "empty"
    end
    return true
end

-- After a category was restored, deleted or replaced: the selection goes if its category did
function DropSelectionIfGone()
    local category = state.itemCategory
    if category and not IndexOf(ns.data.categories, category) then
        DropSelection()
    end
    if FavoriteStale() then
        local typed = saveAt ~= nil or FormDiffers()
        DropSelection()
        if typed then
            SetStatus("The favorite's items were replaced: what was typed was not saved.", true)
        end
    end
end

-- The selected item is gone or replaced (its category restored, deleted, another profile): its
-- waiting change goes too, and the form is empty
function DropSelection()
    saveAt = nil
    state.item, state.itemEntry, state.itemCategory, state.original, state.favSel = nil, nil, nil, nil, nil
    state.icon, state.iconColor = nil, nil
    editor.labelInput:SetText("")
    editor.actionInput:SetText("")
    ShowIconPreview(editor.itemIconButton, nil)
end

local function ClearItemForm()
    -- A change still waiting is saved first: the form is about to be emptied
    FlushPending()
    ns.CloseIconPicker(editor.itemIconButton)
    ClosePalette()
    state.original, state.itemCategory, state.favSel = nil, nil, nil
    state.item = nil
    state.icon = nil
    state.iconColor = nil
    state.itemEntry = nil
    editor.labelInput:SetText("")
    editor.actionInput:SetText("")
    ShowIconPreview(editor.itemIconButton, nil)
end

-- The selected item back as it was when it was selected
local function RevertItem()
    if state.favSel then
        RevertFavorite()
        return
    end
    local item, original = state.itemEntry, state.original
    if not item or not original then
        return
    end
    saveAt = nil
    WriteItem(item, original)
    editor.labelInput:SetText(item.label)
    editor.actionInput:SetText(item.action)
    state.icon = item.icon or nil
    state.iconColor = item.iconColor
    ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
    SetStatus("Reverted.")
    ns.RefreshAll()
    UpdateRevert()
end

-- Enter in a field: saves the selected item now, or creates the new one
local function AddOrSaveItem()
    SaveSelectedItem()
end

local function OnRowSelect(row)
    local category = SelectedCategory()
    if not row.index then
        return
    end
    if not category then
        -- A favorite: the form edits it and all its items
        local action = ns.data.favorites[row.index]
        if not action or (state.favSel and state.favSel.action == action) then
            return
        end
        local flushed, why = FlushPending()
        if not flushed then
            return
        end
        -- (the save may have renamed or merged favorites: the row's favorite by its place now)
        action = ns.data.favorites[row.index]
        if not action then
            return
        end
        SelectFavorite(action)
        -- (a change that could not be saved keeps its message)
        if why ~= "gone" and why ~= "empty" then
            SetStatus(FavoriteTargets(action))
        end
        ns.RefreshEditor()
        return
    end
    -- The item selected before keeps what was typed into it; a refused change stays to be fixed
    if not FlushPending() then
        return
    end
    local item = category.items[row.index]
    if not item then
        return
    end
    -- (a picker opened for the item before goes)
    if item ~= state.itemEntry then
        ns.CloseIconPicker(editor.itemIconButton)
        ClosePalette()
    end
    -- Selected again: Revert still goes back to how it was the first time
    local original = item == state.itemEntry and state.original
    Select(category, row.index)
    state.original = original or state.original
    editor.labelInput:SetText(item.label)
    editor.actionInput:SetText(item.action)
    state.icon = item.icon or nil
    state.iconColor = item.iconColor
    ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
    SetStatus("Changes are saved as you go; Revert puts the item back.")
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
        -- The selected item goes: what was typed into it goes with it; another item's going
        -- leaves the selection as it is
        if category.items[row.index] == state.itemEntry then
            DropSelection()
        end
        table.remove(category.items, row.index)
    else
        local selected = state.favSel and ns.data.favorites[row.index] == state.favSel.action
        -- (its items stay: what was typed for them is saved first; held or refused, the
        -- favorite stays too, with the reason)
        if selected and not FlushPending() then
            return
        end
        table.remove(ns.data.favorites, row.index)
        -- (gone, unless an import had it twice)
        if selected and state.favSel and not IndexOf(ns.data.favorites, state.favSel.action) then
            DropSelection()
        end
    end
    ns.RefreshAll()
end

local function OnRowFavorite(row)
    local category = SelectedCategory()
    if category then
        local item = category.items[row.index]
        if not item then
            return
        end
        ns.ToggleFavorite(item.action)
        ns.RefreshAll()
    end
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


local function FinishDrag()
    if not drag then
        return
    end
    -- A change waiting for the dragged item counts in the checks of where it goes; a refused one
    -- stops the drop (it stays to be fixed or reverted)
    local finished = drag
    local saved = true
    if finished.entry and finished.entry == state.itemEntry then
        saved = FlushPending()
        if not saved then
            SetStatus("Not moved: fix the selected item's action first, or Revert it.", true)
        end
    end
    drag = nil
    editor:SetScript("OnUpdate", nil)
    editor.dragGhost:Hide()
    ClearDropHighlights()

    local target = finished.target
    if not target or not saved then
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
        -- The selected item moved away: the form empties; another item's move leaves it
        if finished.entry == state.itemEntry then
            ClearItemForm()
        end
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
                if not FlushPending() then
                    return
                end
                ClearItemForm()
                state.category = self:GetParent().categoryIndex
                state.itemOffset = 0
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
            -- What was typed into the selected item is saved first (a refused change stays)
            if not FlushPending() then
                return
            end
            ClearItemForm()
            state.category = self.categoryIndex
            state.itemOffset = 0
            SetStatus(self.categoryIndex == FAVORITES and "Click a favorite to change it, together with every item that has its action." or "")
            -- Its name is ready to be changed (a name still typed for the one before is saved)
            ShowCategoryName(ns.data.categories[self.categoryIndex])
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
        row.deleteButton = delete
        ns.AddTooltip(delete, function()
            return state.category == FAVORITES and "Remove from favorites" or "Delete item"
        end)

        row:SetScript("OnClick", OnRowSelect)
        EnableRowDrag(row, "item")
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
        -- Closing the options keeps what was typed (what waits for a dialog or the Edit action
        -- window is saved by the timer once it is closed)
        if saveAt and not Waiting() then
            SaveSelectedItem()
        end
        if nameSaveAt then
            SaveCategoryName()
        end
        ClosePalette()
        if drag then
            drag.target = nil
            FinishDrag()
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
        -- (a favorite's change is saved before the question: its items in categories that stay
        -- would lose it otherwise)
        if state.favSel and not FlushPending() then
            return
        end
        AskAbout(nil, "CHARADES_RESTORE_BUILTIN")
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

    -- The selected category's name saves itself; with Favorites selected, Enter creates a category
    editor.categoryInput = CreateInput(editor, LEFT_WIDTH - 36, 40, function()
        if SelectedCategory() then
            SaveCategoryName()
        else
            AddCategory()
        end
    end, "Name of the category")
    editor.categoryInput:SetPoint("TOPLEFT", LEFT_X + 36, formTop - 16)
    editor.categoryInput:HookScript("OnTextChanged", function(_, userInput)
        if userInput and nameCategory and SelectedCategory() == nameCategory then
            nameSaveAt = GetTime() + NAME_DELAY
            autosaver:Show()
        end
    end)
    editor.categoryInput:HookScript("OnEditFocusLost", function()
        if nameSaveAt then
            SaveCategoryName()
        end
    end)

    -- New, above the name field (as New item is above the Action field)
    local newButton = CreateTextButton(editor, "New", 70, AddCategory)
    newButton:SetHeight(20)
    newButton:SetPoint("BOTTOMRIGHT", editor.categoryInput, "TOPRIGHT", 0, 2)
    ns.AddTooltip(newButton, "New category", { "Creates a category and selects it: type its name, it is saved as you go." })
    editor.newCategoryButton = newButton
    editor.categoryButtons = {}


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
            state.iconTouched = true
            ShowIconPreview(self, nil)
            SaveSelectedItem()
            return
        end
        ns.OpenIconPicker(self, function(icon)
            state.icon = icon or nil
            state.iconTouched = true
            ShowIconPreview(self, state.icon, state.iconColor)
            SaveSelectedItem()
        end)
    end)
    ns.AddTooltip(editor.itemIconButton, "Icon (optional)", { "Left-click: choose icon", "Right-click: no icon" })
    AddColorSwatch(editor.itemIconButton, function(color)
        state.iconColor = color
        state.colorTouched = true
        ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
        SaveSelectedItem()
    end)
    ShowIconPreview(editor.itemIconButton, nil)

    -- (255: room for any label an item may have, links and colours too, so selecting an item never
    -- cuts its name)
    editor.labelInput = CreateInput(editor, 150, 255, AddOrSaveItem, "Shown on the button")
    editor.labelInput:SetPoint("TOPLEFT", RIGHT_X + 36, formTop - 16)
    -- New item: an empty form; it becomes an item as soon as it has an action
    editor.clearButton = CreateTextButton(editor, "New item", 120, function()
        -- A refused change of the selected item stays, with its error
        if not FlushPending() then
            return
        end
        ClearItemForm()
        SetStatus("Type an action (and a name) to create a new item.")
        ns.RefreshEditor()
        editor.actionInput:SetFocus()
    end)
    editor.clearButton:SetPoint("TOPLEFT", RIGHT_X + 196, formTop - 15)
    ns.AddTooltip(editor.clearButton, "New item", { "Empties the form for a new item: it is created as soon as it has an action." })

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
    -- The Edit action window (ActionEditor.lua): Done puts the action back here, unless another
    -- item was selected in the meantime (the window is not modal)
    local function WindowClosed()
        windowForNew = nil
    end
    local function OpenActionEditor(options)
        -- The category itself (its place in the list may change while the window is open)
        local function Category()
            return state.category == FAVORITES and FAVORITES or ns.data.categories[state.category]
        end
        -- What waits for a selected item is saved first. A new form is not created from a
        -- half-typed action: it waits while the window is open (Done creates it).
        if saveAt and (state.itemEntry or state.favSel) then
            local _, why = SaveSelectedItem()
            -- (the favorite is gone: nothing to edit)
            if why == "gone" then
                return
            end
        end
        options = options or {}
        options.onClose = WindowClosed
        local category, entry, favorite = Category(), state.itemEntry, state.favSel
        local opened = ns.ShowActionEditor(editor.actionInput:GetText(), function(action)
            -- (a favorite by its action: selected again, it is the same one)
            if favorite and not state.favSel then
                return false, "The favorite this was opened for is not selected any more (left, removed, or its items changed): select it again, then click Done."
            end
            local sameFavorite = state.favSel == favorite or (state.favSel ~= nil and favorite ~= nil and state.favSel.action == favorite.action
                and SameItemSet(state.favSel.original.items, favorite.original.items))
            if Category() ~= category or state.itemEntry ~= entry or not sameFavorite then
                return false, "Another item is selected in the options now. Select the one you opened this for, then click Done."
            end
            -- Too long: the window keeps it to be shortened (the field would cut it in a step)
            if ns.CharacterCount(action) > ns.MAX_ACTION then
                return false, "Longer than " .. ns.MAX_ACTION .. " characters: shorten it before Done."
            end
            -- Saved at once (a new form becomes an item); one it cannot take stays in the window,
            -- the Action field as it was
            local refused
            if state.favSel then
                refused = FavoriteRefused(strtrim(action))
            elseif state.itemEntry or SelectedCategory() then
                refused = RefusedAction(strtrim(action))
            end
            if refused then
                return false, refused
            end
            -- (a dialog asks about a category of the favorite's items: the field stays as it was)
            if state.favSel and Waiting() then
                return false, "A dialog in the options asks about a category of this favorite's items: answer it, then click Done."
            end
            editor.actionInput:SetText(action)
            local _, why = SaveSelectedItem()
            if why == "gone" then
                return false, "The favorite is not there any more (or its items changed): nothing was saved."
            elseif why == "waiting" then
                return false, "A dialog in the options asks about a category of this favorite's items: answer it, then click Done."
            end
            return true
        end, options)
        -- (only a window opened now takes WindowClosed; one just raised is someone else's)
        if opened then
            windowForNew = (not entry and not favorite) or nil
        end
    end
    expand:SetScript("OnClick", function() OpenActionEditor() end)
    ns.AddTooltip(expand, "Edit action", { "One step per line, what the action would do now, and the guide with examples." })
    editor.expandButton = expand
    -- The "?" opens the same window, for its guide
    help:SetScript("OnClick", function() OpenActionEditor({ guide = true }) end)
    editor.helpButton = help

    editor.autosaver = autosaver -- (for the tests)
    -- Revert: the selected item as it was when selected (on only when something changed)
    editor.revertButton = CreateTextButton(editor, "Revert", 100, RevertItem)
    ns.AddTooltip(editor.revertButton, "Revert", { "Puts back what you changed since you selected it (a favorite: all its items).", "Changes are saved as you go." })
    -- Typing saves shortly after (a new form becomes an item); leaving the field saves at once
    for _, input in ipairs({ editor.labelInput, editor.actionInput }) do
        input:HookScript("OnTextChanged", function(_, userInput)
            if userInput then
                SaveSoon()
                UpdateRevert()
            end
        end)
        input:HookScript("OnEditFocusLost", function(self)
            if saveAt then
                SaveSelectedItem()
            end
            -- (a favorite's emptied name: its items kept theirs, the field shows it again)
            if self == editor.labelInput and state.favSel and strtrim(self:GetText() or "") == "" then
                self:SetText(state.favSel.shown.label)
            end
        end)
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

    -- The profile may have been switched on the General page: start from Favorites again
    if editor.shownData ~= ns.data then
        editor.shownData = ns.data
        state.category = FAVORITES
        state.categoryOffset = 0
        state.itemOffset = 0
        DropSelection()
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
            -- Gone from its list (an import, the panel): nothing to save into
            DropSelection()
        end
    end
    -- The selected favorite removed (here, the panel, the wheel, another profile): the form empties
    if state.favSel and (not isFavorites or not IndexOf(ns.data.favorites, state.favSel.action) or FavoriteStale()) then
        local typed = saveAt ~= nil or FormDiffers()
        DropSelection()
        if typed then
            SetStatus("The favorite was removed or its items changed: what was typed was not saved.", true)
        end
    end
    -- The name field follows the selected category (arrows on another row, a restore, a delete,
    -- another profile): a name still typed for the one before is saved to it first
    if SelectedCategory() ~= nameCategory then
        ShowCategoryName(SelectedCategory())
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
            row.selected:SetShown((not isFavorites and state.item == index) or (isFavorites and state.favSel ~= nil and state.favSel.action == entry))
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
        SetStatus(isFavorites and "Nothing yet. Use the star next to an item in a category to add it." or "This category is empty: click New item and type an action.")
    end

    -- The form: a category's items, or in Favorites the selected favorite (no New item there; a
    -- favorite without an item has only its action)
    local formShown = not isFavorites or state.favSel ~= nil
    local valuesShown = formShown and not (state.favSel and #FavoriteItems(state.favSel.action) == 0)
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
    UpdateRevert()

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
