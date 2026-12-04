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
local blocker, padButtons
for _, w in ipairs(all) do
  if w.scripts.OnGamePadStick then blocker = w end
  if w.scripts.OnGamePadButtonUp then padButtons = w end
end
local function stick(clock, length, name)
  local r = math.rad(clock)
  blocker.scripts.OnGamePadStick(blocker, name or "Right", math.sin(r) * (length or 1), math.cos(r) * (length or 1), length or 1)
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function rest() blocker.scripts.OnGamePadStick(blocker, "Right", 0, 0, 0); CharadesWheel.scripts.OnUpdate(CharadesWheel) end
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

press()
check("gamepad: opens on Favorites' items, in the middle of the screen", CharadesWheel.center.text == "Favorites" and CharadesWheel.cx == 0 and CharadesWheel.cy == 0)
check("gamepad: the sticks are taken from the character and camera", G.IsReading() and blocker.shown)
check("gamepad: enter and back click the wheel", overrides["PADLTRIGGER"].button == "PadEnter" and overrides["PAD2"].button == "PadBack")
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
check("gamepad: a stick still pushed stays taken after closing", not G.IsReading() and blocker.shown)
rest()
check("gamepad: back in the middle, the stick is free again", not blocker.shown)

-- back to the categories, a category previewed, a category of one action
press()
back()
check("gamepad: back goes to the categories", CharadesWheel.center.text == "" and #shownItems() == 0 and CharadesWheel.shown)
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
secureClick(CharadesSecureWheel, "LeftButton")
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
C_GamePad.GetDeviceMappedState, C_GamePad.StickIndexToConfigName = nil, nil

-- the dead zone stays in the range the options offer
ns.db.gamepadDeadZone = 0.9
check("gamepad: the dead zone is kept to 10..50 %", G.DeadZone() == 0.5)
ns.db.gamepadDeadZone = 0.25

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
blocker.scripts.OnGamePadStick(blocker, "Left", 0, 0, 0)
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
rawset(UIParent, "w", nil); rawset(UIParent, "h", nil)
ns.SetWheelStyle("RING")

-- in combat: a gamepad button clicks an ordinary button; the buttons are taken by a frame
local secureEvents
for _, w in ipairs(all) do if w.scripts.OnEvent and w ~= loader and w.scripts.OnEvent ~= loader.scripts.OnEvent then secureEvents = secureEvents or w end end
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
check("gamepad page: waiting for a button", enterRow.text:find("Press a gamepad button") ~= nil)
enterRow.scripts.OnGamePadButtonDown(enterRow, "PADRSHOULDER")
check("gamepad page: the pressed button is chosen", ns.db.gamepadEnter == "PADRSHOULDER" and enterRow.text == "Right shoulder")
cvars.GamePadEmulateShift = "PADLSHOULDER"
enterRow.scripts.OnClick(enterRow, "LeftButton")
enterRow.scripts.OnGamePadButtonDown(enterRow, "PADLSHOULDER")
check("gamepad page: a button set as Shift is not chosen", ns.db.gamepadEnter == "PADRSHOULDER" and enterRow.text:find("Press a gamepad button") ~= nil)
enterRow.scripts.OnKeyDown(enterRow, "ESCAPE")
-- the Key Bindings page waits for the button a gamepad modifier modifies
subpage:Show()
local wheelBtn
for _, w in ipairs(all) do if rawget(w, "command") == "CHARADES_WHEEL" and w.slot == 2 then wheelBtn = w end end
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
CharadesKeyCatcher.scripts.OnGamePadButtonDown(CharadesKeyCatcher, "PADLSHOULDER")
check("key bindings: a gamepad modifier alone is not bound", bindings["PADLSHOULDER"] == nil and CharadesKeyCatcher.shown)
mods.shift = true; CharadesKeyCatcher.scripts.OnGamePadButtonDown(CharadesKeyCatcher, "PAD1"); mods.shift = false
check("key bindings: the gamepad button after it is, with the modifier", bindings["SHIFT-PAD1"] == "CHARADES_WHEEL")
SetBinding("SHIFT-PAD1"); ns.UpdateSecureKeys()
subpage:Hide()
cvars.GamePadEmulateShift = nil
enterRow.scripts.OnClick(enterRow, "RightButton")
check("gamepad page: right-click sets the default", ns.db.gamepadEnter == "AUTO" and enterRow.text:find("automatic") ~= nil)
enterRow.scripts.OnClick(enterRow, "LeftButton")
enterRow.scripts.OnKeyDown(enterRow, "W")
check("gamepad page: any key stops waiting", enterRow.text:find("Press a gamepad button") == nil)
enterRow.scripts.OnClick(enterRow, "LeftButton")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
check("gamepad page: combat stops waiting", enterRow.text:find("Press a gamepad button") == nil)
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
gamepadPage:Hide()

-- /charades gamepad says what the game reports
local lines = G.Describe()
check("gamepad: the diagnosis names the wheel's button", lines[1]:find("no") ~= nil and table.concat(lines, "\n"):find("PADRTRIGGER") ~= nil)

SetBinding("PADRTRIGGER"); ns.UpdateSecureKeys()
ns.data.categories, ns.data.favorites = savedCategories, savedFavorites
