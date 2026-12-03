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
ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
