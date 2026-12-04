-- Wheel size: the ring scales, icons and text keep their size
local R = ns.WheelRing
local savedFavorites, savedCategories = ns.data.favorites, ns.data.categories
ns.data.favorites = { "/wave", "/bow", "/cheer" }
ns.data.categories = { { title = "Group", items = { { label = "Hop", action = "/wave" }, { label = "Skip", action = "/bow" } } } }
ns.db.showRecent = false
ns.SetWheelStyle("RING")
check("size: 100 % by default", ns.db.wheelScale == 1 and ns.WheelScale() == 1)
local function sizes()
  local tex, icon
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "tex") == "Interface\\AddOns\\Charades\\Textures\\ring-inner-fill" then tex = tex or w end
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") == 1 and rawget(w, "slot") then icon = w.icon end
  end
  return tex, icon
end
cursor = { 500, 400 }
Charades_Wheel("down"); CharadesWheel:Hide()
local tex = sizes()
check("size: textures at 128 at 100 %", tex ~= nil and tex.w == 128 and R.INNER_RADIUS2 == 128)
ns.db.wheelScale = 1.5
cursor = { 500, 400 }
Charades_Wheel("down")
local icon
tex, icon = sizes()
check("size: 150 % scales the ring and its textures", R.INNER_RADIUS2 == 192 and R.HUB_RADIUS == 75 and tex.w == 192)
check("size: icons keep their size", icon ~= nil and icon.w == 20)
-- pointing works on the bigger ring: an item in the first arc at its new distance
local _, _, clock = R.ItemPlace(0, 3, 3)
cursor = { 500 + math.sin(math.rad(clock)) * R.BandMiddle(1), 400 + math.cos(math.rad(clock)) * R.BandMiddle(1) }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("size: pointing at an item on the bigger ring", CharadesWheel.center.text == ns.LabelFor("/cheer"))
-- the middle of the bigger hub closes the category; at 100 % that spot was a sector
cursor = { 500, 400 + 60 }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("size: the bigger hub", CharadesWheel.center.text == "")
CharadesWheel:Hide()
ns.db.wheelScale = 0.5
check("size: kept within 85 to 150 %", ns.WheelScale() == 0.85)
ns.db.wheelScale = 1
-- boxes: the boxes stand further apart
ns.SetWheelStyle("BOXES")
local function boxRadius()
  cursor = { 500, 400 }; Charades_Wheel("down")
  local r
  for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.label.text == "Group" then r = math.sqrt(w.x * w.x + w.y * w.y) end end
  CharadesWheel:Hide()
  return r
end
local normal = boxRadius()
ns.db.wheelScale = 1.5
check("size: boxes stand further apart", boxRadius() > normal * 1.4)
ns.db.wheelScale = 1
-- the General page sets it
local dd = ns.generalPage.wheelSizeDropdown
ns.generalPage:Show()
dd.scripts.OnClick(dd)
for _, row in ipairs(dd.rows) do if row.key == 120 then row.scripts.OnClick(row) end end
check("size: General page, 85 to 150 % in steps of 5", #dd.rows == 14 and dd.rows[1].key == 85 and ns.db.wheelScale == 1.2 and dd.text.text == "120 %")
ns.generalPage:Hide()
ns.db.wheelScale = 1
ns.SetWheelStyle("RING"); cursor = { 500, 400 }; Charades_Wheel("down"); CharadesWheel:Hide()
check("size: back to 100 %", R.INNER_RADIUS2 == 128)

-- Text size: the wheel's fonts and icons grow with it, and never run out of their place
check("text size: 100 % by default", ns.db.wheelTextScale == 1 and ns.WheelTextScale() == 1 and ns.fonts.ring.fontSize == 10)
ns.db.wheelTextScale = 3
check("text size: kept within 80 to 150 %", ns.WheelTextScale() == 1.5)
ns.db.wheelScale = 0.85 -- the smallest ring leaves the least room
cursor = { 500, 400 }; Charades_Wheel("down")
local _, catIcon = sizes()
check("text size: the wheel's fonts grow, the menu's do not", ns.fonts.ring.fontSize == 15 and ns.fonts.wheelCenter.fontSize == 23
    and ns.fonts.wheelBox.fontSize == 20 and ns.fonts.button.fontSize == 13 and R.LINE_HEIGHT == 18)
check("text size: a category's icon grows only as far as its sector allows (on the smallest ring not at all)", catIcon.w == 20
    and catIcon.w == R.IconSizeFor(R.INNER_RADIUS1, R.INNER_RADIUS2, R.INNER_WIDTH, 30))
-- every icon's square stays inside its sector, at every wheel size, for categories and every arc
ns.db.wheelScale = 1.5
CharadesWheel:Hide(); cursor = { 500, 400 }; Charades_Wheel("down")
_, catIcon = sizes()
check("text size: on a bigger ring the category's icon does grow", catIcon.w == 30)
local inside = true
local function sectorHolds(r1, r2, width, size)
  local half = math.rad(width / 2)
  -- the icon's inner corners, lined up with the sector: distance r1 + 4, size / 2 to the side
  local d = r1 + 4
  local sideRoom = d * math.sin(half) - (size / 2) * math.cos(half)
  return sideRoom >= 2.9 and r1 + 4 + size + 6 + R.LINE_HEIGHT <= r2 + 0.01
end
for _, wheelSize in ipairs({ 0.85, 1, 1.5 }) do
  R.SetScale(wheelSize)
  for _, text in ipairs({ 0.8, 1, 1.5 }) do
    R.SetTextScale(text)
    local size = R.IconSizeFor(R.INNER_RADIUS1, R.INNER_RADIUS2, R.INNER_WIDTH, 20 * text)
    inside = inside and sectorHolds(R.INNER_RADIUS1, R.INNER_RADIUS2, R.INNER_WIDTH, size)
    for band = 1, R.BANDS do
      local r1, r2 = R.BandRadii(band)
      size = R.IconSizeFor(r1, r2, R.ItemWidth(band), 20 * text)
      inside = inside and sectorHolds(r1, r2, R.ItemWidth(band), size)
    end
  end
end
R.SetTextScale(1.5); R.SetScale(ns.WheelScale())
check("text size: icons stay inside their sectors at every wheel and text size", inside)
local center = CharadesWheel.center
local lines = center.maxLines or 1
local lineHeight = math.ceil(15 * 1.5 * 1.2)
check("text size: the text in the middle stays inside the hub", center.w > 0
    and (center.w / 2) ^ 2 + (lines * lineHeight / 2) ^ 2 <= (R.HUB_RADIUS - 2) ^ 2)
local fits = true
for radius = 30, 90, 3 do
  for _, lh in ipairs({ 18, 22, 28 }) do
    local w, n = R.CenterText(radius, lh)
    fits = fits and (w / 2) ^ 2 + (n * lh / 2) ^ 2 <= radius ^ 2
  end
end
check("text size: the middle's text fits its circle for any size", fits)
CharadesWheel:Hide()
-- boxes: bigger boxes for the bigger text, the text in the middle clear of the boxes beside it
ns.db.wheelScale = 1
ns.SetWheelStyle("BOXES")
local twoCategories = ns.data.categories
ns.data.categories = { twoCategories[1] }
for k = 2, 3 do ns.data.categories[k] = { title = "Category with a long name " .. k, items = { { label = "Hop", action = "/wave" }, { label = "Skip", action = "/bow" } } } end
cursor = { 500, 400 }; Charades_Wheel("down")
local group
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.label.text == "Group" then group = w end end
check("text size: boxes grow with the text, their icons too", group.w == 156 and group.h == 33 and group.icon.w == 24)
local clear, beside = center.w > 0, 0
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.x then
    -- the middle's line and the box overlap when they overlap both ways
    local across = math.abs(w.x) - w.w / 2 < center.w / 2
    local along = math.abs(w.y) < lineHeight / 2 + w.h / 2
    if along then beside = beside + 1 end
    clear = clear and not (across and along)
  end
end
check("text size: the text in the middle stays clear of the boxes beside it", beside > 0 and clear and center.maxLines == 1)
CharadesWheel:Hide()
ns.data.categories = twoCategories
-- the General page sets it
local tdd = ns.generalPage.wheelTextSizeDropdown
ns.generalPage:Show()
tdd.scripts.OnClick(tdd)
for _, row in ipairs(tdd.rows) do if row.key == 120 then row.scripts.OnClick(row) end end
check("text size: General page, 80 to 150 % in steps of 10", #tdd.rows == 8 and tdd.rows[1].key == 80 and ns.db.wheelTextScale == 1.2 and tdd.text.text == "120 %")
ns.generalPage:Hide()
ns.db.wheelTextScale = 1
ns.SetWheelStyle("RING"); cursor = { 500, 400 }; Charades_Wheel("down")
_, catIcon = sizes()
check("text size: back to 100 %", ns.fonts.ring.fontSize == 10 and catIcon.w == 20 and R.LINE_HEIGHT == 12)
CharadesWheel:Hide()
ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
