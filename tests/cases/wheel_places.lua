-- How many places the ring has: the category places (the editor's "Category slots") and a
-- category's places around the whole circle (the editor's "Action slots"), with the
-- sector textures of each number of places
local R = ns.WheelRing
local savedCategories, savedFavorites, savedRecent, savedPick = ns.data.categories, ns.data.favorites, ns.db.showRecent, ns.db.wheelPick
local savedRecentList, savedRecentCount = ns.data.recent, ns.db.recentCount
ns.SetWheelStyle("RING")
ns.SetTheme("MODERN")
ns.data.categories = {
  { title = "Greetings", items = { { label = "Wave", action = "/wave" }, { label = "Bow", action = "/bow" }, { label = "Hi", action = "/s Hi" } } },
  { title = "Dance", items = { { label = "Dance", action = "/dance" } } },
  { title = "Moods", items = { { label = "Cheer", action = "/cheer" }, { label = "Cry", action = "/cry" } } },
}
ns.data.favorites = { "/roar", "/silly" }
ns.db.showRecent = false
ns.db.wheelPick = "PLACE"
ns.db.wheelOpenFavorites = true

local function at(clock, distance)
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function ringTextures(name)
  local list = {}
  for _, w in ipairs(all) do
    if type(rawget(w, "tex")) == "string" and rawget(w, "tex"):find(name, 1, true) and w.shown and rawget(w, "parent") == CharadesWheel then table.insert(list, w) end
  end
  return list
end
local function node(title)
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.labelText == title then return w end
  end
end
local function shownItems()
  local list = {}
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "listIndex") and not rawget(w, "index") then list[w.listIndex] = w end
  end
  return list
end
local function open()
  cursor = { 500, 400 }
  secureHalf(CharadesSecureWheel, "WheelKey", true)
end
local function close()
  CharadesWheel:Hide()
end

-- The rules ------------------------------------------------------------------------------------

R.SetInnerSlots(7)
local slot3, exact3 = R.SlotFor(R.InnerClock(3))
local slotNear, exactNear = R.SlotFor(60)
local slotTop = R.SlotFor(359)
check("places: a saved place of the same number of places is exactly that place", slot3 == 3 and exact3)
check("places: another angle takes the nearest place, not exactly", slotNear == 1 and not exactNear and slotTop == 0)
R.SetInnerSlots(1)
check("places: never fewer than 2 category places", R.INNER_SLOTS == 2 and R.INNER_WIDTH == 180)
R.SetInnerSlots(12)
check("places: the circle has as many places as items, or as set, never fewer than the items",
  R.CirclePlaces(3) == 3 and R.CirclePlaces(3, 8) == 8 and R.CirclePlaces(10, 8) == 10 and R.CirclePlaces(1) == 2 and R.CirclePlaces(30) == 24)

-- Every number of places has its textures, the arc by the rule, each sector inside its square
local layers = { "shadow", "fill", "grain", "shade", "line", "line2", "inset", "metal", "stripe", "glow" }
local missing = {}
local function exists(name)
  local file = io.open("Textures/ring-" .. name .. ".tga", "rb")
  if file then file:close() else table.insert(missing, name) end
end
-- The farthest point of a sector (r1..r2, width degrees, pointing up) from a point on its axis
local function reach(r1, r2, width, middle)
  local far = 0
  for i = 0, 64 do
    local a = math.rad(-width / 2 + width * i / 64)
    for _, r in ipairs({ r1, r2 }) do
      far = math.max(far, math.sqrt((r * math.sin(a)) ^ 2 + (r * math.cos(a) - middle) ^ 2))
    end
  end
  return far
end
local fits, bandsAgree = true, true
for places = 2, 12 do
  local info = ns.RingTextures.inner[places]
  local name = places == 12 and "inner" or "inner" .. places
  for _, layer in ipairs(layers) do exists(name .. "-" .. layer) end
  exists(name .. "-lip"); exists(name .. "-lip2")
  -- (the shadow reaches 6 units out of the sector)
  if reach(54, 128, 360 / places, info.middle) + 6 > info.size / 2 then fits = false end
end
for places = 2, 24 do
  local info = ns.RingTextures.circle[places]
  for _, layer in ipairs(layers) do exists("circle" .. places .. "-" .. layer) end
  local band = 1
  while band < R.BANDS and places > math.floor(360 / R.ItemWidth(band)) do band = band + 1 end
  if info.band ~= band or R.CircleBand(places) ~= band then bandsAgree = false end
  local r1, r2 = R.BandRadii(info.band)
  if reach(r1 / R.scale, r2 / R.scale, 360 / places, info.middle) + 6 > info.size / 2 then fits = false end
end
check("places: every number of places has its textures", #missing == 0, table.concat(missing, ", "))
check("places: the arc of the circle's places as the rule says", bandsAgree)
check("places: every sector with its shadow inside its texture", fits)

-- Category slots (the editor) ----------------------------------------------------------------

local general = ns.generalPage
general.scripts.OnShow(general)
check("places: 12 category places by default", ns.db.wheelCategorySlots == 12 and ns.editor.categoryPlacesDropdown.text.text == "12 slots")
open()
check("places: 12 places, the free ones shown", #ringTextures("ring-inner-fill") == 12)
close()

-- (an open preview follows the setting)
ns.PreviewWheel()
pick(ns.editor.categoryPlacesDropdown, 4)
check("places: an open preview shows the places picked", CharadesWheel.shown and R.INNER_SLOTS == 4)
CharadesWheel:Hide()
pick(ns.editor.categoryPlacesDropdown, 6)
check("places: the dropdown sets the number", ns.db.wheelCategorySlots == 6 and ns.editor.categoryPlacesDropdown.text.text == "6 slots")
open()
local slotsTaken, distinct = {}, true
for _, title in ipairs({ "Favorites", "Greetings", "Dance", "Moods" }) do
  local n = node(title)
  if not n or slotsTaken[n.slot] then distinct = false else slotsTaken[n.slot] = true end
end
check("places: 6 places of 60 degrees, their own textures", #ringTextures("ring-inner6-fill") == 6 and #ringTextures("ring-inner-fill") == 0
  and node("Favorites").slot == 0 and distinct and node("Greetings").clock % 60 == 0)
local sector = node("Greetings").sector
check("places: a wider place has a larger texture", sector.fill.w == 256 * R.scale and sector.middle == 91 * R.scale)
check("places: a layer the theme does not show is never loaded", #(function()
  local list = {}
  for _, w in ipairs(all) do if rawget(w, "tex") and rawget(w, "tex"):find("ring-inner6-metal", 1, true) then table.insert(list, w) end end
  return list
end)() == 0)
local moods = node("Moods")
-- (twice: the cursor rests there, a quick move past would not open it)
at(moods.clock + 25, R.INNER_MIDDLE); at(moods.clock + 25, R.INNER_MIDDLE)
check("places: pointing anywhere in the wider place opens it", CharadesWheel.center.text == "Moods")
local greetingsNode = node("Greetings")
at(greetingsNode.clock - 28, R.INNER_MIDDLE); at(greetingsNode.clock - 28, R.INNER_MIDDLE)
check("places: (another, from the other side of its place)", CharadesWheel.center.text == "Greetings")
close()

-- The number set is the most the ring shows: 2 set, Favorites and the first category only
pick(ns.editor.categoryPlacesDropdown, 2)
open()
local shownNodes = 0
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then shownNodes = shownNodes + 1 end end
check("places: 2 set, the ring shows 2 (Favorites and the first category)", R.INNER_SLOTS == 2 and #ringTextures("ring-inner2-fill") == 2
  and shownNodes == 2 and node("Favorites") ~= nil and node(ns.data.categories[1].title) ~= nil and node(ns.data.categories[2].title) == nil)
check("places: the categories past them are not in the wheel", ns.WheelCategoryLimit() == 1)
close()
pick(ns.editor.categoryPlacesDropdown, "AUTO")
check("places: Auto", ns.db.wheelCategorySlots == "AUTO" and ns.editor.categoryPlacesDropdown.text.text == "Auto")
open()
check("places: Auto, as many places as categories, none free", #ringTextures("ring-inner4-fill") == 4)
close()
ns.data.categories[4] = { title = "Silly", items = { { label = "Silly", action = "/silly" } } }
open()
check("places: Auto, a new category makes a place for itself", #ringTextures("ring-inner5-fill") == 5 and node("Silly") ~= nil)
close()
table.remove(ns.data.categories, 4)

-- An arranged category: its saved place on the nearest place of the number now
ns.data.categories[3].wheelAngle = 90
pick(ns.editor.categoryPlacesDropdown, 4)
open()
check("places: an arranged place on 4 places", node("Moods").clock == 90)
close()
-- (an open preview follows the setting)
ns.PreviewWheel()
pick(ns.editor.categoryPlacesDropdown, 4)
check("places: an open preview shows the places picked", CharadesWheel.shown and R.INNER_SLOTS == 4)
CharadesWheel:Hide()
pick(ns.editor.categoryPlacesDropdown, 6)
open()
check("places: the same on 6 places: the nearest (halfway, the earlier)", node("Moods").clock == 60)
close()
ns.data.categories[3].wheelAngle = nil

-- Arranging with 7 places saves a place's clock; Recent's saved place on 7 places is its own
pick(ns.editor.categoryPlacesDropdown, 7)
ns.db.showRecent, ns.db.recentCount, ns.data.recent = true, 8, { "/wave" }
ns.data.recentWheelAngle = 360 / 7 * 4
open()
local recentNode = node("Recent")
check("places: Recent on its own place of 7", #ringTextures("ring-inner7-fill") == 7 and recentNode and recentNode.slot == 4)
close()
ns.ArrangeWheel()
local dance = node("Dance")
dance.scripts.OnDragStart(dance)
at(R.InnerClock(5), R.INNER_MIDDLE)
dance.scripts.OnDragStop(dance)
check("places: arranging snaps to the 7 places and saves the place", math.abs(ns.data.categories[2].wheelAngle - 360 / 7 * 5) < 1e-6)
close()
open()
check("places: and it is there next time", node("Dance").slot == 5)
close()
ns.data.categories[2].wheelAngle = nil
ns.db.showRecent, ns.data.recent, ns.data.recentWheelAngle = false, savedRecentList, nil
-- Auto with Recent on before its first item: its place counts already, so nothing moves when it
-- appears
pick(ns.editor.categoryPlacesDropdown, "AUTO")
ns.db.showRecent, ns.data.recent = true, {}
open()
local beforeRecent = node("Moods").clock
check("places: Auto counts Recent turned on, still empty", #ringTextures("ring-inner5-fill") == 5)
close()
ns.data.recent = { "/wave" }
open()
check("places: Recent appears in it, the categories stay", #ringTextures("ring-inner5-fill") == 5 and node("Recent") ~= nil and node("Moods").clock == beforeRecent)
close()
ns.db.showRecent, ns.data.recent = false, savedRecentList

-- In Boxes the number does nothing (the dropdown fades)
pick(general.wheelStyleDropdown, "BOXES")
check("places: faded in Boxes", ns.editor.categoryPlacesDropdown.alpha == 0.45 and ns.editor.categoryPlacesDropdown.enabled == false)
pick(general.wheelStyleDropdown, "RING")
check("places: back in the ring", ns.editor.categoryPlacesDropdown.alpha == 1 and ns.editor.categoryPlacesDropdown.enabled == true)

-- A larger wheel enlarges the large textures alike
local before = R.scale
R.SetScale(1.5)
check("places: the wheel size scales a larger texture", sector.fill.w == 256 * 1.5 and sector.middle == 91 * 1.5)
R.SetScale(before)
pick(ns.editor.categoryPlacesDropdown, 12)

-- The items around the whole circle (Pick by: Direction, as the gamepad) -------------------------

ns.db.wheelPick = "DIRECTION"
open()
local items = shownItems()
check("places: Favorites' 2 actions around the circle in 2 places", items[1].clock == 0 and items[2].clock == 180
  and #ringTextures("ring-circle2-fill") == 2)
close()
-- One action on Auto: no free place beside it, every direction picks it
ns.data.favorites = { "/roar" }
open()
at(180, 300)
check("places: one action on Auto, no free place, every direction picks it", #ringTextures("ring-circle2-fill") == 1 and CharadesWheel.center.text == "roar")
close()
ns.data.favorites = { "/roar", "/silly" }
open()
-- back to the categories, into Greetings: Auto, 3 places
at(0, 5)
secureClick(CharadesSecureWheelClicks, "LeftButton")
local greetings = node("Greetings")
at(greetings.clock, 300)
secureClick(CharadesSecureWheelClicks, "LeftButton")
items = shownItems()
check("places: Auto, the 3 actions in 3 places", items[1].clock == 0 and items[2].clock == 120 and items[3].clock == 240
  and #ringTextures("ring-circle3-fill") == 3)
local autoWidth = items[1].label.w
close()

-- 8 places: the actions keep theirs, the others free; pointing at a free one picks nothing
ns.data.categories[1].wheelSlots = 8
open()
at(0, 5)
secureClick(CharadesSecureWheelClicks, "LeftButton")
at(node("Greetings").clock, 300)
secureClick(CharadesSecureWheelClicks, "LeftButton")
items = shownItems()
check("places: 8 places, the actions at the first 3", items[1].clock == 0 and items[2].clock == 45 and items[3].clock == 90
  and #ringTextures("ring-circle8-fill") == 8)
check("places: narrower places give the labels less room", items[1].label.w < autoWidth)
at(40, 300)
check("places: the direction picks the action of its place", CharadesWheel.center.text == "Bow")
at(0, 300)
at(20, 300)
check("places: up to half a place away", CharadesWheel.center.text == "Wave")
at(180, 300)
log = {}
secureHalf(CharadesSecureWheel, "WheelKey", false)
check("places: pointing at a free place picks nothing", #log == 0 and not CharadesWheel.shown)
-- Boxes: on that many places too, the nearest box picks (no free places shown)
ns.SetWheelStyle("BOXES")
open()
at(0, 5)
secureClick(CharadesSecureWheelClicks, "LeftButton")
local boxGreetings = node("Greetings")
at((90 - boxGreetings.angle) % 360, 900)
secureClick(CharadesSecureWheelClicks, "LeftButton")
items = shownItems()
check("places: Boxes, the actions where 3 of 8 places are", items[1].x and items[2].x > 0 and items[2].y > items[3].y)
close()
ns.SetWheelStyle("RING")
-- 2 places for 3 actions: the circle shows the first 2, the third is not reached from any direction
ns.data.categories[1].wheelSlots = 2
open()
at(0, 5)
secureClick(CharadesSecureWheelClicks, "LeftButton")
at(node("Greetings").clock, 300)
secureClick(CharadesSecureWheelClicks, "LeftButton")
items = shownItems()
local thirdPicked = false
for clock = 0, 350, 10 do
  at(clock, 300)
  if CharadesWheel.center.text == "Hi" then thirdPicked = true end
end
check("places: 2 set for 3 actions, the circle shows the first 2", #items == 2 and #ringTextures("ring-circle2-fill") == 2 and not thirdPicked)
close()
-- (picking by place, the arcs show them all)
ns.db.wheelPick = "PLACE"
open()
at(node("Greetings").clock, R.INNER_MIDDLE); at(node("Greetings").clock, R.INNER_MIDDLE)
check("places: picking by place the arcs show all 3", #shownItems() == 3)
close()
ns.db.wheelPick = "DIRECTION"
-- the editor marks where the circle ends
ns.OpenEditor()
ns.RefreshAll()
for _, r in ipairs(ns.editor.categoryRows) do if r.categoryIndex == 1 then r.scripts.OnClick(r) end end
local circleEnd = ns.editor.itemRows[3]
check("places: the editor marks the actions past the circle's places", ns.editor.listNote.text:find("Around the circle the first 2", 1, true) ~= nil
  and circleEnd.divider.shown and circleEnd.dividerLabel.text:find("not around the circle", 1, true) ~= nil and not ns.editor.itemRows[2].divider.shown)
ns.editor:Hide()
ns.data.categories[1].wheelSlots = nil

-- The editor: per category, and for all
ns.OpenEditor()
ns.RefreshAll()
local ed = ns.editor
local row
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 3 then row = r end end
row.scripts.OnClick(row)
check("places: the editor shows Auto", ed.placesDropdown.text.text == "Auto")
-- (picked in the dropdown: the list marks where the circle ends at once)
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 1 then r.scripts.OnClick(r) end end
pick(ed.placesDropdown, 2)
check("places: picking a number marks the list at once", ed.listNote.text:find("first 2", 1, true) ~= nil and ed.itemRows[3].divider.shown)
pick(ed.placesDropdown, "AUTO")
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 3 then r.scripts.OnClick(r) end end
pick(ed.placesDropdown, 10)
check("places: the editor sets the category's places", ns.data.categories[3].wheelSlots == 10 and ed.placesDropdown.text.text == "10 slots"
  and ns.data.categories[1].wheelSlots == nil)
check("places: the long list in columns", ed.placesDropdown.list.w == 96 * 3 and #ed.placesDropdown.rows == 24)
ed.placesDropdown.scripts.OnClick(ed.placesDropdown)
local listOpen = ed.placesDropdown.list.shown
ed.scripts.OnHide(ed)
check("places: closing the options closes the open list", listOpen and not ed.placesDropdown.list.shown)
ed.scripts.OnShow(ed)
ed.placesForAllButton.scripts.OnClick(ed.placesForAllButton)
check("places: Set for all", ns.data.categories[1].wheelSlots == 10 and ns.data.categories[2].wheelSlots == 10 and ns.data.favoritesWheelSlots == 10
  and ed.status.text:find("10 action slots", 1, true) ~= nil)
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 0 then row = r end end
row.scripts.OnClick(row)
pick(ed.placesDropdown, "AUTO")
check("places: Favorites back to Auto", ns.data.favoritesWheelSlots == nil and ed.placesDropdown.text.text == "Auto")
open()
items = shownItems()
check("places: (Favorites in the wheel: Auto again)", items[2].clock == 180)
close()

-- Export and import keep them; bad numbers are dropped
ns.data.favoritesWheelSlots = 6
local exported = ns.ExportData(ns.data)
local imported = ns.ImportData(exported)
check("places: export and import keep them", exported:find('"wheelSlots": 10', 1, true) ~= nil and imported.categories[3].wheelSlots == 10
  and imported.favoritesWheelSlots == 6)
local bad = ns.ImportData((exported:gsub('"wheelSlots": 10', '"wheelSlots": 25', 1):gsub('"favoritesWheelSlots": 6', '"favoritesWheelSlots": 2.5')))
check("places: import drops a bad number", bad.categories[1].wheelSlots == nil and bad.categories[2].wheelSlots == 10 and bad.favoritesWheelSlots == nil)
-- Restore keeps a built-in category's places
ns.data.categories = ns.BuildDefaultData().categories
ns.data.categories[1].wheelSlots = 9
ns.ResetCategory(1)
check("places: Restore keeps them", ns.data.categories[1].wheelSlots == 9)

ns.data.categories, ns.data.favorites, ns.db.showRecent, ns.db.wheelPick = savedCategories, savedFavorites, savedRecent, savedPick
ns.data.recent, ns.db.recentCount, ns.data.favoritesWheelSlots = savedRecentList, savedRecentCount, nil
-- The saved data as a reload (or an import) prepares it: a place of 7 and places kept, bad ones dropped
local original = ns.data
local loaded = ns.DeepCopy(original)
loaded.categories = { { title = "One", items = {} }, { title = "Two", items = {} } }
loaded.categories[1].wheelAngle, loaded.categories[1].wheelSlots = 360 / 7 * 5, 8
loaded.categories[2].wheelAngle, loaded.categories[2].wheelSlots = 400, 30
loaded.favoritesWheelSlots = 5
ns.ReplaceActiveData(loaded)
check("places: saved data keeps a place of 7 and the places", math.abs(ns.data.categories[1].wheelAngle - 360 / 7 * 5) < 1e-9
  and ns.data.categories[1].wheelSlots == 8 and ns.data.favoritesWheelSlots == 5)
check("places: saved data drops a bad place and bad places", ns.data.categories[2].wheelAngle == nil and ns.data.categories[2].wheelSlots == nil)
ns.ReplaceActiveData(original)
ns.RefreshAll()
