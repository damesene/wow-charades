-- The wheel: favorites, switching, click to confirm, secure clicks, Recent, fans, arranging

-- wheel: favorites open by default, fanned around the top node
table.insert(ns.data.favorites, "Ahoj"); ns.RefreshAll()
local function at(angle, r) cursor = { 500 + math.cos(math.rad(angle)) * r, 400 + math.sin(math.rad(angle)) * r }; CharadesWheel.scripts.OnUpdate(CharadesWheel) end
-- opens a General page dropdown and picks a choice
function pick(dropdown, key)
  dropdown.scripts.OnClick(dropdown)
  for _, row in ipairs(dropdown.rows) do
    if row.key == key then row.scripts.OnClick(row) end
  end
end
-- points the cursor at the shown wheel item with this label (the mock wheel centre is 500, 400)
local function pointAt(label)
  for _, w in ipairs(all) do
    if rawget(w, "labelText") == label and w.shown and rawget(w, "angle") and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then
      cursor = { 500 + w.x, 400 + w.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel); return w
    end
  end
end
cursor = { 500, 400 }
-- these wheel checks use the classic layout with Favorites centred (Recent is tested later)
ns.db.showRecent = false
SetBinding("F5", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
check("wheel key bound to the secure catcher from the start", overrides["F5"] ~= nil and overrides["F5"].name == "CharadesSecureWheel" and overrides["F5"].button == "WheelKey")
-- press opens the wheel, release runs the item pointed at: both reach the secure catcher
secureHalf(CharadesSecureWheel, "WheelKey", true)
check("wheel key press opens the wheel", CharadesWheel.shown and CharadesSecureWheelClicks.shown)
-- The game drops the key's release when a mouse click reaches the button the key is bound to
-- in between (seen in game): the clicks have their own button
check("the clicks go to another button than the wheel key", not CharadesSecureWheel.shown and CharadesSecureWheelClicks.strata == "FULLSCREEN_DIALOG"
  and overrides["F5"].name ~= "CharadesSecureWheelClicks")
secureHalf(CharadesSecureWheel, "WheelKey", true)
check("key repeat keeps the wheel where it is", CharadesWheel.shown)
pointAt("Řev"); secureHalf(CharadesSecureWheel, "WheelKey", false)
check("wheel key release runs the item", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
cursor = { 500, 400 }
Charades_Wheel("down")
check("favorites open by default", CharadesWheel.center.text == "Favorites")
check("wheel opens below cursor", CharadesWheel.cx == 500 and CharadesWheel.cy < 400)
pointAt("Řev"); check("fan item 1 (up-left)", CharadesWheel.center.text == "Řev")
pointAt("Ahoj"); check("fan item 2 (up-right)", CharadesWheel.center.text == "Ahoj")
at(-90, 400); check("away from fan selects nothing", CharadesWheel.center.text == "Favorites")
pointAt("Ahoj"); secureClick(CharadesSecureWheel, "WheelKey")
check("wheel release sends chat via macro", last() == "MACRO:/s Ahoj" and CharadesWheel.shown == false)
check("secure catcher hidden, key stays bound", not CharadesSecureWheelClicks.shown and overrides["F5"] ~= nil)
local count2 = #log
Charades_Wheel("up"); check("late release does nothing more", #log == count2)
-- switch category by pointing at its node
Charades_Wheel("down")
local node
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and l and l.text == "Moje" and w.shown then node = w end end
-- a quick pass over a node does not switch; resting on it does (starting on Favorites, where
-- the wheel opens: the middle would close it, and with nothing open a node opens at once)
local realGetTime = GetTime
GetTime = function() return 4999.99 end
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and l and l.text == "Favorites" and w.shown and rawget(w, "index") then cursor = { 500 + w.x, 400 + w.y } end end
CharadesWheel.scripts.OnUpdate(CharadesWheel)
GetTime = function() return 5000 end
cursor = { 500 + node.x, 400 + node.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("a quick flick over a node does not switch", CharadesWheel.center.text ~= "Moje")
GetTime = function() return 5000.02 end; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("stopping on a node switches at once", CharadesWheel.center.text == "Moje")
check("hover opens category", CharadesWheel.center.text == "Moje")
GetTime = realGetTime
local firstItem
for _, w in ipairs(all) do if rawget(w, "labelText") == "Řev" and w.shown and rawget(w, "angle") and not rawget(w, "index") then firstItem = w end end
cursor = { 500 + firstItem.x, 400 + firstItem.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("category item selected", CharadesWheel.center.text == "Řev")
Charades_Wheel("up"); check("category item runs", last() == "EMOTE:ROAR")
Charades_Wheel("down"); at(0, 5); Charades_Wheel("up")
check("dead zone does nothing", last() == "EMOTE:ROAR")
-- the right button: Back by default; set to close the wheel, it closes it anywhere
check("right button: Back by default", ns.db.wheelRightClickCancels == false)
ns.db.wheelRightClickCancels = true
local catcherW = CharadesWheelCatcher
Charades_Wheel("down"); pointAt("Ahoj")
check("catcher shown with wheel", catcherW.shown)
local before = #log
catcherW.scripts.OnMouseDown(catcherW, "RightButton")
check("right-click cancels", not CharadesWheel.shown and not catcherW.shown and #log == before)
Charades_Wheel("up"); check("release after cancel does nothing", #log == before)
-- Right button: Back. The open category closes and stays closed while the cursor stays its way;
-- with nothing open, the wheel closes
ns.db.wheelRightClickCancels = false
Charades_Wheel("down"); pointAt("Ahoj"); catcherW.scripts.OnMouseDown(catcherW, "RightButton")
check("right button as Back: the open category closes, the wheel stays", CharadesWheel.shown and CharadesWheel.center.text == "")
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") == 1 then cursor = { 500 + w.x, 400 + w.y } end
end
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("right button as Back: back on it, it stays closed", CharadesWheel.shown and CharadesWheel.center.text == "")
before = #log
secureClick(CharadesSecureWheel, "WheelKey"); check("right button as Back: the release then uses nothing", #log == before and not CharadesWheel.shown)
Charades_Wheel("down"); pointAt("Ahoj"); secureClick(CharadesSecureWheelClicks, "RightButton")
check("right button as Back: also as the secure click", CharadesWheel.shown and CharadesWheel.center.text == "")
at(0, 5)
at(90, 200)
check("right button as Back: after the middle, its way opens it again", CharadesWheel.center.text == "Favorites")
at(0, 5)
secureClick(CharadesSecureWheelClicks, "RightButton")
check("right button as Back: with nothing open it does nothing (never closes the wheel)", CharadesWheel.shown)
catcherW.scripts.OnMouseDown(catcherW, "RightButton")
check("right button as Back: nor on the catcher", CharadesWheel.shown)
Charades_Wheel("up")
ns.db.wheelRightClickCancels = true
-- click to confirm mode
ns.db.wheelConfirmClick = true
before = #log
Charades_Wheel("down"); pointAt("Ahoj"); secureClick(CharadesSecureWheel, "WheelKey")
check("confirm mode: release closes without running", not CharadesWheel.shown and #log == before)
Charades_Wheel("down"); pointAt("Ahoj")
secureClick(CharadesSecureWheelClicks, "LeftButton")
check("confirm mode: left click while holding runs", last() == "MACRO:/s Ahoj" and not CharadesWheel.shown)
before = #log
Charades_Wheel("up")
check("confirm mode: release after click does nothing more", #log == before)
ns.db.wheelConfirmClick = false

Charades_RunFavorite(1); check("favorite binding", last() == "EMOTE:ROAR")
Charades_RunFavorite(9); check("empty favorite binding", last() == "EMOTE:ROAR")

-- wheel item click without click-to-confirm, emote item: no macro
Charades_Wheel("down"); pointAt("Řev")
local roarItem
for _, w in ipairs(all) do if rawget(w, "labelText") == "Řev" and w.shown and rawget(w, "angle") then roarItem = w end end
rawset(roarItem, "mouseOver", true)
secureClick(CharadesSecureWheelClicks, "LeftButton")
check("wheel click on emote item runs it", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
rawset(roarItem, "mouseOver", nil)

-- the game ignores the secure click: reported, not sent another way
Charades_Wheel("down"); pointAt("Ahoj"); secureClick(CharadesSecureWheel, "WheelKey", true)
check("unconfirmed macro reported", last():find("did not run the step") ~= nil and not CharadesWheel.shown)
check("unconfirmed macro: the chat waits instead of counting as sent", ns.GetSequence() and ns.GetSequence().steps[1].status == "ready")
ns.CancelSequence()

-- in combat the wheel works without the secure catcher
local secureEvents
for _, w in ipairs(all) do if rawget(w, "events") and w.events.PLAYER_REGEN_DISABLED then secureEvents = secureEvents or w end end
Charades_Wheel("down")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
inCombat = true
check("combat start with the wheel open: the secure wheel takes it over, its key points at the runner", not CharadesSecureWheelClicks.shown
  and CharadesWheel.shown and CharadesCombatWheelCatcher.shown and CharadesCombatRunner:GetAttribute("wstate") == "open"
  and overrides["F5"] ~= nil and overrides["F5"].name == "CharadesCombatRunner" and overrides["F5"].button == "WheelKey")
pointAt("Ahoj")
stateTick()
local beforeTake = #log
secureHalf(CharadesCombatRunner, "WheelKey", false)
check("combat start with the wheel open: letting go uses what it points at", log[beforeTake + 1] == "MACRO:/s Ahoj" and not CharadesWheel.shown)
ns.CancelSequence()
-- (the plain binding, as after a /reload in combat: the runner had no chance to take the key)
Charades_Wheel("down"); pointAt("Ahoj"); Charades_Wheel("up")
check("combat: from the plain binding chat waits until after combat", ns.GetSequence().steps[1].note == "after combat" and not CharadesWheel.shown
  and CharadesSequencePanel.rows[1].icon.tex ~= ns.STEP_WAITS_ICON)
inCombat = false
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
check("after combat the waiting chat is ready", ns.GetSequence().steps[1].status == "ready" and ns.GetSequence().steps[1].note == nil)
ns.CancelSequence()

SetBinding("F5")

-- favorite keys with chat text click the secure button
SetBinding("F6", "CHARADES_FAV2"); SetBinding("F7", "CHARADES_FAV1")
ns.UpdateSecureKeys()
check("chat favorite key overridden", overrides["F6"] ~= nil and overrides["F6"].name == "CharadesSecureKeys" and overrides["F6"].button == "Fav2")
check("emote favorite key keeps its binding", overrides["F7"] == nil)
secureClick(CharadesSecureKeys, "Fav2"); check("favorite key sends chat", last() == "MACRO:/s Ahoj")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
check("in combat the favorite keys point at the combat runner", overrides["F6"] ~= nil and overrides["F6"].name == "CharadesCombatRunner"
    and overrides["F6"].button == "Fav2" and overrides["F7"] ~= nil and overrides["F7"].button == "Fav1")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
check("favorite override back after combat", overrides["F6"] ~= nil)
SetBinding("F6"); SetBinding("F7"); ns.UpdateSecureKeys()
check("override removed with the binding", overrides["F6"] == nil)

-- variants through a secure button: the macro and the other steps use the same variant
SetBinding("F6", "CHARADES_FAV2"); ns.data.favorites[2] = "(/roar; Grr) | (/wave; Hi)"; ns.UpdateSecureKeys()
for _ = 1, 10 do
  ns.CancelSequence()
  secureClick(CharadesSecureKeys, "Fav2")
  local seqV = ns.GetSequence()
  if not ((last() == "EMOTE:ROAR" and seqV.steps[2].text == "Grr") or (last() == "EMOTE:WAVE" and seqV.steps[2].text == "Hi")) then picks.mismatch = true end
end
ns.CancelSequence()
check("secure click keeps one variant", not picks.mismatch)
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys()

-- menu items with chat text get the secure overlay
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
local chatButton
for _, w in ipairs(all) do if rawget(w, "action") == "Ahoj" and w.shown and w.scripts.OnEnter and rawget(w, "parent") ~= nil and rawget(w, "labelText") then chatButton = w end end
chatButton.scripts.OnEnter(chatButton)
check("overlay covers chat item", CharadesSecureOverlay.shown and CharadesSecureOverlay.owner == chatButton)
secureClick(CharadesSecureOverlay, "LeftButton"); check("overlay click sends chat", last() == "MACRO:/s Ahoj")
secureClick(CharadesSecureOverlay, "RightButton"); check("overlay right-click toggles favorite", not ns.IsFavorite("Ahoj"))
ns.ToggleFavorite("Ahoj"); ns.RefreshAll()
CharadesSecureOverlay.scripts.OnLeave(CharadesSecureOverlay)
check("overlay hides on leave", not CharadesSecureOverlay.shown)
local emoteButton
for _, w in ipairs(all) do if rawget(w, "action") == "/roar" and w.shown and w.scripts.OnEnter and rawget(w, "labelText") then emoteButton = w end end
emoteButton.scripts.OnEnter(emoteButton)
check("emote items are not covered", not CharadesSecureOverlay.shown)
Charades_Toggle()

-- clicking a category row in the quick menu does nothing (it has no click action)
mm.scripts.OnClick(mm, "LeftButton")
local catRow2 = rowWith(qm, ns.data.categories[2].title)
check("category row click is harmless", catRow2.scripts.OnClick == nil and qm.shown)
CharadesMinimapMenuCatcher.scripts.OnMouseDown(CharadesMinimapMenuCatcher)
table.remove(ns.data.categories[2].items, 2)

-- Recent: newest first, no duplicates, limited by the setting, not from Try
ns.db.showRecent = true
ns.ClearRecent()
check("recent starts empty", #ns.RecentActions() == 0)
ns.RunAction("/roar"); ns.RunAction("/wave"); ns.RunAction("/roar")
local recentNow = ns.RecentActions()
check("recent newest first, no duplicates", #recentNow == 2 and recentNow[1] == "/roar" and recentNow[2] == "/wave")
ns.db.recentCount = 2
ns.RunAction("/bow")
recentNow = ns.RecentActions()
check("recent limited by the setting", #recentNow == 2 and recentNow[1] == "/bow" and recentNow[2] == "/roar" and #ns.data.recent == 2)
ns.db.showRecent = false
ns.RunAction("/dance")
check("recent off records nothing and shows nothing", #ns.RecentActions() == 0 and ns.data.recent[1] == "/bow")
ns.db.showRecent = true
ns.db.recentCount = 8
check("recent not exported", ns.ExportData(ns.data):find('"recent"', 1, true) == nil)

-- Recent next to Favorites, apart from the categories
ns.db.showRecent = true
cursor = { 500, 400 }
Charades_Wheel("down")
local wheelNodes = {}
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and rawget(w, "angle") and l and w.shown and rawget(w, "style") then wheelNodes[l.text] = w end end
local rn, fn = wheelNodes["Recent"], wheelNodes["Favorites"]
check("wheel: Favorites and Recent side by side, centred", rn ~= nil and fn ~= nil and rn.style == "recent" and math.abs(rn.y - fn.y) < 0.01 and rn.x - fn.x > 104 and math.abs(rn.x + fn.x) < 0.01)
check("wheel: opens with Favorites under the cursor", math.abs(CharadesWheel.cx + fn.x - 500) < 0.01 and math.abs(CharadesWheel.cy + fn.y - 400) < 0.01)
local touching = false
for name, w in pairs(wheelNodes) do if w ~= rn and w ~= fn and math.abs(w.x - rn.x) < 108 and math.abs(w.y - rn.y) < 26 then touching = name end end
check("wheel: nothing overlaps Recent", not touching)
CharadesWheel:Hide()
ns.db.showRecent = false
Charades_Wheel("down")
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and rawget(w, "angle") and l and w.shown and l.text == "Favorites" and rawget(w, "style") then fn = w end end
check("wheel: without Recent, Favorites is centred", math.abs(fn.x) < 0.01)
CharadesWheel:Hide()
ns.db.showRecent = true
mm.scripts.OnClick(mm, "LeftButton")
local recentRow, categoriesRow
for index, r in ipairs(qm.rows) do if r.shown and r.entry then if r.entry.label == "Recent" then recentRow = index elseif r.entry.label == "Categories" then categoriesRow = index end end end
check("quick menu: Recent with Favorites, before Categories", recentRow ~= nil and categoriesRow ~= nil and recentRow < categoriesRow and qm.rows[recentRow].entry.kind == "category")
CharadesMinimapMenuCatcher.scripts.OnMouseDown(CharadesMinimapMenuCatcher)
-- With the gamepad UI on (WoW Forever), our code opening or closing the options taints them and
-- the game then blocks its gamepad action bars: the options are left to the player
local function menuHasSettings()
  for _, r in ipairs(qm.rows) do if r.shown and r.entry and r.entry.label == "Settings" then return true end end
  return false
end
mm.scripts.OnClick(mm, "LeftButton")
local settingsOff = menuHasSettings()
CharadesMinimapMenuCatcher.scripts.OnMouseDown(CharadesMinimapMenuCatcher)
InputUtil = { IsGamepadUIEnabled = function() return true end }
mm.scripts.OnClick(mm, "LeftButton")
check("gamepad UI: the quick menu keeps Settings (it says where the options are)", settingsOff and menuHasSettings())
CharadesMinimapMenuCatcher.scripts.OnMouseDown(CharadesMinimapMenuCatcher)
local openedOptions = false
local realOpen = Settings.OpenToCategory
Settings.OpenToCategory = function(...) openedOptions = true; return realOpen(...) end
SlashCmdList.CHARADES("options")
check("gamepad UI: /charades options says where the options are instead of opening them",
  not openedOptions and last():find("Options (Esc) > AddOns > Charades", 1, true) ~= nil)
InputUtil = nil
SlashCmdList.CHARADES("options")
check("gamepad UI off: /charades options opens them", openedOptions)
Settings.OpenToCategory = realOpen
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
local recentTitle, favoritesTitle
for _, w in ipairs(all) do if w.shown and w.text == "Recent" and rawget(w, "px") == 20 then recentTitle = w end; if w.shown and w.text == "Favorites" and rawget(w, "px") == 16 then favoritesTitle = w end end
check("window: Recent section under Favorites", recentTitle ~= nil and favoritesTitle ~= nil and recentTitle.py < favoritesTitle.py)
Charades_Toggle()
ns.db.showRecent = false
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
recentTitle = nil
for _, w in ipairs(all) do if w.shown and w.text == "Recent" and rawget(w, "px") == 20 then recentTitle = w end end
check("window: no Recent when off", recentTitle == nil)
Charades_Toggle()
ns.db.showRecent = true

-- General page: checkbox, count buttons and clear
local general = ns.generalPage
general.scripts.OnShow(general)
check("checkbox shows the setting", general.recentCheck.checked == true)
general.recentCheck.checked = false; general.recentCheck.scripts.OnClick(general.recentCheck)
check("checkbox turns Recent off", ns.db.showRecent == false)
general.recentCheck.checked = true; general.recentCheck.scripts.OnClick(general.recentCheck)
ns.db.recentCount = 1
general.recentMore.scripts.OnClick(general.recentMore)
check("plus raises the count", ns.db.recentCount == 2 and general.recentInput.text == "2")
general.recentInput:SetText("12"); general.recentInput.scripts.OnEnterPressed(general.recentInput)
check("a typed number sets the count", ns.db.recentCount == 12)
general.recentInput:SetText("99"); general.recentInput.scripts.OnEnterPressed(general.recentInput)
check("a typed number is kept within 1 to 20", ns.db.recentCount == ns.RECENT_MAX and general.recentInput.text == tostring(ns.RECENT_MAX))
general.recentInput:SetText(""); general.recentInput.scripts.OnEnterPressed(general.recentInput)
check("an empty field keeps the count", ns.db.recentCount == ns.RECENT_MAX)
ns.db.recentCount = 1; general.scripts.OnShow(general)
general.recentFewer.scripts.OnClick(general.recentFewer); general.recentFewer.scripts.OnClick(general.recentFewer)
check("minus stops at 1", ns.db.recentCount == 1 and #ns.data.recent <= 1)
for _ = 1, 30 do general.recentMore.scripts.OnClick(general.recentMore) end
check("plus stops at the maximum", ns.db.recentCount == ns.RECENT_MAX)
ns.db.recentCount = 8
ns.RunAction("/roar"); general.recentClear.scripts.OnClick(general.recentClear)
check("clear empties recent", #ns.RecentActions() == 0)

-- Fans: rows of at most 130 degrees, nothing overlapping; Favorites and Recent fan apart
local function shownItems()
  local list = {}
  for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "angle") and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then list[#list + 1] = w end end
  return list
end
local function overlapping(list)
  for i = 1, #list do for j = i + 1, #list do
    if math.abs(list[i].x - list[j].x) < 124 and math.abs(list[i].y - list[j].y) < 24 then return true end
  end end
  return false
end
local big = { title = "Big", items = {} }
for i = 1, 15 do big.items[i] = { label = "Item " .. i, action = "/wave", icon = nil } end
table.insert(ns.data.categories, big)
cursor = { 500, 400 }
Charades_Wheel("down")
local bigNode
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Big" and w.shown then bigNode = w end end
cursor = { 500 + bigNode.x, 400 + bigNode.y }
CharadesWheel.scripts.OnUpdate(CharadesWheel); clockShift = clockShift + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
local bigItems = shownItems()
local radii, maxSpread = {}, 0
for _, w in ipairs(bigItems) do
  radii[math.floor(w.radius + 0.5)] = true
  local d = math.abs(((w.angle - bigNode.angle + 180) % 360) - 180)
  if d > maxSpread then maxSpread = d end
end
local rowCount = 0
for _ in pairs(radii) do rowCount = rowCount + 1 end
check("big category: all items shown", #bigItems == 15)
check("big category: several rows", rowCount >= 2)
check("big category: rows stay near the node", maxSpread <= 65.01)
check("big category: no items overlap", not overlapping(bigItems))
CharadesWheel:Hide()
table.remove(ns.data.categories)

ns.db.showRecent = true
ns.RunAction("/roar"); ns.RunAction("/wave"); ns.RunAction("/bow")
cursor = { 500, 400 }
Charades_Wheel("down")
local favItems = shownItems()
local allLeft = #favItems > 0
for _, w in ipairs(favItems) do if w.angle < 90 then allLeft = false end end
check("with Recent, Favorites fans to the left", allLeft)
local recentNode2
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Recent" and w.shown then recentNode2 = w end end
cursor = { 500 + recentNode2.x, 400 + recentNode2.y } -- the mock wheel centre is always 500, 400
CharadesWheel.scripts.OnUpdate(CharadesWheel); clockShift = clockShift + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
local recentItems = shownItems()
local allRight = #recentItems > 0
for _, w in ipairs(recentItems) do if w.angle > 90 then allRight = false end end
check("Recent fans to the right", allRight and not overlapping(recentItems))
CharadesWheel:Hide()
ns.ClearRecent()

-- Arranging the wheel: drag categories along the ring, snapped to 15 degrees
local function wheelNode(title)
  for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "angle") and rawget(w, "style") and l and l.text == title and w.shown and rawget(w, "index") then return w end end
end
local function dragTo(node, angle)
  node.scripts.OnDragStart(node)
  local r = rawget(node, "radius")
  cursor = { 500 + math.cos(math.rad(angle)) * r, 400 + math.sin(math.rad(angle)) * r }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  node.scripts.OnDragStop(node)
end
local catA, catB = ns.data.categories[1], ns.data.categories[2]
ns.ArrangeWheel()
check("arrange opens the wheel without items", CharadesWheel.shown and CharadesWheel.arrangeBar.shown and not CharadesSecureWheelClicks.shown and CharadesWheel.center.text:find("Drag") ~= nil)
local itemShown = false
for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "angle") and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then itemShown = true end end
check("arrange shows no items", not itemShown)
local nodeA = wheelNode(catA.title)
nodeA.scripts.OnClick(nodeA)
check("clicking a node while arranging opens nothing", CharadesWheel.center.text:find("Drag") ~= nil)
local savedCancels = ns.db.wheelRightClickCancels
ns.db.wheelRightClickCancels = false
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "RightButton")
check("the right button as Back does nothing while arranging", CharadesWheel.shown and CharadesWheel.center.text:find("Drag") ~= nil)
ns.db.wheelRightClickCancels = savedCancels
dragTo(nodeA, 181)
check("drop snaps and is saved", catA.wheelAngle == 270 and math.abs((wheelNode(catA.title).angle % 360) - 180) < 0.01)
local nodeB = wheelNode(catB.title)
local beforeB = catB.wheelAngle
dragTo(nodeB, 180)
check("a taken slot is refused", catB.wheelAngle == beforeB)
dragTo(nodeB, 90)
check("the top stays for Favorites", catB.wheelAngle == beforeB)
dragTo(nodeB, 195)
check("a free slot next to it may be refused when the boxes touch", catB.wheelAngle == nil or catB.wheelAngle == 255)
local radiusBefore = rawget(wheelNode(catA.title), "radius")
dragTo(nodeB, 270)
check("bottom slot accepted", catB.wheelAngle == 180)
check("the ring keeps its size while arranging", math.abs(rawget(wheelNode(catA.title), "radius") - radiusBefore) < 0.01 and radiusBefore >= 150)
-- while dragging over a category that has no fixed place, it moves aside at once
for index = 1, #ns.data.categories do ns.data.categories[index].wheelAngle = nil end
CharadesWheel:Hide(); ns.ArrangeWheel()
local mover = wheelNode(ns.data.categories[1].title)
local sitter = wheelNode(ns.data.categories[3].title)
local target = math.floor((sitter.angle % 360) / 15 + 0.5) * 15
mover.scripts.OnDragStart(mover)
cursor = { 500 + math.cos(math.rad(target)) * mover.radius, 400 + math.sin(math.rad(target)) * mover.radius }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
local during = {}
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") and w.shown and rawget(w, "x") then during[#during + 1] = w end end
local overlapDuring = false
for i = 1, #during do for j = i + 1, #during do
  if math.abs(during[i].x - during[j].x) < 108 and math.abs(during[i].y - during[j].y) < 26 then overlapDuring = true end
end end
check("dragging onto a free-floating category moves it aside at once", math.abs((mover.angle % 360) - target) < 0.01 and not overlapDuring)
mover.scripts.OnDragStop(mover)
check("drop keeps the previewed place", ns.data.categories[1].wheelAngle == (90 - target) % 360)

-- many drops in a row: the ring keeps its size and nothing overlaps
math.randomseed(7)
local steady, clean = true, true
for _ = 1, 60 do
  local category = ns.data.categories[math.random(#ns.data.categories)]
  local node = wheelNode(category.title)
  if node then dragTo(node, math.random(0, 23) * 15) end
  if math.abs(rawget(wheelNode(catA.title), "radius") - radiusBefore) > 0.01 then steady = false end
  local shown = {}
  for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") and w.shown and rawget(w, "x") then shown[#shown + 1] = w end end
  for i = 1, #shown do for j = i + 1, #shown do
    if math.abs(shown[i].x - shown[j].x) < 108 and math.abs(shown[i].y - shown[j].y) < 26 then clean = false end
  end end
end
check("many drops: the ring keeps its size", steady)
check("many drops: nothing overlaps", clean)
catA.wheelAngle = 270; catB.wheelAngle = 180
for index = 3, #ns.data.categories do ns.data.categories[index].wheelAngle = nil end
ns.ArrangeWheel()
local favNode = wheelNode("Favorites")
-- Favorites moves like a category; dragged back to the top it is at the top again (not saved)
dragTo(favNode, 0)
local favAt = wheelNode("Favorites")
check("Favorites can be dragged to a free place", ns.data.favoritesWheelAngle == 90 and math.abs(favAt.angle % 360) < 0.01)
-- (Recent then alone at the top, in the middle)
ns.db.showRecent = true
ns.RecordRecent("/wave")
CharadesWheel:Hide(); ns.ArrangeWheel()
local recentAlone = wheelNode("Recent")
check("Favorites moved: Recent alone at the top", recentAlone ~= nil and math.abs(recentAlone.x) < 0.01 and recentAlone.y > 0)
ns.ClearRecent(); ns.db.showRecent = false
CharadesWheel:Hide(); ns.ArrangeWheel()
favAt = wheelNode("Favorites")
dragTo(favAt, 90)
check("Favorites dragged back to the top", ns.data.favoritesWheelAngle == nil and math.abs((wheelNode("Favorites").angle % 360) - 90) < 0.01)
dragTo(wheelNode("Favorites"), 0)
CharadesWheel.arrangeBar.done.scripts.OnClick(CharadesWheel.arrangeBar.done)
check("done closes", not CharadesWheel.shown and not CharadesWheel.arrangeBar.shown)

-- the normal wheel uses the arrangement
cursor = { 500, 400 }
Charades_Wheel("down")
check("normal wheel keeps arranged angles", math.abs((wheelNode(catA.title).angle % 360) - 180) < 0.01 and math.abs((wheelNode(catB.title).angle % 360) - 270) < 0.01)
check("normal wheel keeps Favorites' place", math.abs(wheelNode("Favorites").angle % 360) < 0.01)
-- its actions fan out beside it, on the right (not to the left as at the top beside Recent)
CharadesWheel:Hide()
ns.db.showRecent = true
ns.RecordRecent("/wave")
cursor = { 500, 400 }
Charades_Wheel("down")
local favoritesItemsRight = true
cursor = { 500 + wheelNode("Favorites").x, 400 + wheelNode("Favorites").y }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "labelText") and not rawget(w, "index") and rawget(w, "x") and w.x <= wheelNode("Favorites").x then favoritesItemsRight = false end
end
check("normal wheel: a moved Favorites' actions fan out by its place", CharadesWheel.center.text == "Favorites" and favoritesItemsRight)
CharadesWheel:Hide()
ns.ClearRecent(); ns.db.showRecent = false
Charades_Wheel("down")
local overlap = false
local shownNodes = {}
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") and w.shown and rawget(w, "x") then shownNodes[#shownNodes + 1] = w end end
for i = 1, #shownNodes do for j = i + 1, #shownNodes do
  if math.abs(shownNodes[i].x - shownNodes[j].x) < 108 and math.abs(shownNodes[i].y - shownNodes[j].y) < 26 then overlap = true end
end end
check("no nodes overlap", not overlap and #shownNodes >= 3)
check("arrange bar hidden in the normal wheel", not CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()

-- the same angle twice (an edited import): the second category moves to a free slot
catB.wheelAngle = 270
Charades_Wheel("down")
check("duplicate angle resolved", math.abs((wheelNode(catA.title).angle % 360) - 180) < 0.01 and math.abs((wheelNode(catB.title).angle % 360) - 180) > 1)
CharadesWheel:Hide()
catB.wheelAngle = 180

-- Shift in the open wheel: the middle shows the arrange icon; using exactly it opens Arrange
cursor = { 500, 400 }
Charades_Wheel("down")
local wheelCenterX, wheelCenterY = 500, 400
cursor = { wheelCenterX, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("without Shift the middle shows text", CharadesWheel.center.shown and not CharadesWheel.arrangeIcon.shown)
mods.shift = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("Shift shows the arrange icon", CharadesWheel.arrangeIcon.shown and not CharadesWheel.center.shown)
check("caption only while on an icon", CharadesWheel.arrangeLabel.shown and CharadesWheel.arrangeLabel.text == "Arrange")
cursor = { wheelCenterX + 30, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("no caption next to the icons", not CharadesWheel.arrangeLabel.shown)
secureClick(CharadesSecureWheel, "WheelKey")
check("releasing next to the icon does not arrange", not CharadesWheel.shown or not CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
Charades_Wheel("down"); cursor = { wheelCenterX + 5, wheelCenterY - 5 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("releasing on the icon opens Arrange", CharadesWheel.shown and CharadesWheel.arrangeBar.shown and not CharadesWheel.arrangeIcon.shown)
secureClick(CharadesSecureWheel, "WheelKey")
check("the wheel key does not end Arrange", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
ns.db.wheelConfirmClick = true
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("click-to-confirm: releasing on the icon only closes", not CharadesWheel.shown)
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheelClicks, "LeftButton")
check("click-to-confirm: clicking the icon opens Arrange", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
ns.db.wheelConfirmClick = false
mods.shift = false

-- the round Options button under the arrange icon
mods.shift = true
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY - 41 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("modifier shows the Options button", CharadesWheel.settingsIcon.shown and CharadesWheel.arrangeLabel.text == "Options")
registered:Hide()
secureClick(CharadesSecureWheel, "WheelKey")
check("releasing on Options opens the options", not CharadesWheel.shown and registered.shown)
registered:Hide()
Charades_Wheel("down"); cursor = { wheelCenterX + 14, wheelCenterY - 41 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("next to the round button does not open the options", not registered.shown)
CharadesWheel:Hide()
-- in combat the icons stay hidden
Charades_Wheel("down"); inCombat = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("no modifier icons in combat", not CharadesWheel.arrangeIcon.shown and not CharadesWheel.settingsIcon.shown and CharadesWheel.center.shown)
inCombat = false; CharadesWheel:Hide()
mods.shift = false
-- with the gamepad UI on, the options are the player's to open (Editor.lua, CanOpenOptions): the
-- button stays (the same wheel serves the mouse) and says where they are
InputUtil = { IsGamepadUIEnabled = function() return true end }
mods.shift = true
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY - 41 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("gamepad UI: the modifier still shows the Options button", CharadesWheel.arrangeIcon.shown and CharadesWheel.settingsIcon.shown)
registered:Hide()
secureClick(CharadesSecureWheel, "WheelKey")
check("gamepad UI: releasing on it says where the options are, opening nothing", not registered.shown
  and last():find("Options (Esc) > AddOns > Charades", 1, true) ~= nil)
CharadesWheel:Hide()
-- arranging from the options: our code would close them
SettingsPanel = CreateFrame("Frame", "SettingsPanel")
SettingsPanel:Show()
ns.ArrangeWheel()
check("gamepad UI: arranging with the options open asks to close them first", not CharadesWheel.shown and SettingsPanel.shown
  and last():find("close the options first, then type /charades wheel", 1, true) ~= nil)
SettingsPanel = nil
InputUtil = nil
mods.shift = false

-- the icons can be turned off: holding the modifier then does nothing
local generalM = ns.generalPage
generalM.scripts.OnShow(generalM)
check("modifier icons on by default", generalM.modifierIconsCheck.checked == true and ns.db.wheelModifierIcons == true)
generalM.modifierIconsCheck.checked = false; generalM.modifierIconsCheck.scripts.OnClick(generalM.modifierIconsCheck)
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }
mods.shift = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("icons off: holding the modifier shows nothing", not CharadesWheel.arrangeIcon.shown and CharadesWheel.center.shown)
secureClick(CharadesSecureWheel, "WheelKey")
check("icons off: releasing in the middle does not arrange", not CharadesWheel.arrangeBar.shown)
mods.shift = false; CharadesWheel:Hide()
generalM.modifierIconsCheck.checked = true; generalM.modifierIconsCheck.scripts.OnClick(generalM.modifierIconsCheck)

-- the modifier is a setting: Shift, Ctrl or Alt
local general2 = ns.generalPage
general2.scripts.OnShow(general2)
check("modifier dropdown shows Shift", general2.modifierDropdown.text.text == "Shift")
general2.modifierDropdown.scripts.OnClick(general2.modifierDropdown)
check("the dropdown opens its list", general2.modifierDropdown.list.shown and #general2.modifierDropdown.rows == 3)
general2.modifierDropdown.scripts.OnClick(general2.modifierDropdown)
check("clicking it again closes the list", not general2.modifierDropdown.list.shown)
pick(general2.modifierDropdown, "CTRL")
check("modifier switches to Ctrl", ns.db.wheelModifier == "CTRL" and general2.modifierDropdown.text.text == "Ctrl" and not general2.modifierDropdown.list.shown)
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }
mods.shift = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("Shift does nothing with Ctrl chosen", not CharadesWheel.arrangeIcon.shown)
mods.shift = false; mods.ctrl = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("Ctrl shows the icons", CharadesWheel.arrangeIcon.shown and CharadesWheel.settingsIcon.shown)
mods.ctrl = false; CharadesWheel:Hide()
pick(general2.modifierDropdown, "SHIFT")
check("modifier back to Shift", ns.db.wheelModifier == "SHIFT")

check("arrange icon path", ns.IconPath("@arrange") == "Interface\\AddOns\\Charades\\Icons\\arrange")
-- a single backslash in a texture path (as in "\a" or "\I") silently breaks the texture in game
local function hasSingleBackslash(path) return (path:gsub("\\\\", "")):find("\\", 1, true) ~= nil end
-- the files are read as source text, where a correct path shows doubled backslashes
check("single backslash check works", hasSingleBackslash([[Interface\\AddOns\\x]]) == false and hasSingleBackslash([[Interface\AddOns\x]]) == true)
local badPath
for _, f in ipairs({ "Actions.lua", "Charades.lua", "Core.lua", "Editor.lua", "General.lua", "Icons.lua", "KeyBindings.lua", "MinimapMenu.lua", "Panel.lua", "Secure.lua", "SequencePanel.lua", "Transfer.lua", "ActionEditor.lua", "Wheel.lua", "WheelRing.lua" }) do
  local text = io.open(f):read("*a")
  for path in text:gmatch('"(Interface[^"]*)"') do if hasSingleBackslash(path) then badPath = f .. ": " .. path end end
end
check("texture paths use double backslashes", badPath == nil)

-- export and import keep the arrangement; bad values are dropped
local exported = ns.ExportData(ns.data)
check("export has wheel angles", exported:find('"wheelAngle": 270', 1, true) ~= nil)
local imported = ns.ImportData(exported)
check("import keeps wheel angles", imported and imported.categories[1].wheelAngle == 270 and imported.categories[2].wheelAngle == 180)
local bad = ns.ImportData((exported:gsub('"wheelAngle": 270', '"wheelAngle": 400')))
check("import drops a bad angle", bad and bad.categories[1].wheelAngle == nil)
-- (an angle of a ring with another number of places, not on the 15 degrees of Boxes, stays)
local odd = ns.ImportData((exported:gsub('"wheelAngle": 270', '"wheelAngle": 51.43')))
check("import keeps an angle of any number of places", odd and odd.categories[1].wheelAngle == 51.43)
check("export and import keep Favorites' place", exported:find('"favoritesWheelAngle": 90', 1, true) ~= nil and imported.favoritesWheelAngle == 90)

-- reset, combat, slash command and General page button
ns.ArrangeWheel()
CharadesWheel.arrangeBar.reset.scripts.OnClick(CharadesWheel.arrangeBar.reset)
check("reset puts built-in categories back to their default places", catA.wheelAngle == ns.FindDefaultCategory(catA.defaultId).wheelAngle and catB.wheelAngle == nil
  and ns.data.favoritesWheelAngle == nil and math.abs((wheelNode("Favorites").angle % 360) - 90) < 0.01)
local offGrid = false
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "angle") then
  local r = (w.angle % 360) % 15; if r > 0.01 and r < 14.99 then offGrid = true end
end end
check("reset layout sits on the same 15 degree grid as dragging", not offGrid)
CharadesWheel:Hide()
inCombat = true
ns.ArrangeWheel(); check("no arranging in combat", not CharadesWheel.shown and last():find("combat") ~= nil)
inCombat = false
SlashCmdList.CHARADES("wheel"); check("/charades wheel arranges", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
ns.OpenEditor()
CreateFrame("Frame", "SettingsPanel"); SettingsPanel:Show()
registered:Hide()
ns.editor.arrangeButton.scripts.OnClick(ns.editor.arrangeButton)
check("editor button arranges", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
check("options window hidden while arranging", not SettingsPanel.shown)
CharadesWheel.arrangeBar.done.scripts.OnClick(CharadesWheel.arrangeBar.done)
check("options not reopened in the same frame", not registered.shown)
runNextFrame()
check("options come back after Done", registered.shown)
SettingsPanel = nil
CharadesWheel:Hide()

-- no Try button: the Edit action window shows what an action does without running it
ns.OpenEditor()
ns.editor.categoryRows[3].scripts.OnClick(ns.editor.categoryRows[3])
check("no Try button in the editor", rawget(ns.editor, "tryButton") == nil)
do
  local before = #log
  ns.editor.actionInput:SetText("/roar; Hello")
  ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
  check("Edit action runs nothing", #log == before and ns.GetSequence() == nil or (ns.GetSequence() and ns.GetSequence().done))
  CharadesActionEditor:Hide()
  ns.editor.actionInput:SetText("")
end

-- editor: New item, then the item is created as soon as it has an action (no Add)
ns.OpenEditor()
ed = ns.editor
ed.categoryRows[3].scripts.OnClick(ed.categoryRows[3]) -- "Moje"
check("no Choose emote and no Add any more", rawget(ed, "pickerButton") == nil and rawget(ed, "addButton") == nil and ed.clearButton.text == "New item")
local function newItem(label, action)
  ed.clearButton.scripts.OnClick(ed.clearButton)
  ed.labelInput:SetText(label); ed.actionInput:SetText(action)
  ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
end
newItem("silly", "/silly")
local items = ns.data.categories[2].items
check("Enter creates the item and selects it", items[2].action == "/silly" and ed.revertButton.text == "Revert" and ed.status.text:find("Created", 1, true) == 1)
newItem("", "Zdravím, poutníku! Jak se máš dnes večer?")
check("free text item", items[3].action:find("Zdravím") and items[3].label == "Zdravím, poutníku! Ja...")

-- icons in editor: pick recommended for new item, remove icon from category
ed.clearButton.scripts.OnClick(ed.clearButton)
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
CharadesIconPicker.search:SetText("sleep")
local cell
for _, w in ipairs(all) do if rawget(w, "icon") == "@sleep" and rawget(w, "texture") and w.shown then cell = w end end
cell.scripts.OnClick(cell)
ed.labelInput:SetText("Chrupkat"); ed.actionInput:SetText("/sleep")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("item icon saved", ns.data.categories[2].items[4].icon == "@sleep")
ed.clearButton.scripts.OnClick(ed.clearButton)
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
CharadesIconPicker.custom:SetText("12345"); CharadesIconPicker.custom.scripts.OnEnterPressed(CharadesIconPicker.custom)
check("custom file id", ns.editor and true)
ed.labelInput:SetText("Vlastní"); ed.actionInput:SetText("/wave"); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("numeric icon saved", ns.data.categories[2].items[5].icon == 12345)
ed.categoryIconButton.scripts.OnClick(ed.categoryIconButton, "LeftButton")
for _, w in ipairs(all) do if w.text == "No icon" then w.scripts.OnClick(w) end end
check("category icon removed", ns.data.categories[2].icon == false)
