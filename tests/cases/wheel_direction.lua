-- Pick by: Direction (General page): the mouse drives the gamepad's rules. The cursor's direction
-- from the middle picks (its distance does not count), a left click enters a category or uses an
-- item, a click in the middle goes back, the wheel key's release uses what is pointed at.
local R = ns.WheelRing
local savedCategories, savedFavorites, savedRecent = ns.data.categories, ns.data.favorites, ns.db.showRecent
ns.data.categories = {
  { title = "Greetings", items = { { label = "Wave", action = "/wave" }, { label = "Bow", action = "/bow" }, { label = "Hi", action = "/s Hi" } } },
  { title = "Dance", items = { { label = "Dance", action = "/dance" } } },
}
ns.data.favorites = { "/cheer", "/roar", "/silly" }
ns.db.showRecent = false
ns.db.wheelConfirmClick = false
ns.db.wheelRightClickCancels = true

-- the setting
local general = ns.generalPage
general.scripts.OnShow(general)
check("direction: Pick by is Place by default", ns.db.wheelPick == "PLACE" and general.pickDropdown.text.text == "Place")
pick(general.pickDropdown, "DIRECTION")
check("direction: Pick by switches to Direction", ns.db.wheelPick == "DIRECTION" and general.pickDropdown.text.text == "Direction")
check("right button: Close the wheel as set here", ns.db.wheelRightClickCancels == true and general.rightDropdown.text.text == "Close the wheel")
pick(general.rightDropdown, "BACK")
check("right button: Back", ns.db.wheelRightClickCancels == false and general.rightDropdown.text.text == "Back")
pick(general.rightDropdown, "CLOSE")
check("right button: Close the wheel again", ns.db.wheelRightClickCancels == true)

-- the cursor this far from the wheel's middle (the mock's wheel is at 500, 400), in a clock direction
local function at(clock, distance)
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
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
-- a category's direction as the stick sees it
local function clockOf(n) return n.clock or (90 - n.angle) % 360 end
local function open()
  cursor = { 500, 400 }
  secureHalf(CharadesSecureWheel, "WheelKey", true)
end
local function center() return CharadesWheel.center.text end

for _, style in ipairs({ "RING", "BOXES" }) do
  local tag = " (" .. style .. ")"
  ns.SetWheelStyle(style)
  local far = style == "RING" and 600 or 900

  -- opens on Favorites, its actions around the whole circle; the direction picks one, however far
  open()
  local items = shownItems()
  check("direction: opens on Favorites' actions around the circle" .. tag, CharadesWheel.shown and center() == "Favorites"
    and items[1] and items[2] and items[3] and items[1].alpha == 1 and math.abs(items[2].clock - 120) < 15)
  at(items[2].clock, 80)
  check("direction: just out of the middle, the direction picks" .. tag, center() == "roar", tostring(center()))
  at(items[2].clock, far)
  check("direction: far out, the same" .. tag, center() == "roar")
  log = {}
  secureHalf(CharadesSecureWheel, "WheelKey", false)
  check("direction: releasing the key uses it" .. tag, last() == "EMOTE:ROAR" and not CharadesWheel.shown)

  -- a click in the middle goes back to the categories; pointing at one shows its actions faintly
  open()
  at(0, 5)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  check("direction: a click in the middle goes back to the categories" .. tag, CharadesWheel.shown and center() == "" and next(shownItems()) == nil)
  local greetings = node("Greetings")
  at(clockOf(greetings), far)
  items = shownItems()
  check("direction: pointing at a category shows its actions faintly" .. tag, center() == "Greetings" and items[1] and items[1].alpha < 1)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  items = shownItems()
  check("direction: a click enters it" .. tag, CharadesWheel.shown and items[1].alpha == 1)
  at(items[2].clock, far)
  check("direction: its action in that direction" .. tag, center() == "Bow")
  log = {}
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  check("direction: a click uses it" .. tag, last() == "EMOTE:BOW" and not CharadesWheel.shown)

  -- a category of one action is that action
  open()
  at(0, 5)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  at(clockOf(node("Dance")), far)
  check("direction: a category of one action is selected" .. tag, center() == "Dance")
  log = {}
  secureHalf(CharadesSecureWheel, "WheelKey", false)
  check("direction: releasing the key uses it" .. tag, last() == "EMOTE:DANCE" and not CharadesWheel.shown)

  -- the release on a category of actions only closes
  open()
  at(0, 5)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  at(clockOf(node("Greetings")), far)
  log = {}
  secureHalf(CharadesSecureWheel, "WheelKey", false)
  check("direction: releasing on a category of actions only closes" .. tag, #log == 0 and not CharadesWheel.shown)

  -- the right button: closes (General page), or else goes back to the categories
  open()
  secureClick(CharadesSecureWheelClicks, "RightButton")
  check("direction: right-click closes" .. tag, not CharadesWheel.shown)
  ns.db.wheelRightClickCancels = false
  open()
  secureClick(CharadesSecureWheelClicks, "RightButton")
  check("direction: else it goes back to the categories" .. tag, CharadesWheel.shown and center() == "" and next(shownItems()) == nil)
  CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "RightButton")
  check("direction: on the categories it does nothing (never closes the wheel)" .. tag, CharadesWheel.shown and center() == "")
  secureClick(CharadesSecureWheelClicks, "RightButton")
  check("direction: nor as the secure click" .. tag, CharadesWheel.shown)
  CharadesWheel:Hide()
  ns.db.wheelRightClickCancels = true

  -- click to confirm: the release only closes, a click uses it
  ns.db.wheelConfirmClick = true
  open()
  items = shownItems()
  at(items[1].clock, far)
  log = {}
  secureHalf(CharadesSecureWheel, "WheelKey", false)
  check("direction: with click-to-confirm the release only closes" .. tag, #log == 0 and not CharadesWheel.shown)
  open()
  at(shownItems()[1].clock, far)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  check("direction: with click-to-confirm a click uses it" .. tag, last() == "EMOTE:CHEER" and not CharadesWheel.shown)
  ns.db.wheelConfirmClick = false

  -- the modifier's icons in the middle: Arrange
  open()
  mods.shift = true
  cursor = { 500, 400 + (style == "RING" and 4 or 0) }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  check("direction: holding the modifier shows the icons" .. tag, CharadesWheel.arrangeIcon.shown and not CharadesWheel.center.shown)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  mods.shift = false
  check("direction: a click on Arrange arranges the wheel" .. tag, CharadesWheel.shown and CharadesWheel.arrangeBar.shown)

  -- arranging shows a category's actions as the wheel does: around the whole circle
  local bar = CharadesWheel.arrangeBar
  rawset(bar.done, "SetPoint", function(self, ...) rawset(self, "lastPoint", { ... }) end)
  greetings = node("Greetings")
  greetings.scripts.OnClick(greetings)
  items = shownItems()
  if style == "RING" then
    check("direction: arranging, the actions are around the circle" .. tag, items[1].clock == 0 and items[2].clock == 120 and items[3].clock == 240)
    local _, outer = R.BandRadii(R.CircleBand(3))
    check("direction: arranging, Done goes below them" .. tag, bar.done.lastPoint[1] == "TOPRIGHT" and bar.done.lastPoint[5] == -(outer + 10))
  else
    check("direction: arranging, the actions are around the circle" .. tag, items[1].y > 0 and items[2].x > 0 and items[3].x < 0)
  end
  rawset(bar.done, "SetPoint", nil)
  items[1].scripts.OnDragStart(items[1])
  cursor = { 500 + items[3].x, 400 + items[3].y }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  items[1].scripts.OnDragStop(items[1])
  check("direction: arranging, an action dragged around the circle takes its new place" .. tag, ns.data.categories[1].items[3].label == "Wave")
  table.insert(ns.data.categories[1].items, 1, table.remove(ns.data.categories[1].items, 3))
  CharadesWheel:Hide()

  -- the preview: as the wheel key would open it
  ns.PreviewWheel()
  items = shownItems()
  at(items[3].clock, far)
  check("direction: the preview picks by direction too" .. tag, center() == "silly")
  log = {}
  CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
  check("direction: a click closes the preview, nothing used" .. tag, #log == 0 and not CharadesWheel.shown)
  -- a click right on a box (Boxes take the mouse) closes it too
  ns.PreviewWheel()
  items = shownItems()
  items[1].scripts.OnClick(items[1])
  check("direction: a click on an action's box closes the preview, nothing used" .. tag, #log == 0 and not CharadesWheel.shown)
end
ns.SetWheelStyle("RING")

-- Place again: pointing and arranging as before
pick(general.pickDropdown, "PLACE")
open()
local placeItems = shownItems()
check("direction: Place again, Favorites' actions in an arc over it", placeItems[2].clock == 0 and math.abs(placeItems[1].clock - (360 - R.ItemWidth(1))) < 1e-6)
CharadesWheel:Hide()
-- Place: in the ring the direction indicator shows the cursor's direction from the middle too
local function dot() local view = CharadesWheel.indicator.views.DOT; return view and view.dot end
ns.db.wheelOpenFavorites = false
open()
at(90, 300)
check("place: the indicator shows the cursor's direction", dot() and dot().shown and dot().cx > 15 and math.abs(dot().cy) < 1e-6)
at(0, 3)
check("place: in the middle it hides", not dot().shown)
at(180, 300)
check("place: the other way", dot().shown and dot().cy < -15 and math.abs(dot().cx) < 1e-6)
CharadesWheel:Hide()
check("place: closing the wheel hides it", not dot().shown)
ns.db.gamepadIndicator = "OFF"
open()
at(90, 300)
check("place: Off shows none", not dot().shown)
CharadesWheel:Hide()
ns.db.gamepadIndicator = "DOT"
ns.SetWheelStyle("BOXES")
open()
at(90, 300)
check("place: not in Boxes", not dot().shown)
CharadesWheel:Hide()
ns.db.wheelOpenFavorites = true
ns.SetWheelStyle("RING")

ns.data.categories, ns.data.favorites, ns.db.showRecent = savedCategories, savedFavorites, savedRecent
