-- A category of one action is that action: used right from the wheel and the quick menu
local R = ns.WheelRing
local function ringAt(clock, distance)
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function node(title)
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.label.text == title then return w end
  end
end
local function lipShown(n) return n.sector and n.sector.lip and n.sector.lip.shown end
local savedFavorites, savedCategories = ns.data.favorites, ns.data.categories
ns.data.favorites = { "/bow" }
ns.data.categories = {
  { title = "Group", items = { { label = "Hop", action = "/wave" }, { label = "Skip", action = "/bow" } } },
  { title = "Just roar", items = { { label = "Roar", action = "/roar" } } },
  { title = "Empty", items = {} },
}
ns.db.showRecent = false
ns.db.wheelConfirmClick = false
ns.SetWheelStyle("RING")
ns.SetTheme("MODERN")
cursor = { 500, 400 }
Charades_Wheel("down")
local group, direct, empty, fav = node("Group"), node("Just roar"), node("Empty"), node("Favorites")
check("direct: the category is in the wheel", direct ~= nil and direct.slot ~= nil)
check("direct: groups carry the bar on their outer edge, the direct one does not", lipShown(group) and lipShown(empty) and not lipShown(direct))
check("direct: the open category has no bar", fav ~= nil and not lipShown(fav))
check("direct: the bar in the theme's colour", group.sector.lip.vertex[4] == ns.THEMES.MODERN.ring.lip.normal[4])
check("direct: Modern uses the small bar", not group.sector.lip2.shown)
CharadesWheel:Hide()
ns.SetTheme("BLIZZARD")
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct = node("Group"), node("Just roar")
check("direct: Blizzard uses the larger bar", group.sector.lip2.shown and not group.sector.lip.shown and not direct.sector.lip2.shown)
CharadesWheel:Hide()
ns.SetTheme("MODERN")
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct, empty, fav = node("Group"), node("Just roar"), node("Empty"), node("Favorites")
-- pointing at it selects its action, no items open
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
local shownItems = 0
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "listIndex") and not rawget(w, "index") and rawget(w, "angle") then shownItems = shownItems + 1 end end
check("direct: pointing at it shows its name and no items", CharadesWheel.center.text == "Just roar" and shownItems == 0)
check("direct: it lights up as selected", direct.sector.fill.vertex[1] == ns.THEMES.MODERN.styles.normal.activeBg[1])
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("direct: releasing the key on it runs its action", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
-- further out in its direction: nothing selected, releasing does nothing
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.BandMiddle(1))
check("direct: further out selects nothing", not direct.sector.fill.vertex or direct.sector.fill.vertex[1] ~= ns.THEMES.MODERN.styles.normal.activeBg[1])
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("direct: releasing there does nothing", #log == 0 and not CharadesWheel.shown)
-- from an open group to the direct category: the group's items close
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(group.slot * 30, R.INNER_MIDDLE)
ringAt(group.slot * 30, R.INNER_MIDDLE)
check("direct: a group opens with its bar hidden", CharadesWheel.center.text == "Group" and not lipShown(group))
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
shownItems = 0
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "listIndex") and not rawget(w, "index") and rawget(w, "angle") then shownItems = shownItems + 1 end end
check("direct: the group's items close, its bar is back", shownItems == 0 and lipShown(group) and CharadesWheel.center.text == "Just roar")
-- a click on it uses it
ringAt(0, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE + 20)
log = {}
secureClick(CharadesSecureWheel, "LeftButton")
check("direct: a click on it runs its action", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
-- click to confirm: releasing the key does nothing, a click does
ns.db.wheelConfirmClick = true
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
log = {}
secureClick(CharadesSecureWheel, "LeftButton")
check("direct: click to confirm uses it on a click", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
ns.db.wheelConfirmClick = false
-- arranging: it moves, a click opens nothing
ns.ArrangeWheel()
direct = node("Just roar")
direct.scripts.OnClick(direct)
check("direct: arranging, a click shows no items", CharadesWheel.center.text == "Drag the categories" and CharadesWheel.shown)
CharadesWheel:Hide()

-- boxes: the bar on the outer edge, inside the box; a click on the node runs it
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct, fav = node("Group"), node("Just roar"), node("Favorites")
check("direct: boxes, groups carry the bar", group.lip.shown and not direct.lip.shown and not fav.lip.shown)
check("direct: boxes, the bar is short and thin", (group.lip.w == 12 and group.lip.h == 2) or (group.lip.w == 2 and group.lip.h == 12))
log = {}
direct.scripts.OnClick(direct)
check("direct: boxes, a click on it runs its action", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
CharadesWheel:Hide()

-- quick menu: an action row with the category's name, no submenu
ns.RefreshAll()
local mm, qm = CharadesMinimapButton, CharadesMinimapMenu
mm.scripts.OnClick(mm, "LeftButton")
local row
for _, r in ipairs(qm.rows) do if r.shown and r.entry and r.entry.label == "Just roar" then row = r end end
check("direct: quick menu lists it as an action without an arrow", row ~= nil and row.entry.kind == "action" and not row.arrow.shown)
log = {}
row.scripts.OnClick(row)
check("direct: quick menu runs it", last() == "EMOTE:ROAR" and not qm.shown)

-- Favorites with one item stays a group
ns.SetWheelStyle("RING")
cursor = { 500, 400 }
Charades_Wheel("down")
check("direct: Favorites with one item opens its item", CharadesWheel.center.text == "Favorites" and lipShown(node("Group")))
CharadesWheel:Hide()

-- further out from a direct category the hub is empty: releasing there uses nothing
cursor = { 500, 400 }
Charades_Wheel("down")
direct = node("Just roar")
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.BandMiddle(1))
check("direct: further out the hub is empty", CharadesWheel.center.text == "")
CharadesWheel:Hide()
-- a click on an open item's inner edge, over a direct neighbour, uses the item
ns.data.categories[1].items = {}
for i = 1, 8 do table.insert(ns.data.categories[1].items, { label = "G" .. i, action = "/bow" }) end
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = 120, 150
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct = node("Group"), node("Just roar")
ringAt(group.slot * 30, R.INNER_MIDDLE)
ringAt(group.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.ITEM_REACH - 2)
log = {}
secureClick(CharadesSecureWheel, "LeftButton")
check("direct: an item's edge over a direct neighbour runs the item", last() == "EMOTE:BOW")
CharadesWheel:Hide()
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = nil, nil

ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
