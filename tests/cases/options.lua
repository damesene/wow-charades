-- The options: editor drag and drop, profiles, key bindings, modes, themes, Restore

-- drag and drop in the editor
local function rowCenter(row, upper) local top, bottom = row:GetTop(), row:GetBottom(); return (row:GetLeft() + row:GetRight()) / 2, upper and (top - 3) or (bottom + 3) end
local function dragTo(src, x, y) src.scripts.OnDragStart(src); cursor = { x, y }; ed.scripts.OnUpdate(ed); src.scripts.OnDragStop(src) end
ed.categoryRows[3].scripts.OnClick(ed.categoryRows[3]) -- Moje
local moje = ns.data.categories[2]
local savedMoje, savedGreet, savedFav = {}, {}, {}
for i, v in ipairs(moje.items) do savedMoje[i] = v end
for i, v in ipairs(ns.data.categories[1].items) do savedGreet[i] = v end
for i, v in ipairs(ns.data.favorites) do savedFav[i] = v end
local a1, a2, a3 = moje.items[1].action, moje.items[2].action, moje.items[3].action
local tx, ty = rowCenter(ed.itemRows[3], false)
dragTo(ed.itemRows[1], tx, ty)
check("drag reorder items", moje.items[1].action == a2 and moje.items[2].action == a3 and moje.items[3].action == a1)
local gx, gy = rowCenter(ed.categoryRows[2], true)
local movedAction = moje.items[1].action
dragTo(ed.itemRows[1], gx, gy)
check("drag item to other category", ns.data.categories[1].items[#ns.data.categories[1].items].action == movedAction and moje.items[1].action ~= movedAction)
local fx, fy = rowCenter(ed.categoryRows[1], true)
local favAction = moje.items[1].action
local wasFav = ns.IsFavorite(favAction)
dragTo(ed.itemRows[1], fx, fy)
check("drag item to favorites", wasFav or ns.IsFavorite(favAction))
local cx2, cy2 = rowCenter(ed.categoryRows[2], true)
dragTo(ed.categoryRows[3], cx2, cy2)
check("drag reorder categories", ns.data.categories[1] == moje and state_ok ~= false)
check("selection follows category", ed.listTitle.text == "Moje")
dragTo(ed.itemRows[1], 5000, 5000)
check("drop outside cancels", ns.data.categories[1] == moje)
-- move Moje back to position 2 for the rest of the tests
local bx, by = rowCenter(ed.categoryRows[3], false)
dragTo(ed.categoryRows[2], bx, by)
check("drag category down", ns.data.categories[2] == moje)
moje.items = savedMoje; ns.data.categories[1].items = savedGreet; ns.data.favorites = savedFav; ns.RefreshAll()

-- icon search in "All": file IDs only
GetMacroIcons = function(t) for _, id in ipairs({ 136000, 136001, 237000, 999 }) do table.insert(t, id) end end
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
local allTab
for _, w in ipairs(all) do if w.text == "All" then allTab = w end end
allTab.scripts.OnClick(allTab)
local function visibleCells() local n = 0 for _, w in ipairs(all) do if rawget(w, "texture") and rawget(w, "icon") ~= nil and w.shown and rawget(w, "parent") == CharadesIconPicker then n = n + 1 end end return n end
CharadesIconPicker.search:SetText("")
check("all tab lists ids", visibleCells() == 4)
CharadesIconPicker.search:SetText("1360")
check("all tab numeric search", visibleCells() == 2)
CharadesIconPicker.search:SetText("sleep")
check("all tab text falls back to game icons", visibleCells() >= 1 and CharadesIconPicker.info.text:find("Game icons") ~= nil)
local gameTab
for _, w in ipairs(all) do if w.text == "Game" then gameTab = w end end
gameTab.scripts.OnClick(gameTab)
CharadesIconPicker.search:SetText("")
check("game tab has thousands", CharadesIconPicker.info.text:match("^(%d+)") and tonumber(CharadesIconPicker.info.text:match("^(%d+)")) > 4000)
CharadesIconPicker.search:SetText("food")
local foodCount = tonumber(CharadesIconPicker.info.text:match("^(%d+)"))
check("game search by word", foodCount and foodCount > 20)
CharadesIconPicker.search:SetText("misc food 1")
check("game search multiple words", tonumber(CharadesIconPicker.info.text:match("^(%d+)")) < foodCount)
CharadesIconPicker:Hide()

-- profiles
local profileDropdown = ns.generalPage.profileDropdown
pick(profileDropdown, "CHARACTER")
check("own profile copied", ns.data ~= CharadesDB.shared and #ns.data.categories[2].items == 5)
table.remove(ns.data.categories, 1)
check("isolated", #CharadesDB.shared.categories == #ns.data.categories + 1)
pick(profileDropdown, "SHARED")
check("back to shared", ns.data == CharadesDB.shared and CharadesCharDB.data ~= nil)

-- export/import roundtrip
local text = ns.ExportData(ns.data)
local back = ns.ImportData(text)
check("export is JSON", text:sub(1, 1) == "{" and text:find('"format": "charades"', 1, true) ~= nil and text:find("\n", 1, true) ~= nil)
check("export has no raw pipes", text:find("|", 1, true) == nil)
-- a pipe typed into an edit box comes back doubled
local piped = ns.ImportData((text:gsub('"format"', '"format"')):gsub("\\u007c", "||"))
check("import tolerates doubled pipes", piped ~= nil)
check("old CHARADES1 format is rejected", ns.ImportData("CHARADES1:Q0hBUkFERVM=") == nil)
check("icon roundtrip", back and back.categories[2].items[4].icon == "@sleep" and back.categories[2].items[5].icon == 12345 and back.categories[1].icon == "@group" and back.categories[2].icon == false)
check("roundtrip", back and #back.categories == #ns.data.categories and back.categories[2].items[3].action == ns.data.categories[2].items[3].action and back.favorites[2] == "Ahoj" and back.categories[1].defaultId == "greetings")
local bad, msg = ns.ImportData("hello"); check("bad import", bad == nil and msg ~= nil)
ns.ShowImport(); CharadesTransfer.input:SetText(text)
-- find import button
local importBtn
for _, w in ipairs(all) do if w.text == "Import" then importBtn = w end end
importBtn.scripts.OnClick(importBtn)
check("import popup", popup and popup.name == "CHARADES_IMPORT")
StaticPopupDialogs.CHARADES_IMPORT.OnAccept(nil, popup.data)
check("import applied", ns.data == CharadesDB.shared and ns.data.categories[2].items[3] ~= nil)

-- reset
StaticPopupDialogs.CHARADES_RESET.OnAccept()
check("reset", #ns.data.categories == 6 and ns.data.favorites[1] == "/sit" and ns.data.categories[1].title == "Social" and ns.data.categories[3].title == "Rest" and #ns.data.categories[3].items == 6)
-- fresh install
CharadesDB = nil; CharadesCharDB = nil; ns.InitDatabase()
check("fresh defaults", #ns.data.categories == 6 and ns.data.categories[2].items[1].action == "/dance" and ns.data.version == 11 and ns.data.categories[2].items[1].label == "Dance" and ns.data.categories[2].items[1].icon == "@dance")
local defaultPlaces = {}
for _, c in ipairs(ns.data.categories) do defaultPlaces[c.defaultId] = c.wheelAngle end
check("fresh defaults have their wheel places", defaultPlaces.signals == 300 and defaultPlaces.reactions == 285 and defaultPlaces.greetings == 60 and defaultPlaces.moods == 75 and defaultPlaces.other == 90 and defaultPlaces.shortcuts == 180)
-- v3 data gets default icons once, but keeps removed ones removed afterwards
CharadesDB = { shared = { version = 3, favorites = {}, categories = { { title = "Nálady", defaultId = "moods", items = { { label = "T", action = "/dance" }, { label = "X", action = "/custom" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("v3 -> v7 icons", ns.data.categories[1].items[1].icon == "@dance" and ns.data.categories[1].items[2].icon == nil and ns.data.version == 11)
check("custom label kept", ns.data.categories[1].items[1].label == "T" and ns.data.categories[1].title == "Moods")
ns.data.categories[1].items[1].icon = false; ns.InitDatabase()
check("removed icon stays removed", ns.data.categories[1].items[1].icon == false)
-- v5 data: unchanged old game icons become bundled icons, changed ones stay
CharadesDB = { shared = { version = 5, favorites = {}, categories = { { title = "Moods", defaultId = "moods", icon = "Spell_Shadow_Charm", items = { { label = "Dance", action = "/dance", icon = "Spell_Nature_Lightning" }, { label = "Cry", action = "/cry", icon = "INV_Misc_Fish_02" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
local m = ns.data.categories[1]
check("v5 -> v6 icon upgrade", m.icon == "@smile" and m.items[1].icon == "@dance" and m.items[2].icon == "INV_Misc_Fish_02")
-- v6 data: new categories and new items are added, user's own items and deletions elsewhere stay
CharadesDB = { shared = { version = 6, favorites = {}, categories = {
  { title = "Greetings", defaultId = "greetings", items = { { label = "Wave", action = "/wave" }, { label = "Hi!", action = "/hello" } } },
  { title = "Mine", items = { { label = "X", action = "/x" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
local g = ns.data.categories[1]
local actions = {}
for _, item in ipairs(g.items) do actions[#actions + 1] = item.action end
check("v7 adds new items once", #g.items == 3 and g.items[2].label == "Hi!" and actions[3] == "/curtsey")
check("v7 adds new categories", #ns.data.categories == 4 and ns.data.categories[3].defaultId == "reactions" and ns.data.categories[4].defaultId == "signals" and ns.data.categories[4].collapsed == true)
check("v7 does not re-add other/moods", ns.data.categories[2].title == "Mine")
ns.InitDatabase(); check("v7 idempotent", #ns.data.categories[1].items == 3 and #ns.data.categories == 4)
check("bundled icon path", ns.IconPath("@wave") == "Interface\\AddOns\\Charades\\Icons\\wave")
-- key bindings page
check("subcategory registered", subpage ~= nil)
local generalChecks = 0
for _, w in ipairs(all) do if rawget(w, "parent") == ns.generalPage and rawget(w, "get") then generalChecks = generalChecks + 1 end end
check("general page has 9 on/off options", generalChecks == 9)
ns.generalPage:Show()
local hideCheck
for _, w in ipairs(all) do if rawget(w, "parent") == ns.generalPage and rawget(w, "get") and w.get() == false and w.checked == false then hideCheck = w end end
check("general page shows current values", hideCheck ~= nil)
subpage:Show()
local wheelBtn
for _, w in ipairs(all) do if rawget(w, "command") == "CHARADES_WHEEL" and w.slot == 1 then wheelBtn = w end end
SetBinding("G", "SOMETHING_ELSE"); _G.BINDING_NAME_SOMETHING_ELSE = "Other thing"
GetCurrentKeyBoardFocus = function() return nil end
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
local catcherFrame = CharadesKeyCatcher
check("capture overlay shown", catcherFrame and catcherFrame.shown and wheelBtn.text:find("Waiting") ~= nil)
catcherFrame.scripts.OnKeyDown(catcherFrame, "LSHIFT")
mods.shift = true; catcherFrame.scripts.OnKeyDown(catcherFrame, "G"); mods.shift = false
check("binding set with modifier", bindings["SHIFT-G"] == "CHARADES_WHEEL" and saved == 1 and wheelBtn.text == "SHIFT-G" and not catcherFrame.shown)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "G")
check("rebinding replaces and reports", bindings["G"] == "CHARADES_WHEEL" and bindings["SHIFT-G"] == nil and subpage.status.text:find("Other thing") ~= nil)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "ESCAPE")
check("escape cancels", bindings["G"] == "CHARADES_WHEEL" and wheelBtn.text == "G" and not catcherFrame.shown)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnMouseDown(catcherFrame, "Button4")
check("mouse button", bindings["BUTTON4"] == "CHARADES_WHEEL")
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnMouseDown(catcherFrame, "LeftButton")
check("left click cancels", not catcherFrame.shown and bindings["BUTTON4"] == "CHARADES_WHEEL")
wheelBtn.scripts.OnClick(wheelBtn, "RightButton")
check("right-click clears", GetBindingKey("CHARADES_WHEEL") == nil and wheelBtn.text:find("Not bound") ~= nil)
-- Key 2: a second key next to the first, each slot on its own
do
local wheelBtn2
for _, w in ipairs(all) do if rawget(w, "command") == "CHARADES_WHEEL" and w.slot == 2 then wheelBtn2 = w end end
check("two key columns per action", wheelBtn2 ~= nil)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F5")
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton")
check("Key 2 waits on its own", wheelBtn2.text:find("Waiting") ~= nil and wheelBtn.text == "F5" and catcherFrame.title.text:find("Key 2") ~= nil)
catcherFrame.scripts.OnKeyDown(catcherFrame, "F6")
local k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("Key 2 adds a second key, Key 1 stays", k1 == "F5" and k2 == "F6" and wheelBtn.text == "F5" and wheelBtn2.text == "F6")
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F7")
k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("changing Key 1 keeps Key 2", k1 == "F7" and k2 == "F6" and bindings["F5"] == nil)
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F7")
k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("Key 1's key pressed for Key 2 moves there", k1 == "F7" and k2 == nil)
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F8")
wheelBtn.scripts.OnClick(wheelBtn, "RightButton")
k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("right-click on Key 1 removes only it, Key 2 stays in Key 2", k1 == "F8" and k2 == nil and wheelBtn2.text == "F8" and wheelBtn.text:find("Not bound") ~= nil)
wheelBtn2.scripts.OnClick(wheelBtn2, "RightButton")
-- Key 2 set while Key 1 is empty stays Key 2
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F9")
check("Key 2 set with Key 1 empty stays in Key 2", wheelBtn2.text == "F9" and wheelBtn.text:find("Not bound") ~= nil and bindings["F9"] == "CHARADES_WHEEL")
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F10")
check("then Key 1 fills Key 1", wheelBtn.text == "F10" and wheelBtn2.text == "F9")
wheelBtn.scripts.OnClick(wheelBtn, "RightButton"); wheelBtn2.scripts.OnClick(wheelBtn2, "RightButton")
-- a gamepad button the game uses as Shift (LT): never bound alone, the page says why
cvars.GamePadEmulateShift = "PADLTRIGGER"
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
catcherFrame.scripts.OnGamePadButtonDown(catcherFrame, "PADLTRIGGER")
check("a gamepad Shift alone is not bound, the page says why", bindings["PADLTRIGGER"] == nil and catcherFrame.shown
    and catcherFrame.hint.text:find("is Shift for the gamepad", 1, true) ~= nil)
catcherFrame.scripts.OnKeyDown(catcherFrame, "PADLTRIGGER")
check("nor when the client sends it as a key", bindings["PADLTRIGGER"] == nil and catcherFrame.shown)
catcherFrame.scripts.OnKeyDown(catcherFrame, "ESCAPE")
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
check("the next wait starts with the usual hint", catcherFrame.hint.text:find("Press a key", 1, true) ~= nil)
catcherFrame.scripts.OnKeyDown(catcherFrame, "ESCAPE")
cvars.GamePadEmulateShift = nil
-- a client that lists an action's keys in another order than they were bound (here: Z to A):
-- the page keeps each key in the slot it was put in
local listedInOrder = GetBindingKey
GetBindingKey = function(action)
  local keys = { listedInOrder(action) }
  table.sort(keys, function(a, b) return a > b end)
  return keys[1], keys[2]
end
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F5")
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F6")
check("Key 2 stays Key 2 whatever order the game lists the keys in", wheelBtn.text == "F5" and wheelBtn2.text == "F6")
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F4")
check("changing Key 2 again leaves Key 1 alone", wheelBtn.text == "F5" and wheelBtn2.text == "F4"
    and bindings["F5"] == "CHARADES_WHEEL" and bindings["F4"] == "CHARADES_WHEEL" and bindings["F6"] == nil)
wheelBtn2.scripts.OnClick(wheelBtn2, "RightButton")
check("right-click on Key 2 removes only it", wheelBtn.text == "F5" and wheelBtn2.text:find("Not bound") ~= nil and bindings["F4"] == nil)
wheelBtn.scripts.OnClick(wheelBtn, "RightButton")
GetBindingKey = listedInOrder
end
InCombatLockdown = function() return true end
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
check("combat refused", subpage.status.text:find("combat") ~= nil)
InCombatLockdown = function() return inCombat end
-- Sequences waiting for you: /queue, Continue, Cancel, the sequence panel
ns.CancelSequence()
timers = {}
local panelS = CharadesSequencePanel
ns.db.sequencePanel = "NEEDED"
ns.RunAction("/dance; /wait 1; /bow")
check("When needed: hidden for emotes only", not panelS.shown)
ns.CancelSequence()

ns.RunAction("/wave; /queue /bow; /queue Bye")
check("/queue: the first step runs", last() == "EMOTE:WAVE")
check("When needed: shown from the start when a step will wait", panelS.shown and panelS.title.text ~= "")
check("/queue: no timer runs it", ns.GetSequence().steps[2].status == "waiting")
timers[#timers].fn()
check("/queue: an emote waits for you too", ns.GetSequence().steps[2].status == "ready" and last() == "EMOTE:WAVE" and panelS.state.text == "Waiting for you")
check("panel shows the waiting step", panelS.continue.shown and panelS.continue.action == "/bow" and panelS.continue.enabled == true)
panelS.continue.scripts.OnClick(panelS.continue, "LeftButton")
check("Continue runs the waiting emote", last() == "EMOTE:BOW" and ns.GetSequence().index == 3)
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
check("Continue key clicks the secure button", overrides["F9"] ~= nil and overrides["F9"].name == "CharadesSecureKeys" and overrides["F9"].button == "Continue")
secureClick(CharadesSecureKeys, "Continue")
check("Continue before the pause ends sends the chat at once", last() == "MACRO:/s Bye" and ns.GetSequence().done)
check("When needed: hidden once nothing waits", not panelS.shown)
SetBinding("F9"); ns.UpdateSecureKeys()

-- using the same action again continues it; the panel's Continue is covered for chat text
ns.RunAction("/wave; /queue Hello there")
timers[#timers].fn()
ns.RunAction("/wave; /queue Hello there")
check("using the action again continues (insecure: chat needs a click)", ns.GetSequence().steps[2].note == "needs a click or key")
panelS.continue.scripts.OnEnter(panelS.continue)
check("the panel's Continue gets the secure button", CharadesSecureOverlay.shown and CharadesSecureOverlay.owner == panelS.continue)
secureClick(CharadesSecureOverlay, "LeftButton")
check("Continue through the secure button sends the chat", last() == "MACRO:/s Hello there" and ns.GetSequence().done)
CharadesSecureOverlay.scripts.OnLeave(CharadesSecureOverlay)

-- the tooltip of Continue goes away with the button after the last step
local tooltipOwner
GameTooltip.SetOwner = function(self, owner) tooltipOwner = owner; self.shown = true end
GameTooltip.IsOwned = function(self, widget) return tooltipOwner == widget end
GameTooltip.Hide = function(self) self.shown = false; tooltipOwner = nil end
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
panelS.continue.scripts.OnEnter(panelS.continue)
check("Continue shows its tooltip", GameTooltip.shown and tooltipOwner == panelS.continue)
panelS.continue.scripts.OnClick(panelS.continue, "LeftButton")
check("the tooltip hides with the button after the last step", not GameTooltip.shown)
CharadesSecureOverlay.scripts.OnLeave(CharadesSecureOverlay)

-- Cancel
ns.RunAction("/wave; /queue /bow; /dance")
panelS.cancel.scripts.OnClick(panelS.cancel)
check("Cancel stops the sequence", ns.GetSequence() == nil and not panelS.shown)
Charades_CancelSequence()

-- the other modes
ns.db.sequencePanel = "RUNNING"
ns.RunAction("/dance; /wait 1; /bow")
check("While running: shown for emotes too", panelS.shown and panelS.state.text == "Running")
timers[#timers].fn()
check("While running: Done stays for a moment", panelS.shown and panelS.state.text == "Done")
ns.CancelSequence()
check("While running: hidden when nothing runs", not panelS.shown)
ns.db.sequencePanel = "ALWAYS"; ns.RefreshSequencePanel()
check("Always: one line when idle", panelS.shown and panelS.state.text == "Idle" and not panelS.continue.shown)
ns.db.sequencePanel = "NEEDED"; ns.RefreshSequencePanel()

-- General page: mode button and sound
local general3 = ns.generalPage
general3.scripts.OnShow(general3)
check("mode dropdown shows When needed", general3.sequencePanelDropdown.text.text == "When needed")
pick(general3.sequencePanelDropdown, "RUNNING")
check("mode switches to While running", ns.db.sequencePanel == "RUNNING")
pick(general3.sequencePanelDropdown, "NEEDED")
check("mode back to When needed", ns.db.sequencePanel == "NEEDED")
local played = 0
PlaySound = function() played = played + 1 end
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
check("a soft sound when a step waits", played == 1)
ns.db.sequenceSound = false
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
check("no sound when turned off", played == 1)
ns.db.sequenceSound = true; ns.CancelSequence(); PlaySound = nil

-- moving the panel while arranging; it is kept from the nearest corner; Reset layout resets it
ns.ArrangeWheel()
check("arranging shows the panel with an example", panelS.shown and panelS.title.text == "Example" and panelS.moveHint.shown)
rawset(panelS, "px", -990); rawset(panelS, "py", 0)
panelS.scripts.OnDragStop(panelS)
local pos = ns.db.sequencePanelPosition
check("position kept from the top left corner", pos and pos.point == "TOPLEFT" and pos.x == 10 and pos.y == 1000 - 1080)
rawset(panelS, "px", 900); rawset(panelS, "py", -900)
panelS.scripts.OnDragStop(panelS)
pos = ns.db.sequencePanelPosition
check("position kept from the bottom right corner", pos and pos.point == "BOTTOMRIGHT")
CharadesWheel.arrangeBar.reset.scripts.OnClick(CharadesWheel.arrangeBar.reset)
check("Reset layout resets the panel position", ns.db.sequencePanelPosition == nil)
CharadesWheel:Hide()
check("after arranging the panel hides again", not panelS.shown)

-- themes: the wheel and the sequence panel take the look of the chosen theme
local general4 = ns.generalPage
general4.scripts.OnShow(general4)
check("Modern is the default theme", general4.themeDropdown.text.text == "Modern" and ns.Theme().name == "Modern")
pick(general4.themeDropdown, "BLIZZARD")
check("theme switches to Blizzard", ns.db.theme == "BLIZZARD" and general4.themeDropdown.text.text == "Blizzard")
cursor = { 500, 400 }; Charades_Wheel("down"); CharadesWheel:Hide()
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
pick(general4.themeDropdown, "MODERN")
check("theme switches to Modern", ns.db.theme == "MODERN")
cursor = { 500, 400 }; Charades_Wheel("down")
local favNodeM
for _, w in ipairs(all) do if rawget(w, "index") == 1 and rawget(w, "parent") == CharadesWheel and w.shown then favNodeM = w end end
local otherStripe = false
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and rawget(w, "index") and rawget(w, "index") ~= 1 and w.shown and rawget(w, "stripe") and w.stripe.shown then otherStripe = true end end
check("Modern: the open category has the blue stripe", favNodeM.stripe.shown and not otherStripe)
CharadesWheel:Hide()
panelS.continue.scripts.OnMouseDown(panelS.continue); panelS.continue.scripts.OnMouseUp(panelS.continue)
pick(general4.themeDropdown, "CLASSIC")
check("theme to Classic", ns.db.theme == "CLASSIC")
pick(general4.themeDropdown, "MODERN")
ns.CancelSequence()
ns.db.theme = "NOPE"
check("an unknown theme falls back to Modern", ns.Theme().name == "Modern")
ns.db.theme = "MODERN"

do
-- icon picker: a scroll bar when the icons do not fit
ns.OpenIconPicker(UIParent, function() end)
local pickerFrame = CharadesIconPicker
pickerFrame.search:SetText("")
local bar = pickerFrame.scrollBar
check("icon picker shows a scroll bar", bar.shown and bar.thumb.h ~= nil)
local firstBefore = pickerFrame.cells[1].icon
cursor = { 500, -5000 }
bar.scripts.OnMouseDown(bar)
check("clicking the track below the thumb pages down", pickerFrame.cells[1].icon ~= firstBefore)
cursor = { 500, 5000 }
bar.scripts.OnMouseDown(bar)
check("clicking above the thumb pages back up", pickerFrame.cells[1].icon == firstBefore)
pickerFrame.scripts.OnMouseWheel(pickerFrame, -1)
check("the mouse wheel still scrolls", pickerFrame.cells[1].icon ~= firstBefore)
pickerFrame.search:SetText("sleep")
check("no scroll bar when the icons fit", not bar.shown)
pickerFrame:Hide()

-- editor: move and delete buttons in the category rows
ns.OpenEditor()
local rowsE = ns.editor.categoryRows
check("Favorites row has no move or delete buttons", not rowsE[1].up.shown and not rowsE[1].delete.shown)
check("category rows have them", rowsE[2].up.shown and rowsE[2].down.shown and rowsE[2].delete.shown)
local firstTitle, secondTitle = ns.data.categories[1].title, ns.data.categories[2].title
rowsE[2].down.scripts.OnClick(rowsE[2].down)
check("down moves the category", ns.data.categories[1].title == secondTitle and ns.data.categories[2].title == firstTitle)
rowsE[3].up.scripts.OnClick(rowsE[3].up)
check("up moves it back", ns.data.categories[1].title == firstTitle)
popup = nil
rowsE[2].delete.scripts.OnClick(rowsE[2].delete)
check("delete asks first", popup and popup.name == "CHARADES_DELETE_CATEGORY" and popup.data == ns.data.categories[1])

-- Restore sits in the item list header, only for built-in categories
local restoreButton = ns.editor.resetCategoryButton
local function selectCategoryNamed(title)
  for _, row in ipairs(ns.editor.categoryRows) do
    if row.shown and row.categoryIndex and row.categoryIndex > 0 and ns.data.categories[row.categoryIndex].title == title then row.scripts.OnClick(row) end
  end
end
ns.editor.categoryRows[1].scripts.OnClick(ns.editor.categoryRows[1])
check("no Restore for Favorites", not restoreButton.shown)
local builtIn, custom
for _, c in ipairs(ns.data.categories) do if c.defaultId and ns.FindDefaultCategory(c.defaultId) then builtIn = builtIn or c.title elseif not c.defaultId then custom = custom or c.title end end
selectCategoryNamed(builtIn)
check("Restore shown for a built-in category", restoreButton.shown)
selectCategoryNamed(custom)
check("no Restore for an own category", not restoreButton.shown)

-- editor: the category name field, New and Rename
ns.OpenEditor()
local edU = ns.editor
local function categoryRow(title)
  for _, row in ipairs(edU.categoryRows) do
    if row.shown and row.categoryIndex and row.categoryIndex > 0 and ns.data.categories[row.categoryIndex] and ns.data.categories[row.categoryIndex].title == title then return row end
  end
end
local someTitle = ns.data.categories[2].title
categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
check("selecting a category fills its name", edU.categoryInput.text == someTitle)
edU.categoryInput:SetText(someTitle .. " X"); edU.categoryInput.scripts.OnEnterPressed(edU.categoryInput)
check("Enter renames the selected category", ns.data.categories[2].title == someTitle .. " X")
ns.data.categories[2].title = someTitle
local countBefore = #ns.data.categories
categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
for _, w in ipairs(all) do if rawget(w, "parent") == edU and w.text == "New" and w.scripts.OnClick then w.scripts.OnClick(w) end end
check("New with the selected name in the field makes \"New category\"", #ns.data.categories == countBefore + 1 and ns.data.categories[#ns.data.categories].title == "New category")
table.remove(ns.data.categories); ns.RefreshAll()
-- the name saves itself: shortly after typing, when the field is left, before another category
do
  local realGetTime = GetTime
  local now = 13000
  GetTime = function() return now end
  local function typeName(text) edU.categoryInput:SetText(text); edU.categoryInput.scripts.OnTextChanged(edU.categoryInput, true) end
  local function wait(seconds) now = now + seconds; edU.autosaver.scripts.OnUpdate(edU.autosaver, seconds) end
  check("no Rename button", (function() for _, w in ipairs(all) do if rawget(w, "parent") == edU and w.text == "Rename" and w.shown ~= false then return false end end return true end)()
      and edU.newCategoryButton.text == "New")
  categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
  typeName(someTitle .. " Y")
  wait(0.5)
  check("category name: not before the pause", ns.data.categories[2].title == someTitle)
  wait(0.5)
  check("category name: saved after the pause", ns.data.categories[2].title == someTitle .. " Y")
  typeName("")
  edU.categoryInput.scripts.OnEditFocusLost(edU.categoryInput)
  check("category name: an empty one keeps the old", ns.data.categories[2].title == someTitle .. " Y")
  typeName(someTitle)
  local other = ns.data.categories[3]
  for _, row in ipairs(edU.categoryRows) do if row.categoryIndex == 3 then row.scripts.OnClick(row) end end
  check("category name: saved before another category is selected", ns.data.categories[2].title == someTitle and edU.categoryInput.text == other.title)
  local count = #ns.data.categories
  edU.newCategoryButton.scripts.OnClick(edU.newCategoryButton)
  check("New: creates and selects \"New category\", ready to be named", #ns.data.categories == count + 1 and edU.categoryInput.text == "New category")
  typeName("Mine too"); wait(1)
  check("New: its name saves as typed", ns.data.categories[#ns.data.categories].title == "Mine too")
  table.remove(ns.data.categories); ns.RefreshAll()
  GetTime = realGetTime
end

-- editor: Revert and New item
categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
check("Revert is off with nothing selected", edU.revertButton.text == "Revert" and edU.revertButton.enabled == false)
edU.itemRows[1].scripts.OnClick(edU.itemRows[1], "LeftButton")
check("Revert is off for an unchanged item", edU.revertButton.enabled == false)
edU.clearButton.scripts.OnClick(edU.clearButton)
check("New item empties the form", edU.revertButton.enabled == false and edU.actionInput.text == "" and edU.clearButton.text == "New item")

-- editor: placeholders
check("empty fields show an example", edU.actionInput.placeholder.shown and edU.labelInput.placeholder.shown)
edU.actionInput:SetText("/dance")
check("the example goes away with text", not edU.actionInput.placeholder.shown)
edU.actionInput:SetText("")
check("help icon next to Action", edU.actionHelp ~= nil and edU.actionHelp.shown)

-- editor: wheel limits and the item list scroll bar
local bigC = { title = "Huge", items = {} }
for i = 1, 30 do bigC.items[i] = { label = "I" .. i, action = "/wave" .. i } end
table.insert(ns.data.categories, bigC); ns.RefreshAll()
categoryRow("Huge").scripts.OnClick(categoryRow("Huge"))
check("too many items: the wheel note", edU.listTitle.text:find("first 24") ~= nil)
check("long list: scroll bar", edU.itemScrollBar.shown)
local firstRowLabel = edU.itemRows[1].label.text
cursor = { 500, -5000 }; edU.itemScrollBar.scripts.OnMouseDown(edU.itemScrollBar)
check("scroll bar track pages the list", edU.itemRows[1].label.text ~= firstRowLabel)
table.remove(ns.data.categories); ns.RefreshAll()
edU.categoryRows[1].scripts.OnClick(edU.categoryRows[1])
check("short list: no scroll bar", not edU.itemScrollBar.shown)

-- Restore built-in categories: originals back, own categories and favorites kept
local own = { title = "Mine only", items = { { label = "x", action = "/wave" } } }
table.insert(ns.data.categories, own)
local builtInIndex
for index, c in ipairs(ns.data.categories) do if c.defaultId and ns.FindDefaultCategory(c.defaultId) then builtInIndex = builtInIndex or index end end
local builtInId = ns.data.categories[builtInIndex].defaultId
ns.data.categories[builtInIndex].items = {}
local favoritesBefore = #ns.data.favorites
check("Restore button next to Categories", edU.restoreBuiltInButton ~= nil and edU.restoreBuiltInButton.text == "Restore")
popup = nil
edU.restoreBuiltInButton.scripts.OnClick(edU.restoreBuiltInButton)
check("Restore asks first", popup and popup.name == "CHARADES_RESTORE_BUILTIN")
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
local restoredOk, ownKept = false, false
for _, c in ipairs(ns.data.categories) do
  if c.defaultId == builtInId and #c.items > 0 then restoredOk = true end
  if c == own then ownKept = true end
end
check("built-in category gets its items back", restoredOk)
check("own category and favorites stay", ownKept and #ns.data.favorites == favoritesBefore)
local everyDefault = true
for _, default in ipairs(ns.DefaultCategories) do
  local present = false
  for _, c in ipairs(ns.data.categories) do if c.defaultId == default.id then present = true end end
  if not present then everyDefault = false end
end
check("deleted built-in categories come back", everyDefault)
for index = #ns.data.categories, 1, -1 do if ns.data.categories[index] == own then table.remove(ns.data.categories, index) end end
ns.RefreshAll()

-- General: Use an item, Preview
local generalU = ns.generalPage
generalU.scripts.OnShow(generalU)
check("Use an item shows Release the key", generalU.useDropdown.text.text == "Release the key")
pick(generalU.useDropdown, "CLICK")
check("Use an item: Left click", ns.db.wheelConfirmClick == true)
pick(generalU.useDropdown, "RELEASE")
check("Use an item: back to release", ns.db.wheelConfirmClick == false)
local logCount = #log
generalU.previewButton.scripts.OnClick(generalU.previewButton)
check("Preview opens the wheel without arranging", CharadesWheel.shown and not CharadesWheel.arrangeBar.shown and not CharadesSecureWheelClicks.shown)
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
check("a click closes the preview without running anything", not CharadesWheel.shown and #log == logCount)

-- the larger action editor: one step per line
check("action to lines", ns.ActionToLines("/bow; /wait 1; Hello there") == "/bow\n/wait 1\nHello there")
check("lines to action", ns.LinesToAction("/bow\n\n/wait 1\nHello there; /wave\n") == "/bow; /wait 1; Hello there; /wave")
check("steps on lines, variants stay as written", ns.ActionToLines("Hi; /wave | Hello; /bow") == "Hi\n/wave | Hello\n/bow")
check("and back the same", ns.LinesToAction(ns.ActionToLines("Hi; /wave | Hello; /bow")) == "Hi; /wave | Hello; /bow")
check("an escaped pipe survives the round trip", ns.LinesToAction(ns.ActionToLines("/e a \\| b")) == "/e a \\| b")
check("a link survives the round trip", ns.LinesToAction(ns.ActionToLines("/s |cff0070dd|Hitem:1|h[A]|h|r")) == "/s |cff0070dd|Hitem:1|h[A]|h|r")
ns.OpenEditor()
ns.editor.categoryRows[2].scripts.OnClick(ns.editor.categoryRows[2])
ns.editor.actionInput:SetText("/bow; Hi")
ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
check("Edit... opens the Edit action window with one step per line", CharadesActionEditor.shown and CharadesActionEditor.title.text == "Edit action"
    and CharadesActionEditor.input.text == "/bow\nHi" and CharadesActionEditor.doneButton.shown and CharadesActionEditor.cancelButton.shown and not CharadesActionEditor.closeButton.shown)
CharadesActionEditor.input:SetText("/bow\n/wait 2\nHi\n/wave")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("Done puts the steps back into the Action field", ns.editor.actionInput.text == "/bow; /wait 2; Hi; /wave" and not CharadesActionEditor.shown)
ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
CharadesActionEditor.input:SetText("/dance")
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
check("Cancel keeps the Action field as it was", ns.editor.actionInput.text == "/bow; /wait 2; Hi; /wave" and not CharadesActionEditor.shown)
ns.ShowExport()
check("export is its own window again", CharadesTransfer.shown and CharadesTransfer.title.text == "Export" and rawget(CharadesTransfer, "doneButton") == nil)
CharadesTransfer:Hide()
ns.editor.actionInput:SetText("")

-- wheel fans: columns fill up to 8, adding an item moves nothing else
local function fanPositions(n)
  local c = { title = "Grow", items = {} }
  for i = 1, n do c.items[i] = { label = "G" .. i, action = "/wave" } end
  table.insert(ns.data.categories, c)
  cursor = { 500, 400 }; Charades_Wheel("down")
  local node
  for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Grow" and w.shown then node = w end end
  cursor = { 500 + node.x, 400 + node.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel); clockShift = clockShift + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
  local pos = {}
  for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then pos[w.labelText] = { x = w.x, y = w.y } end end
  CharadesWheel:Hide(); table.remove(ns.data.categories)
  return pos
end
local p9, p10 = fanPositions(9), fanPositions(10)
local moved = false
for i = 1, 9 do local a, b = p9["G" .. i], p10["G" .. i]; if math.abs(a.x - b.x) > 0.01 or math.abs(a.y - b.y) > 0.01 then moved = true end end
check("adding an item to a two-column fan moves nothing else", not moved)
check("the first column stays full", math.abs(p10.G1.x - p10.G8.x) < 130 and math.abs(p10.G9.x - p10.G1.x) > 100)
check("later columns start level with the first", math.abs(p10.G9.y - p10.G1.y) < 0.01)

-- editor: lines where the wheel starts a new column, and where it ends
local colC = { title = "Cols", items = {} }
for i = 1, 26 do colC.items[i] = { label = "C" .. i, action = "/wave" .. i } end
table.insert(ns.data.categories, colC); ns.RefreshAll()
ns.OpenEditor()
for _, row in ipairs(ns.editor.categoryRows) do if row.shown and row.categoryIndex == #ns.data.categories then row.scripts.OnClick(row) end end
local rowsI = ns.editor.itemRows
check("no line above the first item", not rowsI[1].divider.shown)
check("a line where column 2 starts", rowsI[9].divider.shown and rowsI[9].dividerLabel.text:find("wheel column 2") ~= nil)
check("no line inside a column", not rowsI[5].divider.shown and not rowsI[10].divider.shown)
cursor = { 5000, 400 } -- over the item list
ns.editor.scripts.OnMouseWheel(ns.editor, -20)
local endLine, column3
for _, row in ipairs(rowsI) do
  if row.shown and row.index == 25 then endLine = row end
  if row.shown and row.index == 17 then column3 = row end
end
check("a line where the wheel ends", endLine ~= nil and endLine.divider.shown and endLine.dividerLabel.text:find("not in the wheel") ~= nil)
check("column 3 marked", column3 ~= nil and column3.dividerLabel.text:find("wheel column 3") ~= nil)
table.remove(ns.data.categories); ns.RefreshAll()

-- arranging shows the same ring as the wheel; few categories still get a roomy ring
for _, c in ipairs(ns.data.categories) do c.wheelAngle = nil end
cursor = { 500, 400 }; Charades_Wheel("down")
local wheelRadius
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "radius") then wheelRadius = w.radius end end
CharadesWheel:Hide()
ns.ArrangeWheel()
local arrangeRadiusSeen
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "radius") then arrangeRadiusSeen = w.radius end end
CharadesWheel:Hide()
check("arranging uses the same ring as the wheel", wheelRadius and arrangeRadiusSeen and math.abs(wheelRadius - arrangeRadiusSeen) < 0.01)
check("a few categories still get a roomy ring", wheelRadius >= 150)
end
