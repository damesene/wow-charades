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
  compileSnippet(ns.CombatCore.CLICK, "self, button, down")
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
}
for i = 1, 7 do SetBinding("F" .. i, "CHARADES_FAV" .. i) end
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
before = #log
press("Continue")
check("combat: Continue sends it", macros(before) == "/e waves" and seq.steps[2].status == "done")
fireTimer()
check("combat: the emote after it runs on its own", last() == "EMOTE:DANCE" and seq.done)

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

-- /queue: the press runs it through the macro
before = #log
press("Fav7")
check("combat: a queued step waits", macros(before) == "" and ns.GetSequence().steps[1].status == "ready")
press("Continue")
check("combat: Continue runs it", macros(before) == "/dance" and ns.GetSequence().done)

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
