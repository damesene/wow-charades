-- What the options page (Editor.lua) does with what is clicked and typed: the categories, saving
-- an item or a favorite as you go, Revert, the dialogs. Editor.lua builds and draws the page and
-- calls these; EditorDrag.lua drags rows.
local _, ns = ...

local ShowIconPreview, ClosePalette = ns.EditorWidgets.ShowIconPreview, ns.EditorWidgets.ClosePalette

local Logic = {}
ns.EditorLogic = Logic

local FAVORITES = 0 -- pseudo category index shown at the top of the list
Logic.FAVORITES = FAVORITES

local editor -- the page, from Logic.Attach
local state = {
    category = FAVORITES,
    item = nil,
    icon = nil, -- icon chosen in the item form

    categoryOffset = 0,
    itemOffset = 0,
}
Logic.state = state

-- The page, once built
function Logic.Attach(frame)
    editor = frame
end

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

-- Entry points of the page -------------------------------------------------------------------

-- The options close: what was typed is saved (what waits for a dialog or the Edit action window
-- is saved by the timer once it is closed)
function Logic.SaveWaiting()
    if saveAt and not Waiting() then
        SaveSelectedItem()
    end
    if nameSaveAt then
        SaveCategoryName()
    end
end

-- Restore (built-in categories): asks first
function Logic.RestoreBuiltIn()
    -- (a favorite's change is saved before the question: its items in categories that stay
    -- would lose it otherwise)
    if state.favSel and not FlushPending() then
        return
    end
    AskAbout(nil, "CHARADES_RESTORE_BUILTIN")
end

-- Typed into the category name field: saved shortly after typing stops
function Logic.OnCategoryNameTyped(userInput)
    if userInput and nameCategory and SelectedCategory() == nameCategory then
        nameSaveAt = GetTime() + NAME_DELAY
        autosaver:Show()
    end
end

-- The category name field was left: saved now
function Logic.OnCategoryNameLeft()
    if nameSaveAt then
        SaveCategoryName()
    end
end

-- The item form's icon and colour: saved at once
function Logic.RemoveItemIcon()
    state.icon = nil
    state.iconTouched = true
    ShowIconPreview(editor.itemIconButton, nil)
    SaveSelectedItem()
end

function Logic.PickItemIcon(icon)
    state.icon = icon or nil
    state.iconTouched = true
    ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
    SaveSelectedItem()
end

function Logic.PickItemColor(color)
    state.iconColor = color
    state.colorTouched = true
    ShowIconPreview(editor.itemIconButton, state.icon, state.iconColor)
    SaveSelectedItem()
end

-- New item: an empty form; it becomes an item as soon as it has an action
function Logic.NewItem()
    -- A refused change of the selected item stays, with its error
    if not FlushPending() then
        return
    end
    ClearItemForm()
    SetStatus("Type an action (and a name) to create a new item.")
    ns.RefreshEditor()
    editor.actionInput:SetFocus()
end

-- The Edit action window (ActionEditor.lua): Done puts the action back here, unless another
-- item was selected in the meantime (the window is not modal)
local function WindowClosed()
    windowForNew = nil
end
function Logic.OpenActionEditor(options)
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

-- Typed into the label or action field: saved shortly after typing stops
function Logic.OnFormTyped(userInput)
    if userInput then
        SaveSoon()
        UpdateRevert()
    end
end

-- The label or action field was left: saved now
function Logic.OnFormFieldLeft(input)
    if saveAt then
        SaveSelectedItem()
    end
    -- (a favorite's emptied name: its items kept theirs, the field shows it again)
    if input == editor.labelInput and state.favSel and strtrim(input:GetText() or "") == "" then
        input:SetText(state.favSel.shown.label)
    end
end

-- A category row's move and delete buttons: what was typed is saved first (a refused change
-- stays), then fn acts on the row's category
function Logic.ForCategory(index, fn)
    if not FlushPending() then
        return
    end
    ClearItemForm()
    state.category = index
    state.itemOffset = 0
    fn()
end

-- A category row (or Favorites) clicked
function Logic.SelectCategory(index)
    -- What was typed into the selected item is saved first (a refused change stays)
    if not FlushPending() then
        return
    end
    ClearItemForm()
    state.category = index
    state.itemOffset = 0
    SetStatus(index == FAVORITES and "Click a favorite to change it, together with every item that has its action." or "")
    -- Its name is ready to be changed (a name still typed for the one before is saved)
    ShowCategoryName(ns.data.categories[index])
    ns.RefreshEditor()
end

-- Before a refresh: another profile starts from Favorites again, a category that is gone too
function Logic.FollowProfile()
    -- The profile may have been switched on the General page: start from Favorites again
    if editor.shownData ~= ns.data then
        editor.shownData = ns.data
        state.category = FAVORITES
        state.categoryOffset = 0
        state.itemOffset = 0
        DropSelection()
    end

    if state.category ~= FAVORITES and not ns.data.categories[state.category] then
        state.category = FAVORITES
    end
end

-- During a refresh: the selection follows what changed elsewhere (the wheel, the panel, an import,
-- another profile), or goes
function Logic.FollowSelection()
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
end

-- The selected category's places around the whole circle of the gamepad wheel (Favorites': in
-- the profile): a number, or "AUTO" (saved as nothing)
-- The ring's category places (12 by default, or "AUTO")
function Logic.CategoryPlaces()
    local setting = ns.db.wheelCategorySlots
    return setting == "AUTO" and "AUTO" or math.max(2, math.min(12, tonumber(setting) or 12))
end

function Logic.SetCategoryPlaces(key)
    ns.db.wheelCategorySlots = key
    -- (the list marks the categories the ring no longer shows; an open preview shows the places)
    ns.RefreshEditor()
    ns.RefreshWheelPreview()
    SetStatus("Saved.")
end

function Logic.WheelPlaces()
    local setting
    if state.category == FAVORITES then
        setting = ns.data.favoritesWheelSlots
    else
        local category = SelectedCategory()
        setting = category and category.wheelSlots
    end
    return tonumber(setting) or "AUTO"
end

function Logic.SetWheelPlaces(key)
    local value = key ~= "AUTO" and tonumber(key) or nil
    if state.category == FAVORITES then
        ns.data.favoritesWheelSlots = value
    else
        local category = SelectedCategory()
        if not category then
            return
        end
        category.wheelSlots = value
    end
    -- (the list marks where the circle ends)
    ns.RefreshEditor()
    SetStatus("Saved.")
end

-- The selected one's places for every category and Favorites
function Logic.SetWheelPlacesForAll()
    local key = Logic.WheelPlaces()
    local value = key ~= "AUTO" and key or nil
    for _, category in ipairs(ns.data.categories) do
        category.wheelSlots = value
    end
    ns.data.favoritesWheelSlots = value
    ns.RefreshEditor()
    SetStatus(value and ("Every category and Favorites: " .. value .. " action slots.")
        or "Every category and Favorites: Auto action slots, one per action.")
end

Logic.autosaver = autosaver
Logic.SetStatus = SetStatus
Logic.SelectedCategory = SelectedCategory
Logic.CurrentList = CurrentList
Logic.IndexOf = IndexOf
Logic.FlushPending = FlushPending
Logic.ClearItemForm = ClearItemForm
Logic.AddCategory = AddCategory
Logic.MoveCategory = MoveCategory
Logic.DeleteCategory = DeleteCategory
Logic.SaveCategoryName = SaveCategoryName
Logic.ResetSelectedCategory = ResetSelectedCategory
Logic.OnRowSelect = OnRowSelect
Logic.OnRowMove = OnRowMove
Logic.OnRowDelete = OnRowDelete
Logic.OnRowFavorite = OnRowFavorite
Logic.AddOrSaveItem = AddOrSaveItem
Logic.RevertItem = RevertItem
Logic.UpdateRevert = UpdateRevert
Logic.FavoriteItems = FavoriteItems
