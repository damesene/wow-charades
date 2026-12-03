-- the middle of the wheel: the open category closes, nothing is selected
local R = ns.WheelRing
local realGetTime, now = GetTime, 5000
GetTime = function() return now end
local function itemsShown()
  local n = 0
  for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and rawget(w, "label") and not rawget(w, "index") and w.shown then n = n + 1 end end
  return n
end
for _, style in ipairs({ "RING", "BOXES" }) do
  ns.SetWheelStyle(style)
  ns.data.favorites = { "/sit", "/point", "/wave" }
  cursor = { 500, 400 }
  Charades_Wheel("down")
  -- Favorites' place (the mock wheel's middle is 500, 400 wherever it is put)
  local favX, favY
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "index") == 1 and w.shown then favX, favY = 500 + w.x, 400 + w.y end
  end
  local function move(x, y) now = now + 0.016; cursor = { x, y }; CharadesWheel.scripts.OnUpdate(CharadesWheel) end
  move(favX, favY)
  check("middle (" .. style .. "): Favorites open at first", CharadesWheel.center.text == "Favorites" and itemsShown() == 3)
  move(500, 404)
  check("middle (" .. style .. "): nothing open or selected there", CharadesWheel.center.text == "" and itemsShown() == 0)
  log = {}
  secureClick(CharadesSecureWheel, "WheelKey")
  check("middle (" .. style .. "): releasing there does nothing", #log == 0 and not CharadesWheel.shown)
  -- back out quickly onto Favorites: it opens at once
  cursor = { 500, 400 }
  Charades_Wheel("down")
  move(500, 404)
  local steps = 4
  for step = 1, steps do move(500 + (favX - 500) * step / steps, 404 + (favY - 404) * step / steps) end
  check("middle (" .. style .. "): a quick move back opens Favorites at once", CharadesWheel.center.text == "Favorites" and itemsShown() == 3)
  CharadesWheel:Hide()
end
-- ring: a flick from the middle straight to an item picks it
ns.SetWheelStyle("RING")
cursor = { 500, 400 }
Charades_Wheel("down")
local function move(x, y) now = now + 0.016; cursor = { x, y }; CharadesWheel.scripts.OnUpdate(CharadesWheel) end
move(500, 404)
local _, _, pointClock = R.ItemPlace(0, 3, 2)
local tx, ty = math.sin(math.rad(pointClock)) * R.BandMiddle(1), math.cos(math.rad(pointClock)) * R.BandMiddle(1)
move(500 + tx * 0.55, 400 + ty * 0.55) -- onto the category, fast: it opens at once
move(500 + tx, 400 + ty)
check("middle (RING): a quick move out of the middle picks the item", CharadesWheel.center.text == ns.LabelFor("/point"))
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("middle (RING): and releasing uses it", #log == 1)
-- one frame from the middle straight past the categories: the category that way opens
cursor = { 500, 400 }
Charades_Wheel("down")
move(500, 404)
move(500 + tx, 400 + ty)
check("middle (RING): a flick past the categories picks the item that way", CharadesWheel.center.text == ns.LabelFor("/point"))
CharadesWheel:Hide()
-- boxes: a flick from the middle that jumps past every category still opens the one that way
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
move(500, 404)
local favBox
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and rawget(w, "index") == 1 and w.shown then favBox = w end end
move(500 + favBox.x * 2, 400 + favBox.y * 2)
local favoritesItems = false
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and rawget(w, "label") and not rawget(w, "index") and w.shown and w.label.text == ns.LabelFor("/sit") then favoritesItems = true end
end
check("middle (BOXES): a flick past the categories opens the one that way (Favorites)", itemsShown() == 3 and favoritesItems)
CharadesWheel:Hide()
GetTime = realGetTime
ns.SetWheelStyle("BOXES")
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
