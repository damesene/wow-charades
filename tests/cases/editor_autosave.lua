-- The editor saves a selected item as you go; Revert puts it back
closePopup()
local realGetTime = GetTime
local now = 12000
GetTime = function() return now end
local saved = ns.data.categories[1]
local cat = { title = "Saving", items = { { label = "One", action = "/wave" }, { label = "Two", action = "/bow" } } }
ns.data.categories[1] = cat
ns.OpenEditor()
ns.RefreshAll()
local ed = ns.editor
local catRow
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 1 then catRow = r end end
catRow.scripts.OnClick(catRow)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local function typeInto(input, text) input:SetText(text); input.scripts.OnTextChanged(input, true) end
local function wait(seconds) now = now + seconds; ed.autosaver.scripts.OnUpdate(ed.autosaver, seconds) end
typeInto(ed.labelInput, "Hello")
check("autosave: not at once while typing", cat.items[1].label == "One" and ed.revertButton.enabled == true)
wait(0.5)
check("autosave: not before the pause is over", cat.items[1].label == "One")
wait(0.5)
check("autosave: shortly after typing stops", cat.items[1].label == "Hello" and ed.status.text == "Saved.")
typeInto(ed.actionInput, "/cheer")
ed.actionInput.scripts.OnEditFocusLost(ed.actionInput)
check("autosave: leaving the field saves at once", cat.items[1].action == "/cheer")
typeInto(ed.actionInput, "")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("autosave: an empty action is not saved", cat.items[1].action == "/cheer" and ed.status.text:find("needs an action", 1, true) ~= nil)
typeInto(ed.actionInput, "/bow")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("autosave: an action already in the category is not saved", cat.items[1].action == "/cheer" and ed.status.text:find("already", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("Revert: the item as it was when selected", cat.items[1].label == "One" and cat.items[1].action == "/wave" and ed.labelInput.text == "One"
    and ed.actionInput.text == "/wave" and ed.status.text == "Reverted." and ed.revertButton.enabled == false)
-- a change still waiting is saved before another item is selected
typeInto(ed.labelInput, "Uno")
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("autosave: selecting another item keeps the change", cat.items[1].label == "Uno" and ed.labelInput.text == "Two")
-- Done in the Edit action window saves a selected item at once
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText("/bow\n/wave")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("autosave: Done saves the selected item", cat.items[2].action == "/bow; /wave")
-- New item: created by itself as soon as it has an action, then selected
ed.clearButton.scripts.OnClick(ed.clearButton)
check("New item: Revert off", ed.revertButton.enabled == false)
typeInto(ed.labelInput, "Only a name"); wait(3)
check("New item: a name alone creates nothing", #cat.items == 2 and ed.status.text:find("Type an action", 1, true) == 1)
typeInto(ed.actionInput, "/dance"); wait(2)
check("New item: a half-typed action waits longer", #cat.items == 2)
wait(1)
check("New item: created after the pause, and selected", #cat.items == 3 and cat.items[3].action == "/dance" and cat.items[3].label == "Only a name"
    and ed.status.text:find("Created", 1, true) == 1)
typeInto(ed.labelInput, "Dancing"); wait(1)
check("New item: further changes save into it", #cat.items == 3 and cat.items[3].label == "Dancing")
ed.revertButton.scripts.OnClick(ed.revertButton)
check("New item: Revert goes back to how it was created", cat.items[3].label == "Only a name")
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/dance")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("New item: an action already in the category is not created", #cat.items == 3 and ed.status.text:find("Not created", 1, true) ~= nil)
ed.actionInput:SetText("")
ed.actionInput:SetText("")
-- a refused change keeps the item selected, with its error, and Revert on
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/bow; /wave")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("refused: another item is not selected over it", ed.labelInput.text == "Uno" and ed.status.text:find("already", 1, true) ~= nil and ed.revertButton.enabled == true)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("refused: Revert brings the item back", ed.actionInput.text == "/wave")
-- selected again: Revert still goes back to the first time
typeInto(ed.labelInput, "Eins"); wait(1)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.revertButton.scripts.OnClick(ed.revertButton)
check("reselected: Revert goes back to how it was first", cat.items[1].label == "Uno")
-- favorites are actions: a changed action takes its favorite along, in its place, unless another
-- item still has the old action
do
  ed.clearButton.scripts.OnClick(ed.clearButton)
  local a1, a2 = cat.items[1].action, cat.items[2].action
  cat.items[1].action, cat.items[2].action = "/fa", "/fb"
  ns.data.favorites = { "/fa", "/fb" }
  ns.RefreshAll()
  ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
  ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
  typeInto(ed.actionInput, "/fc"); wait(1)
  check("favorites: a changed action takes its favorite along, in its place", ns.data.favorites[1] == "/fc" and ns.data.favorites[2] == "/fb" and #ns.data.favorites == 2)
  ed.revertButton.scripts.OnClick(ed.revertButton)
  check("favorites: Revert takes it back", ns.data.favorites[1] == "/fa" and ns.data.favorites[2] == "/fb")
  ns.data.favorites = { "/fa", "/fz" }
  typeInto(ed.actionInput, "/fz"); wait(1)
  check("favorites: onto an action that is a favorite already, no double", #ns.data.favorites == 1 and ns.data.favorites[1] == "/fz")
  ed.revertButton.scripts.OnClick(ed.revertButton)
  local elsewhere = { title = "Elsewhere", items = { { label = "Same", action = "/fa" } } }
  table.insert(ns.data.categories, elsewhere)
  ns.data.favorites = { "/fa" }
  typeInto(ed.actionInput, "/fc"); wait(1)
  check("favorites: another item still has the old action, the favorite stays", #ns.data.favorites == 1 and ns.data.favorites[1] == "/fa")
  ed.revertButton.scripts.OnClick(ed.revertButton)
  table.remove(ns.data.categories)
  ed.clearButton.scripts.OnClick(ed.clearButton)
  cat.items[1].action, cat.items[2].action = a1, a2
  ns.data.favorites = { "/wave", "/roar" }
  ns.RefreshAll()
  ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
  ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
end
-- a waiting change goes with a deleted item
typeInto(ed.actionInput, "/wav")
ed.itemRows[1].deleteButton.scripts.OnClick(ed.itemRows[1].deleteButton)
check("delete: a waiting change goes with it", ns.data.favorites[1] == "/wave" and #cat.items == 2 and ed.revertButton.enabled == false)
-- a category click saves into the item's own category first
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, "Kept")
local favRow
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 0 then favRow = r end end
favRow.scripts.OnClick(favRow)
check("category click: the waiting change is saved first", cat.items[1].label == "Kept")
catRow.scripts.OnClick(catRow)
-- the category replaced (Restore and the like): the selection goes, typing changes nothing
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local realReset = ns.ResetCategory
ns.ResetCategory = function(index) ns.data.categories[index] = { title = "Restored", items = { { label = "R", action = "/roar" } } } return true end
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnAccept(nil, ns.data.categories[1])
ns.ResetCategory = realReset
check("restored category: the form is emptied", ed.revertButton.enabled == false and ed.labelInput.text == "")
-- Edit action: too long is not taken
ns.data.categories[1] = cat
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local before = cat.items[1].action
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText(string.rep("/wave\n", 140))
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("Edit action: too long stays in the window", CharadesActionEditor.shown and cat.items[1].action == before
    and CharadesActionEditor.hint.text:find("shorten", 1, true) ~= nil)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
-- refused by the saver itself (after the pause): still blocks another selection
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, cat.items[2].action); wait(1)
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("refused after the pause: still the same item", ed.labelInput.text == cat.items[1].label and ed.status.text:find("already", 1, true) ~= nil)
-- Done refused keeps the Edit action window
ed.revertButton.scripts.OnClick(ed.revertButton)
local fieldBefore = ed.actionInput.text
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText(cat.items[2].action)
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("Done refused: the window keeps the action, the field stays", CharadesActionEditor.shown
    and CharadesActionEditor.hint.text:find("already in the category", 1, true) ~= nil and ed.actionInput.text == fieldBefore)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
-- starring the selected item: its favorite follows its action
ns.data.favorites = {}
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[1].favorite.scripts.OnClick(ed.itemRows[1].favorite)
typeInto(ed.actionInput, "/flex"); wait(1)
check("starred while selected: the favorite follows", ns.data.favorites[1] == "/flex")
-- deleting another item keeps the selection
local selectedLabel = ed.labelInput.text
ed.itemRows[2].deleteButton.scripts.OnClick(ed.itemRows[2].deleteButton)
check("deleting another item keeps the selection", ed.labelInput.text == selectedLabel and ed.revertButton.enabled ~= nil and ed.labelInput.text ~= "")
-- restoring the built-in categories: built-in ones are replaced, own ones stay
local realRestore = ns.RestoreBuiltInCategories
ns.RestoreBuiltInCategories = function()
  for index, category in ipairs(ns.data.categories) do
    if category.defaultId then ns.data.categories[index] = { title = category.title, defaultId = category.defaultId, items = {} } end
  end
end
typeInto(ed.labelInput, "Typed before restore")
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
check("restore built-in: a selection in an own category stays, saved", ed.labelInput.text == "Typed before restore" and cat.items[1].label == "Typed before restore")
cat.defaultId = "test-builtin"
typeInto(ed.labelInput, "Typed in a built-in")
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
check("restore built-in: a selection in a replaced one goes, unsaved", ed.revertButton.enabled == false and ed.labelInput.text == "" and cat.items[1].label == "Typed before restore")
ns.RestoreBuiltInCategories = realRestore
cat.defaultId = nil
ns.data.categories[1] = cat
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
-- a long label (imports allow 60) is not cut by selecting and leaving the item
cat.items[1].label = string.rep("L", 50)
ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("a 50-letter label stays whole", cat.items[1].label == string.rep("L", 50))
-- a favorite made by dragging the selected item onto Favorites follows its action
ns.data.favorites = {}
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
table.insert(ns.data.favorites, cat.items[1].action)
ns.RefreshAll()
typeInto(ed.actionInput, "/salute"); wait(1)
check("a favorite added elsewhere follows the selected item's action", ns.data.favorites[1] == "/salute")
-- an emptied action: the name is still saved, the action kept
typeInto(ed.labelInput, "Named anyway"); typeInto(ed.actionInput, ""); wait(1)
check("emptied action: the name is saved, the action kept", cat.items[1].label == "Named anyway" and cat.items[1].action == "/salute")
ed.actionInput:SetText("/salute")
-- a new item does not take over the favorite of another item with the same action elsewhere
ns.data.favorites = { "/wave" }
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/wave"); wait(3)
local created = cat.items[#cat.items]
check("new item: created", created.action == "/wave")
typeInto(ed.actionInput, "/kneel"); wait(1)
-- the icon picker stays open while a new item is created from the form
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/picked")
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
wait(3)
check("new item: the icon picker stays open when it is created", cat.items[#cat.items].action == "/picked" and CharadesIconPicker.shown)
ns.CloseIconPicker()
table.remove(cat.items); ns.RefreshAll()
-- the category's icon picker stays open when an item is selected
ed.categoryIconButton.scripts.OnClick(ed.categoryIconButton, "LeftButton")
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("the category icon picker stays open when an item is selected", CharadesIconPicker.shown)
ns.CloseIconPicker()
ed.clearButton.scripts.OnClick(ed.clearButton)
-- a new form refused (action taken) blocks a row click
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/kneel")
local itemCount = #cat.items
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
check("new form refused: no other item selected over it", ed.actionInput.text == "/kneel" and ed.labelInput.text == "" and #cat.items == itemCount
    and ed.status.text:find("Not created", 1, true) ~= nil)
-- Edit action on a new form: the typed name goes with the item Done creates
typeInto(ed.actionInput, "")
typeInto(ed.labelInput, "From the window")
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText("/cheer\n/clap")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("new form, Edit action Done: created with the typed name", #cat.items == itemCount + 1 and cat.items[#cat.items].label == "From the window"
    and cat.items[#cat.items].action == "/cheer; /clap")
-- a dialog about the item's category holds the waiting change until it is answered
typeInto(ed.labelInput, "Held")
local catRowNow
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 1 then catRowNow = r end end
popup = nil
local realFindDefault = ns.FindDefaultCategory
ns.FindDefaultCategory = function() return {} end
cat.defaultId = "test-builtin"
ed.resetCategoryButton.scripts.OnClick(ed.resetCategoryButton)
wait(2)
check("Restore dialog open: the change waits", popup and popup.name == "CHARADES_RESET_CATEGORY" and cat.items[#cat.items].label == "From the window")
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnHide()
wait(1)
check("Restore answered No: the held change saves after the pause", cat.items[#cat.items].label == "Held")
-- a new item typed in a category being restored goes with the restore
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/pray")
popup = nil
ed.resetCategoryButton.scripts.OnClick(ed.resetCategoryButton)
wait(3)
check("new form, Restore open: not created meanwhile", popup and popup.name == "CHARADES_RESET_CATEGORY" and cat.items[#cat.items].action ~= "/pray")
local restoredTo
local realReset2 = ns.ResetCategory
ns.ResetCategory = function(index) restoredTo = { title = "Restored", defaultId = "test-builtin", items = { { label = "R", action = "/roar" } } }; ns.data.categories[index] = restoredTo; return true end
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnAccept(nil, popup.data)
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnHide()
wait(3)
check("new form, Restore Yes: the restored category gets no new item", #restoredTo.items == 1 and ed.actionInput.text == "")
ns.ResetCategory = realReset2
ns.data.categories[1] = cat
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
ns.FindDefaultCategory = realFindDefault
cat.defaultId = nil
-- the "?" on a new form with a half-typed action: nothing is created while the window is open
ed.clearButton.scripts.OnClick(ed.clearButton)
local countNow = #cat.items
typeInto(ed.actionInput, "/s")
ed.helpButton.scripts.OnClick(ed.helpButton)
wait(3)
check("\"?\" on a new form: nothing created while open", #cat.items == countNow and CharadesActionEditor.shown)
CharadesActionEditor:Hide()
wait(3)
check("\"?\" closed: the new form waits for the timer again", #cat.items == countNow + 1 and cat.items[#cat.items].action == "/s")
table.remove(cat.items); ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
-- both fields emptied to be typed again: the name stays
local nameKept = cat.items[1].label
typeInto(ed.labelInput, ""); typeInto(ed.actionInput, ""); wait(1)
check("both emptied: the name and the action stay", cat.items[1].label == nameKept and cat.items[1].action ~= "")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a dialog that held nothing does not retry a refused change when it closes
typeInto(ed.actionInput, cat.items[2].action); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
ed.status:SetText("probe")
StaticPopupDialogs.CHARADES_RESET.OnHide(); wait(3)
check("a dialog that held nothing: no retry when it closes", ed.status.text == "probe")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- the selected category's row clicked while its new name waits: the field keeps the new name
local catTitle = cat.title
ed.categoryInput:SetText(catTitle .. " B"); ed.categoryInput.scripts.OnTextChanged(ed.categoryInput, true)
catRow.scripts.OnClick(catRow)
check("own row clicked: the name is saved and stays in the field", cat.title == catTitle .. " B" and ed.categoryInput.text == catTitle .. " B")
cat.title = catTitle; ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- Restore that restores nothing keeps a new item being typed
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/ponder")
local realReset3 = ns.ResetCategory
ns.ResetCategory = function() return false end
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnAccept(nil, cat)
ns.ResetCategory = realReset3
check("Restore that restores nothing: the new form stays", ed.actionInput.text == "/ponder")
-- the Edit action window opened for a selected item does not hold a new item typed later
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
table.remove(cat.items); ns.RefreshAll() -- (the "/ponder" left above, created by that click)
ed.expandButton.scripts.OnClick(ed.expandButton)
ed.clearButton.scripts.OnClick(ed.clearButton)
local countOther = #cat.items
typeInto(ed.actionInput, "/ponder2"); wait(3)
check("window for another item: a new item is created as usual", #cat.items == countOther + 1)
CharadesActionEditor:Hide()
table.remove(cat.items); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- the "?" only raising a window already open (with a draft of its own) holds nothing
SlashCmdList.CHARADES("actions")
CharadesActionEditor.input:SetText("/bow")
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/ponder3")
ed.helpButton.scripts.OnClick(ed.helpButton)
CharadesActionEditor:Hide(); wait(3)
check("\"?\" that only raised the window: a new item is still created", #cat.items == countOther + 1 and cat.items[#cat.items].action == "/ponder3")
table.remove(cat.items); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/ponder")
-- closing the options while the Edit action window waits for a new item: created once it closes
ed.helpButton.scripts.OnClick(ed.helpButton)
local beforeHide = #cat.items
ed:Hide()
check("options closed while the window waits: not created yet", #cat.items == beforeHide)
CharadesActionEditor:Hide(); wait(3)
check("options closed, window closed: the new item is created", #cat.items == beforeHide + 1 and cat.items[#cat.items].action == "/ponder")
table.remove(cat.items)
ns.OpenEditor(); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- Delete on another category's row: that one shows selected while asked; a new item waits
local other = { title = "Other", items = {} }
table.insert(ns.data.categories, 2, other)
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
popup = nil
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 2 then r.delete.scripts.OnClick(r.delete) end end
check("Delete on another row: it shows selected", ed.categoryInput.text == "Other" and popup and popup.name == "CHARADES_DELETE_CATEGORY")
local catCount = #cat.items
typeInto(ed.actionInput, "/cower"); wait(3)
check("Delete asked: a new item typed meanwhile waits for the answer", #other.items == 0 and #cat.items == catCount)
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, popup.data)
closePopup(); wait(3)
check("Delete answered: it goes with the category", ns.data.categories[2] ~= other and #cat.items == catCount and ed.actionInput.text == "")
ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- the Edit action window and a dialog: the new item waits for both
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/s")
local countHeld = #cat.items
ed.helpButton.scripts.OnClick(ed.helpButton)
cat.defaultId = "test-builtin"
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
closePopup(); wait(3)
cat.defaultId = nil
check("two holders: the window still holds after the dialog closes", #cat.items == countHeld)
CharadesActionEditor:Hide(); wait(3)
check("two holders: released when both are gone", #cat.items == countHeld + 1)
table.remove(cat.items); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- a dialog that cannot be shown holds nothing
local realShow = StaticPopup_Show
StaticPopup_Show = function() return nil end
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local labelBefore = cat.items[1].label
typeInto(ed.labelInput, "Not held")
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
wait(1)
check("dialog not shown: the change saves as usual", cat.items[1].label == "Not held")
StaticPopup_Show = realShow
cat.items[1].label = labelBefore; ns.RefreshAll()
-- a dialog about other categories (the built-in ones; this one is own) does not stop saving here
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
typeInto(ed.labelInput, "Saved meanwhile"); wait(1)
check("a dialog about other categories: saving goes on", popup and popup.name == "CHARADES_RESTORE_BUILTIN" and cat.items[1].label == "Saved meanwhile")
cat.defaultId = "test-builtin"
typeInto(ed.labelInput, "Waits"); wait(1)
check("the same dialog, now about this category: it waits", cat.items[1].label == "Saved meanwhile")
cat.defaultId = nil
closePopup()
cat.items[1].label = labelBefore; ns.RefreshAll()
ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- the row's Delete saves the change first; the name field empties with the category
local nameBefore = cat.title
popup = nil
catRowNow.delete.scripts.OnClick(catRowNow.delete)
check("row Delete: the waiting change is saved before the dialog", popup and popup.name == "CHARADES_DELETE_CATEGORY" and cat.items[#cat.items].label == "Held")
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, popup.data)
check("deleted category: the name field empties", ed.categoryInput.text == "" and ed.revertButton.enabled == false)
table.insert(ns.data.categories, 1, cat)
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
check("category name: shown again", ed.categoryInput.text == nameBefore)
local second = { title = "Second", items = {} }
table.insert(ns.data.categories, 2, second)
ns.RefreshAll()
ed.categoryInput:SetText(nameBefore .. " 2"); ed.categoryInput.scripts.OnTextChanged(ed.categoryInput, true)
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 2 then r.up.scripts.OnClick(r.up) end end
check("category name: a name typed is saved before another row's arrow selects that one", cat.title == nameBefore .. " 2" and ed.categoryInput.text == "Second"
    and ns.data.categories[1] == second)
table.remove(ns.data.categories, 1)
ns.RefreshAll()
cat.title = nameBefore
ns.data.favorites = {}
GetTime = realGetTime
ns.data.categories[1] = saved
ns.RefreshAll()
