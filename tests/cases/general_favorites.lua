-- Show Favorites and Open on Favorites (General page)
local R = ns.WheelRing
local function ringAt(clock, distance)
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function shownNodes()
  local list = {}
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then list[w.label.text] = w end
  end
  return list
end
local savedFavorites, savedCategories = ns.data.favorites, ns.data.categories
local savedRecentAngle = ns.data.recentWheelAngle
ns.data.favorites = { "/wave", "/bow" }
ns.data.categories = {}
for index = 1, 13 do
  table.insert(ns.data.categories, { title = "C" .. index, items = { { label = "Hop " .. index, action = "/wave" } } })
end
ns.db.showRecent = false
ns.SetWheelStyle("RING")
check("favorites option: both on by default", ns.db.wheelShowFavorites == true and ns.db.wheelOpenFavorites == true)

-- on: as before, Favorites under the cursor and open, also when empty
ns.data.favorites = {}
cursor = { 300, 200 }
Charades_Wheel("down")
check("favorites option: an empty Favorites is still in the wheel", shownNodes()["Favorites"] ~= nil and CharadesWheel.center.text == "Favorites: empty")
check("favorites option: the Favorites node under the cursor", CharadesWheel.cx == 300 - shownNodes()["Favorites"].x and CharadesWheel.cy == 200 - shownNodes()["Favorites"].y)
CharadesWheel:Hide()
ns.data.favorites = { "/wave", "/bow" }

-- Favorites moved to the bottom: the wheel opens with it under the cursor, open; Recent beside it
-- (five categories: free places, so Recent can be beside it)
local allCategories = ns.data.categories
ns.data.categories = { allCategories[1], allCategories[2], allCategories[3], allCategories[4], allCategories[5] }
ns.data.favoritesWheelAngle = 180
ns.db.showRecent = true
ns.RecordRecent("/wave")
cursor = { 300, 200 }
Charades_Wheel("down")
local moved = shownNodes()
check("favorites option: moved Favorites at its place, under the cursor, open", moved["Favorites"].slot == 6
  and CharadesWheel.cx == 300 - moved["Favorites"].x and CharadesWheel.cy == 200 - moved["Favorites"].y and CharadesWheel.center.text == "Favorites")
check("favorites option: Recent beside the moved Favorites", moved["Recent"] ~= nil and moved["Recent"].slot == 7)
CharadesWheel:Hide()
ns.ClearRecent()
ns.db.showRecent = false
ns.data.favoritesWheelAngle = nil
ns.data.categories = allCategories

-- Open on Favorites off: the middle under the cursor, nothing open
ns.db.wheelOpenFavorites = false
cursor = { 300, 200 }
Charades_Wheel("down")
check("favorites option: off opens with the middle under the cursor", CharadesWheel.cx == 300 and CharadesWheel.cy == 200)
check("favorites option: and nothing open", CharadesWheel.center.text == "" and #(function() local l = {} for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "listIndex") and not rawget(w, "index") and rawget(w, "angle") then table.insert(l, w) end end return l end)() == 0)
cursor = { 500, 400 }
ringAt(0, R.INNER_MIDDLE)
check("favorites option: pointing at Favorites opens it", CharadesWheel.center.text == "Favorites")
CharadesWheel:Hide()
ns.db.wheelOpenFavorites = true

-- Show Favorites off: no Favorites, the whole ring for categories, the middle under the cursor
ns.db.wheelShowFavorites = false
check("favorites option: the ring has room for 12 categories", ns.WheelCategoryLimit() == 12)
ns.db.showRecent = true
check("favorites option: 11 with Recent", ns.WheelCategoryLimit() == 11)
ns.db.showRecent = false
check("favorites option: boxes keep 12", (function() ns.db.wheelStyle = "BOXES"; local n = ns.WheelCategoryLimit(); ns.db.wheelStyle = "RING"; return n end)() == 12)
cursor = { 300, 200 }
Charades_Wheel("down")
local nodes = shownNodes()
local count = 0
for _ in pairs(nodes) do count = count + 1 end
check("favorites option: no Favorites in the wheel", nodes["Favorites"] == nil)
check("favorites option: 12 categories fill the ring", count == 12 and nodes["C12"] ~= nil and nodes["C13"] == nil)
check("favorites option: off opens with the middle under the cursor too", CharadesWheel.cx == 300 and CharadesWheel.cy == 200 and CharadesWheel.center.text == "")
CharadesWheel:Hide()

-- a category can be dragged to Favorites' place while it is off
ns.ArrangeWheel()
nodes = shownNodes()
local top
for _, w in pairs(nodes) do if w.slot == 0 then top = w end end
local mover = nodes["C12"] ~= top and nodes["C12"] or nodes["C11"]
local moverCategory = ns.data.categories[mover.index]
mover.scripts.OnDragStart(mover)
ringAt(0, R.INNER_MIDDLE)
mover.scripts.OnDragStop(mover)
check("favorites option: a category takes Favorites' place", moverCategory.wheelAngle == 0 and mover.slot == 0)
CharadesWheel:Hide()

-- Favorites on again: it takes its place back, the category there moves on, the last one drops out
ns.db.wheelShowFavorites = true
ns.ArrangeWheel()
nodes = shownNodes()
check("favorites option: Favorites back at the top", nodes["Favorites"] ~= nil and nodes["Favorites"].slot == 0)
local moved
for _, w in pairs(nodes) do if w.index and ns.data.categories[w.index - 1] == moverCategory then moved = w end end
check("favorites option: the category there moves on, its place kept", (moved == nil or moved.slot ~= 0) and moverCategory.wheelAngle == 0)
check("favorites option: the last category drops out", nodes["C11"] ~= nil and nodes["C12"] == nil)
CharadesWheel:Hide()
-- off again: it is back at the top
ns.db.wheelShowFavorites = false
ns.ArrangeWheel()
nodes = shownNodes()
local back
for _, w in pairs(nodes) do if ns.data.categories[w.index] == moverCategory then back = w end end
check("favorites option: off again, the category is back at the top", back ~= nil and back.slot == 0)
CharadesWheel:Hide()
-- the one on Favorites' place pushes no other arranged category when Favorites comes back
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = 30, 60
ns.db.wheelShowFavorites = true
ns.ArrangeWheel()
nodes = shownNodes()
check("favorites option: arranged neighbours keep their places", nodes["C1"].slot == 1 and nodes["C2"].slot == 2)
local pushed
for _, w in pairs(nodes) do if ns.data.categories[w.index - 1] == moverCategory then pushed = w end end
check("favorites option: the displaced one takes a free place", pushed == nil or (pushed.slot ~= 0 and pushed.slot ~= 1 and pushed.slot ~= 2))
CharadesWheel:Hide()
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = nil, nil
ns.db.wheelShowFavorites = false
-- Recent takes the top in the ring without Favorites, when it is free
moverCategory.wheelAngle = nil
ns.db.showRecent = true
ns.RecordRecent("/wave")
local savedList = ns.data.categories
ns.data.categories = { { title = "Solo", items = { { label = "A", action = "/wave" }, { label = "B", action = "/bow" } }, wheelAngle = 90 } }
ns.ArrangeWheel()
nodes = shownNodes()
check("favorites option: ring, Recent at the top without Favorites", nodes["Recent"] ~= nil and nodes["Recent"].slot == 0)
CharadesWheel:Hide()
ns.data.categories = savedList
ns.ClearRecent()
ns.db.showRecent = false

-- the preview opens as the key would
ns.PreviewWheel()
check("favorites option: preview without Favorites opens nothing", CharadesWheel.shown and CharadesWheel.center.text == "")
CharadesWheel:Hide()

-- Recent alone takes Favorites' place in boxes, and nothing breaks without any node
ns.SetWheelStyle("BOXES")
ns.db.showRecent = true
ns.RecordRecent("/wave")
cursor = { 300, 200 }
Charades_Wheel("down")
local recentBox
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.label.text == "Recent" then recentBox = w end end
check("favorites option: boxes, Recent alone at the top", recentBox ~= nil and math.abs(recentBox.x) < 0.01 and recentBox.y > 0)
check("favorites option: boxes, the middle under the cursor", CharadesWheel.cx == 300 and CharadesWheel.cy == 200)
CharadesWheel:Hide()
ns.ClearRecent()
ns.db.showRecent = false
ns.data.categories = {}
for _, style in ipairs({ "BOXES", "RING" }) do
  ns.SetWheelStyle(style)
  local ok = pcall(function() Charades_Wheel("down"); CharadesWheel:Hide(); ns.PreviewWheel(); CharadesWheel:Hide(); ns.ArrangeWheel(); CharadesWheel:Hide() end)
  check("favorites option: an empty wheel opens (" .. style .. ")", ok)
end

-- the editor fades what the wheel leaves out, under a divider
ns.data.categories = {}
for index = 1, 13 do
  table.insert(ns.data.categories, { title = "C" .. index, items = {} })
end
ns.db.wheelShowFavorites = true
ns.db.showRecent = true
ns.RefreshAll()
local rows = ns.editor.categoryRows
-- row 1 is Favorites, row k + 1 is category k; with Recent the ring has room for 10
check("editor: Favorites not faded while shown", rows[1].icon.alpha == 1 and rows[1].star.alpha == 1)
check("editor: a divider above the first category not in the wheel", rows[12].divider.shown and rows[12].dividerLabel.text:find("not in the wheel") ~= nil and not rows[11].divider.shown)
check("editor: categories past it faded", rows[12].icon.alpha < 1 and rows[11].icon.alpha == 1)
ns.db.wheelShowFavorites = false
ns.RefreshAll()
check("editor: Favorites faded when off", rows[1].icon.alpha < 1 and rows[1].star.alpha < 1)
check("editor: one more category fits", rows[12].icon.alpha == 1 and not rows[12].divider.shown)
ns.db.wheelShowFavorites = true
ns.db.showRecent = false
ns.RefreshAll()

-- the General page: Open on Favorites greys out while Show Favorites is off
local page = ns.generalPage
page:Show()
page.showFavoritesCheck:SetChecked(false)
page.showFavoritesCheck.scripts.OnClick(page.showFavoritesCheck)
check("general: Show Favorites off", ns.db.wheelShowFavorites == false and page.openFavoritesCheck.enabled == false and page.openFavoritesCheck.alpha < 1)
page.showFavoritesCheck:SetChecked(true)
page.showFavoritesCheck.scripts.OnClick(page.showFavoritesCheck)
check("general: Show Favorites on", ns.db.wheelShowFavorites == true and page.openFavoritesCheck.enabled == true and page.openFavoritesCheck.alpha == 1)
page.openFavoritesCheck:SetChecked(false)
page.openFavoritesCheck.scripts.OnClick(page.openFavoritesCheck)
check("general: Open on Favorites off", ns.db.wheelOpenFavorites == false)
page.openFavoritesCheck:SetChecked(true)
page.openFavoritesCheck.scripts.OnClick(page.openFavoritesCheck)
page:Hide()

ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.data.recentWheelAngle = savedRecentAngle
ns.db.wheelShowFavorites, ns.db.wheelOpenFavorites = true, true
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
