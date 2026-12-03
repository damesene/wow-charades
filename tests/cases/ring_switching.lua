-- Ring: under the open arc, a neighbour switches at once nearer the middle, and only after a
-- rest further out (on the way to an item)
local R = ns.WheelRing
local savedFavorites, savedCategories, realGetTime = ns.data.favorites, ns.data.categories, GetTime
local now = 6000
GetTime = function() return now end
local function ringAt(clock, distance)
  now = now + 1
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local many = { title = "Many", wheelAngle = 120, items = {} }
for i = 1, 8 do table.insert(many.items, { label = "M" .. i, action = "/bow" }) end
local next = { title = "Next", wheelAngle = 150, items = { { label = "N1", action = "/wave" }, { label = "N2", action = "/bow" } } }
ns.data.favorites = { "/bow" }
ns.data.categories = { many, next }
ns.SetWheelStyle("RING")
local inner, outer = R.INNER_RADIUS1, R.INNER_RADIUS2
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(120, R.INNER_MIDDLE)
ringAt(120, R.INNER_MIDDLE)
check("ring switch: the first category open", CharadesWheel.center.text == "Many")
ringAt(150, inner + 0.6 * (outer - inner))
check("ring switch: past the middle of the neighbour it switches at once", CharadesWheel.center.text == "Next")
ringAt(120, R.INNER_MIDDLE)
ringAt(150, inner + 0.8 * (outer - inner))
check("ring switch: near the outer edge it waits", CharadesWheel.center.text == "Many")
now = now + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("ring switch: and switches after a rest", CharadesWheel.center.text == "Next")
CharadesWheel:Hide()
GetTime = realGetTime
ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
