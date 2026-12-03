-- Wheel columns, icon colours, arranging the wheel, data from older versions

do
-- icon colours: tile under the glyph, picked colours, Modern draws them flat
ns.db.theme = "CLASSIC"
local holder = CreateFrame("Frame")
local iconTex = holder:CreateTexture()
ns.SetIcon(iconTex, "@wave")
local tileTex
for _, w in ipairs(all) do if rawget(w, "parent") == holder and w ~= iconTex then tileTex = w end end
check("bundled icon: glyph on top", iconTex.tex and iconTex.tex:find("glyph\\wave$") ~= nil)
check("bundled icon: tinted tile under it", tileTex and tileTex.shown and tileTex.tex and tileTex.tex:find("tile$") ~= nil and tileTex.vertex ~= nil)
local ownR = tileTex.vertex[1]
ns.SetIcon(iconTex, "@wave", "6e2048")
check("a picked colour tints the tile", math.abs(tileTex.vertex[1] - math.min(1, (0x6e / 255) * 1.6)) < 0.001 and tileTex.vertex[1] ~= ownR)
ns.db.theme = "MODERN"; ns.SetIcon(iconTex, "@wave", "6e2048")
check("Modern: a flat square instead of the shaded tile", tileTex.colorTex ~= nil and math.abs(tileTex.colorTex[1] - 0x6e / 255) < 0.001)
ns.db.theme = "CLASSIC"
ns.SetIcon(iconTex, "@wave", "none")
check("no colour: the glyph alone, no tile", iconTex.tex:find("glyph\\wave$") ~= nil and not tileTex.shown)
ns.SetIcon(iconTex, "INV_Misc_Bone_HumanSkull_01", "6e2048")
check("game icon: the picture itself, the colour as a frame", iconTex.tex:find("INV_Misc_Bone_HumanSkull_01") ~= nil and tileTex.shown and tileTex.colorTex ~= nil)
ns.SetIcon(iconTex, "INV_Misc_Bone_HumanSkull_01")
check("game icon without a colour: no frame", not tileTex.shown)
ns.SetIcon(iconTex, nil)
check("no icon: both hidden", not iconTex.shown and not tileTex.shown)

-- editor: picking colours for an item and a category
ns.OpenEditor()
local edC = ns.editor
local catIndex
for _, row in ipairs(edC.categoryRows) do if row.shown and row.categoryIndex and row.categoryIndex > 0 then catIndex = catIndex or row.categoryIndex; if row.categoryIndex == catIndex then row.scripts.OnClick(row) end end end
local swatchC = edC.categoryIconButton.swatch
swatchC.scripts.OnClick(swatchC, "LeftButton")
check("the swatch opens the palette", CharadesColorPalette.shown and #CharadesColorPalette.swatches == 18)
local wave = ns.ICON_COLORS.wave
check("the palette starts with the icons' own colours", CharadesColorPalette.swatches[1].color == string.format("%02x%02x%02x", math.floor(wave[1] * 255 + 0.5), math.floor(wave[2] * 255 + 0.5), math.floor(wave[3] * 255 + 0.5)))
CharadesColorPalette.swatches[8].scripts.OnClick(CharadesColorPalette.swatches[8])
check("a palette colour is saved on the category", ns.data.categories[catIndex].iconColor == "6e2048" and not CharadesColorPalette.shown)
swatchC.scripts.OnClick(swatchC, "LeftButton")
CharadesColorPalette.noneButton.scripts.OnClick(CharadesColorPalette.noneButton)
check("None leaves only the symbol", ns.data.categories[catIndex].iconColor == "none")
check("None survives export and import", ns.ImportData(ns.ExportData(ns.data)).categories[catIndex].iconColor == "none")
swatchC.scripts.OnClick(swatchC, "RightButton")
check("right-click returns to the icon's own colour", ns.data.categories[catIndex].iconColor == nil)
edC.clearButton.scripts.OnClick(edC.clearButton)
local swatchI = edC.itemIconButton.swatch
swatchI.scripts.OnClick(swatchI, "LeftButton")
CharadesColorPalette.swatches[2].scripts.OnClick(CharadesColorPalette.swatches[2])
edC.labelInput:SetText("Coloured"); edC.actionInput:SetText("/colourtest")
edC.actionInput.scripts.OnEnterPressed(edC.actionInput)
local added
for _, item in ipairs(ns.data.categories[catIndex].items) do if item.action == "/colourtest" then added = item end end
check("a new item keeps the colour chosen before its action", added and added.iconColor == "0f3a41")
local exportedC = ns.ExportData(ns.data)
check("export has the colour", exportedC:find('"iconColor": "0f3a41"', 1, true) ~= nil)
local importedC = ns.ImportData(exportedC)
local importedItem
for _, c in ipairs(importedC.categories) do for _, item in ipairs(c.items) do if item.action == "/colourtest" then importedItem = item end end end
check("import keeps the colour", importedItem and importedItem.iconColor == "0f3a41")
local badC = ns.ImportData((exportedC:gsub('"iconColor": "0f3a41"', '"iconColor": "nope"')))
local badItem
for _, c in ipairs(badC.categories) do for _, item in ipairs(c.items) do if item.action == "/colourtest" then badItem = item end end end
check("import drops a bad colour", badItem and badItem.iconColor == nil)
for index = #ns.data.categories[catIndex].items, 1, -1 do if ns.data.categories[catIndex].items[index] == added then table.remove(ns.data.categories[catIndex].items, index) end end
ns.RefreshAll()
ns.db.theme = "MODERN"
end

do
-- the 100 new icons are in the picker, with their own colours
local beer = false
for _, entry in ipairs(ns.CustomIcons) do if entry[1] == "beer" then beer = true end end
check("new icons are listed", beer and #ns.CustomIcons >= 276)
check("new icons have their own colour", ns.ICON_COLORS.beer ~= nil and ns.ICON_COLORS.crown ~= nil and ns.ICON_COLORS.note ~= nil)
ns.OpenIconPicker(UIParent, function() end)
CharadesIconPicker.charadesTab.scripts.OnClick(CharadesIconPicker.charadesTab)
CharadesIconPicker.search:SetText("tavern")
local found = false
for _, cell in ipairs(CharadesIconPicker.cells) do if cell.shown and cell.icon == "@beer" then found = true end end
check("new icons can be searched", found)
CharadesIconPicker:Hide()
end

do
-- review fixes
-- 1. a favorite key with variants keeps the whole action (Recent, continuing)
ns.CancelSequence(); ns.ClearRecent(); ns.db.showRecent = true
SetBinding("F6", "CHARADES_FAV2")
ns.data.favorites[2] = "(Hi; /queue /bow) | (Hello; /queue /bow)"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("favorite key: Recent keeps the whole action", ns.RecentActions()[1] == ns.data.favorites[2])
check("favorite key: the sequence belongs to the action", ns.GetSequence().action == ns.data.favorites[2])
timers[#timers].fn()
secureClick(CharadesSecureKeys, "Fav2")
check("favorite key again continues the waiting step", last() == "EMOTE:BOW" and ns.GetSequence().done)
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys(); ns.CancelSequence(); ns.ClearRecent()

-- 2. item links and colours are not variant separators
check("an item link stays one variant", ns.VariantCount("/s Look |cff0070dd|Hitem:123|h[Sword]|h|r") == 1)
check("a link next to a real separator", ns.VariantCount("/s |cff0070dd|Hitem:1|h[A]|h|r || /s B") == 2)
check("the link is sent as it is", ns.SecureMacroFor(ns.PickVariant("/s Look |cff0070dd|Hitem:123|h[Sword]|h|r")) == "/s Look |cff0070dd|Hitem:123|h[Sword]|h|r")
check("typed separators still work", ns.VariantCount("Hi || Hello") == 2 and ns.VariantCount("Hi | Hello") == 2)

-- 3. a Continue whose macro the game did not run keeps the step waiting
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
ns.RunAction("/wave; /queue Bye"); timers[#timers].fn()
secureClick(CharadesSecureKeys, "Continue", true)
check("failed Continue: the step still waits", ns.GetSequence().steps[2].status == "ready" and not ns.GetSequence().done)
secureClick(CharadesSecureKeys, "Continue")
check("the next Continue sends it", last() == "MACRO:/s Bye" and ns.GetSequence().done)
SetBinding("F9"); ns.UpdateSecureKeys(); ns.CancelSequence()

-- 4. the wheel always has room for 12 categories, with or without Recent
local added = {}
while #ns.data.categories < 13 do
  local c = { title = "Fill" .. #ns.data.categories, items = { { label = "x", action = "/wave" } } }
  table.insert(ns.data.categories, c); table.insert(added, c)
end
local function wheelCategories()
  cursor = { 500, 400 }; Charades_Wheel("down")
  local n = 0
  for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "parent") == CharadesWheel then n = n + 1 end end
  CharadesWheel:Hide()
  return n
end
ns.ClearRecent()
local without = wheelCategories()
ns.RunAction("/wave")
local with = wheelCategories()
check("12 categories in the wheel without Recent", without == 12)
check("still 12 once Recent has items", with == 12)
for _, c in ipairs(added) do for i = #ns.data.categories, 1, -1 do if ns.data.categories[i] == c then table.remove(ns.data.categories, i) end end end
ns.ClearRecent(); ns.RefreshAll()

-- 5. the sequence panel shows steps as written
check("escaped pipe shows as a pipe", ns.DisplayStep("a \001 b") == "a || b")
check("a stray pipe is shown, not read as a code", ns.DisplayStep("x | y") == "x || y")
check("links still show as links", ns.DisplayStep("|cffff0000red|r") == "|cffff0000red|r")
end

do
-- arranging: click a category to reorder its actions; dragging categories closes them
local realGetTime = GetTime
local now = 9000
GetTime = function() return now end
local order = { title = "Order", items = {} }
for i = 1, 5 do order.items[i] = { label = "O" .. i, action = "/wave" .. i } end
table.insert(ns.data.categories, order)
for _, c in ipairs(ns.data.categories) do c.wheelAngle = nil end
ns.ArrangeWheel()
local function arrangeNode(title)
  for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == title and w.shown and rawget(w, "parent") == CharadesWheel then return w end end
end
local function shownItemsByLabel()
  local map = {}
  for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then map[w.labelText] = w end end
  return map
end
local orderNode = arrangeNode("Order")
check("arranging starts without actions", next(shownItemsByLabel()) == nil)
orderNode.scripts.OnClick(orderNode)
local shown = shownItemsByLabel()
check("clicking a category shows its actions", shown.O1 and shown.O5 and CharadesWheel.center.text == "Drag the actions")
local log0 = #log
shown.O1.scripts.OnClick(shown.O1)
check("clicking an action while arranging runs nothing", #log == log0 and CharadesWheel.shown)
-- drag O1 onto O3's place
shown.O1.scripts.OnDragStart(shown.O1)
cursor = { 500 + shown.O3.x, 400 + shown.O3.y }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("the order follows the drag", order.items[3].label == "O1" and order.items[1].label == "O2")
shown.O1.scripts.OnDragStop(shown.O1)
check("only the order is kept", order.items[3].label == "O1" and #order.items == 5)
orderNode.scripts.OnClick(orderNode)
check("clicking the category again closes its actions", next(shownItemsByLabel()) == nil)
orderNode.scripts.OnClick(orderNode)
check("and opens them again", shownItemsByLabel().O1 ~= nil)
-- dragging a category closes the actions; the click that comes with the drop opens nothing
local otherNode = arrangeNode(ns.data.categories[1].title)
otherNode.scripts.OnDragStart(otherNode)
check("dragging a category closes the actions", next(shownItemsByLabel()) == nil)
otherNode.scripts.OnDragStop(otherNode)
otherNode.scripts.OnClick(otherNode)
check("the drop does not open the actions", next(shownItemsByLabel()) == nil)
now = now + 1
otherNode.scripts.OnClick(otherNode)
check("a later click does", next(shownItemsByLabel()) ~= nil)
-- Favorites cannot be reordered here
local favNodeA = arrangeNode("Favorites")
now = now + 1
favNodeA.scripts.OnClick(favNodeA)
check("Favorites shows no actions to drag", next(shownItemsByLabel()) == nil)
CharadesWheel:Hide()
for i = #ns.data.categories, 1, -1 do if ns.data.categories[i] == order then table.remove(ns.data.categories, i) end end
ns.RefreshAll()
GetTime = realGetTime
end

do
-- review fixes for reordering in the wheel
local realGetTime = GetTime
local now = 12000
GetTime = function() return now end
local cat = { title = "Follow", items = {} }
for i = 1, 4 do cat.items[i] = { label = "F" .. i, action = "/follow" .. i } end
table.insert(ns.data.categories, cat)
for _, c in ipairs(ns.data.categories) do c.wheelAngle = nil end
ns.RefreshAll()
-- the editor has F3 selected
ns.OpenEditor()
for _, row in ipairs(ns.editor.categoryRows) do if row.shown and row.categoryIndex and ns.data.categories[row.categoryIndex] == cat then row.scripts.OnClick(row) end end
ns.editor.itemRows[3].scripts.OnClick(ns.editor.itemRows[3], "LeftButton")
check("the editor shows F3", ns.editor.labelInput.text == "F3")
-- the wheel moves F1 onto F3's place, so F3 moves up
ns.ArrangeWheel()
local node
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Follow" and w.shown and rawget(w, "parent") == CharadesWheel then node = w end end
node.scripts.OnClick(node)
local shown = {}
for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then shown[w.labelText] = w end end
shown.F1.scripts.OnDragStart(shown.F1)
cursor = { 500 + shown.F3.x, 400 + shown.F3.y }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
shown.F1.scripts.OnDragStop(shown.F1)
check("F3 moved up in the list", cat.items[2].label == "F3")
-- Reset layout with the actions open closes them
CharadesWheel.arrangeBar.reset.scripts.OnClick(CharadesWheel.arrangeBar.reset)
local anyItem = false
for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then anyItem = true end end
check("Reset layout closes the open actions", not anyItem)
CharadesWheel:Hide()
-- Enter saves the item that was selected, not the one now at its old place
ns.RefreshEditor()
ns.editor.labelInput:SetText("F3 renamed")
ns.editor.labelInput.scripts.OnEnterPressed(ns.editor.labelInput)
check("Enter saves the selected item after the reorder", cat.items[2].label == "F3 renamed" and cat.items[3].label == "F1")
-- an empty category keeps its note while arranging
local empty = { title = "Hollow", items = {} }
table.insert(ns.data.categories, empty)
ns.ArrangeWheel()
local hollow
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Hollow" and w.shown and rawget(w, "parent") == CharadesWheel then hollow = w end end
now = now + 1
hollow.scripts.OnClick(hollow)
check("an empty category says so while arranging", CharadesWheel.center.text == "Hollow: empty")
CharadesWheel:Hide()
for i = #ns.data.categories, 1, -1 do if ns.data.categories[i] == cat or ns.data.categories[i] == empty then table.remove(ns.data.categories, i) end end
ns.RefreshAll()
GetTime = realGetTime
end

do
-- saved data from before the default places: built-ins without a place get theirs
local savedShared = CharadesDB.shared
CharadesDB.shared = { version = 8, favorites = {}, categories = {
  { title = "Social", defaultId = "greetings", items = {} },
  { title = "Moods", defaultId = "moods", wheelAngle = 195, items = {} },
  { title = "Mine", items = {} },
} }
ns.InitDatabase()
local migrated = CharadesDB.shared
check("v8 -> v9: a built-in category without a place gets its default", migrated.categories[1].wheelAngle == 60)
check("v8 -> v9: a place set by hand stays, now as clock degrees", migrated.categories[2].wheelAngle == 255)
check("v8 -> v9: own categories get none", migrated.categories[3].wheelAngle == nil)
CharadesDB.shared = savedShared
ns.InitDatabase()
end

do
-- a whole 1.0 profile keeps everything after updating to 1.1
local savedDB, savedCharDB = CharadesDB, CharadesCharDB
CharadesDB = {
  minimapAngle = 90, hideMinimapButton = true, hideAfterUse = true, showIcons = false, panelView = "all",
  wheelRightClickCancels = false, wheelConfirmClick = true, animatedOnly = false,
  shared = { version = 8, favorites = { "/dance", "/e bows deeply.; /wait 2; Well met!", "/hug" }, categories = {
    { title = "My Social", defaultId = "greetings", collapsed = true, items = {
      { label = "Wave", action = "/wave", icon = "@wave" },
      { label = "Long hello", action = "/bow; /wait 1; Hello there, friend!", icon = 132092 },
    } },
    { title = "RP", items = {
      { label = "Smile", action = "/e smiles :)", icon = "@smile" },
      { label = "OOC", action = "(OOC: brb; back soon)", icon = false },
    } },
  } },
}
CharadesCharDB = { useOwn = true, data = { version = 8, favorites = { "/cheer" }, categories = {
  { title = "Alt stuff", items = { { label = "Cheer", action = "/cheer" } } },
} } }
ns.InitDatabase()
local db = CharadesDB
check("1.0 settings stay", db.minimapAngle == 90 and db.hideMinimapButton == true and db.hideAfterUse == true and db.showIcons == false
    and db.panelView == "all" and db.wheelRightClickCancels == false and db.wheelConfirmClick == true and db.animatedOnly == false)
check("new settings get their defaults", db.theme == "MODERN" and db.showRecent ~= nil and db.recentCount ~= nil)
local shared = db.shared
check("1.0 favorites stay", #shared.favorites == 3 and shared.favorites[2] == "/e bows deeply.; /wait 2; Well met!")
check("1.0 categories stay", #shared.categories == 2 and shared.categories[1].title == "My Social" and shared.categories[1].collapsed == true
    and shared.categories[2].title == "RP")
check("1.0 items stay", #shared.categories[1].items == 2 and shared.categories[1].items[2].action == "/bow; /wait 1; Hello there, friend!"
    and shared.categories[1].items[2].icon == 132092 and shared.categories[2].items[2].icon == false)
check("1.0 text in parentheses still says the same", ns.SecureMacroFor(ns.PickVariant(shared.categories[2].items[2].action)) == "/s (OOC: brb; back soon)"
    and ns.SecureMacroFor(ns.PickVariant(shared.categories[2].items[1].action)) == "/e smiles :)")
check("a 1.0 character profile stays", ns.IsUsingOwnProfile() and ns.data == CharadesCharDB.data and ns.data.categories[1].title == "Alt stuff"
    and ns.data.favorites[1] == "/cheer")
CharadesDB, CharadesCharDB = savedDB, savedCharDB
ns.InitDatabase()
end
