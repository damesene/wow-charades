-- The secure runner in combat (CombatPlan.lua, CombatCore.lua): favorites, Continue and Cancel
-- decided by restricted snippets, the sequence following what they report

do
local runner = CharadesCombatRunner
local secureEvents
for _, w in ipairs(all) do if rawget(w, "events") and w.events.PLAYER_REGEN_DISABLED then secureEvents = secureEvents or w end end
local function combatStart() secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED"); inCombat = true end
local function combatEnd() inCombat = false; secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED") end
local function press(button) secureClick(runner, button) end
local function macros(from)
  local out = {}
  for i = from + 1, #log do local line = log[i]:match("^MACRO:(.*)$"); if line then table.insert(out, line) end end
  return table.concat(out, "\n")
end
local function fireTimer() local t = timers[#timers]; timers[#timers] = nil; t.fn() end
-- macro conditions as the game would answer them: every term must be true in gameState
local gameState = {}
local oldParse = SecureCmdOptionParse
SecureCmdOptionParse = function(text)
  local inside, rest = text:match("^%[(.-)%]%s*(.*)$")
  if not inside then return text end
  for term in (inside .. ","):gmatch("([^,]*),") do
    if term ~= "" and not gameState[term] then return nil end
  end
  return rest
end

check("combat: the runner exists and every snippet is one the game accepts", runner ~= nil and pcall(function()
  for _, body in pairs(ns.CombatCore.SNIPPETS) do compileSnippet(body, "self, ...") end
  for _, body in pairs(ns.CombatWheel.SNIPPETS) do compileSnippet(body, "self, ...") end
  compileSnippet(ns.CombatCore.CLICK, "self, button, down")
  compileSnippet(ns.CombatWheel.PULSE, "self, stateid, newstate")
  compileSnippet(ns.CombatWheel.PROBE_HIDDEN, "self")
end))

ns.CancelSequence()
local savedFavorites = ns.data.favorites
ns.data.favorites = {
  "Hi; /e waves; /dance",
  "/bow; Hello there; /wait 0; /y Loud; /wave; Bye",
  "[mod:shift] /s Shifted | /s Plain",
  "/bow; [exists] /s There | /s Nobody",
  "[drawn] /s Armed | /s Calm",
  "(/roar; Grr) | (/wave; Ahoy)",
  "/queue /dance",
  "[exists] /queue [mod:shift] /s Both | /s Other",
  "[exists] /wait 3 | Hello; /s After",
  "Hi; [exists] /wait 0 | /s Hello; /s Bye",
}
for i = 1, 8 do SetBinding("F" .. i, "CHARADES_FAV" .. i) end
SetBinding("F11", "CHARADES_FAV9"); SetBinding("NUMPAD1", "CHARADES_FAV10")
SetBinding("F9", "CHARADES_CONTINUE"); SetBinding("F10", "CHARADES_CANCEL")
ns.UpdateSecureKeys()
GetSheathState = function() return 2 end
combatStart()
GetSheathState = function() return 1 end
check("combat: favorites, Continue and Cancel point at the runner", overrides["F1"].name == "CharadesCombatRunner" and overrides["F1"].button == "Fav1"
  and overrides["F9"].button == "Continue" and overrides["F10"].button == "Cancel" and overrides["F7"].button == "Fav7")

-- chat at the start goes with the press; later chat waits for Continue
timers = {}
local before = #log
press("Fav1")
local seq = ns.GetSequence()
check("combat: chat at the start is sent by the press", macros(before) == "/s Hi" and seq.steps[1].status == "done")
check("combat: chat after a pause waits", seq.steps[2].status == "waiting" and seq.steps[2].protected)
fireTimer()
check("combat: and then waits for the Continue key", seq.steps[2].status == "ready" and seq.steps[2].note == "press F9")
local waitRow = CharadesSequencePanel.rows[2]
check("combat: the panel shows it waiting for you (not blocked), with the key", waitRow.icon.tex == ns.STEP_WAITS_ICON
  and waitRow.right.text == "press F9")
check("combat: the panel's Continue is off while the runner leads", CharadesSequencePanel.continue.enabled == false)
before = #log
press("Continue")
check("combat: Continue sends it", macros(before) == "/e waves" and seq.steps[2].status == "done")
fireTimer()
check("combat: the emote after it runs on its own", last() == "EMOTE:DANCE" and seq.done)

-- without a Continue key the step says to use the action again, which continues it
do
  local realKey = GetBindingKey
  GetBindingKey = function(binding)
    if binding == "CHARADES_CONTINUE" then return nil end
    return realKey(binding)
  end
  timers = {}
  press("Fav1")
  local again = ns.GetSequence()
  fireTimer()
  check("combat: without a Continue key the step says to use the action again", again.steps[2].status == "ready" and again.steps[2].note == "use it again"
    and CharadesSequencePanel.rows[2].icon.tex == ns.STEP_WAITS_ICON)
  -- the panel's Continue cannot send it in combat: off, and its tooltip says what does
  local continueButton = CharadesSequencePanel.continue
  local tipLines = {}
  local realAddLine = GameTooltip.AddLine
  GameTooltip.AddLine = function(_, line) table.insert(tipLines, line) end
  continueButton.scripts.OnEnter(continueButton)
  GameTooltip.AddLine = realAddLine
  check("combat: the panel's Continue is off while the runner leads, its tooltip says to use the action again",
    continueButton.enabled == false and table.concat(tipLines, " "):find("Use the same action again", 1, true) ~= nil)
  before = #log
  press("Fav1")
  check("combat: and using it again sends it", macros(before) == "/e waves" and again.steps[2].status == "done")
  fireTimer()
  -- an action no key reaches in this combat (no favorite's key, no wheel key) cannot be used again
  local hidden = { CHARADES_CONTINUE = true, CHARADES_FAV1 = true, CHARADES_WHEEL = true }
  GetBindingKey = function(binding)
    if hidden[binding] then return nil end
    return realKey(binding)
  end
  check("combat: (the favorite can be used again while its key is bound)", ns.CombatCore.CanUseAgain(ns.data.favorites[1]))
  combatEnd(); combatStart()
  check("combat: an action no key reaches is not one to use again", not ns.CombatCore.CanUseAgain(ns.data.favorites[1]))
  timers = {}
  press("Fav1")
  local unreached = ns.GetSequence()
  fireTimer()
  check("combat: its step waiting for a press waits for the end of combat", unreached.steps[2].status == "ready"
    and unreached.steps[2].note == "after combat")
  ns.CancelSequence()
  -- the wheel's key alone reaches what the wheel holds
  hidden.CHARADES_WHEEL = nil
  SetBinding("F7", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
  combatEnd(); combatStart()
  check("combat: an action in the wheel can be used again by the wheel's key alone", ns.CombatCore.CanUseAgain(ns.data.categories[1].items[1].action)
    and not ns.CombatCore.CanUseAgain("/s nowhere"))
  SetBinding("F7", "CHARADES_FAV7"); ns.UpdateSecureKeys()
  GetBindingKey = realKey
  -- (as this combat started: weapon drawn, put away since)
  combatEnd(); GetSheathState = function() return 2 end; combatStart(); GetSheathState = function() return 1 end
  check("combat: (its key back, it is again)", ns.CombatCore.CanUseAgain(ns.data.favorites[1]))
end

-- Continue before the pause ends; steps without a pause between go together
timers = {}
press("Fav2")
seq = ns.GetSequence()
check("combat: an emote at the start runs", last() == "EMOTE:BOW" and seq.action == ns.data.favorites[2])
before = #log
press("Continue")
check("combat: Continue early sends the next chat, and the chat right after it", macros(before) == "/s Hello there\n/y Loud")
check("combat: the sequence marks both sent", seq.steps[2].status == "done" and seq.steps[3].status == "done")
fireTimer()
check("combat: the emote after them runs after its pause", last() == "EMOTE:WAVE")
fireTimer()
check("combat: the last chat waits", seq.steps[5].status == "ready")
before = #log
press("Fav2")
check("combat: using the action again continues it", macros(before) == "/s Bye" and seq.done)

-- conditions: modifiers when the action started, macro conditions at the press
mods.shift = true
before = #log
press("Fav3")
check("combat: [mod:shift] with Shift held", macros(before) == "/s Shifted" and ns.GetSequence().steps[1].text == "/s Shifted")
mods.shift = nil
before = #log
press("Fav3")
check("combat: and without", macros(before) == "/s Plain")
timers = {}
press("Fav4")
seq = ns.GetSequence()
gameState.exists = true
before = #log
press("Continue")
check("combat: macro conditions are asked at the press that sends", macros(before) == "/s There" and seq.steps[2].text == "/s There")
gameState.exists = nil
press("Fav4")
before = #log
press("Continue")
check("combat: and a condition that does not hold is not taken", macros(before) == "/s Nobody")
-- Charades' own conditions keep the value they had when combat started
before = #log
press("Fav5")
check("combat: [drawn] as at the start of combat", macros(before) == "/s Armed")
ns.RunAction("[drawn] /dance | /bow")
check("combat: steps run by Lua take [drawn] as the runner does", last() == "EMOTE:DANCE")

-- a random group: the sequence shows what the runner picked
local seen, mismatch = {}, false
for _ = 1, 30 do
  timers = {}
  press("Cancel")
  press("Fav6")
  seq = ns.GetSequence()
  local emote = last()
  before = #log
  press("Continue")
  local sent = macros(before)
  seen[sent] = true
  if not ((emote == "EMOTE:ROAR" and sent == "/s Grr") or (emote == "EMOTE:WAVE" and sent == "/s Ahoy")) or "/s " .. seq.steps[2].text ~= sent then mismatch = true end
end
check("combat: a random group is picked by the runner and followed", not mismatch and seen["/s Grr"] and seen["/s Ahoy"])
press("Cancel")
check("combat: Cancel ends the sequence", ns.GetSequence() == nil)
-- the panel's Cancel button: the runner cannot hear of it, so it points at the Cancel key
timers = {}
press("Fav2")
ns.CancelSequenceByClick()
check("combat: the panel's Cancel asks for the Cancel key and stops nothing", ns.GetSequence() ~= nil and last():find("press F10", 1, true) ~= nil)
press("Cancel")

-- /queue: the press runs it through the macro
before = #log
press("Fav7")
check("combat: a queued step waits", macros(before) == "" and ns.GetSequence().steps[1].status == "ready")
press("Continue")
check("combat: Continue runs it", macros(before) == "/dance" and ns.GetSequence().done)
-- two condition lists ("[a] /queue [b]"): both must hold, as out of combat
gameState.exists = true
before = #log
press("Fav8")
press("Continue")
check("combat: with two condition lists one holding is not enough", macros(before) == "/s Other")
mods.shift = true
before = #log
press("Fav8")
press("Continue")
check("combat: and both holding takes it", macros(before) == "/s Both")
-- a step with chat or a pause: the pause picked is not said aloud, it is the pause before the next
timers = {}
before = #log
press("Fav9")
seq = ns.GetSequence()
check("combat: a /wait picked among chat says nothing and holds the next chat", macros(before) == "" and seq.steps[1].text == "/s After")
press("Continue")
check("combat: and Continue sends the chat after it", macros(before) == "/s After" and seq.done)
-- a "/wait 0" picked after a sent step: the step after it goes with the same press
press("Cancel")
timers = {}
before = #log
press("Fav10")
check("combat: a picked /wait 0 lets the next chat go with the press", macros(before) == "/s Hi\n/s Bye")
press("Cancel")
-- a "/wait" picked where a /queue starts: the step after it waits for the press
combatEnd()
ns.data.favorites[10] = "/queue ([exists] /wait 1 | /s Q; /dance); /s After"
combatStart()
timers = {}
before = #log
press("Fav10")
press("Continue")
check("combat: a picked /wait at the start of a /queue passes the wait for the press on", macros(before) == "/dance")
press("Cancel")
-- not beyond its /queue: a top-level "/queue" that picks /wait leaves the next step to run on its own
combatEnd()
ns.data.favorites[10] = "/queue [exists] /wait 1 | /s Q; /dance"
combatStart()
timers = {}
before = #log
press("Fav10")
fireTimer()
press("Continue")
check("combat: a /wait picked by a /queue step does not make the next step wait", macros(before) == "" and last() == "EMOTE:DANCE")
press("Cancel")
-- a /queue whose first step has nothing that holds: the next step of the /queue waits instead
combatEnd()
ns.data.favorites[10] = "/queue ([exists] /s X; /dance); /s After"
gameState.exists = nil
combatStart()
timers = {}
before = #log
press("Fav10")
local queuedSeq = ns.GetSequence()
press("Continue")
check("combat: nothing holding at the start of a /queue passes the wait for the press on", macros(before) == "/dance"
  and queuedSeq.steps[2].status == "done")
press("Cancel")
-- a /queue step after a pause is decided at its own press, not at the start
combatEnd()
ns.data.favorites[10] = "/bow; /queue [exists] /wait 1 | /s Q; /dance"
combatStart()
gameState.exists = true
timers = {}
before = #log
press("Fav10")
gameState.exists = nil
fireTimer()
press("Continue")
check("combat: a /queue step after a pause takes its conditions at its own press", macros(before) == "/s Q")
press("Cancel")
-- a step after a pause is decided when its turn comes, as out of combat
local function favoriteTen(action) combatEnd(); ns.data.favorites[10] = action; combatStart(); timers = {} end
favoriteTen("/bow; [exists] /s B; /s C")
gameState.exists = nil
before = #log
press("Fav10")
gameState.exists = true
fireTimer()
press("Continue")
check("combat: a step with nothing holding at the start press takes its conditions at its turn", macros(before) == "/s B")
press("Cancel")
favoriteTen("/wait 1; [exists] /s A; /s B")
gameState.exists = nil
before = #log
press("Fav10")
check("combat: a step after the first pause does not go with the start press", macros(before) == "")
press("Cancel")
favoriteTen("Hi; [exists] /wait 1 | /s A; /s B")
gameState.exists = true
before = #log
press("Fav10")
gameState.exists = nil
fireTimer()
press("Continue")
check("combat: a /wait after a pause is picked at its turn too", macros(before) == "/s Hi\n/s A")
press("Cancel")
favoriteTen("/bow; /s A; [exists] /s B; /s C")
gameState.exists = nil
before = #log
press("Fav10")
fireTimer()
press("Continue")
gameState.exists = true
fireTimer()
press("Continue")
check("combat: and after a Continue, the step after the next pause at its turn", macros(before) == "/s A\n/s B")
press("Cancel")
gameState.exists = nil
-- a /wait after a pause at a Continue press is picked at its turn too
favoriteTen("/bow; /s A; [exists] /wait 1 | /s X; /s C")
before = #log
press("Fav10")
gameState.exists = true
press("Continue")
gameState.exists = nil
fireTimer()
press("Continue")
check("combat: a /wait after a pause at a Continue is picked at its turn too", macros(before) == "/s A\n/s X")
press("Cancel")
-- a /wait after a pause that goes with the step after it is decided with it: nothing is left
favoriteTen("/s A; /wait 1; [exists] /s X | /wait 0; /s C")
before = #log
press("Fav10")
gameState.exists = true
press("Fav10")
check("combat: a /wait that went with the step after it leaves nothing for the next press", macros(before) == "/s A\n/s C\n/s A")
press("Cancel")
gameState.exists = nil
favoriteTen("/bow; /s A; /wait 1; [exists] /s X | /wait 0; /s C")
before = #log
press("Fav10")
press("Continue")
gameState.exists = true
press("Fav10")
check("combat: and so at a Continue", macros(before) == "/s A\n/s C" and last() == "EMOTE:BOW")
press("Cancel")
gameState.exists = nil
-- a step the sequence passed over at its turn (nothing held) is not waited for: the key starts anew
favoriteTen("/s A; /wait 1; [exists] /s X; /dance")
before = #log
press("Fav10")
while #timers > 0 do fireTimer() end
press("Fav10")
check("combat: a step passed over at its turn leaves the key to start the action anew", macros(before) == "/s A\n/s A")
press("Cancel")
-- and one that takes a /wait (the conditions that hold come first, as in the pick)
favoriteTen("/s A; /wait 1; [exists] /wait 1 | /s X; /dance")
gameState.exists = true
before = #log
press("Fav10")
while #timers > 0 do fireTimer() end
press("Fav10")
check("combat: a step that took a /wait at its turn leaves the key to start the action anew", macros(before) == "/s A\n/s A")
press("Cancel")
gameState.exists = nil
-- and one decided at the start (a step with groups) keeps what it took
favoriteTen("/s A; /wait 1; [exists] (/s G1; /s G2) | [help] /s Y | /wait 1; /dance")
before = #log
press("Fav10")
gameState.help = true
while #timers > 0 do fireTimer() end
press("Fav10")
check("combat: a step decided at the start as a /wait leaves the key to start the action anew", macros(before) == "/s A\n/s A")
press("Cancel")
gameState.help = nil
-- a step of random variants, one of them a /wait, still counts as one to come
favoriteTen("/s A; /wait 1; Hi | /wait 1")
local counted = true
for _ = 1, 20 do
  timers = {}
  press("Fav10")
  before = #log
  press("Fav10")
  if macros(before):find("/s A", 1, true) then counted = false end
  press("Cancel")
end
check("combat: a step that may still be chat counts as one to come, whatever is picked later", counted)

-- WoW Forever's Character window (protected in combat) opens through the game's button with the
-- runner's press, as out of combat through a click; not with the gamepad UI on (it runs tainted)
CreateFrame("Button", "CharacterMicroButton")
favoriteTen("/charades open character; /bow; /charades open character")
before = #log
press("Fav10")
check("combat: Character at the start opens with the press, by the game's button", macros(before) == "/click CharacterMicroButton"
  and not table.concat(log, "\n", before + 1):find("OPEN:", 1, true))
fireTimer(); fireTimer()
local windowStep = ns.GetSequence().steps[3]
check("combat: Character after a pause waits for Continue", windowStep.status == "ready" and windowStep.note == "press F9")
before = #log
press("Continue")
check("combat: and Continue opens it by the game's button", macros(before) == "/click CharacterMicroButton"
  and ns.GetSequence().steps[3].status == "done" and ns.GetSequence().done)
press("Cancel")
CreateFrame("Button", "SpellbookMicroButton"); CreateFrame("Button", "TalentMicroButton"); CreateFrame("Button", "ProfessionMicroButton")
local clickedAll = true
for id, button in pairs({ spellbook = "SpellbookMicroButton", talents = "TalentMicroButton", professions = "ProfessionMicroButton" }) do
  favoriteTen("/charades open " .. id)
  before = #log
  press("Fav10")
  clickedAll = clickedAll and macros(before) == "/click " .. button
  press("Cancel")
end
check("combat: Spellbook, Talents and Professions open with the press too, by the game's buttons", clickedAll)
SpellbookMicroButton, TalentMicroButton, ProfessionMicroButton = nil, nil, nil
favoriteTen("/charades open map")
before = #log
press("Fav10")
check("combat: a window the game does not protect still opens from our code", macros(before) == ""
  and table.concat(log, "\n", before + 1):find("OPEN:map", 1, true) ~= nil)
press("Cancel")
InputUtil = { IsGamepadUIEnabled = function() return true end }
favoriteTen("/charades open character")
before = #log
press("Fav10")
InputUtil = nil
check("combat: with the gamepad UI on at the start of combat Character only says so", macros(before) == ""
  and table.concat(log, "\n", before + 1):find("with the gamepad UI on, Charades cannot open Character", 1, true) ~= nil)
press("Cancel")
CharacterMicroButton = nil

-- combat starting while a /queue waits: a mark passed on before combat stays passed
combatEnd()
timers = {}
ns.RunAction("/queue ([exists] /s A; /dance); /s After")
check("combat: (out of combat the /queue's second step waits)", ns.GetSequence().steps[2].status == "ready")
combatStart()
before = #log
press("Continue")
check("combat: combat starting keeps the /queue's wait on its second step", macros(before) == "/dance")
press("Cancel")
mods.shift = nil
gameState.exists = nil
timers = {}
before = #log
press("Fav9")
check("combat: the chat picked instead goes with the press", macros(before) == "/s Hello")
press("Cancel")

-- after combat the keys go back; a sequence running when combat starts goes on with the runner
combatEnd()
check("combat: after combat the runner lets the keys go", overrides["F9"] == nil or overrides["F9"].name ~= "CharadesCombatRunner")
timers = {}
ns.RunAction("/bow; /wait 1; /s Second; /s Third")
fireTimer()
check("combat: out of combat the chat waits", ns.GetSequence().steps[2].status == "ready")
combatStart()
before = #log
press("Continue")
check("combat: combat starting in the middle, Continue sends the waiting chat", macros(before) == "/s Second" and ns.GetSequence().steps[2].status == "done")
fireTimer()
before = #log
press("Continue")
check("combat: and the next one", macros(before) == "/s Third" and ns.GetSequence().done)
combatEnd()

ns.CancelSequence()
ns.data.favorites = savedFavorites
for i = 1, 7 do SetBinding("F" .. i) end
SetBinding("F9"); SetBinding("F10")
ns.UpdateSecureKeys()
SecureCmdOptionParse = oldParse; GetSheathState = nil
end

-- The wheel in combat (CombatWheel.lua): the runner picks from the cursor and the wheel's layout
do
local runner = CharadesCombatRunner
local catcherC = CharadesCombatWheelCatcher
local secureEvents
for _, w in ipairs(all) do if rawget(w, "events") and w.events.PLAYER_REGEN_DISABLED then secureEvents = secureEvents or w end end
local function combatStart() secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED"); inCombat = true end
local function combatEnd() inCombat = false; secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED") end
local function macros(from)
  local out = {}
  for i = from + 1, #log do local line = log[i]:match("^MACRO:(.*)$"); if line then table.insert(out, line) end end
  return table.concat(out, "\n")
end
local function env() return rawget(runner, "renv") end
-- the wheel opens centred where the mock's wheel is (GetCenter: 500, 400)
local function openWheel()
  local fields = { strsplit("\031", runner:GetAttribute("wheel")) }
  cursor = { 500 + tonumber(fields[6]), 400 + tonumber(fields[7]) }
  secureHalf(runner, "WheelKey", true)
end
-- the cursor moves there: a frame (the probe tells the runner), then a tick of the clock
local function glide(x, y)
  cursor = { 500 + x, 400 + y }
  autoHideFrame()
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function move(x, y)
  glide(x, y)
  stateTick()
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function frames(kind)
  local list = {}
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "angle") then
      if kind == "node" and rawget(w, "index") then list[rawget(w, "index")] = w end
      if kind == "item" and not rawget(w, "index") and rawget(w, "listIndex") then list[rawget(w, "listIndex")] = w end
    end
  end
  return list
end

local savedCategories, savedFavorites, savedRecent = ns.data.categories, ns.data.favorites, ns.db.showRecent
ns.db.showRecent = false
ns.data.favorites = { "/bow", "Ahoj" }
ns.data.categories = {
  { title = "Talk", items = { { label = "Hi", action = "Hi there" }, { label = "Bye", action = "/y Bye" }, { label = "Wave", action = "/wave" } } },
  { title = "Cheer", items = { { label = "Cheer", action = "/cheer" } } },
  { title = "Many", items = {} },
}
for i = 1, 11 do table.insert(ns.data.categories[3].items, { label = "M" .. i, action = "/s M" .. i }) end
SetBinding("F11", "CHARADES_WHEEL"); ns.UpdateSecureKeys()

for _, style in ipairs({ "RING", "BOXES" }) do
  local tag = " (" .. style .. ")"
  ns.SetWheelStyle(style)
  ns.CancelSequence()
  combatStart()
  check("combat wheel: the wheel key points at the runner, the clock runs" .. tag, overrides["F11"] and overrides["F11"].name == "CharadesCombatRunner"
    and overrides["F11"].button == "WheelKey" and stateDriverCount() == 1 and runner:GetAttribute("wheel") ~= nil)
  openWheel()
  check("combat wheel: the press opens it, with Favorites open" .. tag, CharadesWheel.shown and catcherC.shown and env().OPEN == 1
    and overrides["ESCAPE"] and overrides["ESCAPE"].button == "WheelEscape")
  -- every item of every category: pointing at it selects it in the runner and in the wheel shown
  local mismatch = {}
  local nodes = frames("node")
  for index = 1, #nodes do
    move(nodes[index].x, nodes[index].y)
    if env().OPEN ~= index then table.insert(mismatch, "node " .. index) end
    for k, item in pairs(frames("item")) do
      move(item.x, item.y)
      if env().OPEN ~= index or env().SEL ~= k or CharadesWheel.center.text ~= item.labelText then
        table.insert(mismatch, index .. ":" .. k .. " " .. tostring(env().OPEN) .. "/" .. tostring(env().SEL))
      end
      -- back over the category, so the next item is reached from it
      move(nodes[index].x, nodes[index].y)
    end
  end
  check("combat wheel: every item pointed at is the one selected, in the runner and on screen" .. tag, #mismatch == 0, table.concat(mismatch, ", "))
  -- pointing far away from the open category's items selects nothing
  move(nodes[2].x, nodes[2].y)
  local first = frames("item")[1]
  move(-first.x * 3, -first.y * 3)
  check("combat wheel: pointing away from the items selects nothing" .. tag, env().OPEN == 2 and env().SEL == 0)
  -- a category of one action is that action
  move(nodes[3].x, nodes[3].y)
  check("combat wheel: a category of one action is selected itself" .. tag, env().OPEN == 3 and env().SEL == -1 and CharadesWheel.center.text == "Cheer")
  -- past the categories only the direction counts: further out it stays selected, and from the
  -- open items of another category, pointing its way past them selects it
  move(nodes[3].x * 3, nodes[3].y * 3)
  check("combat wheel: further out in its direction it stays selected" .. tag, env().OPEN == 3 and env().SEL == -1 and CharadesWheel.center.text == "Cheer")
  move(0, 0)
  move(nodes[3].x * 3, nodes[3].y * 3)
  check("combat wheel: a flick out of the middle past it selects it" .. tag, env().OPEN == 3 and env().SEL == -1)
  move(nodes[2].x, nodes[2].y)
  move(nodes[3].x * 3, nodes[3].y * 3)
  check("combat wheel: pointing its way past the open category's items selects it" .. tag, env().OPEN == 3 and env().SEL == -1 and CharadesWheel.center.text == "Cheer")
  -- the middle closes the open category
  move(0, 0)
  check("combat wheel: the middle closes it" .. tag, env().OPEN == nil and env().SEL == 0)
  -- the release uses what is selected: chat goes with it
  move(nodes[2].x, nodes[2].y)
  local hi = frames("item")[1]
  move(hi.x, hi.y)
  local before = #log
  secureHalf(runner, "WheelKey", false)
  check("combat wheel: the release sends the item's chat" .. tag, macros(before) == "/s Hi there" and not CharadesWheel.shown and not catcherC.shown
    and overrides["ESCAPE"] == nil and ns.GetSequence() and ns.GetSequence().action == "Hi there")
  -- a click on an item uses it; a click on nothing keeps the wheel open
  openWheel()
  move(0, 0)
  secureClick(catcherC, "LeftButton")
  check("combat wheel: a click on nothing keeps it open" .. tag, CharadesWheel.shown and catcherC.shown)
  move(nodes[2].x, nodes[2].y)
  local bye = frames("item")[2]
  move(bye.x, bye.y)
  before = #log
  secureClick(catcherC, "LeftButton")
  check("combat wheel: a click on an item uses it" .. tag, macros(before) == "/y Bye" and not CharadesWheel.shown)
  -- Boxes: a click next to an item (pointing at it, not on it) does not use it, as out of
  -- combat. The ring: past the categories only the direction counts, a click further out uses it.
  openWheel()
  move(nodes[2].x, nodes[2].y)
  bye = frames("item")[2]
  local offX = style == "BOXES" and 70 or 0
  local offR = style == "RING" and 120 or 0
  local length = math.sqrt(bye.x * bye.x + bye.y * bye.y)
  move(bye.x + offX + bye.x / length * offR, bye.y + bye.y / length * offR)
  local pointed = env().SEL
  before = #log
  secureClick(catcherC, "LeftButton")
  if style == "RING" then
    check("combat wheel: a click further out in an item's direction uses it" .. tag, pointed == 2 and macros(before) == "/y Bye" and not CharadesWheel.shown)
  else
    check("combat wheel: a click next to an item does not use it" .. tag, pointed == 2 and macros(before) == "" and CharadesWheel.shown)
    secureClick(runner, "WheelEscape")
  end
  -- Escape closes it without using anything
  openWheel()
  move(nodes[2].x, nodes[2].y); move(hi.x, hi.y)
  before = #log
  secureClick(runner, "WheelEscape")
  check("combat wheel: Escape closes it" .. tag, not CharadesWheel.shown and not catcherC.shown and macros(before) == "")
  -- with click-to-confirm the release only closes it
  combatEnd()
  check("combat wheel: after combat the key and the clock go" .. tag, (overrides["F11"] == nil or overrides["F11"].name ~= "CharadesCombatRunner") and stateDriverCount() == 0)
  ns.db.wheelConfirmClick = true
  combatStart()
  openWheel()
  move(nodes[2].x, nodes[2].y); move(hi.x, hi.y)
  before = #log
  secureHalf(runner, "WheelKey", false)
  check("combat wheel: with click-to-confirm the release only closes it" .. tag, not CharadesWheel.shown and macros(before) == "")
  ns.db.wheelConfirmClick = nil
  combatEnd()
end
ns.SetWheelStyle("RING")

-- past the categories the wheel out of combat and the runner's "_point" pick alike: every
-- direction, from an open category of 3 and one of 11 (two arcs), near and far
do
  local titles = { "Favorites", "Talk", "Cheer", "Many" }
  local labels = { {}, {}, {}, {} }
  for k, action in ipairs(ns.data.favorites) do labels[1][k] = ns.LabelFor(action) end
  for i, category in ipairs(ns.data.categories) do
    for k, item in ipairs(category.items) do labels[i + 1][k] = item.label end
  end
  for _, style in ipairs({ "RING", "BOXES" }) do
    ns.SetWheelStyle(style)
    local cases = {}
    for _, index in ipairs({ 2, 4 }) do
      cursor = { 500, 400 }
      Charades_Wheel("down")
      local n = frames("node")[index]
      local r = math.sqrt(n.x * n.x + n.y * n.y)
      local distances = style == "RING" and { ns.WheelRing.BandMiddle(1), ns.WheelRing.BandMiddle(2), 500 } or { r * 1.6, r * 2.5, 700 }
      CharadesWheel:Hide()
      for _, distance in ipairs(distances) do
        for clock = 2.5, 360, 5 do
          table.insert(cases, { index = index, x = math.sin(math.rad(clock)) * distance, y = math.cos(math.rad(clock)) * distance })
        end
      end
    end
    -- out of combat: open the category, then point there
    for _, case in ipairs(cases) do
      cursor = { 500, 400 }
      Charades_Wheel("down")
      local n = frames("node")[case.index]
      cursor = { 500 + n.x, 400 + n.y }
      CharadesWheel.scripts.OnUpdate(CharadesWheel); CharadesWheel.scripts.OnUpdate(CharadesWheel)
      cursor = { 500 + case.x, 400 + case.y }
      CharadesWheel.scripts.OnUpdate(CharadesWheel)
      case.lua = CharadesWheel.center.text
      CharadesWheel:Hide()
    end
    -- in combat: the same open category, the same point
    combatStart()
    local mismatch = {}
    for _, case in ipairs(cases) do
      runner:SetAttribute("wopen", case.index)
      local open, selected = ns.CombatWheel.Pick(case.x, case.y)
      local text = ""
      if selected == -1 then
        text = titles[open]
      elseif selected > 0 then
        text = labels[open][selected]
      elseif open and titles[open] ~= "Cheer" then
        text = titles[open]
      end
      if text ~= case.lua then
        table.insert(mismatch, case.index .. "@" .. math.floor(case.x) .. "," .. math.floor(case.y) .. " " .. tostring(case.lua) .. "/" .. tostring(text))
      end
    end
    runner:SetAttribute("wopen", 0)
    combatEnd()
    check("combat wheel: past the categories it picks as out of combat (" .. style .. ", " .. #cases .. " points)", #mismatch == 0,
      table.concat(mismatch, "; "))
    -- the same after Back closed the category (right button): it stays closed its way
    ns.db.wheelRightClickCancels = false
    for _, case in ipairs(cases) do
      cursor = { 500, 400 }
      Charades_Wheel("down")
      local n = frames("node")[case.index]
      cursor = { 500 + n.x, 400 + n.y }
      CharadesWheel.scripts.OnUpdate(CharadesWheel); CharadesWheel.scripts.OnUpdate(CharadesWheel)
      CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "RightButton")
      cursor = { 500 + case.x, 400 + case.y }
      CharadesWheel.scripts.OnUpdate(CharadesWheel)
      case.lua = CharadesWheel.center.text
      CharadesWheel:Hide()
    end
    combatStart()
    mismatch = {}
    local closedSome = 0
    for _, case in ipairs(cases) do
      runner:SetAttribute("wopen", 0)
      runner:SetAttribute("wshut", case.index)
      local open, selected = ns.CombatWheel.Pick(case.x, case.y)
      local text = ""
      if selected == -1 then
        text = titles[open]
      elseif selected > 0 then
        text = labels[open][selected]
      elseif open and titles[open] ~= "Cheer" then
        text = titles[open]
      end
      if text == "" then closedSome = closedSome + 1 end
      if text ~= case.lua then
        table.insert(mismatch, case.index .. "@" .. math.floor(case.x) .. "," .. math.floor(case.y) .. " " .. tostring(case.lua) .. "/" .. tostring(text))
      end
    end
    runner:SetAttribute("wshut", 0)
    combatEnd()
    ns.db.wheelRightClickCancels = true
    check("combat wheel: after Back it picks as out of combat (" .. style .. ", " .. #cases .. " points)", #mismatch == 0 and closedSome > 0,
      table.concat(mismatch, "; "))
  end
  ns.SetWheelStyle("RING")
  -- the right button as Back in combat: the open category closes and stays closed; with none
  -- open, the wheel closes
  ns.db.wheelRightClickCancels = false
  combatStart()
  openWheel()
  move(0, 120)
  local combatDot = CharadesWheel.indicator.views.DOT and CharadesWheel.indicator.views.DOT.dot
  check("combat wheel: the indicator shows the cursor's direction", combatDot and combatDot.shown and combatDot.cy > 15)
  secureClick(runner, "WheelEscape")
  openWheel()
  secureClick(catcherC, "RightButton")
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  check("combat wheel: the right button as Back closes the open category", env().OPEN == nil and env().SHUT == 1
    and runner:GetAttribute("wshut") == 1 and runner:GetAttribute("wstate") == "open" and CharadesWheel.shown and CharadesWheel.center.text == "")
  local favoritesNode = frames("node")[1]
  move(favoritesNode.x, favoritesNode.y)
  check("combat wheel: back on it, it stays closed", env().OPEN == nil and env().SHUT == 1 and CharadesWheel.center.text == "")
  move(0, 2)
  check("combat wheel: the middle ends it", env().SHUT == nil and runner:GetAttribute("wshut") == 0)
  secureClick(catcherC, "RightButton")
  check("combat wheel: Back with nothing open does nothing (never closes the wheel)", runner:GetAttribute("wstate") == "open")
  secureClick(runner, "WheelEscape")
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  combatEnd()
  ns.db.wheelRightClickCancels = true
end

-- picking by direction in combat ("dir"): the gamepad's rules, with the cursor's direction from
-- the middle as the stick, a left click as the enter button
do
  local function dir(clock, distance)
    move(math.sin(math.rad(clock)) * distance, math.cos(math.rad(clock)) * distance)
  end
  local function clockOf(n) return n.clock or (90 - n.angle) % 360 end
  local function itemsShown() local n = 0; for _ in pairs(frames("item")) do n = n + 1 end return n end
  -- a click on the wheel, then a frame: the screen follows the runner
  local function click(button)
    secureClick(catcherC, button)
    CharadesWheel.scripts.OnUpdate(CharadesWheel)
  end
  ns.db.wheelPick = "DIRECTION"
  ns.db.wheelRightClickCancels = true
  for _, style in ipairs({ "RING", "BOXES" }) do
    local tag = " (" .. style .. ")"
    ns.SetWheelStyle(style)
    ns.CancelSequence()
    combatStart()
    cursor = { 500, 400 }
    secureHalf(runner, "WheelKey", true)
    check("combat dir: the press opens it by direction, on Favorites' actions" .. tag, env().MODE == "dir" and env().PHASE == "items"
      and env().PADOPEN == 1 and runner:GetAttribute("wmode") == "dir" and CharadesWheel.shown and catcherC.shown
      and not CharadesCombatWheelProbe.shown and overrides["ESCAPE"] ~= nil)
    dir(180, 60)
    check("combat dir: just out of the middle the direction picks, runner and screen alike" .. tag, env().SEL == 2
      and CharadesWheel.center.text == ns.LabelFor("Ahoj"))
    dir(180, 700)
    local before = #log
    secureHalf(runner, "WheelKey", false)
    check("combat dir: releasing the key uses it" .. tag, macros(before) == "/s Ahoj" and not CharadesWheel.shown and not catcherC.shown
      and overrides["ESCAPE"] == nil)
    -- a click in the middle goes back; pointing at a category, a click enters it
    ns.CancelSequence()
    cursor = { 500, 400 }
    secureHalf(runner, "WheelKey", true)
    dir(0, 0)
    click("LeftButton")
    check("combat dir: a click in the middle goes back to the categories" .. tag, env().PHASE == "categories" and CharadesWheel.shown and itemsShown() == 0)
    local talk = frames("node")[2]
    dir(clockOf(talk), 500)
    check("combat dir: pointing at a category shows it" .. tag, env().POINTED == 2 and CharadesWheel.center.text == "Talk" and itemsShown() == 3)
    click("LeftButton")
    check("combat dir: a click enters it" .. tag, env().PHASE == "items" and env().PADOPEN == 2 and frames("item")[1].alpha == 1)
    dir(frames("item")[2].clock, 500)
    check("combat dir: its action in that direction" .. tag, env().SEL == 2 and CharadesWheel.center.text == "Bye")
    before = #log
    click("LeftButton")
    check("combat dir: a click uses it" .. tag, macros(before) == "/y Bye" and not CharadesWheel.shown)
    -- a category of one action, released on
    ns.CancelSequence()
    cursor = { 500, 400 }
    secureHalf(runner, "WheelKey", true)
    dir(0, 0)
    click("LeftButton")
    dir(clockOf(frames("node")[3]), 500)
    before = #log
    secureHalf(runner, "WheelKey", false)
    local after = table.concat(log, ",", before + 1)
    check("combat dir: a category of one action is used on the release" .. tag, (after:find("CHEER") or after:find("cheer")) ~= nil and not CharadesWheel.shown, after)
    -- the right button closes it (General page), Escape too
    ns.CancelSequence()
    cursor = { 500, 400 }
    secureHalf(runner, "WheelKey", true)
    click("RightButton")
    check("combat dir: right-click closes it" .. tag, not CharadesWheel.shown and runner:GetAttribute("wstate") == "closed")
    combatEnd()
    ns.db.wheelRightClickCancels = false
    combatStart()
    cursor = { 500, 400 }
    secureHalf(runner, "WheelKey", true)
    click("RightButton")
    check("combat dir: else right-click goes back to the categories" .. tag, CharadesWheel.shown and env().PHASE == "categories"
      and runner:GetAttribute("wstate") == "open")
    click("RightButton")
    check("combat dir: on the categories it does nothing (never closes the wheel)" .. tag, CharadesWheel.shown and runner:GetAttribute("wstate") == "open")
    secureClick(runner, "WheelEscape")
    combatEnd()
    ns.db.wheelRightClickCancels = true
    combatStart()
    cursor = { 500, 400 }
    secureHalf(runner, "WheelKey", true)
    secureClick(runner, "WheelEscape")
    check("combat dir: Escape closes it" .. tag, not CharadesWheel.shown and not catcherC.shown)
    combatEnd()
  end
  -- Boxes: the actions sit on an ellipse (a wide screen), not evenly apart in direction: the
  -- runner picks the box the cursor points at, as the screen shows it
  ns.SetWheelStyle("BOXES")
  local savedW, savedH = rawget(UIParent, "GetWidth"), rawget(UIParent, "GetHeight")
  rawset(UIParent, "GetWidth", function() return 1600 end); rawset(UIParent, "GetHeight", function() return 300 end)
  ns.CancelSequence()
  combatStart()
  cursor = { 500, 400 }
  secureHalf(runner, "WheelKey", true)
  dir(0, 0)
  click("LeftButton")
  dir(clockOf(frames("node")[4]), 500)
  click("LeftButton")
  local wrong, uneven = {}, false
  for k, item in pairs(frames("item")) do
    if math.abs(item.clock - (k - 1) * 360 / 11) > 1 then uneven = true end
    dir(0, 0) -- (from the middle: the pick before would stay within the hysteresis of a close neighbour)
    dir(item.clock, 900)
    if env().SEL ~= k or CharadesWheel.center.text ~= item.labelText then table.insert(wrong, k .. ":" .. tostring(env().SEL)) end
  end
  check("combat dir: (Boxes on a wide screen: the actions not evenly apart)", uneven and env().PADOPEN == 4)
  check("combat dir: Boxes, the runner picks the action the cursor points at", #wrong == 0, table.concat(wrong, ", "))
  secureClick(runner, "WheelEscape")
  combatEnd()
  rawset(UIParent, "GetWidth", savedW); rawset(UIParent, "GetHeight", savedH)
  ns.SetWheelStyle("RING")
  -- combat starting while it is open: the runner goes on in the phase it was in
  ns.CancelSequence()
  cursor = { 500, 400 }
  secureHalf(CharadesSecureWheel, "WheelKey", true)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  local talk = frames("node")[2]
  cursor = { 500 + math.sin(math.rad(talk.clock)) * 500, 400 + math.cos(math.rad(talk.clock)) * 500 }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  secureClick(CharadesSecureWheelClicks, "LeftButton")
  combatStart()
  check("combat dir: taken over at combat start, in its phase", runner:GetAttribute("wstate") == "open" and runner:GetAttribute("wmode") == "dir"
    and runner:GetAttribute("wphase") == "items" and runner:GetAttribute("wpadopen") == 2 and CharadesWheel.shown and catcherC.shown)
  dir(0, 500)
  local before = #log
  secureHalf(CharadesSecureWheel, "WheelKey", false)
  check("combat dir: taken over, the release uses the item pointed at", macros(before) == "/s Hi there" and not CharadesWheel.shown)
  combatEnd()
  ns.CancelSequence()
  ns.db.wheelPick = "PLACE"
end

-- combat starting while the wheel is open with the mouse: the key's release may come to the
-- out-of-combat wheel button that got its press; it acts for the runner then
cursor = { 500, 400 }
secureHalf(CharadesSecureWheel, "WheelKey", true)
combatStart()
do
  local talk = frames("node")[2]
  move(talk.x, talk.y)
  local hi = frames("item")[1]
  move(hi.x, hi.y)
  local before = #log
  secureHalf(CharadesSecureWheel, "WheelKey", false)
  check("combat wheel: taken over, the release at the old button uses the item", macros(before) == "/s Hi there" and not CharadesWheel.shown
    and runner:GetAttribute("wstate") == "closed")
end
combatEnd()
ns.CancelSequence()

-- a button that should act for the runner but comes in combat (a /reload in combat) is wrapped after it
do
  combatStart()
  local late = CreateFrame("Button", "CharadesTestLateForward", UIParent, "SecureActionButtonTemplate")
  ns.CombatCore.Forward(late, "if button == \"Nothing\" then return end\n")
  local inCombatWrapped = rawget(late, "wrapClick") ~= nil
  combatEnd()
  check("combat: a button to act for the runner given in combat is wrapped after combat", not inCombatWrapped and rawget(late, "wrapClick") ~= nil)
end

-- combat ending with the wheel open: it closes, and its probe stays off
combatStart()
cursor = { 500, 400 }
secureHalf(runner, "WheelKey", true)
check("combat wheel: (open, the probe on the cursor)", CharadesCombatWheelProbe.shown)
combatEnd()
check("combat wheel: combat ending closes it and stops the probe", not CharadesWheel.shown and not CharadesCombatWheelProbe.shown
  and autoHide[CharadesCombatWheelProbe] == nil)
ns.CancelSequence()

-- the ring: on the way to an item over a neighbour, the neighbour opens only when the cursor rests
-- (a full ring, so the categories are next to each other)
for i = 1, 8 do table.insert(ns.data.categories, { title = "Extra" .. i, items = { { label = "E" .. i, action = "/e" .. i } } }) end
combatStart()
openWheel()
local nodes = frames("node")
local many, neighbour
for index, node in pairs(nodes) do if node.labelText == "Many" then many = node end end
for _, node in pairs(nodes) do if (node.clock - many.clock) % 360 == 30 then neighbour = node end end
move(many.x, many.y)
-- a point in the outer part of the neighbour's sector, under Many's arc of items
local radius = ns.WheelRing.INNER_RADIUS2 - 4
local x, y = radius * math.sin(math.rad(neighbour.clock)), radius * math.cos(math.rad(neighbour.clock))
move(x, y)
check("combat wheel: on the way to an item a neighbour does not open", env().OPEN == many.index)
move(x, y)
check("combat wheel: resting on it opens it", env().OPEN == neighbour.index)
-- frame by frame, without the clock: moving slowly onto a category opens it at once; a quick
-- flick across one does not
local function slide(fromX, fromY, toX, toY, steps)
  for i = 1, steps do glide(fromX + (toX - fromX) * i / steps, fromY + (toY - fromY) * i / steps) end
end
move(0, 0)
check("combat wheel: back in the middle nothing is open", env().OPEN == nil)
move(many.x, many.y)
slide(many.x, many.y, neighbour.x, neighbour.y, 20)
check("combat wheel: moving slowly onto a category opens it, frame by frame", env().OPEN == neighbour.index
  and CharadesWheel.center.text == neighbour.labelText and CharadesCombatWheelProbe.shown)
glide(many.x, many.y)
check("combat wheel: a quick flick onto a category does not open it", env().OPEN == neighbour.index)
stateTick(); CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("combat wheel: staying on it opens it", env().OPEN == many.index)
-- moving on fast loses the probe (the game's hover driver waits for the cursor to enter it);
-- the screen shows only what the secure wheel has open, and the next tick finds the cursor again
glide((many.x + neighbour.x) / 2, (many.y + neighbour.y) / 2)
glide(neighbour.x, neighbour.y)
glide(neighbour.x + 1, neighbour.y)
check("combat wheel: moving on fast, the runner sees nothing more until the tick", env().OPEN == many.index)
check("combat wheel: and the screen shows what a release would use now", CharadesWheel.center.text == neighbour.labelText)
stateTick(); CharadesWheel.scripts.OnUpdate(CharadesWheel)
slide(neighbour.x + 1, neighbour.y, many.x, many.y, 20)
check("combat wheel: after the tick a slow move is followed frame by frame again", env().OPEN == many.index and CharadesWheel.center.text == many.labelText)
slide(many.x, many.y, neighbour.x, neighbour.y, 20)
check("combat wheel: and opens what it reaches", env().OPEN == neighbour.index)
-- the probe is a square: a slow diagonal move out of it is not quick (a circle would say it is)
do
  move(many.x, many.y)
  local q = 700 / 60
  local function opens(x, y) return (ns.CombatWheel.Pick(x, y)) end
  local from, to
  for t = 0.05, 0.95, 0.01 do
    local bx, by = many.x + (neighbour.x - many.x) * t, many.y + (neighbour.y - many.y) * t
    for _, sx in ipairs({ 1, -1 }) do
      for _, sy in ipairs({ 1, -1 }) do
        local fx, fy = bx - sx * 0.75 * q, by - sy * 0.75 * q
        local tx, ty = fx + sx * 1.5 * q, fy + sy * 1.5 * q
        if not from and opens(fx, fy) == many.index and opens(tx, ty) == neighbour.index then from, to = { fx, fy }, { tx, ty } end
      end
    end
  end
  check("combat wheel: (a diagonal step from Many onto its neighbour found)", from ~= nil)
  if from then
    move(from[1], from[2])
    glide(from[1], from[2]) -- a frame at rest: the hover driver sees the cursor on the probe
    check("combat wheel: (on Many)", env().OPEN == many.index)
    glide(to[1], to[2])
    check("combat wheel: a slow diagonal move out of the probe is not quick", env().OPEN == neighbour.index)
  end
  move(neighbour.x, neighbour.y)
end
-- a frame where the screen is drawn before the hover driver looked: it still shows the runner's state
cursor = { 500 + many.x, 400 + many.y }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("combat wheel: before the hover driver looks, the screen keeps to the runner", CharadesWheel.center.text ~= many.labelText, CharadesWheel.center.text)
glide(many.x, many.y)
-- a flick right after opening is quick too, as out of combat (its first frame)
secureClick(runner, "WheelEscape")
-- (the wheel opens this far from the cursor: its middle where the other checks have it)
cursor = { 500 + (env().WHEEL.offsetX or 0), 400 + (env().WHEEL.offsetY or 0) }
secureHalf(runner, "WheelKey", true)
autoHideFrame() -- a frame: the hover driver sees the cursor on the probe
local target
for _, node in ipairs(frames("node")) do
  if not target and node.index ~= env().OPEN and ns.CombatWheel.Pick(node.x, node.y) == node.index then target = node end
end
check("combat wheel: (a category that opens at once found)", target ~= nil)
if target then
  glide(target.x, target.y)
  check("combat wheel: a flick right after opening does not open a category", env().OPEN ~= target.index)
  stateTick(); CharadesWheel.scripts.OnUpdate(CharadesWheel)
  check("combat wheel: staying there opens it", env().OPEN == target.index)
end
secureClick(runner, "WheelEscape")
check("combat wheel: closed, the probe stops", not CharadesCombatWheelProbe.shown and autoHide[CharadesCombatWheelProbe] == nil)
combatEnd()

-- the gamepad wheel in combat: the runner reads the stick at each press
local savedPad = C_GamePad
local padStick = { x = 0, y = 0, len = 0 }
C_GamePad = { IsEnabled = function() return true end, GetActiveDeviceID = function() return 1 end,
  GetDeviceMappedState = function() return { sticks = { { x = 0, y = 0, len = 0 }, padStick }, buttons = {} } end,
  StickIndexToConfigName = function(i) return ({ [0] = "Left", [1] = "Right" })[i] end }
ns.db.gamepadStick = "RIGHT"
for i = 1, 8 do table.remove(ns.data.categories) end
SetBinding("PADRTRIGGER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
local dispatcher = ns.Gamepad.frames.dispatcher
local function stick(clock, length)
  local r = math.rad(clock or 0)
  length = clock and (length or 1) or 0
  padStick.x, padStick.y, padStick.len = math.sin(r) * length, math.cos(r) * length, length
  dispatcher.scripts.OnGamePadStick(dispatcher, "Right", padStick.x, padStick.y, length)
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function keyFor(button) for key, o in pairs(overrides) do if o.name == "CharadesCombatRunner" and o.button == button then return key end end end
local function padPress(button) secureClick(runner, button) end
ns.CancelSequence()
-- combat starting while the gamepad wheel is open: the secure wheel takes it over, in its phase
stick(nil)
secureHalf(CharadesSecureWheel, "WheelPad", true)
check("combat pad wheel: (open from the gamepad before combat)", CharadesWheel.shown and ns.Gamepad.IsReading())
combatStart()
check("combat pad wheel: combat starting takes it over", CharadesWheel.shown and ns.Gamepad.IsReading() and runner:GetAttribute("wstate") == "open"
  and runner:GetAttribute("wmode") == "pad" and keyFor("WheelPadBack") ~= nil
  and ns.Gamepad.frames.dispatcher.shown)
stick(120)
local beforeTake = #log
-- (the release of the button pressed before combat may come to the button that got the press)
secureHalf(CharadesSecureWheel, "WheelPad", false)
check("combat pad wheel: letting go uses what the stick points at", macros(beforeTake) == "/s Ahoj" and not CharadesWheel.shown)
combatEnd()
ns.CancelSequence()
-- the gamepad no longer in use as combat starts: the wheel closes, also when the mouse picks by
-- direction (it does not come back as the mouse's wheel while the runner reads the stick)
stick(nil)
secureHalf(CharadesSecureWheel, "WheelPad", true)
ns.db.wheelPick = "DIRECTION"
local padEnabled = C_GamePad.IsEnabled
C_GamePad.IsEnabled = function() return false end
combatStart()
check("combat pad wheel: the gamepad gone as combat starts, it closes", not CharadesWheel.shown and runner:GetAttribute("wstate") == "closed")
C_GamePad.IsEnabled = padEnabled
ns.db.wheelPick = "PLACE"
combatEnd()
ns.CancelSequence()
-- Continue on the gamepad's back button too: the wheel takes the button while open only
local padBackKey = ns.Gamepad.BackButton()
SetBinding(padBackKey, "CHARADES_CONTINUE")
combatStart()
check("combat pad wheel: the gamepad's wheel button points at the runner", overrides["PADRTRIGGER"] and overrides["PADRTRIGGER"].name == "CharadesCombatRunner"
  and overrides["PADRTRIGGER"].button == "WheelPad")
stick(nil)
secureHalf(runner, "WheelPad", true)
local enterKey, backKey = keyFor("WheelPadEnter"), keyFor("WheelPadBack")
check("combat pad wheel: the press opens it on Favorites' items, its enter and back buttons bound", CharadesWheel.shown and env().MODE == "pad"
  and env().PHASE == "items" and env().PADOPEN == 1 and enterKey ~= nil and backKey ~= nil and not catcherC.shown)
padPress("WheelPadBack")
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("combat pad wheel: back goes to the categories, on screen too", env().PHASE == "categories" and #frames("item") == 0)
local nodes = frames("node")
-- in the ring a direction with no category in reach points at none
stick((nodes[1].clock + nodes[2].clock) / 2)
padPress("WheelPadEnter")
check("combat pad wheel: between categories nothing is pointed at", env().PHASE == "categories" and CharadesWheel.center.text == "")
stick(nodes[2].clock)
check("combat pad wheel: the stick points at a category on screen as the runner will take it", CharadesWheel.center.text == "Talk")
padPress("WheelPadEnter")
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("combat pad wheel: enter enters it", env().PHASE == "items" and env().PADOPEN == 2 and #frames("item") == 3)
stick(120)
check("combat pad wheel: the stick picks an item around the circle", CharadesWheel.center.text == "Bye")
-- the pick stays until another one is clearly nearer (the clock remembers it)
stateTick()
stick(183)
check("combat pad wheel: just past the middle between two items the pick stays", CharadesWheel.center.text == "Bye")
stick(190)
check("combat pad wheel: clearly nearer the next one, it changes", CharadesWheel.center.text == "Wave")
stick(183)
stateTick()
check("combat pad wheel: and back just past the middle, the one before stays", CharadesWheel.center.text == "Bye")
local before = #log
secureHalf(runner, "WheelPad", false)
check("combat pad wheel: letting go uses what it shows, its chat with the press", macros(before) == "/y Bye" and not CharadesWheel.shown
  and keyFor("WheelPadEnter") == nil and overrides["ESCAPE"] == nil)
check("combat pad wheel: closing gives the back button back to Continue", overrides[padBackKey] and overrides[padBackKey].button == "Continue")
-- a category of one action: enter uses it
stick(nil)
secureHalf(runner, "WheelPad", true)
padPress("WheelPadBack")
stick(nodes[3].clock)
check("combat pad wheel: a category of one action is selected itself", CharadesWheel.center.text == "Cheer")
padPress("WheelPadEnter")
check("combat pad wheel: enter uses it", last() == "EMOTE:CHEER" and not CharadesWheel.shown)
secureHalf(runner, "WheelPad", false)
check("combat pad wheel: the wheel button's release after it does nothing", not CharadesWheel.shown)
-- enter pressed before the wheel opened does not count
stick(nil)
secureHalf(runner, "WheelPadEnter", true)
secureHalf(runner, "WheelPad", true)
secureHalf(runner, "WheelPadEnter", false)
check("combat pad wheel: an enter pressed before it opened does not count", CharadesWheel.shown and env().PHASE == "items")
secureClick(runner, "WheelEscape")
combatEnd()
-- Boxes on a wide screen: the items' ellipse (with room kept for the button hints) puts them not
-- evenly apart; the runner picks the box the stick points at, as the screen shows it
do
  ns.SetWheelStyle("BOXES")
  local savedW, savedH = rawget(UIParent, "GetWidth"), rawget(UIParent, "GetHeight")
  rawset(UIParent, "GetWidth", function() return 1600 end); rawset(UIParent, "GetHeight", function() return 300 end)
  ns.db.gamepadHints = true
  ns.CancelSequence()
  combatStart()
  stick(nil)
  secureHalf(runner, "WheelPad", true)
  padPress("WheelPadBack")
  local many
  for _, n in pairs(frames("node")) do if n.labelText == "Many" then many = n end end
  stick((90 - many.angle) % 360)
  padPress("WheelPadEnter")
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  local wrong, uneven = {}, false
  for k, item in pairs(frames("item")) do
    if math.abs(item.clock - (k - 1) * 360 / 11) > 1 then uneven = true end
    -- (from the middle: the pick before would stay within the hysteresis of a close neighbour)
    stick(nil); stateTick()
    stick(item.clock)
    stateTick()
    if env().SEL ~= k or CharadesWheel.center.text ~= item.labelText then table.insert(wrong, k .. ":" .. tostring(env().SEL)) end
  end
  check("combat pad wheel: (Boxes on a wide screen: the items not evenly apart)", uneven and env().PADOPEN == many.index)
  check("combat pad wheel: Boxes, the runner picks the box the stick points at", #wrong == 0, table.concat(wrong, ", "))
  secureClick(runner, "WheelEscape")
  combatEnd()
  rawset(UIParent, "GetWidth", savedW); rawset(UIParent, "GetHeight", savedH)
  ns.SetWheelStyle("RING")
end
-- Another number of category places, and a category's places around the circle with free ones:
-- the runner points and picks as the screen shows, a free place picks nothing
do
  ns.db.wheelCategorySlots = 7
  ns.data.categories[1].wheelSlots = 8
  -- (Favorites moved off the top: the runner has it where the screen shows it)
  ns.data.favoritesWheelAngle = 180
  ns.CancelSequence()
  combatStart()
  -- (changed in combat, the settings wait: the runner has the places of the start of combat)
  ns.db.wheelCategorySlots = 4
  ns.data.categories[1].wheelSlots = 3
  stick(nil)
  secureHalf(runner, "WheelPad", true)
  padPress("WheelPadBack")
  local wrong, talk, favorites = {}, nil, nil
  for index, n in pairs(frames("node")) do
    if n.labelText == "Talk" then talk = n end
    if n.labelText == "Favorites" then favorites = n end
    stick(nil); stateTick()
    -- (near the edge of its place: 7 places are 51.4 degrees wide)
    stick(n.clock + 24); stateTick()
    if env().POINTED ~= index or CharadesWheel.center.text ~= n.labelText then table.insert(wrong, n.labelText .. ":" .. tostring(env().POINTED)) end
  end
  check("combat places: 7 category places, the runner points as the screen shows", ns.WheelRing.INNER_SLOTS == 7 and #wrong == 0, table.concat(wrong, ", "))
  check("combat places: Favorites moved to the bottom", favorites ~= nil and math.abs(favorites.clock - 180) < 360 / 7 / 2 + 0.001)
  stick(nil); stateTick()
  stick(talk.clock); stateTick()
  padPress("WheelPadEnter")
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  local items = frames("item")
  check("combat places: Talk's 3 actions in 3 of 8 places (as at the start of combat)", env().PHASE == "items" and items[2].clock == 45 and items[3].clock == 90)
  stick(nil); stateTick()
  stick(62); stateTick()
  check("combat places: half a place from an action picks it, runner and screen alike", env().SEL == 2 and CharadesWheel.center.text == "Bye")
  stick(nil); stateTick()
  stick(180); stateTick()
  check("combat places: a free place picks nothing, runner and screen alike", env().SEL == 0 and CharadesWheel.center.text ~= "Bye"
    and CharadesWheel.center.text ~= "Hi" and CharadesWheel.center.text ~= "Wave")
  secureClick(runner, "WheelEscape")
  combatEnd()
  ns.db.wheelCategorySlots = 12
  ns.data.categories[1].wheelSlots = nil
  ns.data.favoritesWheelAngle = nil
end
-- Auto: a category added in combat changes nothing on the screen, the runner has the places of
-- the start of combat
do
  ns.db.wheelCategorySlots = "AUTO"
  ns.CancelSequence()
  combatStart()
  local atStart = ns.WheelRing.INNER_SLOTS
  table.insert(ns.data.categories, { title = "Added", items = { { label = "Hop", action = "/wave" } } })
  stick(nil)
  secureHalf(runner, "WheelPad", true)
  padPress("WheelPadBack")
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  check("combat places: Auto keeps the places of the start of combat", ns.WheelRing.INNER_SLOTS == atStart)
  secureClick(runner, "WheelEscape")
  combatEnd()
  table.remove(ns.data.categories)
  ns.db.wheelCategorySlots = 12
end
-- 2 places for Talk's 3 actions: the runner, as the screen, never picks the third
do
  ns.data.categories[1].wheelSlots = 2
  ns.CancelSequence()
  combatStart()
  stick(nil)
  secureHalf(runner, "WheelPad", true)
  padPress("WheelPadBack")
  local talk
  for _, n in pairs(frames("node")) do if n.labelText == "Talk" then talk = n end end
  stick(nil); stateTick()
  stick(talk.clock); stateTick()
  padPress("WheelPadEnter")
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  local third, shown = false, 0
  for _ in pairs(frames("item")) do shown = shown + 1 end
  for clock = 0, 350, 10 do
    stick(nil); stateTick()
    stick(clock); stateTick()
    if env().SEL == 3 then third = true end
  end
  check("combat places: 2 places, the runner and the screen show and pick the first 2", shown == 2 and not third)
  secureClick(runner, "WheelEscape")
  combatEnd()
  ns.data.categories[1].wheelSlots = nil
end
SetBinding("PADRTRIGGER"); SetBinding(padBackKey); ns.UpdateSecureKeys()

-- gamepad pairs in combat (WoW Forever, CombatPairs.lua): the runner looks at the gamepad at each
-- tick and binds a pair's button while the modifier's button is held
local padButtons = {}
local padIndex = { PAD1 = 0, PAD3 = 2, PADLSHOULDER = 4, PADLTRIGGER = 6, PADRTRIGGER = 7 }
C_GamePad = { IsEnabled = function() return true end, GetActiveDeviceID = function() return 1 end,
  GetDeviceMappedState = function() return { sticks = { { x = 0, y = 0, len = 0 }, padStick }, buttons = padButtons } end,
  StickIndexToConfigName = function(i) return ({ [0] = "Left", [1] = "Right" })[i] end,
  ButtonBindingToIndex = function(button) return padIndex[button] end }
local function hold(button, down) padButtons[padIndex[button] + 1] = down or nil end
-- a release counts at the second tick that sees it (a trigger eased off is up a moment early)
local function ticks() stateTick(); stateTick() end
local savedShift, savedAlt = cvars.GamePadEmulateShift, cvars.GamePadEmulateAlt
cvars.GamePadEmulateShift, cvars.GamePadEmulateAlt = "PADLTRIGGER", "PADRTRIGGER"
SetBinding("SHIFT-PADLSHOULDER", "CHARADES_WHEEL"); SetBinding("SHIFT-PAD1", "CHARADES_CANCEL")
SetBinding("PADLSHOULDER", "CHARADES_CONTINUE"); SetBinding("ALT-SHIFT-PAD1", "CHARADES_FAV1"); SetBinding("SHIFT-PAD3", "CHARADES_TOGGLE")
ns.UpdateSecureKeys()
local function boundTo(key) return overrides[key] and overrides[key].name == "CharadesCombatRunner" and overrides[key].button end
local drivers = stateDriverCount()
combatStart()
check("combat pairs: the runner watches the gamepad (a clock of its own beside the wheel's)", stateDriverCount() == drivers + 2
  and runner:GetAttribute("ppairs") ~= nil and boundTo("PADLSHOULDER") == "Continue" and not boundTo("PAD1"))
stateTick()
check("combat pairs: nothing held, the buttons keep their own bindings", boundTo("PADLSHOULDER") == "Continue" and not boundTo("PAD1")
  and overrides["PAD3"] == nil)
hold("PADLTRIGGER", true); stateTick()
check("combat pairs: with Shift's button held, LB opens the wheel, A does the pair's command, X the menu toggle",
  boundTo("PADLSHOULDER") == "WheelPad" and boundTo("PAD1") == "Cancel" and overrides["PADLTRIGGER"] == nil
  and overrides["PAD3"] and overrides["PAD3"].command == "CHARADES_TOGGLE")
hold("PADRTRIGGER", true); stateTick()
check("combat pairs: with Alt's button held too, A does the pair of both", boundTo("PAD1") == "Fav1" and boundTo("PADLSHOULDER") == "Continue")
hold("PADRTRIGGER"); stateTick()
hold("PADLSHOULDER", true); stick(nil)
secureHalf(runner, "WheelPad", true)
check("combat pairs: the pair's press opens the gamepad wheel", CharadesWheel.shown and env().MODE == "pad")
hold("PADLTRIGGER"); ticks()
check("combat pairs: Shift let go while the wheel is open: nothing changes", boundTo("PADLSHOULDER") == "WheelPad")
stick(120)
local beforePair = #log
secureHalf(runner, "WheelPad", false); hold("PADLSHOULDER")
check("combat pairs: letting go of LB uses what the stick points at", macros(beforePair) ~= "" and not CharadesWheel.shown)
stateTick()
check("combat pairs: a release just seen keeps the binding a tick", boundTo("PADLSHOULDER") == "WheelPad")
stateTick()
check("combat pairs: all let go, LB is Continue again and A has its own binding", boundTo("PADLSHOULDER") == "Continue" and not boundTo("PAD1")
  and overrides["PAD3"] == nil)
-- a button already held is not switched over: its release must reach the binding of its press
hold("PADLSHOULDER", true); hold("PADLTRIGGER", true); stateTick()
check("combat pairs: LB held before Shift's button keeps its binding (the other order does not open the wheel)",
  boundTo("PADLSHOULDER") == "Continue" and boundTo("PAD1") == "Cancel" and not CharadesWheel.shown)
hold("PADLSHOULDER"); ticks()
check("combat pairs: let go, the pair takes it", boundTo("PADLSHOULDER") == "WheelPad")
-- the wheel opened by another key gives its buttons back on closing; the pairs are bound again
secureHalf(runner, "WheelKey", true)
hold("PADLTRIGGER"); ticks()
check("combat pairs: while the wheel is open nothing is bound or given back", boundTo("PADLSHOULDER") == "WheelPad")
secureClick(runner, "WheelEscape")
hold("PADLTRIGGER", true); stateTick()
check("combat pairs: after the wheel closes, the pairs follow the buttons again", boundTo("PADLSHOULDER") == "WheelPad" and boundTo("PAD1") == "Cancel")
-- the wheel opened and closed between two ticks, its back button one of a pair's: bound again
ns.db.gamepadBack = "PAD1"
combatEnd(); combatStart()
stateTick()
check("combat pairs: (A is the wheel's back button and Cancel with Shift)", boundTo("PAD1") == "Cancel" and keyFor("WheelPadBack") == nil)
secureHalf(runner, "WheelPad", true)
check("combat pairs: (the open wheel takes A)", boundTo("PAD1") == "WheelPadBack")
secureHalf(runner, "WheelPad", false)
stateTick()
check("combat pairs: a wheel opened and closed between two ticks leaves the pair bound", boundTo("PAD1") == "Cancel")
ns.db.gamepadBack = nil
-- WoW Forever's gamepad UI binds LB to its own button while the wheel is open: taken back while
-- held; a release missed all the same closes the wheel at the third tick, using nothing
combatEnd(); combatStart()
hold("PADLTRIGGER", true); stateTick()
hold("PADLSHOULDER", true); stick(nil)
secureHalf(runner, "WheelPad", true)
overrides["PADLSHOULDER"] = { name = "InputFunctionBindingButton_PADLSHOULDER", button = "LeftButton" }
stateTick()
check("combat pairs: LB taken by another while the wheel is open: bound to the wheel again", boundTo("PADLSHOULDER") == "WheelPad" and CharadesWheel.shown)
overrides["PADLSHOULDER"] = { name = "InputFunctionBindingButton_PADLSHOULDER", button = "LeftButton" }
stick(120)
local beforeMissed = #log
hold("PADLSHOULDER"); for _ = 1, 2 do stateTick() end; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("combat pairs: (a release missed: the wheel waits two ticks, a trigger eased off may read as up early)",
  CharadesWheel.shown and runner:GetAttribute("wstate") == "open")
stateTick()
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("combat pairs: a release missed closes the wheel at the third tick, using nothing", not CharadesWheel.shown
  and runner:GetAttribute("wstate") == "closed" and #log == beforeMissed)
-- the wheel opened by another button: the pair's LB, never held during this opening, closes
-- nothing; also when it was held while the wheel was open a moment before (no tick between)
ticks()
hold("PADLSHOULDER", true)
secureHalf(runner, "WheelPad", true)
stateTick()
secureHalf(runner, "WheelPad", false); hold("PADLSHOULDER")
check("combat pairs: (LB seen held, its release closes the wheel)", runner:GetAttribute("wstate") == "closed")
secureHalf(runner, "WheelPad", true)
for _ = 1, 6 do stateTick() end; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("combat pairs: the wheel opened again by another button stays open while the pair's LB rests", CharadesWheel.shown
  and runner:GetAttribute("wstate") == "open")
secureClick(runner, "WheelEscape")
hold("PADLTRIGGER"); ticks()
-- a modifier with a button but in no pair counts too, as out of combat: held as well, no pair
cvars.GamePadEmulateCtrl = "PADRSHOULDER"; padIndex.PADRSHOULDER = 5
combatEnd(); combatStart()
hold("PADLTRIGGER", true); hold("PADRSHOULDER", true); ticks()
check("combat pairs: with Ctrl's button held too (no pair of it), A does nothing", not boundTo("PAD1") and boundTo("PADLSHOULDER") == "Continue")
hold("PADRSHOULDER"); ticks()
check("combat pairs: (Shift's button alone again: the pair)", boundTo("PAD1") == "Cancel")
hold("PADLTRIGGER"); ticks()
cvars.GamePadEmulateCtrl = nil; padIndex.PADRSHOULDER = nil
-- a wheel key that is also a pair's button: let go, it opens the wheel again
SetBinding("SHIFT-PAD3"); SetBinding("PAD3", "CHARADES_WHEEL"); SetBinding("SHIFT-PAD3", "CHARADES_TOGGLE")
SetBinding("SHIFT-PADLSHOULDER"); ns.UpdateSecureKeys()
combatEnd(); combatStart()
check("combat pairs: (X opens the wheel in combat)", boundTo("PAD3") == "WheelPad")
hold("PADLTRIGGER", true); stateTick()
check("combat pairs: (with Shift's button X is the menu toggle)", overrides["PAD3"] and overrides["PAD3"].command == "CHARADES_TOGGLE")
hold("PADLTRIGGER"); ticks()
check("combat pairs: Shift let go, X opens the wheel again", boundTo("PAD3") == "WheelPad")
SetBinding("PAD3"); SetBinding("SHIFT-PAD3", "CHARADES_TOGGLE"); SetBinding("SHIFT-PADLSHOULDER", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
combatEnd(); combatStart()
-- no gamepad any more: the buttons get their own bindings back
local savedState = C_GamePad.GetDeviceMappedState
C_GamePad.GetDeviceMappedState = function() return nil end
ticks()
check("combat pairs: no gamepad state, the buttons get their own bindings back", boundTo("PADLSHOULDER") == "Continue" and not boundTo("PAD1"))
C_GamePad.GetDeviceMappedState = savedState
hold("PADLTRIGGER")
-- the same rule as out of combat (GamepadPairs.Wanted), step by step
local entries = { { prefix = "SHIFT-", button = "PADLSHOULDER", target = "WheelPad" }, { prefix = "SHIFT-", button = "PAD1", target = "Cancel" },
  { prefix = "ALT-SHIFT-", button = "PAD1", target = "Fav1" } }
local steps = { { "PADLTRIGGER" }, { "PADLTRIGGER", "PAD1" }, { "PAD1" }, { "PAD1", "PADRTRIGGER", "PADLTRIGGER" }, {},
  { "PADRTRIGGER", "PADLTRIGGER" }, { "PADRTRIGGER" }, { "PADLSHOULDER" }, { "PADLSHOULDER", "PADLTRIGGER" }, {} }
local applied, same = {}, true
for _, step in ipairs(steps) do
  local held = {}
  for button in pairs(padIndex) do hold(button) end
  for _, button in ipairs(step) do held[button] = true; hold(button, true) end
  ticks()
  applied = ns.GamepadPairs.Wanted(entries, ns.GamepadPairs.Prefix(held, ns.Gamepad.ModifierButton), held, applied, false)
  for _, button in ipairs({ "PADLSHOULDER", "PAD1" }) do
    local own = button == "PADLSHOULDER" and "Continue" or nil
    if (applied[button] or own) ~= (boundTo(button) or nil) then same = false end
  end
end
check("combat pairs: the runner binds as the pairs out of combat do", same)
for button in pairs(padIndex) do hold(button) end
combatEnd()
check("combat pairs: after combat both clocks stop and the game's pace stays", stateDriverCount() == drivers
  and SecureStateDriverManager:GetAttribute("updatetime") == nil)
-- a faster pace for the combat only; the wheel's clock keeps the game's pace
ns.db.gamepadPairsPace = 0.1
combatStart()
check("combat pairs: a faster pace is the game's for the combat, the wheel counts every second tick",
  SecureStateDriverManager:GetAttribute("updatetime") == 0.1 and CharadesCombatPulse:GetAttribute("every") == 2)
local wheelTick = runner:GetAttribute("_wtick")
runner:SetAttribute("_wtick", "WTICKS = (WTICKS or 0) + 1\n" .. wheelTick)
env().WTICKS = 0
for _ = 1, 4 do stateTick() end
check("combat pairs: four ticks of the faster clock are two of the wheel's", env().WTICKS == 2)
-- a combat ending mid-count: the next one counts anew (its first wheel tick at the second pulse)
stateTick()
combatEnd(); combatStart()
env().WTICKS = 0
stateTick()
check("combat pairs: a new combat counts the wheel's ticks anew", env().WTICKS == 0)
stateTick()
check("combat pairs: (its first wheel tick at the second pulse)", env().WTICKS == 1)
runner:SetAttribute("_wtick", wheelTick)
combatEnd()
check("combat pairs: after combat the game's pace is back", SecureStateDriverManager:GetAttribute("updatetime") == 0.2)
-- another addon's pace: a slower one is put back after combat, a faster one stays
SecureStateDriverManager:SetAttribute("updatetime", 0.15)
combatStart(); combatEnd()
check("combat pairs: another addon's slower pace is put back", SecureStateDriverManager:GetAttribute("updatetime") == 0.15)
SecureStateDriverManager:SetAttribute("updatetime", 0.05)
combatStart()
check("combat pairs: another addon's faster pace stays, the wheel still ticks at the game's pace",
  SecureStateDriverManager:GetAttribute("updatetime") == 0.05 and CharadesCombatPulse:GetAttribute("every") == 4)
combatEnd()
SecureStateDriverManager:SetAttribute("updatetime", nil)
-- off, and retail (the game makes the pairs there): the runner does not watch
ns.db.gamepadPairsPace = 0
combatStart()
hold("PADLTRIGGER", true); ticks()
check("combat pairs: off, nothing is watched or bound", runner:GetAttribute("ppairs") == nil and stateDriverCount() == drivers + 1
  and boundTo("PADLSHOULDER") == "Continue")
combatEnd()
ns.db.gamepadPairsPace = nil
GetBuildInfo = function() return "12.0.7", "0", "", 120107 end
combatStart()
ticks()
check("combat pairs: retail does not need them", runner:GetAttribute("ppairs") == nil and boundTo("PADLSHOULDER") == "Continue")
combatEnd()
GetBuildInfo = nil
hold("PADLTRIGGER")
SetBinding("SHIFT-PADLSHOULDER"); SetBinding("SHIFT-PAD1"); SetBinding("PADLSHOULDER"); SetBinding("ALT-SHIFT-PAD1"); SetBinding("SHIFT-PAD3")
ns.UpdateSecureKeys()
cvars.GamePadEmulateShift, cvars.GamePadEmulateAlt = savedShift, savedAlt
C_GamePad = savedPad

-- out of combat everything is as before
check("combat wheel: out of combat the wheel key clicks the secure catcher again", overrides["F11"] and overrides["F11"].name == "CharadesSecureWheel")
SetBinding("F11"); ns.UpdateSecureKeys()
ns.CancelSequence()
ns.data.categories, ns.data.favorites, ns.db.showRecent = savedCategories, savedFavorites, savedRecent
end

