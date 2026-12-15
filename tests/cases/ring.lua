-- The ring wheel (wheel style "Ring")
ns.CancelSequence(); timers = {}
local R = ns.WheelRing
-- pure geometry
check("ring: places of the categories", R.InnerSlot(0) == 0 and R.InnerSlot(14) == 0 and R.InnerSlot(16) == 1 and R.InnerSlot(350) == 0 and R.InnerSlot(180) == 6)
local _, _, c1 = R.ItemPlace(0, 1, 1)
local b3, p3, c3 = R.ItemPlace(0, 6, 3)
check("ring: an arc is centred over its category", c1 == 0 and b3 == 1 and p3 == 3 and c3 == 360 - R.ItemWidth(1) / 2)
local b9, p9, c9 = R.ItemPlace(90, 10, 9)
check("ring: the ninth item starts the next arc", b9 == 2 and p9 == 1 and c9 == 90 - R.ItemWidth(2) / 2)
local _, _, c8 = R.ItemPlace(90, 10, 8)
check("ring: a full arc spans 8 places", c8 == 90 + 3.5 * R.ItemWidth(1))
check("ring: items further out take fewer degrees, about as wide", R.ItemWidth(1) > R.ItemWidth(2) and R.ItemWidth(2) > R.ItemWidth(3)
    and math.abs(math.rad(R.ItemWidth(1)) * R.BandMiddle(1) - math.rad(R.ItemWidth(3)) * R.BandMiddle(3)) < 4)
check("ring: items by direction", R.ItemAt(0, 6, 1, 350) == 3 and R.ItemAt(0, 6, 1, 0.1) == 4 and R.ItemAt(0, 6, 1, 3 * R.ItemWidth(1) + 1) == nil and R.ItemAt(0, 6, 1, 360 - 3 * R.ItemWidth(1) - 1) == nil)
check("ring: items in the second arc", R.ItemAt(90, 10, 2, 82) == 9 and R.ItemAt(90, 10, 2, 98) == 10 and R.ItemAt(90, 10, 2, 120) == nil)
check("ring: arcs by distance", R.BandAt(R.BandMiddle(1), 6) == 1 and R.BandAt(400, 6) == 1 and R.BandAt(R.BandMiddle(1), 20) == 1 and R.BandAt(R.BandMiddle(2), 20) == 2 and R.BandAt(R.BandMiddle(3), 20) == 3 and R.BandAt(500, 12) == 2)
check("ring: the wheel grows with its arcs", R.Size(3) < R.Size(9) and R.Size(9) < R.Size(17) and R.Size(0) == R.Size(8))
-- turning a texture: a point to the right of a texture turned a quarter clockwise shows its top
local coords
R.Turn({ SetTexCoord = function(_, ...) coords = { ... } end }, 90)
local function near(a, b) return math.abs(a - b) < 1e-9 end
-- upper left corner (-0.5, 0.5) turned back: reads the texture at (-0.5, -0.5) -> u 0, v 1
check("ring: textures turn clockwise", near(coords[1], 0) and near(coords[2], 1) and near(coords[5], 0) and near(coords[6], 0))

-- the wheel in the ring style
local savedFavorites = ns.data.favorites
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
ns.db.showRecent = false
check("ring: boxes have room for 12 categories", ns.db.wheelStyle == "BOXES" and ns.WheelCategoryLimit() == 12)
ns.SetWheelStyle("RING")
check("ring: room for 11 categories next to Favorites without Recent", ns.WheelCategoryLimit() == 11)
ns.db.showRecent = true
check("ring: room for 10 categories with Favorites and Recent", ns.WheelCategoryLimit() == 10)
ns.db.showRecent = false
ns.db.wheelStyle = "SOMETHING"
check("ring: a style it does not know is the ring", ns.WheelCategoryLimit() == 11)
ns.db.wheelStyle = "RING"
-- icons turn with their sector: upright at the top, bottom and sides
local turned = {}
local probe = { SetRotation = function(self, r) turned[#turned + 1] = r end }
for _, clock in ipairs({ 0, 30, 45, 60, 90, 180, 270, 300 }) do
  ns.SetIconRotation(probe, -math.rad((clock + 45) % 90 - 45))
end
local function deg(r) return math.floor(-math.deg(r) + 0.5) end
check("ring: SetIconRotation passes the turn on", deg(turned[1]) == 0 and deg(turned[2]) == 30 and deg(turned[3]) == -45)
-- labels: outside the icon, as wide as their sector allows, alike on both halves
local r1b, r2b = R.BandRadii(1)
local w1 = R.ItemWidth(1)
local up = R.Content(90 - w1 / 2, r1b, r2b, w1, true, 20)
local down = R.Content(90 + w1 / 2, r1b, r2b, w1, true, 20)
check("ring: side sectors above and below the middle lay out alike", up.labelWidth == down.labelWidth)
local top = R.Content(0, r1b, r2b, w1, true, 20)
check("ring: at the top the label stands outside the icon", top.labelRadius > top.iconRadius and top.labelWidth > 20)
local inner = R.Content(0, R.INNER_RADIUS1, R.INNER_RADIUS2, R.INNER_WIDTH, false, 20)
check("ring: without an icon the label takes the middle", inner.labelWidth > 30)
check("ring: no turning where the client cannot", pcall(ns.SetIconRotation, {}, 1))
-- a label of several words too long for one line takes two, in a box the sector has room for
local r1w, r2w = R.BandRadii(1)
local wrapContent = R.Content(0, r1w, r2w, R.ItemWidth(1), true, 20)
check("ring: room for two lines too", wrapContent.twoLineWidth > 10 and wrapContent.twoLineRadius <= wrapContent.labelRadius)
-- labels stay level and alike on both halves of the wheel
check("ring: labels alike left and right", R.Content(60, r1w, r2w, R.ItemWidth(1), true, 20).labelWidth == R.Content(300, r1w, r2w, R.ItemWidth(1), true, 20).labelWidth)
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
local labelsSeen = {}
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and rawget(w, "label") and not rawget(w, "index") then
    rawset(w.label, "GetStringWidth", function(self) return #(self.text or "") * 5 end)
    labelsSeen[#labelsSeen + 1] = w
  end
end
ns.data.favorites = { "Hello there friend" }
local savedLabel = ns.LabelFor
ns.LabelFor = function(action) if action == "Hello there friend" then return "Hello there friend" end return savedLabel(action) end
cursor = { 500, 400 }
Charades_Wheel("down")
local wrapped, single
for _, w in ipairs(labelsSeen) do
  if w.shown and w.label.text == "Hello there friend" then wrapped = w end
end
check("ring: a long label of several words wraps to two lines", wrapped ~= nil and wrapped.label.h == 2 * R.LINE_HEIGHT)
CharadesWheel:Hide()
ns.data.favorites = { "/sit" }
Charades_Wheel("down")
for _, w in ipairs(labelsSeen) do
  if w.shown and w.label.text == ns.LabelFor("/sit") then single = w end
end
check("ring: a short label stays on one line", single ~= nil and single.label.h == R.LINE_HEIGHT)
-- what the wrapped label was given: its width, wrapping and two lines at most; never a turn
local given = {}
rawset(wrapped.label, "SetWordWrap", function(self, v) given.wrap = v end)
rawset(wrapped.label, "SetMaxLines", function(self, v) given.lines = v end)
rawset(wrapped.label, "SetRotation", function(self, v) given.turn = v end)
CharadesWheel:Hide()
ns.data.favorites = { "Hello there friend" }
Charades_Wheel("down")
check("ring: the wrapped label wraps, in two lines at most, as wide as two lines allow", given.wrap == true and given.lines == 2 and wrapped.label.w == wrapContent.twoLineWidth)
check("ring: the label stays level", given.turn == nil)
CharadesWheel:Hide()
ns.data.favorites = { "Hellotherefriend" }
local savedLabel2 = ns.LabelFor
ns.LabelFor = function(action) return action end
Charades_Wheel("down")
check("ring: one long word stays on one line", given.wrap == false and given.lines == 1 and wrapped.label.h == R.LINE_HEIGHT)
-- in a slanted sector the two-line box is narrower than a word: the label stays on one line
local r1d, r2d = R.BandRadii(1)
local slanted = R.Content(45, r1d, r2d, R.ItemWidth(1), true, 20)
check("ring: slanted sectors have little room for two lines", slanted.twoLineWidth < 5 * #"Hello")
CharadesWheel:Hide()
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "Hello there friend" }
ns.LabelFor = function(action) if action == "Hello there friend" then return action end return savedLabel2(action) end
-- with an icon, as most items have (without one the label gets more room)
local savedIconFor = ns.IconFor
ns.IconFor = function(action) if action == "Hello there friend" then return "@wave" end return savedIconFor(action) end
Charades_Wheel("down")
ns.IconFor = savedIconFor
local slantedLabel
for _, w in ipairs(labelsSeen) do
  if w.shown and w.label.text == "Hello there friend" then slantedLabel = w end
end
local _, _, helloClock = R.ItemPlace(0, 6, 6)
local helloContent = R.Content(helloClock, r1d, r2d, R.ItemWidth(1), true, 20)
check("ring: a word too wide for two lines keeps one line", helloContent.twoLineWidth < 5 * #"Hello" and slantedLabel ~= nil and slantedLabel.icon.shown and slantedLabel.label.h == R.LINE_HEIGHT)
CharadesWheel:Hide()
ns.LabelFor = savedLabel2
rawset(wrapped.label, "SetWordWrap", nil); rawset(wrapped.label, "SetMaxLines", nil); rawset(wrapped.label, "SetRotation", nil)
CharadesWheel:Hide()
ns.LabelFor = savedLabel
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
local realRotation = ns.SetIconRotation
local rotations = {}
ns.SetIconRotation = function(texture, r) rotations[texture] = r end
cursor = { 500, 400 }
Charades_Wheel("down")
ns.SetIconRotation = realRotation
local turnsOk, seen = true, 0
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and type(rawget(w, "clock")) == "number" and rawget(w, "icon") then
    seen = seen + 1
    local want = -math.rad((w.clock + 45) % 90 - 45)
    if not rotations[w.icon] or math.abs(rotations[w.icon] - want) > 1e-9 then turnsOk = false end
  end
end
check("ring: every icon in the wheel turns with its sector", turnsOk and seen > 6)
CharadesWheel:Hide()
local function ringAt(clock, distance)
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
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: opens with Favorites", CharadesWheel.shown and CharadesWheel.center.text == "Favorites")
check("ring: the boxes' hub is hidden", not CharadesWheel.hub.shown and #ringTextures("ring-hub-fill") == 1)
check("ring: 12 category places", #ringTextures("ring-inner-fill") == 12)
check("ring: one arc of 6 items", #ringTextures("ring-band1-fill") == 6 and #ringTextures("ring-band2-fill") == 0)
ringAt(0, R.INNER_MIDDLE)
check("ring: Favorites under the cursor", CharadesWheel.center.text == "Favorites")
local _, _, waveClock = R.ItemPlace(0, 6, 3)
ringAt(waveClock, R.BandMiddle(1))
check("ring: pointing at an item selects it", CharadesWheel.center.text == ns.LabelFor("/wave"))
ringAt(waveClock, 400)
check("ring: further out in the same direction too", CharadesWheel.center.text == ns.LabelFor("/wave"))
ringAt(90, R.BandMiddle(1))
check("ring: away from the arc selects nothing", CharadesWheel.center.text == "Favorites")
ringAt(waveClock, R.BandMiddle(1))
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("ring: releasing the key uses the item", last() == "EMOTE:WAVE" and not CharadesWheel.shown)

-- another category opens when pointed at
cursor = { 500, 400 }
Charades_Wheel("down")
local other
local function isGroup(title) for _, c in ipairs(ns.data.categories) do if c.title == title then return #c.items ~= 1 end end end
for _, w in ipairs(all) do
  if rawget(w, "slot") and rawget(w, "slot") ~= 0 and w.shown and rawget(w, "parent") == CharadesWheel and rawget(w, "index") then other = w end
end
check("ring: a category on another place", other ~= nil)
ringAt(other.slot * 30, R.INNER_MIDDLE)
ringAt(other.slot * 30, R.INNER_MIDDLE)
check("ring: pointing at it opens it", CharadesWheel.center.text:find(other.label.text, 1, true) == 1)
local free
for slot = 0, 11 do
  local taken = false
  for _, w in ipairs(all) do if rawget(w, "slot") == slot and w.shown and rawget(w, "index") and rawget(w, "parent") == CharadesWheel then taken = true end end
  if not taken then free = slot end
end
ringAt(free * 30, R.INNER_MIDDLE)
-- a group stays open; a category of one action is no longer selected there, so the hub is empty
check("ring: a free place opens nothing", CharadesWheel.center.text:find(other.label.text, 1, true) == 1
    or (not isGroup(other.label.text) and CharadesWheel.center.text == ""))
CharadesWheel:Hide()

-- a second arc for items 9 to 16
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow", "/cry", "/laugh", "/roar", "/flex" }
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: 8 in the first arc, 2 in the second", #ringTextures("ring-band1-fill") == 8 and #ringTextures("ring-band2-fill") == 2)
local _, _, roarClock = R.ItemPlace(0, 10, 9)
ringAt(roarClock, R.BandMiddle(2))
check("ring: an item in the second arc", CharadesWheel.center.text == ns.LabelFor("/roar"))
local _, _, sitClock = R.ItemPlace(0, 10, 1)
ringAt(sitClock, R.BandMiddle(1))
check("ring: the first arc under it", CharadesWheel.center.text == ns.LabelFor("/sit"))
ringAt(sitClock, R.BandMiddle(2))
check("ring: pointing past it where the second arc is shorter", CharadesWheel.center.text == ns.LabelFor("/sit"))
ringAt(sitClock, 500)
check("ring: and far past it", CharadesWheel.center.text == ns.LabelFor("/sit"))
CharadesWheel:Hide()
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }

-- a category next to the open one does not open on the way out to an item above it
local neighbour = ns.data.categories[1]
local savedAngle = neighbour.wheelAngle
local realGetTime, now = GetTime, 1000
GetTime = function() return now end
neighbour.wheelAngle = 330
cursor = { 500, 400 }
Charades_Wheel("down")
-- a straight move at about 390 units a second from Favorites to its first item, across the
-- outer half of the neighbour at 330
local _, _, firstClock = R.ItemPlace(0, 6, 1)
local sx, sy = 0, R.INNER_MIDDLE
local ex, ey = math.sin(math.rad(firstClock)) * R.BandMiddle(1), math.cos(math.rad(firstClock)) * R.BandMiddle(1)
local crossed = false
for step = 0, 10 do
  local x, y = sx + (ex - sx) * step / 10, sy + (ey - sy) * step / 10
  cursor = { 500 + x, 400 + y }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  local c, d = R.Polar(x, y)
  if R.InnerSlot(c) == 11 and d > R.INNER_MIDDLE and d < R.ITEM_REACH then crossed = true end
  now = now + 0.03
end
check("ring: the move crosses the neighbour", crossed)
check("ring: heading out over a neighbour keeps the open category", CharadesWheel.center.text == ns.LabelFor("/sit"))
CharadesWheel:Hide()
cursor = { 500, 400 }
Charades_Wheel("down")
-- the same move slowly (about 85 units a second): longer over the neighbour than a rest takes
for step = 0, 45 do
  local x, y = sx + (ex - sx) * step / 45, sy + (ey - sy) * step / 45
  cursor = { 500 + x, 400 + y }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  now = now + 0.03
end
check("ring: a slow move over a neighbour keeps the open category", CharadesWheel.center.text == ns.LabelFor("/sit"))
ringAt(335, 105)
now = now + 0.2
ringAt(335, 105)
check("ring: a short stop on the neighbour keeps it", CharadesWheel.center.text == "Favorites")
-- a hand tremor: 1-2 units back and forth every frame (fast per frame, but going nowhere)
for frame = 1, 10 do
  now = now + 0.016
  ringAt(335 + (frame % 2) * 0.6, 105 + (frame % 2) * 1.2)
end
check("ring: a slight tremor still counts as resting", (CharadesWheel.center.text or ""):find(neighbour.title, 1, true) == 1)
now = now + 0.2
ringAt(335, 105)
check("ring: resting on the neighbour opens it", (CharadesWheel.center.text or ""):find(neighbour.title, 1, true) == 1)
CharadesWheel:Hide()
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(350, R.INNER_MIDDLE - 15)
now = now + 0.05
ringAt(331, R.INNER_MIDDLE - 15)
check("ring: moving along the inner half opens a neighbour at once", (CharadesWheel.center.text or ""):find(neighbour.title, 1, true) == 1)
CharadesWheel:Hide()
neighbour.wheelAngle = savedAngle
GetTime = realGetTime

-- a click on an item's sector (in combat the catcher gets it)
cursor = { 500, 400 }
Charades_Wheel("down")
inCombat = true
local _, _, bowClock = R.ItemPlace(0, 6, 6)
ringAt(bowClock, R.BandMiddle(1) + 25)
log = {}
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
check("ring: a click anywhere on the sector uses it", last() == "EMOTE:BOW" and not CharadesWheel.shown)
inCombat = false

-- Arrange and Options in the hub
cursor = { 500, 400 }
Charades_Wheel("down")
mods.shift = true
cursor = { 500, 404 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("ring: Shift shows the icons in the hub", CharadesWheel.arrangeIcon.shown and CharadesWheel.settingsIcon.shown and not CharadesWheel.center.shown)
cursor = { 500, 400 - 27 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("ring: Options under Arrange", CharadesWheel.arrangeLabel.text == "Options")
cursor = { 500, 404 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("ring: releasing on Arrange arranges", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
mods.shift = false

-- dragging a category to a free place
local dragged
for _, w in ipairs(all) do
  if rawget(w, "slot") and rawget(w, "slot") > 1 and w.shown and rawget(w, "index") and rawget(w, "parent") == CharadesWheel then dragged = dragged or w end
end
local freeSlot
for slot = 11, 2, -1 do
  local taken = false
  for _, w in ipairs(all) do if rawget(w, "slot") == slot and w.shown and rawget(w, "index") and rawget(w, "parent") == CharadesWheel then taken = true end end
  if not taken then freeSlot = freeSlot or slot end
end
local draggedCategory = ns.data.categories[dragged.index - 1]
dragged.scripts.OnDragStart(dragged)
ringAt(freeSlot * 30, R.INNER_MIDDLE)
dragged.scripts.OnDragStop(dragged)
check("ring: a dragged category lands on its place", draggedCategory.wheelAngle == freeSlot * 30 and dragged.slot == freeSlot)
local firstCategoryNode
for _, w in ipairs(all) do if rawget(w, "index") == 2 and rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "slot") then firstCategoryNode = w end end
dragged = firstCategoryNode
local before = ns.data.categories[1].wheelAngle
dragged.scripts.OnDragStart(dragged)
ringAt(0, R.INNER_MIDDLE)
dragged.scripts.OnDragStop(dragged)
local favoritesNode
for _, w in ipairs(all) do if rawget(w, "index") == 1 and rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "slot") then favoritesNode = w end end
check("ring: a category dropped on Favorites swaps places with it", ns.data.categories[1].wheelAngle == 0
  and ns.data.favoritesWheelAngle == R.InnerClock(R.SlotFor(before or 30)) and favoritesNode.slot == R.SlotFor(before or 30))
-- Favorites dragged back to the top: the category goes back too
favoritesNode.scripts.OnDragStart(favoritesNode)
ringAt(0, R.INNER_MIDDLE)
favoritesNode.scripts.OnDragStop(favoritesNode)
check("ring: Favorites dragged back to the top, not moved any more", favoritesNode.slot == 0 and ns.data.favoritesWheelAngle == nil
  and ns.data.categories[1].wheelAngle == R.InnerClock(R.SlotFor(before or 30)))
ns.data.favoritesWheelAngle, ns.data.categories[1].wheelAngle = nil, before
CharadesWheel:Hide(); ns.ArrangeWheel()
dragged.scripts.OnDragStart(dragged)
ringAt(30, R.INNER_MIDDLE)
dragged.scripts.OnDragStop(dragged)
check("ring: without Recent its usual place is free for a category", ns.data.categories[1].wheelAngle == 30)
-- Recent appears: it takes a free place next to Favorites and moves no category
ns.db.showRecent = true
ns.RecordRecent("/wave")
CharadesWheel:Hide(); ns.ArrangeWheel()
local recentNode, firstNode
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then
    if w.label.text == "Recent" then recentNode = w end
    if w.index == 2 then firstNode = w end
  end
end
check("ring: Recent appears next to Favorites without moving a category", recentNode ~= nil and recentNode.slot == 11 and firstNode.slot == 1 and ns.data.categories[1].wheelAngle == 30)
-- Recent can be dragged to a place of its own, kept in the profile
recentNode.scripts.OnDragStart(recentNode)
ringAt(210, R.INNER_MIDDLE)
recentNode.scripts.OnDragStop(recentNode)
check("ring: Recent dragged to a place of its own", recentNode.slot == 7 and ns.data.recentWheelAngle == 210)
-- and swaps with a category dropped on it
firstNode.scripts.OnDragStart(firstNode)
ringAt(210, R.INNER_MIDDLE)
firstNode.scripts.OnDragStop(firstNode)
check("ring: a category dropped on Recent swaps with it", ns.data.categories[1].wheelAngle == 210 and ns.data.recentWheelAngle == 30 and recentNode.slot == 1)
-- a category drag does not pin Recent where it happens to stand
ns.data.recentWheelAngle = nil
CharadesWheel:Hide(); ns.ArrangeWheel()
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then
    if w.label.text == "Recent" then recentNode = w end
    if w.index == 2 then firstNode = w end
  end
end
firstNode.scripts.OnDragStart(firstNode)
ringAt(120, R.INNER_MIDDLE)
firstNode.scripts.OnDragStop(firstNode)
check("ring: a category drag leaves Recent's place unset", ns.data.recentWheelAngle == nil)
-- Recent dropped on a category nobody arranged swaps with it too
ns.data.categories[1].wheelAngle = nil
CharadesWheel:Hide(); ns.ArrangeWheel()
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then
    if w.label.text == "Recent" then recentNode = w end
    if w.index == 2 then firstNode = w end
  end
end
local autoSlot, recentStart = firstNode.slot, recentNode.slot
recentNode.scripts.OnDragStart(recentNode)
ringAt(autoSlot * 30, R.INNER_MIDDLE)
recentNode.scripts.OnDragStop(recentNode)
check("ring: Recent dropped on an unarranged category swaps with it", recentNode.slot == autoSlot and firstNode.slot == recentStart
    and ns.data.categories[1].wheelAngle == recentStart * 30 and ns.data.recentWheelAngle == autoSlot * 30)
-- Recent's place goes with an export
local exported = ns.ExportData(ns.data)
local imported = ns.ImportData(exported)
check("ring: Recent's place in export and import", exported:find('"recentWheelAngle": ' .. autoSlot * 30, 1, true) ~= nil and imported.recentWheelAngle == autoSlot * 30)
check("ring: a Recent place outside the circle is not imported", ns.ImportData((exported:gsub('"recentWheelAngle": %d+', '"recentWheelAngle": 360'))).recentWheelAngle == nil)
check("ring: a Recent place of another number of places is imported", ns.ImportData((exported:gsub('"recentWheelAngle": %d+', '"recentWheelAngle": 72'))).recentWheelAngle == 72)
ns.ResetWheelArrangement()
check("ring: Reset layout puts Recent back next to Favorites", ns.data.recentWheelAngle == nil)
ns.db.showRecent = false
CharadesWheel:Hide(); ns.ArrangeWheel()
-- dropping onto another arranged category swaps the two
local addedSecond = not ns.data.categories[2]
if addedSecond then table.insert(ns.data.categories, { title = "Second", items = { { label = "Hop", action = "/wave" }, { label = "Skip", action = "/bow" } } }) end
local a, b = ns.data.categories[1], ns.data.categories[2]
a.wheelAngle, b.wheelAngle = 120, 240
CharadesWheel:Hide(); ns.ArrangeWheel()
local aSlot, bSlot = 4, 8
local nodeA
for _, w in ipairs(all) do if rawget(w, "index") == 2 and rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "slot") then nodeA = w end end
nodeA.scripts.OnDragStart(nodeA)
ringAt(bSlot * 30, R.INNER_MIDDLE)
nodeA.scripts.OnDragStop(nodeA)
check("ring: dropping on a category swaps them", a.wheelAngle == bSlot * 30 and b.wheelAngle == aSlot * 30)
-- Done and Reset: below the wheel, above it when a lower category's items are open
local bar = CharadesWheel.arrangeBar
rawset(bar.done, "SetPoint", function(self, ...) rawset(self, "lastPoint", { ... }) end)
b.wheelAngle = 180
ns.data.categories[1].wheelAngle = 60
CharadesWheel:Hide(); ns.ArrangeWheel()
check("ring: Done below the wheel", bar.done.lastPoint[1] == "TOPRIGHT" and bar.done.lastPoint[5] < 0)
local lower
for _, w in ipairs(all) do if rawget(w, "slot") == 6 and rawget(w, "index") and rawget(w, "parent") == CharadesWheel and w.shown then lower = w end end
lower.scripts.OnClick(lower)
check("ring: Done above the wheel over a lower category's items", bar.done.lastPoint[1] == "BOTTOMRIGHT" and bar.done.lastPoint[5] > 0)
rawset(bar.done, "SetPoint", nil)
CharadesWheel:Hide()
if addedSecond then table.remove(ns.data.categories, 2) end

-- arranging with the default places (60, 75, 90, 285, 300 like a clock)
local savedCategories = ns.data.categories
local function cat(title, angle, n)
  local c = { title = title, wheelAngle = angle, items = {} }
  for i = 1, n or 2 do table.insert(c.items, { label = title .. i, action = "/wave" }) end
  return c
end
local social, moods, rest, reactions, signals = cat("Social", 60), cat("Moods", 75, 8), cat("Rest", 90, 8), cat("Reactions", 285), cat("Signals", 300)
ns.data.categories = { social, moods, rest, reactions, signals }
ns.ArrangeWheel()
local function nodeOf(title)
  for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "slot") and w.label.text == title then return w end end
end
check("ring: default places", nodeOf("Social").slot == 2 and nodeOf("Moods").slot == 3 and nodeOf("Rest").slot == 4 and nodeOf("Reactions").slot == 9 and nodeOf("Signals").slot == 10)
local socialNode = nodeOf("Social")
socialNode.scripts.OnDragStart(socialNode)
ringAt(150, R.INNER_MIDDLE)
check("ring: dragged away, the others are rounded to their places", moods.wheelAngle == 90 and rest.wheelAngle == 120)
ringAt(60, R.INNER_MIDDLE)
socialNode.scripts.OnDragStop(socialNode)
check("ring: a drag that changes nothing keeps the saved angles", moods.wheelAngle == 75 and rest.wheelAngle == 90 and social.wheelAngle == 60)
local turns = 0
local realPlace = R.PlaceSector
socialNode.scripts.OnDragStart(socialNode)
R.PlaceSector = function(...) turns = turns + 1; return realPlace(...) end
ringAt(60, R.INNER_MIDDLE); ringAt(61, R.INNER_MIDDLE); ringAt(59, R.INNER_MIDDLE)
R.PlaceSector = realPlace
socialNode.scripts.OnDragStop(socialNode)
check("ring: holding a category on its place draws nothing again", turns == 0)
local reactionsNode = nodeOf("Reactions")
reactionsNode.scripts.OnDragStart(reactionsNode)
ringAt(90, R.INNER_MIDDLE)
reactionsNode.scripts.OnDragStop(reactionsNode)
check("ring: a drop swaps with the category shown there", nodeOf("Reactions").slot == 3 and nodeOf("Moods").slot == 9 and nodeOf("Social").slot == 2 and nodeOf("Rest").slot == 4)
-- dragging across others and dropping on a free place leaves them where they were
local signalsNode = nodeOf("Signals")
signalsNode.scripts.OnDragStart(signalsNode)
ringAt(60, R.INNER_MIDDLE)
ringAt(120, R.INNER_MIDDLE)
ringAt(210, R.INNER_MIDDLE)
signalsNode.scripts.OnDragStop(signalsNode)
check("ring: passing over categories does not move them", nodeOf("Signals").slot == 7 and nodeOf("Social").slot == 2 and nodeOf("Rest").slot == 4 and nodeOf("Reactions").slot == 3)
-- Done and Reset go above for a side category whose items reach down
rawset(bar.done, "SetPoint", function(self, ...) rawset(self, "lastPoint", { ... }) end)
local moodsNode = nodeOf("Moods")
check("ring: Moods at the side", moodsNode.slot == 9)
moodsNode.scripts.OnClick(moodsNode)
check("ring: Done above when a side category's items reach below", bar.done.lastPoint[1] == "BOTTOMRIGHT")
rawset(bar.done, "SetPoint", nil)
CharadesWheel:Hide()
-- in combat a click on a category opens it
cursor = { 500, 400 }
Charades_Wheel("down")
inCombat = true
ringAt(nodeOf("Social").slot * 30, R.INNER_MIDDLE - 20)
ringAt(0, 20)
cursor = { 500 + math.sin(math.rad(60)) * 80, 400 + math.cos(math.rad(60)) * 80 }
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
check("ring: in combat a click on a category opens it", (CharadesWheel.center.text or ""):find("Social", 1, true) == 1)
inCombat = false
CharadesWheel:Hide()
ns.data.categories = savedCategories

-- a click past an item where the outer arc is shorter
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow", "/cry", "/laugh", "/roar", "/flex" }
cursor = { 500, 400 }
Charades_Wheel("down")
local _, _, sitPast = R.ItemPlace(0, 10, 1)
local _, past = R.BandRadii(2)
cursor = { 500 + math.sin(math.rad(sitPast)) * (past + 10), 400 + math.cos(math.rad(sitPast)) * (past + 10) }
log = {}
secureClick(CharadesSecureWheelClicks, "LeftButton")
check("ring: a click past an item uses it", (last() == "EMOTE:SIT" or last() == "CHATBOX:/sit") and not CharadesWheel.shown)
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }

-- every theme draws it
local okThemes = true
for _, key in ipairs(ns.THEME_ORDER) do
  ns.SetTheme(key)
  cursor = { 500, 400 }
  local ok = pcall(function() Charades_Wheel("down"); ringAt(waveClock, R.BandMiddle(1)); CharadesWheel:Hide() end)
  okThemes = okThemes and ok
end
check("ring: every theme draws it", okThemes)
ns.SetTheme("BLIZZARD")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: Blizzard frames its sectors in metal", #ringTextures("ring-inner-metal") == 12 and #ringTextures("ring-hub-metal") == 1 and #ringTextures("ring-inner-line2") == 0 and #ringTextures("ring-inner-stripe") == 0)
check("ring: Blizzard grains, shades and lights the open category", #ringTextures("ring-inner-grain") == 12 and #ringTextures("ring-inner-shadow") == 12 and #ringTextures("ring-inner-glow") == 1)
CharadesWheel:Hide()
ns.SetTheme("MODERN")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: Modern marks the open category with a stripe", #ringTextures("ring-inner-stripe") == 1 and #ringTextures("ring-inner-line") == 0 and #ringTextures("ring-inner-glow") == 0 and #ringTextures("ring-inner-metal") == 0)
CharadesWheel:Hide()
ns.SetTheme("CLASSIC")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: Classic outlines its sectors thinly", #ringTextures("ring-inner-line") > 0 and #ringTextures("ring-inner-line2") == 0 and #ringTextures("ring-inner-metal") == 0 and #ringTextures("ring-inner-glow") == 1)
CharadesWheel:Hide()
ns.SetTheme("MODERN")

-- the preview shows it; back to boxes
ns.PreviewWheel()
check("ring: preview", CharadesWheel.shown and #ringTextures("ring-inner-fill") == 12)
CharadesWheel:Hide()
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: back to boxes hides the ring", #ringTextures("ring-inner-fill") == 0 and CharadesWheel.hub.shown and ns.WheelCategoryLimit() == 12)
local boxNode
for _, w in ipairs(all) do if rawget(w, "index") == 1 and rawget(w, "parent") == CharadesWheel and w.shown then boxNode = w end end
CharadesWheel:Hide()
-- back in boxes, ring icons stand upright again (once, before the icon is set)
ns.SetWheelStyle("RING")
cursor = { 500, 400 }
Charades_Wheel("down"); CharadesWheel:Hide()
local uprights, order = {}, {}
local realRotationB, realSetIcon = ns.SetIconRotation, ns.SetIcon
ns.SetIconRotation = function(texture, r) if r == 0 then uprights[texture] = true; order[texture] = order[texture] or "rotation" end end
ns.SetIcon = function(texture, ...) order[texture] = order[texture] or "icon"; return realSetIcon(texture, ...) end
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
ns.SetIconRotation, ns.SetIcon = realRotationB, realSetIcon
check("ring: icons upright again in boxes, before the icon is set", uprights[boxNode.icon] == true and order[boxNode.icon] == "rotation")
check("ring: boxes get their size, icon and label back", boxNode.w == 104 and boxNode.h == 22 and boxNode.icon.w == ns.ICON_SIZE and boxNode.label.shown and boxNode.sector == false)
CharadesWheel:Hide()
ns.data.favorites = savedFavorites
