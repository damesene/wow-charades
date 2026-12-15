-- the gamepad: the stick picks by direction, in two phases (categories, then a category's
-- items around the whole circle); the enter button enters or uses, back goes back, letting go
-- of the wheel button uses or closes
local G = ns.Gamepad

-- the pure rules
check("gamepad: a stick in the dead zone points nowhere", G.StickClock(0, 0.1, 0.1, 0.25) == nil)
check("gamepad: up is 0, right is 90", G.StickClock(0, 1, 1, 0.25) == 0 and math.abs(G.StickClock(1, 0, 1, 0.25) - 90) < 1e-9)
local centers = { 0, 120, 240 }
check("gamepad: the nearest is picked", G.PickNearest(100, centers, nil, 180, 6) == 2)
check("gamepad: near a border the previous pick stays", G.PickNearest(62, centers, 1, 180, 6) == 1)
check("gamepad: clearly nearer another, it changes", G.PickNearest(70, centers, 1, 180, 6) == 2)
check("gamepad: further than the reach picks nothing", G.PickNearest(60, { [1] = 0, [3] = 120 }, nil, 15, 6) == nil)
check("gamepad: missing places are skipped", G.PickNearest(100, { [2] = 120 }, nil, 180, 6) == 2)
check("gamepad: the circle starts at the top", G.CircleClock(1, 4) == 0 and G.CircleClock(2, 4) == 90)
check("gamepad: a binding's button", G.PadButton("SHIFT-PADRTRIGGER") == "PADRTRIGGER" and G.PadButton("F5") == nil)
local function plan(kind, state) return G.Plan(kind, state) or {} end
check("gamepad plan: release on an item uses it", plan("release", { phase = "items", selectedAction = "/wave" }).run == true)
check("gamepad plan: release with click-to-confirm only closes",
  plan("release", { phase = "items", selectedAction = "/wave", confirmClick = true }).run == false)
check("gamepad plan: release on a category of items closes",
  plan("release", { phase = "categories", pointed = 2 }).close == true and not plan("release", { phase = "categories", pointed = 2 }).run)
check("gamepad plan: release on a category of one action uses it", plan("release", { phase = "categories", pointed = 2, pointedAction = "/dance" }).action == "/dance")
check("gamepad plan: enter on a category shows its items", plan("enter", { phase = "categories", pointed = 3 }).enter == 3)
check("gamepad plan: enter on an item uses it", plan("enter", { phase = "items", selectedAction = "/wave" }).action == "/wave")
check("gamepad plan: enter in the middle goes back", plan("enter", { phase = "items" }).back == true)
check("gamepad plan: enter in the middle of the categories does nothing", G.Plan("enter", { phase = "categories" }) == nil)
check("gamepad plan: back from the items", plan("back", { phase = "items", selectedAction = "/wave" }).back == true)
check("gamepad plan: back never closes", G.Plan("back", { phase = "categories", pointed = 1 }) == nil)

-- a profile to point at: Favorites, a category of three, a category of one
local savedCategories, savedFavorites = ns.data.categories, ns.data.favorites
ns.data.categories = {
  { title = "Greetings", items = { { label = "Wave", action = "/wave" }, { label = "Bow", action = "/bow" }, { label = "Hi", action = "/s Hi" } } },
  { title = "Dance", items = { { label = "Dance", action = "/dance" } } },
}
ns.data.favorites = { "/cheer", "/roar", "/silly" }
ns.db.showRecent = false
ns.SetWheelStyle("RING")

-- the wheel's gamepad button clicks the secure catcher as the gamepad's
SetBinding("PADRTRIGGER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
check("gamepad: the wheel's gamepad button is the gamepad's", overrides["PADRTRIGGER"] and overrides["PADRTRIGGER"].button == "WheelPad")
check("gamepad: by default the other trigger enters", G.EnterButton() == "PADLTRIGGER")

-- without a gamepad in use it works as the wheel key
secureHalf(CharadesSecureWheel, "WheelPad", true)
check("gamepad: none in use, the stick is not read and no buttons are taken", CharadesWheel.shown and not G.IsReading() and overrides["PADLTRIGGER"] == nil)
secureHalf(CharadesSecureWheel, "WheelPad", false)
check("gamepad: none in use, letting go closes as the wheel key", not CharadesWheel.shown)

C_GamePad = { IsEnabled = function() return true end, GetActiveDeviceID = function() return 1 end }
local sticks, padButtons
for _, w in ipairs(all) do
  if w.scripts.OnGamePadButtonUp and w ~= G.watcher and w ~= rawget(_G, "CharadesKeyCatcher") and w ~= rawget(_G, "CharadesPadCatcher") and w ~= rawget(_G, "CharadesPadPairs") then padButtons = w end
end
sticks = G.frames.dispatcher
-- (the raw event shows the swallow frame for its twin; the end of the frame hides it again)
local function frameEnd() G.frames.swallow.scripts.OnUpdate(G.frames.swallow) end
local function stick(clock, length, name)
  local r = math.rad(clock)
  sticks.scripts.OnGamePadStick(sticks, name or "Right", math.sin(r) * (length or 1), math.cos(r) * (length or 1), length or 1)
  frameEnd()
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function rest() sticks.scripts.OnGamePadStick(sticks, "Right", 0, 0, 0); frameEnd(); CharadesWheel.scripts.OnUpdate(CharadesWheel) end
local function press() secureHalf(CharadesSecureWheel, "WheelPad", true) end
local function letGo() secureHalf(CharadesSecureWheel, "WheelPad", false) end
local function enter() secureClick(CharadesSecureWheel, "PadEnter") end
local function back() secureClick(CharadesSecureWheel, "PadBack") end
local function nodeClock(title)
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "index") and w.shown and rawget(w, "labelText") == title then return w.clock end
  end
end
local function shownItems()
  local list = {}
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "labelText") and not rawget(w, "index") and w.shown then list[#list + 1] = w end
  end
  return list
end

-- out of combat as in combat the wheel keeps its stick by the twins (see the twins checks), and
-- no frame of the gamepad's takes the buttons out of combat: they reach their bindings
press()
check("gamepad: opens on Favorites' items, in the middle of the screen", CharadesWheel.center.text == "Favorites" and CharadesWheel.cx == 0 and CharadesWheel.cy == 0)
check("gamepad: the sticks are taken from the character and camera, the buttons left to their bindings", G.IsReading() and sticks.shown
  and not padButtons.shown and not sticks.scripts.OnGamePadButtonDown)
check("gamepad: enter and back click the wheel", overrides["PADLTRIGGER"].button == "PadEnter" and overrides["PAD2"].button == "PadBack")
local function nodeAlpha(title)
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "index") and w.shown and rawget(w, "labelText") == title then return rawget(w, "alpha") end
  end
end
check("gamepad: on a category's items the other categories step back", nodeAlpha("Greetings") == 0.45 and nodeAlpha("Favorites") == 1)
local favorites = shownItems()
local clocks = {}
for _, w in ipairs(favorites) do clocks[#clocks + 1] = w.clock end
table.sort(clocks)
check("gamepad: the items go around the whole circle", #favorites == 3 and clocks[1] == 0 and clocks[2] == 120 and clocks[3] == 240)
stick(0)
check("gamepad: the stick picks by direction", CharadesWheel.center.text == ns.LabelFor("/cheer"))
stick(62)
check("gamepad: near a border the pick stays", CharadesWheel.center.text == ns.LabelFor("/cheer"))
stick(125)
check("gamepad: further on, the next one", CharadesWheel.center.text == ns.LabelFor("/roar"))
stick(240, 1, "Left")
check("gamepad: the other stick does not point", CharadesWheel.center.text == ns.LabelFor("/roar"))
log = {}
letGo()
check("gamepad: letting go uses the item", #log == 1 and not CharadesWheel.shown and overrides["PADLTRIGGER"] == nil)
check("gamepad: a stick still pushed stays taken after closing", not G.IsReading() and sticks.shown)
rest()
check("gamepad: back in the middle, the stick is free again", not sticks.shown)

-- back to the categories, a category previewed, a category of one action
press()
back()
check("gamepad: back goes to the categories", CharadesWheel.center.text == "" and #shownItems() == 0 and CharadesWheel.shown)
check("gamepad: on the categories they are all clear again", nodeAlpha("Greetings") == 1 and nodeAlpha("Favorites") == 1)
back()
check("gamepad: back again does not close", CharadesWheel.shown)
stick(nodeClock("Greetings"))
local preview = shownItems()
check("gamepad: a category pointed at shows its items faintly", CharadesWheel.center.text == "Greetings" and #preview == 3 and rawget(preview[1], "alpha") == 0.45)
log = {}
letGo()
check("gamepad: letting go on a category of items closes without using anything", #log == 0 and not CharadesWheel.shown)
rest()
press(); back()
stick(nodeClock("Dance"))
log = {}
letGo()
check("gamepad: letting go on a category of one action uses it", log[1] == "EMOTE:DANCE" and not CharadesWheel.shown)
rest()

-- enter: into a category, then use an item; in the middle back again
press(); back()
stick(nodeClock("Greetings"))
enter()
local entered = shownItems()
check("gamepad: enter shows the category's items", CharadesWheel.center.text == "Greetings" and #entered == 3 and rawget(entered[1], "alpha") == 1)
stick(0)
check("gamepad: then the stick picks among them", CharadesWheel.center.text == "Wave")
rest()
enter()
check("gamepad: enter with the stick in the middle goes back", CharadesWheel.center.text == "" and #shownItems() == 0 and CharadesWheel.shown)
stick(nodeClock("Greetings")); enter(); stick(120)
log = {}
enter()
check("gamepad: enter on an item uses it", log[1] == "EMOTE:BOW" and not CharadesWheel.shown)
rest()

-- a button held when the wheel opened: its release alone does nothing
press(); stick(0)
log = {}
secureHalf(CharadesSecureWheel, "PadEnter", false)
check("gamepad: a release without a press in the wheel does nothing", #log == 0 and CharadesWheel.shown)
letGo(); rest()

-- a mouse click does not use the items the stick shows (they are not where the mouse's layout has them)
press(); back(); stick(nodeClock("Greetings"))
log = {}
-- the mouse over another category (the mock wheel's middle is 500, 400)
local dance = math.rad(nodeClock("Dance"))
cursor = { 500 + math.sin(dance) * ns.WheelRing.INNER_MIDDLE, 400 + math.cos(dance) * ns.WheelRing.INNER_MIDDLE }
secureClick(CharadesSecureWheelClicks, "LeftButton")
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
cursor = { 500, 400 }
for _, w in ipairs(shownItems()) do w.scripts.OnClick(w, "LeftButton") end
check("gamepad: a left click uses nothing in gamepad mode", #log == 0 and CharadesWheel.shown and CharadesWheel.center.text == "Greetings")
letGo(); rest()

-- a stick already pushed when the wheel opens counts at once
local mapped = { sticks = { { x = 0, y = 0, len = 0 }, { x = 0, y = 1, len = 1 } } }
C_GamePad.GetDeviceMappedState = function() return mapped end
C_GamePad.StickIndexToConfigName = function(i) return ({ [0] = "Left", [1] = "Right" })[i] end
press()
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("gamepad: a stick pushed before opening points at once", CharadesWheel.center.text == ns.LabelFor("/cheer"))
letGo(); rest()
-- the wheel button's release kept from the binding: the gamepad's state closes the wheel
C_GamePad.ButtonBindingToIndex = function(button) return ({ PADRTRIGGER = 7, PADLTRIGGER = 6 })[button] end
mapped.buttons = { [8] = true }
press()
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("gamepad: the wheel button held, the wheel stays", CharadesWheel.shown)
mapped.buttons = {}
log = {}
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("gamepad: just let go, a moment for the release to come", CharadesWheel.shown)
clockShift = clockShift + 1
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("gamepad: let go without the release, closed from the gamepad's state and used", not CharadesWheel.shown and #log == 1)
rest()
-- an action with chat text waits longer for the release (only the secure click sends it)
local favoritesBefore = ns.data.favorites[1]
ns.data.favorites[1] = "Hello there"
mapped.buttons = { [8] = true }
press()
stick(0)
mapped.buttons = {}
log = {}
CharadesWheel.scripts.OnUpdate(CharadesWheel)
clockShift = clockShift + 0.5
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("gamepad: for chat text the wheel waits longer for the release", CharadesWheel.shown)
letGo()
check("gamepad: the release that comes sends the chat text", not CharadesWheel.shown and log[1] == "MACRO:/s Hello there")
rest()
ns.CancelSequence()
ns.data.favorites[1] = favoritesBefore
mapped.buttons = nil
C_GamePad.GetDeviceMappedState, C_GamePad.StickIndexToConfigName, C_GamePad.ButtonBindingToIndex = nil, nil, nil

-- the dead zone: 10 % by default, kept in the range the options offer
check("gamepad: the dead zone is 10 % by default", ns.db.gamepadDeadZone == 0.1 and G.DeadZone() == 0.1)
ns.db.gamepadDeadZone = 0.9
check("gamepad: the dead zone is kept to 5..50 %", G.DeadZone() == 0.5)
ns.db.gamepadDeadZone = 0.01
check("gamepad: 5 % is the least", G.DeadZone() == 0.05)
ns.db.gamepadDeadZone = 0.05
check("gamepad: 5 % can be chosen", G.DeadZone() == 0.05)
ns.db.gamepadDeadZone = 0.1

-- two buttons together: RT is the game's Ctrl, the wheel is on RT+RB (CTRL-PADRSHOULDER)
local Hints = ns.GamepadHints
cvars.GamePadEmulateCtrl = "PADRTRIGGER"
SetBinding("PADRTRIGGER"); SetBinding("CTRL-PADRSHOULDER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
check("gamepad combo: the combination clicks the wheel as its gamepad button", overrides["CTRL-PADRSHOULDER"]
    and overrides["CTRL-PADRSHOULDER"].button == "WheelPad" and G.WheelButtons().PADRSHOULDER)
check("gamepad combo: its badge names both buttons", Hints.ShortName("CTRL-PADRSHOULDER") == "RT+RB"
    and Hints.Buttons().wheel == "CTRL-PADRSHOULDER" and Hints.ShortName("PAD1") == "A")
press()
check("gamepad combo: enter and back work with the modifier still held", overrides["CTRL-PADLTRIGGER"]
    and overrides["CTRL-PADLTRIGGER"].button == "PadEnter" and overrides["CTRL-PAD2"] and overrides["CTRL-PAD2"].button == "PadBack"
    and overrides["PADLTRIGGER"].button == "PadEnter")
stick(0)
log = {}
letGo()
check("gamepad combo: letting go uses the item", log[1] == "EMOTE:CHEER" and not CharadesWheel.shown and overrides["CTRL-PAD2"] == nil)
rest()
check("gamepad combo: nothing missing while RT is the game's Ctrl", G.MissingWheelModifier() == nil)
cvars.GamePadEmulateCtrl = nil
check("gamepad combo: without a gamepad Ctrl the badge says Ctrl, and it is missing", Hints.ShortName("CTRL-PADRSHOULDER") == "Ctrl+RB"
    and G.MissingWheelModifier() == "CTRL")
local describe = table.concat(G.Describe(), "\n")
check("gamepad combo: /charades gamepad says the combination cannot be pressed", describe:find("needs CTRL", 1, true) ~= nil)
SetBinding("CTRL-PADRSHOULDER"); SetBinding("PADRTRIGGER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()

-- click-to-confirm (General page): letting go only closes, enter uses
ns.db.wheelConfirmClick = true
press(); stick(0)
log = {}
letGo()
check("gamepad: with click-to-confirm, letting go only closes", #log == 0 and not CharadesWheel.shown)
rest()
press(); stick(0); enter()
check("gamepad: with click-to-confirm, enter uses the item", log[1] == "EMOTE:CHEER" and not CharadesWheel.shown)
rest()
ns.db.wheelConfirmClick = false

-- the settings: the left stick, other buttons
ns.db.gamepadStick = "LEFT"
press()
stick(120)
check("gamepad: the right stick does not point when the left one is chosen", CharadesWheel.center.text == "Favorites")
stick(120, 1, "Left")
check("gamepad: the left one does", CharadesWheel.center.text == ns.LabelFor("/roar"))
letGo()
sticks.scripts.OnGamePadStick(sticks, "Left", 0, 0, 0); frameEnd()
ns.db.gamepadStick = "RIGHT"
ns.db.gamepadBack = "PAD3"
press()
check("gamepad: the chosen back button", overrides["PAD3"] and overrides["PAD3"].button == "PadBack" and overrides["PAD2"] == nil)
letGo()
ns.db.gamepadBack = "PAD2"
SetBinding("PADRTRIGGER"); SetBinding("PADLTRIGGER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
check("gamepad: with the wheel on the left trigger, the right one enters", G.EnterButton() == "PADRTRIGGER")
cvars.GamePadEmulateCtrl = "PADRTRIGGER"
check("gamepad: the automatic enter skips a trigger used as Ctrl", G.EnterButton() == "PADRSHOULDER")
cvars.GamePadEmulateCtrl = nil
SetBinding("PADRTRIGGER", "CHARADES_WHEEL")
check("gamepad: with the wheel on both triggers, a shoulder enters", G.EnterButton() == "PADRSHOULDER")
SetBinding("PADLTRIGGER"); ns.UpdateSecureKeys()

-- the ring with many items: the circle takes the narrower sectors further out
ns.data.categories[1].items = {}
for i = 1, 24 do table.insert(ns.data.categories[1].items, { label = "Item " .. i, action = "/wave" }) end
press(); back(); stick(nodeClock("Greetings")); enter()
local many = shownItems()
check("gamepad: 24 items fit around the circle further out", #many == 24 and many[1].band == 2 and ns.WheelRing.CircleBand(21) == 1)
letGo(); rest()

-- Boxes: many items stay apart and on the screen (two circles in turn)
ns.SetWheelStyle("BOXES")
rawset(UIParent, "w", 1366); rawset(UIParent, "h", 768)
for _, count in ipairs({ 3, 12, 18, 24 }) do
  ns.data.categories[1].items = {}
  for i = 1, count do table.insert(ns.data.categories[1].items, { label = "Item " .. i, action = "/wave" }) end
  press(); back()
  local clock
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "index") and w.shown and rawget(w, "labelText") == "Greetings" then clock = ns.WheelRing.ClockToMath(w.angle) end
  end
  stick(clock); enter()
  local boxes, apart, onScreen = shownItems(), true, true
  for i = 1, #boxes do
    if math.abs(boxes[i].y) + 12 > UIParent:GetHeight() / 2 or math.abs(boxes[i].x) + 62 > UIParent:GetWidth() / 2 then onScreen = false end
    for j = i + 1, #boxes do
      if math.abs(boxes[i].x - boxes[j].x) < 124 and math.abs(boxes[i].y - boxes[j].y) < 24 then apart = false end
    end
    for _, node in ipairs(all) do
      if rawget(node, "parent") == CharadesWheel and rawget(node, "index") and node.shown
        and math.abs(boxes[i].x - node.x) < 114 and math.abs(boxes[i].y - node.y) < 23 then apart = false end
    end
  end
  check("gamepad (BOXES): " .. count .. " items apart and on the screen", #boxes == count and apart and onScreen)
  letGo(); rest()
end

-- button hints under the wheel: what each button does now, as bound
local Hints = ns.GamepadHints
local buttons = { enter = "PADLTRIGGER", back = "PAD2", wheel = "PADRTRIGGER" }
local function texts(state)
  local slots = Hints.Slots(state, buttons)
  return slots[1].text .. "|" .. tostring(slots[1].active) .. "|" .. slots[2].text .. "|" .. tostring(slots[2].active) .. "|" .. slots[3].text
end
check("hints: nothing pointed at", texts({ phase = "categories" }) == "Open|false|Back|false|Let go: Close")
check("hints: a category", texts({ phase = "categories", pointed = 1, pointedTitle = "Social" }) == "Open Social|true|Back|false|Let go: Close")
check("hints: a category of one action", texts({ phase = "categories", pointed = 2, pointedTitle = "Dance", pointedAction = "/dance", actionLabel = "Dance" })
  == "Use Dance|true|Back|false|Let go: Use Dance")
check("hints: an item", texts({ phase = "items", pointed = 1, selectedAction = "/wave", actionLabel = "Wave" }) == "Use Wave|true|Back|true|Let go: Use Wave")
check("hints: an item, Use an item: Left click", texts({ phase = "items", pointed = 1, selectedAction = "/wave", actionLabel = "Wave", confirmClick = true })
  == "Use Wave|true|Back|true|Let go: Close")
check("hints: the items, stick in the middle", texts({ phase = "items", pointed = 1 }) == "Back|true|Back|true|Let go: Close")
check("hints: short names on the badges", Hints.ShortName("PADLTRIGGER") == "LT" and Hints.ShortName("PAD2") == "B" and Hints.ShortName("PADPADDLE1") == "PADDLE1")
check("hints: placement keeps off a rectangle", Hints.Overlaps({ left = 0, right = 10, bottom = 0, top = 10 }, { left = 5, right = 15, bottom = 5, top = 15 })
  and not Hints.Overlaps({ left = 0, right = 10, bottom = 0, top = 10 }, { left = 10, right = 15, bottom = 0, top = 10 }))

local placed = Hints.Placement(600, 250, -250, 0, nil, 700)
check("hints: a wheel too low for the bar moves up as far as it must", placed.shown and placed.shift == 10 and placed.barTop == -254)
check("hints: no room above or below, no bar", not Hints.Placement(500, 250, -250, 0, nil, 700).shown)

local slots = Hints.Slots({ phase = "items", pointed = 1, selectedAction = "/wave", actionLabel = "Wave" },
  { enter = "PADLTRIGGER", back = "PADLTRIGGER", wheel = "PADRTRIGGER", backUnbound = true })
check("hints: back the same button as enter is dimmed (it works as enter)", slots[1].active and not slots[2].active)
slots = Hints.Slots({ phase = "categories", pointed = 1, pointedTitle = "Social" },
  { enter = "PADRTRIGGER", back = "PAD2", wheel = "PADRTRIGGER", enterUnbound = true })
check("hints: enter on the wheel's button is dimmed", not slots[1].active)

-- in the wheel: under all of it, in both styles and any number of items, never over a box
local hint = CharadesWheel.hint
local realHeight = UIParent.GetHeight
UIParent.GetHeight = function() return 768 end
local function hintKeepsOff()
  local barTop = hint.barTop - CharadesWheel.cy -- from the wheel's middle
  local barBottom = barTop - Hints.HEIGHT
  if barBottom < -UIParent:GetHeight() / 2 - CharadesWheel.cy then return false end
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "labelText") and w.shown and w.y then
      local half = rawget(w, "index") and 11 or 12
      if w.y - half < barTop then return false end
    end
  end
  return true
end
for _, style in ipairs({ "BOXES", "RING" }) do
  ns.SetWheelStyle(style)
  for _, count in ipairs({ 3, 12, 24 }) do
    ns.data.categories[1].items = {}
    for i = 1, count do table.insert(ns.data.categories[1].items, { label = "Item " .. i, action = "/wave" }) end
    press(); back()
    stick(nodeClock("Greetings") or 0); enter()
    local ok = hint.shown and hintKeepsOff()
    if style == "RING" then
      -- the ring's sectors reach out to its size: the bar starts under that
      ok = ok and hint.barTop - CharadesWheel.cy <= -ns.WheelRing.Size(count, ns.WheelRing.CircleBand(count)) / 2 - Hints.GAP + 0.001
    end
    check("hints (" .. style .. "): under " .. count .. " items, on the screen", ok)
    letGo(); rest()
  end
end
-- Boxes: every category's items keep off the hints, in their own places (one with many places
-- fills only the top of the circle, a small one on Auto reaches the bottom)
do
  ns.SetWheelStyle("BOXES")
  local savedFavorites = ns.data.favorites
  ns.data.favorites = { "/cheer", "/roar" }
  ns.data.categories[1].items = {}
  for i = 1, 6 do table.insert(ns.data.categories[1].items, { label = "Item " .. i, action = "/wave" }) end
  ns.data.categories[1].wheelSlots = 24
  press()
  local favoritesOff = hint.shown and hintKeepsOff()
  back()
  stick(nodeClock("Greetings") or 0); enter()
  check("hints (BOXES): off the items of every category, whatever their places", favoritesOff and hint.shown and hintKeepsOff())
  letGo(); rest()
  ns.data.categories[1].wheelSlots = nil
  ns.data.favorites = savedFavorites
  ns.SetWheelStyle("RING")
end
check("hints: the badges show the buttons as bound", hint.slots[1].key.text == "LT" and hint.slots[3].key.text == "RT")
-- the text follows the stick, the place does not move
press(); back()
local barTop = hint.barTop
check("hints: at the start", hint.slots[1].text.text == "Open" and hint.slots[3].text.text == "Let go: Close")
stick(nodeClock("Greetings")); CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("hints: follow what is pointed at", hint.slots[1].text.text == "Open Greetings")
enter(); stick(0); CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("hints: in the items", hint.slots[1].text.text == "Use Item 1" and hint.slots[2].text.text == "Back" and hint.slots[3].text.text == "Let go: Use Item 1"
  and hint.barTop == barTop)
letGo(); rest()
-- the mouse preview after the gamepad: no hints
press(); letGo(); rest()
ns.PreviewWheel()
check("hints: not on the mouse preview after a gamepad open", CharadesWheel.shown and not hint.shown)
CharadesWheel:Hide()
-- off on the Gamepad page: none
ns.db.gamepadHints = false
press()
check("hints: off, not shown", not hint.shown and CharadesWheel.cy == 0)
letGo(); rest()
ns.db.gamepadHints = nil
-- the sequence panel under the wheel: the hints go over it
local panel = ns.SequencePanelFrame()
local panelShown = panel.shown
panel:Show(); rawset(panel, "px", 683 - 200 - 1000); rawset(panel, "py", 384 - 200 - 1000); rawset(panel, "w", 400); rawset(panel, "h", 150)
ns.data.categories[1].items = { { label = "Wave", action = "/wave" } , { label = "Bow", action = "/bow" } }
press()
check("hints: over the wheel when the sequence panel is under it", hint.shown and hint.barTop - CharadesWheel.cy > 0)
letGo(); rest()
if not panelShown then panel:Hide() end
-- a screen too small for the wheel and the bar: no bar rather than one over the wheel
UIParent.GetHeight = function() return 300 end
ns.SetWheelStyle("RING")
ns.data.categories[1].items = {}
for i = 1, 24 do table.insert(ns.data.categories[1].items, { label = "Item " .. i, action = "/wave" }) end
press()
check("hints: no room, no bar", not hint.shown)
letGo(); rest()
UIParent.GetHeight = realHeight


-- the direction indicator: where the stick points, round the middle, at one distance
local Indicator = ns.GamepadIndicator
local ix, iy = Indicator.Offset(90, 40)
check("indicator: a direction becomes a place round the middle", math.abs(ix - 40) < 1e-9 and math.abs(iy) < 1e-9)
check("indicator: the Gamepad page offers each kind and Off", #Indicator.Options() == #Indicator.KINDS + 1 and Indicator.Options()[1].key == "DOT"
  and Indicator.Options()[#Indicator.Options()].key == "OFF")
check("indicator: kept off a box that comes closer", Indicator.ClearRadius(46, { { x = 0, y = 60, halfWidth = 52, halfHeight = 11 } }, 8, 20) == 41
  and Indicator.ClearRadius(46, { { x = 200, y = 0, halfWidth = 52, halfHeight = 11 } }, 8, 20) == 46
  and Indicator.ClearRadius(46, { { x = 0, y = 20, halfWidth = 52, halfHeight = 11 } }, 8, 20) == 20)
local indicator = CharadesWheel.indicator
ns.data.categories[1].items = { { label = "Wave", action = "/wave" }, { label = "Bow", action = "/bow" } }
local function dot() return indicator.views.DOT and indicator.views.DOT.dot end
for _, style in ipairs({ "RING", "BOXES" }) do
  ns.SetWheelStyle(style)
  press(); back()
  stick(90, 0.5)
  local first = dot()
  local x, y, shownAt = first and first.cx, first and first.cy, first and first.shown
  stick(90, 1)
  check("indicator (" .. style .. "): shows where the stick points", shownAt and math.abs(y) < 1e-9 and x > 15)
  check("indicator (" .. style .. "): pushed further, it stays where it was", dot().cx == x and dot().cy == y)
  -- the name in the middle stays inside the indicator's circle, and no category box reaches it
  local radius = x
  check("indicator (" .. style .. "): the name in the middle keeps inside it", CharadesWheel.center.w and CharadesWheel.center.w / 2 + 4 <= radius)
  local clear = true
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "index") and w.shown and w.x and style == "BOXES" then
      local dx = math.max(math.abs(w.x) - 52, 0); local dy = math.max(math.abs(w.y) - 11, 0)
      if math.sqrt(dx * dx + dy * dy) < radius + 4 then clear = false end
    end
  end
  check("indicator (" .. style .. "): no category box over it", clear)
  rest()
  check("indicator (" .. style .. "): the stick at rest hides it", not dot().shown)
  letGo(); rest()
end
ns.db.gamepadIndicator = "OFF"
press(); stick(90)
check("indicator: Off shows none", not dot().shown)
letGo(); rest()
ns.db.gamepadIndicator = nil
press(); stick(90); letGo()
check("indicator: closing the wheel hides it", not dot().shown)
rest()
rawset(UIParent, "w", nil); rawset(UIParent, "h", nil)
ns.SetWheelStyle("RING")

-- in combat: a gamepad button clicks an ordinary button; the buttons are taken by a frame
local secureEvents
for _, w in ipairs(all) do if rawget(w, "events") and w.events.PLAYER_REGEN_DISABLED then secureEvents = secureEvents or w end end
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
inCombat = true
check("gamepad combat: the wheel's gamepad button clicks the wheel's own button", overrides["PADRTRIGGER"] and overrides["PADRTRIGGER"].name == "CharadesWheelPad")
CharadesWheelPad.scripts.OnClick(CharadesWheelPad, "LeftButton", true)
check("gamepad combat: it opens for the stick, the buttons go to a frame", CharadesWheel.shown and G.IsReading() and padButtons.shown)
padButtons.scripts.OnGamePadButtonDown(padButtons, "PAD2")
stick(nodeClock("Greetings")); padButtons.scripts.OnGamePadButtonDown(padButtons, "PADLTRIGGER")
CharadesWheelPad.scripts.OnClick(CharadesWheelPad, "LeftButton", true)
check("gamepad combat: a repeated press does not reopen the wheel", CharadesWheel.center.text == "Greetings" and #shownItems() > 0 and rawget(shownItems()[1], "alpha") == 1)
padButtons.scripts.OnGamePadButtonDown(padButtons, "PAD2")
stick(nodeClock("Dance"))
log = {}
padButtons.scripts.OnGamePadButtonDown(padButtons, "PADLTRIGGER")
check("gamepad combat: enter uses the category of one action", log[1] == "EMOTE:DANCE" and not CharadesWheel.shown and not padButtons.shown)
rest()
CharadesWheelPad.scripts.OnClick(CharadesWheelPad, "LeftButton", true)
stick(0)
log = {}
CharadesWheelPad.scripts.OnClick(CharadesWheelPad, "LeftButton", false)
check("gamepad combat: letting go uses the item", #log == 1 and not CharadesWheel.shown)
rest()
-- the wheel open from the keyboard: a tap of the gamepad's wheel button does nothing
SetBinding("F5", "CHARADES_WHEEL")
Charades_Wheel("down")
CharadesWheelPad.scripts.OnClick(CharadesWheelPad, "LeftButton", true)
CharadesWheelPad.scripts.OnClick(CharadesWheelPad, "LeftButton", false)
check("gamepad combat: a gamepad tap does not close a wheel open from the keyboard", CharadesWheel.shown)
Charades_Wheel("up")
SetBinding("F5")
-- after a /reload in combat the plain binding runs: the gamepad tells it was its button
Charades_Wheel("down")
check("gamepad combat: the plain binding with the wheel on gamepad buttons only opens for the stick", CharadesWheel.shown and G.IsReading())
Charades_Wheel("up")
rest()
SetBinding("F5", "CHARADES_WHEEL")
Charades_Wheel("down")
check("gamepad combat: with a key too, a gamepad that says nothing is held opens the mouse wheel", CharadesWheel.shown and not G.IsReading())
Charades_Wheel("up")
SetBinding("F5")
inCombat = false
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
check("gamepad combat: after combat the secure binding is back", overrides["PADRTRIGGER"] and overrides["PADRTRIGGER"].button == "WheelPad")

-- the Gamepad options page: always there, with a warning without a gamepad
local gamepadPage = subpages["Gamepad"]
local function warning()
  for _, w in ipairs(all) do
    if type(w.text) == "string" and (w.text:find("No gamepad in use") or w.text:find("no gamepad support")) then return w end
  end
end
gamepadPage:Show()
check("gamepad page: no warning with a gamepad in use", gamepadPage ~= nil and not (warning() and warning().shown))
C_GamePad = nil
gamepadPage:Hide(); gamepadPage:Show()
check("gamepad page: the warning without a gamepad", warning() and warning().shown)
-- a button chosen by pressing it; right-click for the default
local enterRow
for _, w in ipairs(all) do if type(w.text) == "string" and w.text:find("%(automatic%)") then enterRow = w end end
enterRow.scripts.OnClick(enterRow, "LeftButton")
local padCatcher = CharadesPadCatcher
check("gamepad page: waiting for a button, on a frame over everything", enterRow.text:find("Press a gamepad button") ~= nil
    and padCatcher and padCatcher.shown and padCatcher.strata == "FULLSCREEN_DIALOG" and padCatcher.propagate == false)
padCatcher.scripts.OnGamePadButtonDown(padCatcher, "PADRSHOULDER")
check("gamepad page: the pressed button is chosen", ns.db.gamepadEnter == "PADRSHOULDER" and enterRow.text == "Right shoulder" and not padCatcher.shown)
cvars.GamePadEmulateShift = "PADLSHOULDER"
enterRow.scripts.OnClick(enterRow, "LeftButton")
padCatcher.scripts.OnGamePadButtonDown(padCatcher, "PADLSHOULDER")
check("gamepad page: a button set as Shift is not chosen", ns.db.gamepadEnter == "PADRSHOULDER" and enterRow.text:find("Press a gamepad button") ~= nil)
padCatcher.scripts.OnKeyDown(padCatcher, "PADLSHOULDER")
check("gamepad page: a Shift button sent as a key is not chosen either", ns.db.gamepadEnter == "PADRSHOULDER" and enterRow.text:find("Press a gamepad button") ~= nil)
padCatcher.scripts.OnKeyDown(padCatcher, "PAD4")
check("gamepad page: a gamepad button sent as a key is chosen", ns.db.gamepadEnter == "PAD4")
ns.db.gamepadEnter = "PADRSHOULDER"
enterRow.scripts.OnClick(enterRow, "LeftButton")
padCatcher.scripts.OnKeyDown(padCatcher, "ESCAPE")
check("gamepad page: Escape cancels", not padCatcher.shown and ns.db.gamepadEnter == "PADRSHOULDER")
-- the Key Bindings page waits for the button a gamepad modifier modifies
subpage:Show()
local wheelBtn
for _, w in ipairs(all) do if rawget(w, "command") == "CHARADES_WHEEL" and w.slot == 2 then wheelBtn = w end end
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
CharadesKeyCatcher.scripts.OnGamePadButtonDown(CharadesKeyCatcher, "PADLSHOULDER")
check("key bindings: a gamepad modifier alone is not bound", bindings["PADLSHOULDER"] == nil and CharadesKeyCatcher.shown)
-- The game does not report the held gamepad Shift while the frame takes the gamepad
CharadesKeyCatcher.scripts.OnGamePadButtonDown(CharadesKeyCatcher, "PAD1")
check("key bindings: the gamepad button after it is, with the modifier", bindings["SHIFT-PAD1"] == "CHARADES_WHEEL")
CharadesKeyCatcher.scripts.OnGamePadButtonUp(CharadesKeyCatcher, "PADLSHOULDER")
SetBinding("SHIFT-PAD1"); ns.UpdateSecureKeys()
subpage:Hide()
cvars.GamePadEmulateShift = nil
enterRow.scripts.OnClick(enterRow, "RightButton")
check("gamepad page: right-click sets the default", ns.db.gamepadEnter == "AUTO" and enterRow.text:find("automatic") ~= nil)
enterRow.scripts.OnClick(enterRow, "LeftButton")
padCatcher.scripts.OnKeyDown(padCatcher, "W")
check("gamepad page: any key stops waiting", enterRow.text:find("Press a gamepad button") == nil)
enterRow.scripts.OnClick(enterRow, "LeftButton")
padCatcher.scripts.OnMouseDown(padCatcher, "LeftButton")
check("gamepad page: a click stops waiting", not padCatcher.shown and enterRow.text:find("Press a gamepad button") == nil)
enterRow.scripts.OnClick(enterRow, "LeftButton")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
check("gamepad page: combat stops waiting", enterRow.text:find("Press a gamepad button") == nil)
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
-- the wheel's gamepad button, set on the Gamepad page: a pair with one of the game's modifiers
local function row(prefix)
  for _, w in ipairs(all) do
    if rawget(w, "Refresh") and w.scripts and w.scripts.OnClick and type(w.text) == "string" and rawget(w, "parent") == gamepadPage
        and w.text:find(prefix, 1, true) == 1 then return w end
  end
end
local padCatcher2 = CharadesPadCatcher
local wheelRow = row("RT")
check("gamepad page: the wheel's button shows", wheelRow ~= nil)
cvars.GamePadEmulateShift = "PADLTRIGGER"
wheelRow.scripts.OnClick(wheelRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADLTRIGGER")
check("gamepad page: a modifier alone waits for the pair", padCatcher2.shown and padCatcher2.hint.text:find("keep holding it", 1, true) ~= nil
    and bindings["PADLTRIGGER"] == nil)
-- The game does not report the held gamepad Shift while the frame takes the gamepad
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADRTRIGGER")
check("gamepad page: the pair replaces the wheel's gamepad button, in its slot", bindings["SHIFT-PADRTRIGGER"] == "CHARADES_WHEEL"
    and bindings["PADRTRIGGER"] == nil and wheelRow.text == "LT+RT" and overrides["SHIFT-PADRTRIGGER"] ~= nil)
padCatcher2.scripts.OnGamePadButtonUp(padCatcher2, "PADRTRIGGER")
wheelRow.scripts.OnClick(wheelRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADLTRIGGER")
padCatcher2.scripts.OnGamePadButtonUp(padCatcher2, "PADLTRIGGER")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADRTRIGGER")
check("gamepad page: after the modifier is let go, a button binds alone", bindings["PADRTRIGGER"] == "CHARADES_WHEEL"
    and bindings["SHIFT-PADRTRIGGER"] == nil)
padCatcher2.scripts.OnGamePadButtonUp(padCatcher2, "PADRTRIGGER")
-- a modifier let go while no capture frame saw it does not stay held
wheelRow.scripts.OnClick(wheelRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADLTRIGGER")
padCatcher2.scripts.OnMouseDown(padCatcher2, "LeftButton")
wheelRow.scripts.OnClick(wheelRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADRTRIGGER")
check("gamepad page: a new wait starts with no modifier held", bindings["PADRTRIGGER"] == "CHARADES_WHEEL"
    and bindings["SHIFT-PADRTRIGGER"] == nil)
padCatcher2.scripts.OnGamePadButtonUp(padCatcher2, "PADRTRIGGER")
wheelRow.scripts.OnClick(wheelRow, "RightButton")
check("gamepad page: right-click takes the wheel's gamepad button away", bindings["SHIFT-PADRTRIGGER"] == nil and wheelRow.text:find("Not bound") ~= nil)
SetBinding("PADRTRIGGER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()

-- the game's gamepad modifiers, changed here
local shiftRow, ctrlRow, altRow = row("Left trigger"), nil, nil
local modifierRows = {}
for _, w in ipairs(all) do
  if rawget(w, "parent") == gamepadPage and rawget(w, "Refresh") and type(w.text) == "string" and (w.text:find("None") or w.text == "Left trigger") then
    modifierRows[#modifierRows + 1] = w
  end
end
check("gamepad page: a row for each of the game's modifiers", #modifierRows == 3 and shiftRow ~= nil)
ctrlRow, altRow = modifierRows[2], modifierRows[3]
ctrlRow.scripts.OnClick(ctrlRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADRSHOULDER")
check("gamepad page: a free button becomes Ctrl at once", cvars.GamePadEmulateCtrl == "PADRSHOULDER" and popup == nil
    and ctrlRow.text == "Right shoulder" and ns.db.gamepadModifiersBefore ~= nil)
-- a button with its own action: asked first
SetBinding("PADLSHOULDER", "CHARADES_TOGGLE")
altRow.scripts.OnClick(altRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADLSHOULDER")
check("gamepad page: a button with an action of its own asks first", popup and popup.name == "CHARADES_GAMEPAD_MODIFIER"
    and popup.text:find("it still will, and held it also makes the pairs", 1, true) ~= nil and cvars.GamePadEmulateAlt == nil)
StaticPopupDialogs[popup.name].OnAccept(nil, popup.data); closePopup()
check("gamepad page: and then it is Alt", cvars.GamePadEmulateAlt == "PADLSHOULDER")
SetBinding("PADLSHOULDER")
-- a button that is another modifier moves; that one gets no button
shiftRow.scripts.OnClick(shiftRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADRSHOULDER")
check("gamepad page: taking Ctrl's button for Shift says Ctrl loses it", popup and popup.text:find("Ctrl gets no button", 1, true) ~= nil)
StaticPopupDialogs[popup.name].OnAccept(nil, popup.data); closePopup()
check("gamepad page: Shift has it, Ctrl none", cvars.GamePadEmulateShift == "PADRSHOULDER" and cvars.GamePadEmulateCtrl == "NONE")
-- the wheel on a pair: taking its modifier away asks, and says why
SetBinding("PADRTRIGGER"); SetBinding("SHIFT-PADRTRIGGER", "CHARADES_WHEEL")
shiftRow.scripts.OnClick(shiftRow, "RightButton")
check("gamepad page: no Shift would leave the wheel's pair unpressable: asked", popup and popup.text:find("cannot press it", 1, true) ~= nil)
closePopup()
SetBinding("SHIFT-PADRTRIGGER"); SetBinding("PADRTRIGGER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
-- a game that does not take the change: said, with the command that works
local realSetCVar = SetCVar
SetCVar = function() end
altRow.scripts.OnClick(altRow, "LeftButton")
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADDUP")
local statusText
for _, w in ipairs(all) do if type(w.text) == "string" and w.text:find("did not take the change", 1, true) then statusText = w.text end end
check("gamepad page: a change the game refuses is said, with /console", statusText ~= nil and statusText:find("/console GamePadEmulateAlt PADDUP", 1, true) ~= nil)
SetCVar = realSetCVar
-- in combat nothing changes
inCombat = true
ctrlRow.scripts.OnClick(ctrlRow, "LeftButton")
check("gamepad page: not in combat", not padCatcher2.shown)
inCombat = false
-- back as they were before the first change
local restore
for _, w in ipairs(all) do if rawget(w, "parent") == gamepadPage and w.text == "Restore previous" then restore = w end end
restore.scripts.OnClick(restore)
check("gamepad page: Restore previous puts them back", cvars.GamePadEmulateShift == "PADLTRIGGER" and cvars.GamePadEmulateCtrl == "NONE"
    and cvars.GamePadEmulateAlt == "NONE" and ns.db.gamepadModifiersBefore == nil)
cvars.GamePadEmulateShift, cvars.GamePadEmulateAlt = nil, nil
-- the recommended layout: a button that says what it sets, and asks first
local recommended
for _, w in ipairs(all) do if rawget(w, "parent") == gamepadPage and w.text == "Recommended layout" then recommended = w end end
local tipLines = {}
local realAddLine = GameTooltip.AddLine
GameTooltip.AddLine = function(_, text) tipLines[#tipLines + 1] = text end
recommended.scripts.OnEnter(recommended)
GameTooltip.AddLine = realAddLine
local tip = table.concat(tipLines, "\n")
check("gamepad page: the recommended layout's tooltip says what it sets", tip:find("LT+LB", 1, true) ~= nil and tip:find("RB", 1, true) ~= nil
    and tip:find("right stick press", 1, true) ~= nil and tip:find("Stick: right stick", 1, true) ~= nil)
local savedEnter, savedBack, savedStick = ns.db.gamepadEnter, ns.db.gamepadBack, ns.db.gamepadStick
local savedCtrl = cvars.GamePadEmulateCtrl
cvars.GamePadEmulateCtrl = "PADRTRIGGER"
ns.db.gamepadEnter, ns.db.gamepadBack, ns.db.gamepadStick = "AUTO", "PAD2", "LEFT"
SetBinding("SHIFT-PADLSHOULDER", "CHARADES_TOGGLE")
recommended.scripts.OnClick(recommended)
check("gamepad page: the recommended layout asks first, with what it changes and costs", popup and popup.name == "CHARADES_GAMEPAD_RECOMMENDED"
    and popup.text:find("Left trigger becomes the game's gamepad Shift", 1, true) ~= nil and popup.text:find("Wheel button: LT+LB", 1, true) ~= nil
    and popup.text:find("Enter: Right shoulder", 1, true) ~= nil and popup.text:find("Back: Right stick press", 1, true) ~= nil
    and popup.text:find("Stick: right stick", 1, true) ~= nil and popup.text:find("it will open the wheel instead", 1, true) ~= nil
    and popup.text:find("RT gives way to LT+LB", 1, true) ~= nil and cvars.GamePadEmulateShift == nil and ns.db.gamepadEnter == "AUTO")
closePopup()
check("gamepad page: no means nothing changes", cvars.GamePadEmulateShift == nil and bindings["SHIFT-PADLSHOULDER"] == "CHARADES_TOGGLE"
    and ns.db.gamepadBack == "PAD2")
recommended.scripts.OnClick(recommended)
StaticPopupDialogs[popup.name].OnAccept(nil, popup.data); closePopup()
check("gamepad page: yes sets the recommended layout", cvars.GamePadEmulateShift == "PADLTRIGGER" and bindings["SHIFT-PADLSHOULDER"] == "CHARADES_WHEEL"
    and bindings["PADRTRIGGER"] == nil and ns.db.gamepadEnter == "PADRSHOULDER" and ns.db.gamepadBack == "PADRSTICK" and ns.db.gamepadStick == "RIGHT"
    and overrides["SHIFT-PADLSHOULDER"] ~= nil)
recommended.scripts.OnClick(recommended)
local setAlready
for _, w in ipairs(all) do if type(w.text) == "string" and w.text:find("set already", 1, true) and w.shown ~= false then setAlready = w end end
check("gamepad page: set already, nothing to ask", popup == nil and setAlready ~= nil)
-- Left trigger none of the modifiers, all three taken; Right shoulder one of them
cvars.GamePadEmulateShift, cvars.GamePadEmulateCtrl, cvars.GamePadEmulateAlt = "PADRSHOULDER", "PADRTRIGGER", "PADDUP"
ns.db.gamepadEnter, ns.db.gamepadBack = "AUTO", "PAD2"
recommended.scripts.OnClick(recommended)
check("gamepad page: what it cannot set is said", popup and popup.text:find("The wheel button stays", 1, true) ~= nil
    and popup.text:find("Enter stays", 1, true) ~= nil and popup.text:find("Wheel button: LT+LB", 1, true) == nil)
closePopup()
ns.db.gamepadBack = "PADRSTICK"
recommended.scripts.OnClick(recommended)
local cannot
for _, w in ipairs(all) do if type(w.text) == "string" and w.text:find("^The wheel button stays") then cannot = w end end
check("gamepad page: only what it cannot set left: said, nothing asked", popup == nil and cannot ~= nil and cannot.text:find("Enter stays", 1, true) ~= nil)
-- Left shoulder one of the modifiers: no pair with it; Back staying on Right shoulder: Enter stays
cvars.GamePadEmulateShift, cvars.GamePadEmulateCtrl, cvars.GamePadEmulateAlt = "PADLSHOULDER", nil, nil
ns.db.gamepadEnter, ns.db.gamepadBack = "AUTO", "PADRSHOULDER"
local realIsModifier = G.IsModifierButton
G.IsModifierButton = function(button) return button == "PADRSTICK" or realIsModifier(button) end
local plan = G.RecommendedPlan()
G.IsModifierButton = realIsModifier
check("gamepad page: Left shoulder a modifier: the wheel button stays", plan.wheelKey == nil and plan.modifier == nil
  and table.concat(plan.costs, "\n"):find("Left shoulder is one of the game's gamepad modifiers", 1, true) ~= nil)
check("gamepad page: Enter never set to the button Back keeps", plan.enter == nil and plan.back == nil
  and table.concat(plan.costs, "\n"):find("Enter stays: Right shoulder is Back now.", 1, true) ~= nil)
inCombat = true
recommended.scripts.OnClick(recommended)
check("gamepad page: the recommended layout not in combat", popup == nil)
inCombat = false
SetBinding("SHIFT-PADLSHOULDER"); SetBinding("PADRTRIGGER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
cvars.GamePadEmulateShift, cvars.GamePadEmulateCtrl, cvars.GamePadEmulateAlt = nil, savedCtrl, nil
ns.db.gamepadEnter, ns.db.gamepadBack, ns.db.gamepadStick = savedEnter, savedBack, savedStick
-- the button hints: on by default, a preview with the buttons chosen here
local hintCheck, preview
for _, w in ipairs(all) do
  if rawget(w, "label") and type(w.label) == "table" and w.label.text == "Button hints under the wheel" then hintCheck = w end
  if rawget(w, "parent") == gamepadPage and rawget(w, "slots") then preview = w end
end
gamepadPage:Hide(); gamepadPage:Show()
check("gamepad page: button hints on by default", hintCheck and hintCheck.checked == true)
check("gamepad page: the hints' preview uses the chosen buttons", preview and preview.slots[1].key.text == "LT" and preview.slots[1].text.text == "Use Wave"
  and preview.slots[3].key.text == "RT" and preview.alpha == 1)
hintCheck.checked = false; hintCheck.scripts.OnClick(hintCheck)
check("gamepad page: hints off, the preview dims", ns.db.gamepadHints == false and preview.alpha < 1)
hintCheck.checked = true; hintCheck.scripts.OnClick(hintCheck)
gamepadPage:Hide()

-- /charades gamepad says what the game reports
SlashCmdList.CHARADES("gamepad debug")
check("gamepad debug: on, the clicks show in chat", G.debug and G.watcher.shown)
press(); letGo(); rest()
local said = false
for _, entry in ipairs(log) do if entry:find("click down WheelPad", 1, true) then said = true end end
check("gamepad debug: a press is reported", said)
SlashCmdList.CHARADES("gamepad debug")
check("gamepad debug: off again", not G.debug and not G.watcher.shown)
local lines = G.Describe()
check("gamepad: the diagnosis says what the game does with the wheel's button",
  table.concat(lines, "\n"):find("PADRTRIGGER does now: CLICK CharadesSecureWheel:WheelPad", 1, true) ~= nil)
check("gamepad: the diagnosis names the wheel's button", lines[1]:find("no") ~= nil and table.concat(lines, "\n"):find("PADRTRIGGER") ~= nil
  and table.concat(lines, "\n"):find("no gamepad button", 1, true) == nil and table.concat(lines, "\n"):find("(automatic)", 1, true) ~= nil)
SetBinding("PADRTRIGGER"); SetBinding("BUTTON5", "CHARADES_WHEEL")
check("gamepad: the diagnosis says when the wheel has no gamepad button", table.concat(G.Describe(), "\n"):find("no gamepad button", 1, true) ~= nil)
SetBinding("BUTTON5"); SetBinding("PADRTRIGGER", "CHARADES_WHEEL")
cvars.GamePadEmulateCtrl = "PADRTRIGGER"
check("gamepad: the diagnosis says when the wheel's button is a modifier", table.concat(G.Describe(), "\n"):find("alone it does not open the wheel", 1, true) ~= nil
  and table.concat(G.Describe(), "\n"):find("Ctrl PADRTRIGGER", 1, true) ~= nil)
cvars.GamePadEmulateCtrl = nil

-- pairs made by Charades (WoW Forever does not act on the game's gamepad modifiers)
local Pairs = ns.GamepadPairs
local function buttonOf(modifier) return ({ SHIFT = "PADLTRIGGER", CTRL = "PADLSHOULDER" })[modifier] end
check("gamepad pairs: the held modifiers as a binding's start, in the game's order",
  Pairs.Prefix({ PADLTRIGGER = true }, buttonOf) == "SHIFT-" and Pairs.Prefix({ PADLTRIGGER = true, PADLSHOULDER = true }, buttonOf) == "CTRL-SHIFT-"
  and Pairs.Prefix({ PAD1 = true }, buttonOf) == "")
check("gamepad pairs: while the wheel reads the gamepad, no new button is bound",
  next(Pairs.Wanted({ { prefix = "SHIFT-", button = "PAD1", target = "X" } }, "SHIFT-", { PAD1 = true }, {}, true)) == nil
  and Pairs.Wanted({ { prefix = "SHIFT-", button = "PAD1", target = "X" } }, "SHIFT-", {}, {}, false).PAD1 == "X")
local savedPad = C_GamePad
local padHeld = {}
C_GamePad = { IsEnabled = function() return true end, GetActiveDeviceID = function() return 1 end,
  GetDeviceMappedState = function() return { buttons = padHeld } end,
  ButtonBindingToIndex = function(button) return ({ PADLTRIGGER = 6, PADRTRIGGER = 7, PAD1 = 0 })[button] end }
cvars.GamePadEmulateShift = "PADLTRIGGER"
SetBinding("PADRTRIGGER"); SetBinding("SHIFT-PADRTRIGGER", "CHARADES_WHEEL"); SetBinding("SHIFT-PAD1", "CHARADES_CANCEL")
ns.UpdateSecureKeys()
local pairsFrame = CharadesPadPairs
-- (the combat tests above told only Secure.lua that combat ended; the game tells every frame)
pairsFrame.scripts.OnEvent(pairsFrame, "PLAYER_REGEN_ENABLED")
local function down(button) padHeld[({ PADLTRIGGER = 7, PADRTRIGGER = 8, PAD1 = 1 })[button]] = true; pairsFrame.scripts.OnGamePadButtonDown(pairsFrame, button) end
local function poll(button)
  padHeld[({ PADLTRIGGER = 7, PADRTRIGGER = 8, PAD1 = 1 })[button]] = nil
  pairsFrame.scripts.OnUpdate(pairsFrame, 1)
  clockShift = clockShift + 1000
  pairsFrame.scripts.OnUpdate(pairsFrame, 1)
end
check("gamepad pairs: the frame only watches", pairsFrame.propagate == true and pairsFrame.shown ~= false)
down("PADRTRIGGER"); poll("PADRTRIGGER")
check("gamepad pairs: RT alone keeps its own binding", overrides["PADRTRIGGER"] == nil)
down("PADLTRIGGER")
check("gamepad pairs: with Shift's button held, RT opens the wheel and A does the pair's command",
  overrides["PADRTRIGGER"] and overrides["PADRTRIGGER"].name == "CharadesSecureWheel" and overrides["PADRTRIGGER"].button == "WheelPad"
  and overrides["PAD1"] and overrides["PAD1"].command == "CHARADES_CANCEL")
down("PADRTRIGGER")
pairsFrame.scripts.OnGamePadButtonUp(pairsFrame, "PADLTRIGGER"); padHeld[7] = nil
check("gamepad pairs: Shift let go first, RT stays on the wheel until it is let go", overrides["PADRTRIGGER"] ~= nil and overrides["PAD1"] == nil)
poll("PADRTRIGGER")
check("gamepad pairs: a release the gamepad reports (no event) gives RT back", overrides["PADRTRIGGER"] == nil and next(Pairs.Applied()) == nil)
-- a trigger eased off counts as up for the gamepad a moment early: the binding waits a little
down("PADLTRIGGER"); down("PADRTRIGGER")
pairsFrame.scripts.OnGamePadButtonUp(pairsFrame, "PADLTRIGGER"); padHeld[7] = nil
padHeld[8] = nil; pairsFrame.scripts.OnUpdate(pairsFrame, 1)
check("gamepad pairs: a release just reported keeps the binding a moment", overrides["PADRTRIGGER"] ~= nil)
poll("PADRTRIGGER"); poll("PADLTRIGGER")
-- a button already held is not switched over, the wheel's excepted: the other order opens it
down("PAD1"); down("PADLTRIGGER")
check("gamepad pairs: a button held before the modifier keeps its own binding", overrides["PAD1"] == nil)
poll("PAD1"); poll("PADLTRIGGER")
down("PADRTRIGGER")
check("gamepad pairs: RT pressed first does its own thing", overrides["PADRTRIGGER"] == nil and not CharadesWheel.shown)
down("PADLTRIGGER")
check("gamepad pairs: Shift's button pressed second opens the wheel, and RT's release goes where its press went",
  CharadesWheel.shown and G.IsReading() and overrides["PADRTRIGGER"] == nil)
check("gamepad pairs: while the wheel is open, the other pairs give way to its buttons", overrides["PAD1"] == nil)
-- RT let go: the gamepad tells the wheel (no secure click comes)
padHeld[8] = nil
clockShift = clockShift + 1000; CharadesWheel.scripts.OnUpdate(CharadesWheel)
clockShift = clockShift + 1000; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("gamepad pairs: letting go of RT closes the wheel opened the other way", not CharadesWheel.shown)
rest()
poll("PADRTRIGGER"); poll("PADLTRIGGER")
check("gamepad pairs: all let go, nothing stays bound", next(Pairs.Applied()) == nil and not CharadesWheel.shown)
down("PADLTRIGGER")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
inCombat = true
check("gamepad pairs: combat takes the pairs away", overrides["PAD1"] == nil
  and (overrides["PADRTRIGGER"] == nil or overrides["PADRTRIGGER"].owner ~= pairsFrame))
down("PADLTRIGGER")
check("gamepad pairs: none in combat", overrides["PAD1"] == nil)
inCombat = false
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
pairsFrame.scripts.OnEvent(pairsFrame, "PLAYER_REGEN_ENABLED")
check("gamepad pairs: after combat, the modifier still held makes its pairs again", overrides["PAD1"] and overrides["PAD1"].owner == pairsFrame)
poll("PADLTRIGGER")
-- combat starting with the wheel open from a pair: the wheel closing does not bind them again
down("PADLTRIGGER"); down("PADRTRIGGER"); press()
check("gamepad pairs: (the wheel is open from the pair)", G.IsReading())
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
inCombat = true
local leftBound = false
for _, o in pairs(overrides) do if o.owner == pairsFrame then leftBound = true end end
check("gamepad pairs: combat starting with the wheel open leaves no pair bound", not leftBound and not CharadesWheel.shown)
inCombat = false
-- after combat the pairs frame may hear of it first: the secure targets come back with Secure.lua
local favoriteBefore = ns.data.favorites[1]
ns.data.favorites[1] = "Hello there"
SetBinding("SHIFT-PAD3", "CHARADES_FAV1")
pairsFrame.scripts.OnEvent(pairsFrame, "PLAYER_REGEN_ENABLED")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
check("gamepad pairs: after combat a pair of a chat favorite clicks the secure button again",
  overrides["PAD3"] and overrides["PAD3"].owner == pairsFrame and overrides["PAD3"].name == "CharadesSecureKeys")
SetBinding("SHIFT-PAD3"); ns.data.favorites[1] = favoriteBefore; ns.UpdateSecureKeys()
poll("PADRTRIGGER"); poll("PADLTRIGGER")
check("gamepad pairs: (nothing left bound after)", next(Pairs.Applied()) == nil)
-- RT just let go (still counted held a moment): Shift's button then does not open the wheel
down("PADRTRIGGER"); padHeld[8] = nil; pairsFrame.scripts.OnUpdate(pairsFrame, 1)
down("PADLTRIGGER")
check("gamepad pairs: a wheel button the gamepad says is up does not open the wheel", not CharadesWheel.shown)
poll("PADRTRIGGER"); poll("PADLTRIGGER")
check("gamepad page: making Shift's button Ctrl says the wheel's pair loses it",
  table.concat(G.ModifierChangeCosts("CTRL", "PADLTRIGGER"), "\n"):find("cannot press it", 1, true) ~= nil)
-- choosing the wheel's button: a modifier the gamepad says is let go (no release event) does not count
wheelRow.scripts.OnClick(wheelRow, "LeftButton")
padHeld[7] = true; padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADLTRIGGER")
padHeld[7] = nil
padCatcher2.scripts.OnGamePadButtonDown(padCatcher2, "PADRTRIGGER")
check("gamepad page: a modifier the gamepad reports let go is no longer held", bindings["PADRTRIGGER"] == "CHARADES_WHEEL"
  and bindings["SHIFT-PADRTRIGGER"] == nil)
check("gamepad page: binding what is already bound says nothing old", ns.BindGamepadKey("CHARADES_WHEEL", "PADRTRIGGER") == "")
SetBinding("PADRTRIGGER")
SetBinding("SHIFT-PADRTRIGGER"); SetBinding("SHIFT-PAD1"); cvars.GamePadEmulateShift = nil
C_GamePad = savedPad

SetBinding("PADRTRIGGER"); ns.UpdateSecureKeys()
ns.data.categories, ns.data.favorites = savedCategories, savedFavorites

do
-- In combat the sticks are kept by their twins: a frame shown between a stick's raw event and
-- its twin takes just that twin (Gamepad.lua, Twins)
local G = ns.Gamepad
local d, sw = G.frames.dispatcher, G.frames.swallow
-- an event reaches the swallow frame when it is shown (it keeps it), else the dispatcher (passed on)
local function deliver(name, length)
  if sw.shown then sw.scripts.OnGamePadStick(sw, name, 0, length or 1, length or 1); return "kept" end
  d.scripts.OnGamePadStick(d, name, 0, length or 1, length or 1); return "passed"
end
local function frameEnd() d.scripts.OnUpdate(d) end
sw:Hide(); frameEnd()
check("twins: the raw event of the wheel's stick passes", deliver("Right") == "passed")
check("twins: its twin is kept", deliver("Camera") == "kept" and not sw.shown)
frameEnd()
deliver("Left"); deliver("Right")
check("twins: with the other stick moving first, its twin passes", deliver("Movement") == "passed")
check("twins: and then the wheel's twin is kept", deliver("Camera") == "kept")
frameEnd()
check("twins: the gyro turns the camera, kept with the right stick", deliver("Gyro") == "passed" and deliver("Look") == "kept")
frameEnd()
check("twins: the other stick alone passes", deliver("Left") == "passed" and deliver("Movement") == "passed")
frameEnd()
ns.db.gamepadStick = "LEFT"
deliver("Left")
check("twins: the left stick as the wheel's: its twin is kept", deliver("Movement") == "kept")
check("twins: and the right one walks the camera", deliver("Right") == "passed" and deliver("Camera") == "passed")
frameEnd()
ns.db.gamepadStick = nil
local savedPad = C_GamePad
C_GamePad = { IsEnabled = function() return true end, GetActiveDeviceID = function() return 1 end }
inCombat = true
G.StartReading(function() end)
check("twins: in combat the wheel reads by the twins", d.shown)
G.StopReading()
check("twins: closed, the dispatcher goes", not d.shown)
inCombat = false
G.StartReading(function() end)
check("twins: out of combat too", d.shown)
G.StopReading()

-- The wheel closed with its stick pushed: the dispatcher stays until the stick rests. The raw
-- event that says so (still a little pushed, within the dead zone) shows the swallow frame and
-- hides the dispatcher at once; should no twin follow, the swallow frame must still go at the
-- end of the frame (it would keep every stick and button from the game), though the hidden
-- dispatcher's OnUpdate does not run
inCombat = true
G.StartReading(function() end)
d.scripts.OnGamePadStick(d, "Right", 0, 0.8, 0.8)
G.StopReading()
check("twins: closed with the stick pushed, the dispatcher stays", d.shown)
d.scripts.OnGamePadStick(d, "Right", 0, 0.05, 0.05)
check("twins: the stick at rest hides the dispatcher in the frame that showed the swallow frame", not d.shown and sw.shown)
-- the end of the frame: only shown frames update
for _, frame in ipairs({ d, sw }) do
  if frame.shown and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame) end
end
check("twins: the swallow frame goes on its own at the end of the frame", not sw.shown)

-- The combat frame that takes the wheel's buttons never outlasts the reading
local b = G.frames.buttons
G.StartReading(function() end)
check("twins: in combat the wheel without the secure one takes the buttons", b.shown)
b:Show() -- (as if the wheel had failed before it could call StopReading)
G.StopReading(); b:Show()
b.scripts.OnUpdate(b)
check("twins: the buttons frame goes when the wheel does not read", not b.shown)
G.StartReading(function() end)
b.scripts.OnUpdate(b)
check("twins: and stays while it reads", b.shown)
G.StopReading()
check("twins: /charades gamepad says which frames take the gamepad", table.concat(G.Describe(), "\n"):find("frames shown: none", 1, true) ~= nil)
inCombat = false
C_GamePad = savedPad
end
