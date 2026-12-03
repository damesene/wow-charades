-- Favorites in the editor: a selected favorite edits all items with its action, and itself
local realGetTime = GetTime
local now = 15000
GetTime = function() return now end
local savedCategories, savedFavorites = ns.data.categories, ns.data.favorites
local wa = { label = "Wave A", action = "/wave", icon = 136243 }
local da = { label = "Dance A", action = "/dance" }
local ra = { label = "Roar A", action = "/roar" }
local wb = { label = "Hi B", action = "/wave" }
local jc = { label = "Jump C", action = "/jump" }
local sc = { label = "Sit C", action = "/sit" }
local A = { title = "A", items = { wa, da, ra } }
local B = { title = "B", items = { wb } }
local C = { title = "C", items = { jc, sc } }
ns.data.categories = { A, B, C }
ns.data.favorites = { "/wave", "/ghost", "/dance", "/sit" }
ns.OpenEditor()
ns.RefreshAll()
local ed = ns.editor
local function typeInto(input, text) input:SetText(text); input.scripts.OnTextChanged(input, true) end
local function wait(seconds) now = now + seconds; ed.autosaver.scripts.OnUpdate(ed.autosaver, seconds) end
local function row(categoryIndex) for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == categoryIndex then return r end end end
row(0).scripts.OnClick(row(0))
check("favorites: no form until a favorite is selected, no New item", not ed.actionInput.shown and not ed.clearButton.shown)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
check("favorites: a click shows the favorite in the form", ed.actionInput.shown and ed.labelInput.text == "Wave A" and ed.actionInput.text == "/wave"
  and ed.itemRows[1].selected.shown and ed.status.text:find("2 items", 1, true) ~= nil and not ed.clearButton.shown)
typeInto(ed.labelInput, "Waving"); wait(1)
check("favorites: a name goes to all its items", wa.label == "Waving" and wb.label == "Waving" and ed.status.text:find("2 items", 1, true) ~= nil)
typeInto(ed.actionInput, "/wave2"); wait(1)
check("favorites: an action goes to all its items and the favorite, in its place", wa.action == "/wave2" and wb.action == "/wave2" and ns.data.favorites[1] == "/wave2"
  and #ns.data.favorites == 4)
check("favorites: what was not changed stays each item's own", wa.icon == 136243 and (wb.icon or false) == false)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert puts every item and the favorite back", wa.label == "Wave A" and wb.label == "Hi B" and wa.action == "/wave" and wb.action == "/wave"
  and ns.data.favorites[1] == "/wave" and ed.revertButton.enabled == false)
-- refused: an item of another action has it in one of the categories
typeInto(ed.actionInput, "/roar"); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("favorites: refused when a category of its items has the action", wa.action == "/wave" and ed.status.text:find("already in \"A\"", 1, true) ~= nil
  and ed.revertButton.enabled == true)
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: a refused change keeps the favorite selected", ed.actionInput.text == "/roar" and ed.itemRows[1].selected.shown)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- another favorite's action: refused (two favorites do not become one)
typeInto(ed.actionInput, "/sit"); wait(1)
check("favorites: another favorite's action is refused", wa.action == "/wave" and #ns.data.favorites == 4 and ed.status.text:find("already a favorite", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- no icon (right-click) goes to every item, even when the first one had none to lose
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
wa.icon = false; wb.icon = 136243
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "RightButton")
check("favorites: no icon goes to every item", (wb.icon or false) == false)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert brings each item's icon back", wb.icon == 136243 and (wa.icon or false) == false)
wa.icon = 136243; wb.icon = nil
-- a change waits while Restore built-in asks about a category of its items, and goes if they are replaced
A.defaultId = "test-a"
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
typeInto(ed.labelInput, "Held wave")
wait(1)
check("favorites: waits while Restore built-in asks", wa.label == "Wave A")
local realRestore = ns.RestoreBuiltInCategories
ns.RestoreBuiltInCategories = function() A = { title = "A", defaultId = "test-a", items = { { label = "Wave A", action = "/wave" } } }; ns.data.categories[1] = A end
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
closePopup(); wait(1)
ns.RestoreBuiltInCategories = realRestore
check("favorites: its items replaced, the selection goes unsaved", not ed.actionInput.shown and wb.label == "Hi B")
ns.data.categories[1] = { title = "A", items = { wa, da, ra } }; A = ns.data.categories[1]
ns.RefreshAll()
-- a favorite without an item: only its action
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("favorites: without an item only the action shows", ed.actionInput.shown and not ed.labelInput.shown and not ed.itemIconButton.shown
  and ed.status.text:find("no item", 1, true) ~= nil)
typeInto(ed.actionInput, "/ghost2"); wait(1)
check("favorites: without an item, its action changes", ns.data.favorites[2] == "/ghost2")
typeInto(ed.actionInput, "/jump"); wait(1)
check("favorites: another item's action is refused, also without items of its own", ns.data.favorites[2] == "/ghost2" and ed.status.text:find("already in \"C\"", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert takes it back to its old action", ns.data.favorites[2] == "/ghost" and jc.action == "/jump")
-- a pause on a half-typed action that another item has ties nothing: refused, then typed on
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/jump"); wait(1)
typeInto(ed.actionInput, "/jumping"); wait(1)
check("favorites: a pause on another item's action ties nothing", jc.action == "/jump" and wa.action == "/jumping" and wb.action == "/jumping")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a change typed while a dialog asks about a category of its items goes when another favorite is chosen
A.defaultId = "test-a"
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
typeInto(ed.labelInput, "Asked")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: a change held by a dialog waits, and keeps the favorite selected", wa.label == "Wave A" and wb.label == "Hi B"
  and ed.labelInput.text == "Asked" and ed.status.text:find("Waits", 1, true) == 1)
ed.labelInput.scripts.OnEnterPressed(ed.labelInput)
check("favorites: Enter does not save it while the dialog asks", wa.label == "Wave A")
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert waits for the dialog too", ed.labelInput.text == "Asked" and ed.status.text:find("Waits", 1, true) == 1)
closePopup(); wait(1)
check("favorites: answered, it is saved", wa.label == "Asked" and wb.label == "Asked")
ed.revertButton.scripts.OnClick(ed.revertButton)
A.defaultId = nil
-- an item with the favorite's action comes (a restore, an import): the selection goes, the item untouched
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
local arrived = { label = "Ghost C", action = "/ghost", icon = 136243 }
table.insert(C.items, arrived); ns.RefreshAll()
check("favorites: an item with its action arrives, the selection goes", not ed.actionInput.shown and arrived.label == "Ghost C" and arrived.icon == 136243)
table.remove(C.items)
-- a letter typed and deleted again changes no item's name
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, "Wave Ax"); typeInto(ed.labelInput, "Wave A"); wait(1)
check("favorites: the name typed back as it was changes nothing", wa.label == "Wave A" and wb.label == "Hi B")
-- renamed, then the old action becomes a favorite again elsewhere: Revert does what it can, then is off
typeInto(ed.actionInput, "/wave3"); wait(1)
table.insert(ns.data.favorites, "/wave"); ns.RefreshAll()
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: a partial Revert keeps the action, says why, and is off", wa.action == "/wave3" and wb.action == "/wave3" and ed.revertButton.enabled == false
  and ed.status.text:find("another favorite", 1, true) ~= nil)
wa.action, wb.action = "/wave", "/wave"
table.remove(ns.data.favorites)
for i, v in ipairs(ns.data.favorites) do if v == "/wave3" then ns.data.favorites[i] = "/wave" end end
ns.RefreshAll()
-- another item becomes the first (categories reordered): nothing is saved, Revert stays off
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ns.data.categories[1], ns.data.categories[2] = ns.data.categories[2], ns.data.categories[1]
ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: a reorder saves nothing into its items", wa.label == "Wave A" and wb.label == "Hi B" and wb.icon == nil)
ns.data.categories[1], ns.data.categories[2] = ns.data.categories[2], ns.data.categories[1]
ns.RefreshAll()
-- Done after selecting another favorite and coming back
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
CharadesActionEditor.input:SetText("/dance")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done works for the same favorite selected again", not CharadesActionEditor.shown)
-- another profile with the same favorite (no items): the selection goes
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
local profileData = ns.data
ns.data = { version = profileData.version, categories = {}, favorites = { "/wave", "/ghost", "/dance", "/sit" }, recent = {} }
ns.RefreshAll()
check("favorites: another profile, the selection goes", not ed.actionInput.shown)
ns.data = profileData
ns.RefreshAll()
-- a category deleted while a favorite is selected: one with no items there stays, with Revert
local D = { title = "D", items = { { label = "Other D", action = "/other" } } }
table.insert(ns.data.categories, D); ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
typeInto(ed.labelInput, "Dance kept"); wait(1)
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, D); closePopup()
check("favorites: another category deleted, the selection stays", ed.actionInput.shown and ed.labelInput.text == "Dance kept" and ed.revertButton.enabled == true)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: and Revert still works", da.label == "Dance A")
-- one with items in the deleted category goes, unsaved
local E = { title = "E", items = { { label = "Dance E", action = "/dance" } } }
table.insert(ns.data.categories, E); ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
typeInto(ed.labelInput, "Not saved")
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, E); closePopup(); wait(1)
check("favorites: its category deleted, the selection goes unsaved", not ed.actionInput.shown and da.label == "Dance A")
-- Revert when another item has the old action now: the action stays
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
typeInto(ed.actionInput, "/dance9"); wait(1)
table.insert(C.items, { label = "Dance C", action = "/dance" }); ns.RefreshAll()
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert does not tie another item with the old action", da.action == "/dance9" and ed.status.text:find("action stays", 1, true) ~= nil)
table.remove(C.items); da.action = "/dance"
for i, v in ipairs(ns.data.favorites) do if v == "/dance9" then ns.data.favorites[i] = "/dance" end end
ns.RefreshAll()
-- Done for a favorite removed meanwhile says so
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
ns.ToggleFavorite("/dance"); ns.RefreshAll()
CharadesActionEditor.input:SetText("/dance")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done for a removed favorite says it is gone", CharadesActionEditor.shown and CharadesActionEditor.hint.text:find("not selected any more", 1, true) ~= nil)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
table.insert(ns.data.favorites, 3, "/dance"); ns.RefreshAll()
-- Done while a dialog asks about a category of its items: refused, the field stays, Cancel leaves nothing waiting
A.defaultId = "test-a"
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
CharadesActionEditor.input:SetText("/cheer")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done while a dialog asks is refused, the field stays", CharadesActionEditor.shown and ed.actionInput.text == "/wave"
  and CharadesActionEditor.hint.text:find("answer it", 1, true) ~= nil)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
closePopup(); wait(1)
check("favorites: cancelled, nothing is saved after the answer", wa.action == "/wave")
A.defaultId = nil
-- deleting the only category with an action: a favorite's waiting change to it is saved after
local F = { title = "F", items = { { label = "Free F", action = "/free" } } }
table.insert(ns.data.categories, F); ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/free")
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, F); closePopup()
check("favorites: an action only the deleted category had is taken", wa.action == "/free" and wb.action == "/free")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- the icon picker closes when another favorite is selected
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
local pickerOpen = CharadesIconPicker and CharadesIconPicker.shown
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: the icon picker closes on another selection", pickerOpen and not CharadesIconPicker.shown)
-- an emptied name: each item keeps its own, the field shows it again, the status says why
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, ""); wait(1)
check("favorites: an emptied name keeps each item's own and says so, the field stays empty while typing", wa.label == "Wave A" and wb.label == "Hi B"
  and ed.labelInput.text == "" and ed.status.text:find("cannot be empty", 1, true) ~= nil)
ed.labelInput.scripts.OnEditFocusLost(ed.labelInput)
check("favorites: left empty, the field shows the name again", ed.labelInput.text == "Wave A")
-- an emptied name with another change: saved, and it says the names stay
typeInto(ed.labelInput, ""); ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "RightButton")
check("favorites: an emptied name with another change says the names stay", (wa.icon or false) == false and wa.label == "Wave A" and ed.status.text:find("keeps its own", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- deleting the row of a favorite whose change is refused: it stays, with the reason
typeInto(ed.actionInput, "/roar"); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
local rowCount = #ns.data.favorites
ed.itemRows[1].deleteButton.scripts.OnClick(ed.itemRows[1].deleteButton)
check("favorites: a refused change keeps its favorite from being removed", #ns.data.favorites == rowCount and ed.status.text:find("already in", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a favorite's change typed before Restore built-in is saved before the question
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, "Before restore")
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
check("favorites: Restore built-in saves a favorite's change first", wb.label == "Before restore" and popup and popup.name == "CHARADES_RESTORE_BUILTIN")
closePopup()
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a favorite listed twice (an import): every entry follows
table.insert(ns.data.favorites, "/wave"); ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/wave4"); wait(1)
check("favorites: listed twice, both entries follow", ns.data.favorites[1] == "/wave4" and ns.data.favorites[#ns.data.favorites] == "/wave4")
ed.revertButton.scripts.OnClick(ed.revertButton)
table.remove(ns.data.favorites); ns.RefreshAll()
-- Edit action Done edits the favorite
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText("/dance\n/cheer")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done in Edit action saves into the favorite and its item", da.action == "/dance; /cheer" and ns.data.favorites[3] == "/dance; /cheer")
-- a change still waiting is saved when another category is selected
typeInto(ed.labelInput, "Dancing")
row(1).scripts.OnClick(row(1))
check("favorites: a waiting change is saved before leaving Favorites", da.label == "Dancing")
-- a category's icon picker closes when Favorites is chosen
ed.categoryIconButton.scripts.OnClick(ed.categoryIconButton, "LeftButton")
local categoryPicker = CharadesIconPicker and CharadesIconPicker.shown
row(0).scripts.OnClick(row(0))
check("favorites: a category's icon picker closes in Favorites", categoryPicker and not CharadesIconPicker.shown)
-- deleting one entry of a favorite listed twice keeps the selection
table.insert(ns.data.favorites, "/wave"); ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local duplicate = ed.itemRows[#ns.data.favorites]
duplicate.deleteButton.scripts.OnClick(duplicate.deleteButton)
check("favorites: one of two entries removed, the selection stays", #ns.data.favorites == 4 and ed.actionInput.shown and ed.actionInput.text == "/wave"
  and ed.itemRows[1].selected.shown)
-- Revert when its items changed meanwhile: nothing is reverted, the selection goes
typeInto(ed.labelInput, "Unsaved")
local newcomer = { label = "New C", action = "/wave" }
table.insert(C.items, newcomer)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert after its items changed reverts nothing", not ed.actionInput.shown and wa.label == "Wave A" and newcomer.label == "New C"
  and ed.status.text:find("nothing was reverted", 1, true) ~= nil)
table.remove(C.items); ns.RefreshAll()
-- removed elsewhere while selected: the form empties
row(0).scripts.OnClick(row(0))
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ns.ToggleFavorite("/wave"); ns.RefreshAll()
check("favorites: removed elsewhere, the form empties", not ed.actionInput.shown and ed.revertButton.enabled == false)
-- removing the selected favorite here: its items stay, what was typed for them is saved
local sitRow = ed.itemRows[IndexOfList(ns.data.favorites, "/sit")]
sitRow.scripts.OnClick(sitRow, "LeftButton")
local selectedAction = ed.actionInput.text
typeInto(ed.labelInput, "Kept too")
sitRow.deleteButton.scripts.OnClick(sitRow.deleteButton)
wait(1)
local labelled = false
for _, c in ipairs(ns.data.categories) do for _, it in ipairs(c.items) do if it.action == selectedAction and it.label == "Kept too" then labelled = true end end end
check("favorites: the selected one removed, its items keep what was typed", IndexOfList(ns.data.favorites, selectedAction) == nil and not ed.actionInput.shown and labelled)
ns.data.categories, ns.data.favorites = savedCategories, savedFavorites
GetTime = realGetTime
ns.RefreshAll()
