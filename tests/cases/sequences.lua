-- Steps, variants and groups, conditions, waiting steps, imports from older versions

do
-- the icon picker explains the custom field with a "?"
ns.OpenIconPicker(UIParent, function() end)
check("custom icon field has a help icon", CharadesIconPicker.customHelp ~= nil and CharadesIconPicker.customHelp.scripts.OnEnter ~= nil)
CharadesIconPicker:Hide()
end

do
-- variants belong to a step; parentheses make a whole sequence one variant
for _ = 1, 20 do
  local picked = ns.PickVariant("/dance; /wait 5; hello | hi | hoj")
  if not picked:find("^/dance; /wait 5; ") then check("step variants keep the other steps", false) end
end
check("a step's variants: the other steps always stay", ns.VariantCount("/dance; /wait 5; hello | hi | hoj") == 3)
check("several steps with variants multiply", ns.VariantCount("/wave | /bow; Hi | Hello") == 4)
local seen = {}
for _ = 1, 60 do seen[ns.PickVariant("(/bow; Hi) | (/wave; Hello)")] = true end
check("a group is a whole sequence", seen["/bow; Hi"] and seen["/wave; Hello"] and ns.VariantCount("(/bow; Hi) | (/wave; Hello)") == 2)
check("groups and steps together", ns.VariantCount("/dance; (/bow; Hi) | (/wave; Hello); Bye | Ciao") == 4)
check("a picked action stays the same", ns.PickVariant("/bow; Hi") == "/bow; Hi")
-- parentheses in text stay text
check("a smiley stays text", ns.SecureMacroFor(ns.PickVariant("/e smiles :)")) == "/e smiles :)")
check("text in parentheses stays text", ns.SecureMacroFor(ns.PickVariant("Hello (friend)")) == "/s Hello (friend)" and ns.VariantCount("(waves)") == 1)
check("an escaped parenthesis", ns.SecureMacroFor(ns.PickVariant("\\(; Hi; x\\)")) == "/s (\n/s Hi\n/s x)")
check("a label from a group's first variant", ns.DefaultLabel("(Hello there; /wave) | (Hi; /bow)") == "Hello there")
check("protected text inside a group", ns.HasProtectedSteps("(/bow; /wave) | (/dance; Hi)") and not ns.HasProtectedSteps("(/bow; /wave) | (/dance; /cheer)"))
-- /reload is in the game's plain command list, but ReloadUI is protected: it goes through the
-- secure click's macro like /cast
SLASH_RELOAD1 = "/reload"; SLASH_RELOAD2 = "/rl"
check("protected: /reload and its alias go with the press", ns.HasProtectedSteps("/reload") and ns.HasProtectedSteps("/bow; /RL")
  and ns.WantsSecureClick("/reload") and not ns.HasProtectedSteps("/bow"))
SLASH_RELOAD1, SLASH_RELOAD2 = nil, nil
-- WoW Forever keeps its secure command list to itself: IsSecureCmd tells instead
local savedSecure = SecureCmdList
SecureCmdList = nil
IsSecureCmd = function(command) return string.upper(command) == "/CLICK" end
check("protected: without the game's list, IsSecureCmd tells (/click goes with the press)",
  ns.HasProtectedSteps("/click CharacterMicroButton") and not ns.HasProtectedSteps("/bow")
  and ns.SimulateAction("/click CharacterMicroButton").steps[1].kind == "secure")
IsSecureCmd = nil
-- neither the list nor IsSecureCmd (retail 12.x may have neither): the commands the game is known
-- to register secure
SLASH_TARGET1, SLASH_USE_TOY1 = "/target", "/usetoy"
check("protected: with neither, the known secure commands go with the press (retail's too)",
  ns.HasProtectedSteps("/target Hogger") and ns.HasProtectedSteps("/cast Fire Nova") and ns.HasProtectedSteps("/usetoy Hearthstone")
  and not ns.HasProtectedSteps("/bow; /dance"))
SLASH_TARGET1, SLASH_USE_TOY1 = nil, nil
SecureCmdList = savedSecure
check("parentheses around variants group them", ns.VariantCount("/bow; (Hi | Hello)") == 2 and not ns.PickVariant("(Hi | Hello)"):find("|", 1, true))
check("a typed escaped pipe survives Edit action", ns.LinesToAction(ns.ActionToLines("/e a \\|| b; Hi")) == "/e a \\|| b; Hi")
check("a backslash does not hide a ;", ns.SecureMacroFor(ns.PickVariant("/e a\\; Hi")) == "/e a\\\n/s Hi")
-- the user's example: dance now, a greeting waits after the pause
timers = {}
ns.RunAction("/dance; /wait 5; hello | hi | hoj | cest")
check("the dance runs, the greeting waits", last() == "EMOTE:DANCE" and ns.GetSequence().steps[2].status == "waiting" and #timers == 1 and timers[1].d == 5)
timers[1].fn()
check("after the pause it waits for you", ns.GetSequence().steps[2].status == "ready")
ns.CancelSequence()
-- the Edit action window shows the action as it is, groups spread over lines
check("groups become blocks in Edit action", ns.ActionToLines("/dance; (/bow; Hi) | (/wave; Hello); Bye") == "/dance\n(\n/bow\nHi\n) | (\n/wave\nHello\n)\nBye")
check("and come back the same", ns.LinesToAction("/dance\n(\n/bow\nHi\n) | (\n/wave\nHello\n)\nBye") == "/dance; (/bow; Hi) | (/wave; Hello); Bye")
check("a plain variant stays on the line", ns.ActionToLines("(/dance; /wait 5; hello | hi | hoj | cest) | test") == "(\n/dance\n/wait 5\nhello | hi | hoj | cest\n) | test")
check("nothing is added or taken away", ns.LinesToAction("(\n/dance\n/wait 5\nhello | hi | hoj | cest\n) | (\ntest\n)") == "(/dance; /wait 5; hello | hi | hoj | cest) | (test)")
check("typed pipes keep their form", ns.ActionToLines("(/bow; Hi) || cest || aaa") == "(\n/bow\nHi\n) || cest || aaa"
    and ns.ActionToLines("test || (/bow; Hi)") == "test || (\n/bow\nHi\n)")
check("a block with variants keeps its parentheses", ns.LinesToAction("(\nhello | hi\n) | (\n/bow\nHi\n)") == "(hello | hi) | (/bow; Hi)")
check("short forms are understood", ns.LinesToAction("(\n/dance\nHi\n) | test") == "(/dance; Hi) | test"
    and ns.LinesToAction("test | (\n/dance\nHi\n)") == "test | (/dance; Hi)"
    and ns.LinesToAction("(/bow; Hi) | (/wave; Hello)") == "(/bow; Hi) | (/wave; Hello)")
check("a lone block stays as written", ns.LinesToAction("Hey\n(\n/bow\nHi\n)\nBye") == "Hey; (/bow; Hi); Bye")
check("an unclosed block stays unclosed", ns.LinesToAction("(\n/bow\nHi\n) | (\n/wave") == "(/bow; Hi) | (/wave")
check("a smiley at the end of a line is text", ns.LinesToAction("/s :(\nHi\n:)\n/s :) | (wink)") == "/s :(; Hi; :); /s :) | (wink)")
check("text in parentheses stays text in Edit action", ns.LinesToAction("Hello (friend)\n(waves)\n/s :(\n/s :)") == "Hello (friend); (waves); /s :(; /s :)")
check("nested groups", ns.LinesToAction(ns.ActionToLines("(/a; (/b; c) | d) | e")) == "(/a; (/b; c) | d) | e")
local roundTrips = {
  "(/dance; /wait 5; hello | hi | hoj) | cest | aaa", "(hello | hi) | test", "(waves) | (/bow; Hi)",
  "/cheer; (/dance; /wait 5; hello | hi | hoj | cest) | test; Bye", "test | (/bow; Hi)",
  "(/e a \\|| b; Hi) | x", "/s |cff0070dd|Hitem:1|h[A]|h|r; (/bow; Hi) | (/wave; Hello)",
  "(OOC: brb; back soon)", "Hi | Hello; /wave", "(/bow; Hi :)) | (/wave; Hello)", "(/bow) | (/wave; Hi)",
  "/queue (/bow; Hi) | (/wave; Hello)", "(sighs; Hi", "/s :(; /s :)",
  "Hello |; Bye", "Hello ||; Bye", "Hi; ); Bye", "x; ) | y", "Hi | (; Bye", "Hi; (; Bye", "Hello |; (/bow; Hi) | x",
  "(/bow; Hi); ) | y", "(/bow; ); Hi) | x", "a |(/bow; Hi)", "(/a; b)|(/c; d)", "/QUEUE (/bow; Hi) | (/wave; Hello)",
  "x | (/a; (/b; c) || d) |e",
}
-- a line ending with "|" goes on with variants on the next line
check("a variant after ') |' on the next line", ns.LinesToAction("(\n/dance\n/wait 5\nhello | hi | hoj\n) |\ncest") == "(/dance; /wait 5; hello | hi | hoj) | cest")
check("and with an empty line between", ns.LinesToAction("(\n/dance\nHi\n) ||\n\ncest\nBye") == "(/dance; Hi) || cest; Bye")
check("a variant line ending with '|' before a block", ns.LinesToAction("test |\n(\n/bow\nHi\n)") == "test | (/bow; Hi)")
check("several variants over lines", ns.LinesToAction("(\n/bow\nHi\n) |\ncest |\naaa\nBye") == "(/bow; Hi) | cest | aaa; Bye")
check("a left over ')' stays", ns.LinesToAction("(\n/dance\nHi\n) |\ncest\n)\nBye") == "(/dance; Hi) | cest); Bye")
check("an escaped pipe at the end is text", ns.LinesToAction("/e a \\||\nHi") == "/e a \\||; Hi")
-- review fixes
check("an unclosed parenthesis keeps its place in Edit action", ns.LinesToAction(ns.ActionToLines("(sighs; Hi")) == "(sighs; Hi"
    and ns.LinesToAction(ns.ActionToLines("(OOC brb")) == "(OOC brb")
local function Outcomes(action)
  local seen, count = {}, 0
  for _ = 1, 80 do
    local picked = ns.PickVariant(action):gsub("\002", "("):gsub("\003", ")")
    if not seen[picked] then seen[picked] = true; count = count + 1 end
  end
  return seen, count
end
local seen, count = Outcomes("(/bow; Hi :)) | (/wave; Hello)")
check("a smiley inside a group", count == 2 and seen["/bow; Hi :)"] and seen["/wave; Hello"])
seen, count = Outcomes("(/bow; Hi :( ) | (/wave; Hello)")
check("a sad smiley inside a group", count == 2 and seen["/bow; Hi :("] and seen["/wave; Hello"])
check("nested groups still match", ns.VariantCount("(/a; (/b; c) | d) | e") == 3)
seen, count = Outcomes("(/bow) | (/wave; Hi)")
check("a group of one command runs it", count == 2 and seen["/bow"] and seen["/wave; Hi"])
seen, count = Outcomes("(waves) | (bows)")
check("text in parentheses is not a command", count == 2 and seen["(waves)"] and seen["(bows)"])
seen, count = Outcomes("/queue (/bow; Hi) | (/wave; Hello)")
check("/queue before groups queues the picked one", count == 2 and seen["/queue /bow; Hi"] and seen["/queue /wave; Hello"])
check("/queue before text stays as it was", ns.SecureMacroFor(ns.PickVariant("/queue (waves)")) == "/s (waves)")
check("/queue groups stay on one line in Edit action", ns.ActionToLines("/queue (/bow; Hi) | (/wave; Hello)") == "/queue (/bow; Hi) | (/wave; Hello)")
local label = ns.DefaultLabel("Hello there my frie\\|| how are you")
check("a cut label shows a pipe whole", label == "Hello there my frie||...")
label = ns.DefaultLabel("Look at |cff0070dd|Hitem:1|h[Some very long item]|h|r now")
check("a cut label drops colours and links", not string.find(label, "|c") and not string.find(label, "|H") and string.find(label, "%.%.%.$"))
check("a short label keeps its link", ns.DefaultLabel("|cff0070dd|Hitem:1|h[A]|h|r") == "|cff0070dd|Hitem:1|h[A]|h|r")
-- second review
check("/queue in capitals before groups", ns.VariantCount("/QUEUE (/bow; Hi) | (/wave; Hello)") == 2
    and string.find(ns.PickVariant("/Queue (/bow; Hi) | (/wave; Hello)"), "^/queue /[bw]"))
check("/queue right before a group", ns.VariantCount("/queue(/bow; Hi) | (/wave; Hello)") == 2
    and string.find(ns.PickVariant("/queue(/bow; Hi) | (/wave; Hello)"), "^/queue /[bw]"))
seen, count = Outcomes("/queue (/wait 2; /bow) | (/wait 2; /wave)")
check("/queue goes past a leading pause", count == 2 and seen["/wait 2; /queue /bow"] and seen["/wait 2; /queue /wave"])
check("a lone group with a command runs", ns.PickVariant("/bow; (/wave; Hi)") == "/bow; /wave; Hi"
    and ns.PickVariant("/queue (/bow; Hi)") == "/queue /bow; Hi")
check("lone text in parentheses stays text", ns.SecureMacroFor(ns.PickVariant("(OOC: brb; back soon)")) == "/s (OOC: brb; back soon)")
check("a step ending with | keeps its line partner", ns.ActionToLines("Hello |; Bye") == "Hello |; Bye")
check("a step that looks like a parenthesis keeps its line partner", ns.ActionToLines("Hi; ); Bye") == "Hi; )\nBye"
    and ns.ActionToLines("Hi | (; Bye") == "Hi | (; Bye" and ns.ActionToLines("x; ) | y") == "x; ) | y")
check("a group next to such a step stays on one line", ns.ActionToLines("Hello |; (/bow; Hi) | x") == "Hello |; (/bow; Hi) | x")
check("spaces around | stay as they were", ns.ActionToLines("a |(/bow; Hi)") == "a |(\n/bow\nHi\n)"
    and ns.ActionToLines("(/a; b)|(/c; d)") == "(\n/a\nb\n)|(\n/c\nd\n)")
check("a cut label keeps || before r", ns.DefaultLabel("Hello there my frie\\||row your boat now please") == "Hello there my frie||r...")
for _, category in ipairs(ns.DefaultCategories) do
  for _, item in ipairs(category.items or {}) do
    table.insert(roundTrips, item.action)
  end
end
for _, action in ipairs(roundTrips) do
  local back = ns.LinesToAction(ns.ActionToLines(action))
  if back ~= action then print("ROUNDTRIP", action, "->", back) end
  check("Edit action gives back the same action: " .. action, back == action)
end
end

do
-- text in parentheses on its own stays text, even with a ";" inside
check("OOC text keeps its parentheses", ns.SecureMacroFor(ns.PickVariant("(OOC: brb; back soon)")) == "/s (OOC: brb; back soon)" and ns.VariantCount("(OOC: brb; back soon)") == 1)
check("as one of several variants it is a sequence", ns.VariantCount("(/bow; Hi) | Hello") == 2)
end

do
-- Conditions: "[exists] /e waves at %t | /wave"
ns.CancelSequence(); timers = {}
local state = { exists = false, mounted = false, equipped = {} }
local parsed = {}
SecureCmdOptionParse = function(text)
  table.insert(parsed, text)
  local inside, value = text:match("^%[(.-)%]%s*(.*)$")
  for part in (inside .. ","):gmatch("([^,]*),") do
    part = strtrim(part)
    if part ~= "" and not part:find("^@") then
      local name, arg = part:match("^(%a+):?(.*)$")
      local negated = name:sub(1, 2) == "no"
      if negated then name = name:sub(3) end
      local holds
      if name == "exists" then holds = state.exists
      elseif name == "combat" then holds = inCombat
      elseif name == "mounted" then holds = state.mounted
      elseif name == "equipped" or name == "worn" then holds = state.equipped[arg] == true
      else holds = false end
      if negated then holds = not holds end
      if not holds then return nil end
    end
  end
  return value
end
local function picks(action, n)
  local seen, count = {}, 0
  for _ = 1, n or 60 do
    local p = ns.PickVariant(action)
    if not seen[p] then seen[p] = true; count = count + 1 end
  end
  return seen, count
end

-- which brackets are conditions
check("conditions: a variant with conditions counts", ns.VariantCount("[exists] /e waves at %t | /wave") == 2)
check("conditions: known conditions are detected", ns.HasConditions("[exists] Hi") and ns.HasConditions("/bow; [combat, nomounted] Hi")
    and ns.HasConditions("[@focus, exists] Hi") and ns.HasConditions("[mod:shift/ctrl] Hi") and ns.HasConditions("[equipped:Fishing Pole] Hi")
    and ns.HasConditions("[] Hi") and ns.HasConditions("[target=focus, help] Hi"))
check("conditions: [OOC] stays text", not ns.HasConditions("[OOC] brb") and ns.SecureMacroFor(ns.PickVariant("[OOC] brb")) == "/s [OOC] brb")
check("conditions: [target] is not a macro condition", not ns.HasConditions("[target] Hi"))
check("conditions: \\[ keeps a [ of the text", not ns.HasConditions("\\[combat] Hi") and ns.SecureMacroFor(ns.PickVariant("\\[combat] Hi")) == "/s [combat] Hi")
check("conditions: \\[ shows as [", ns.DisplayStep(ns.PickVariant("\\[combat] Hi")) == "[combat] Hi")
check("conditions: brackets inside text are text", ns.SecureMacroFor(ns.PickVariant("/s look [exists] here")) == "/s look [exists] here")
check("conditions: an item link stays as it is", ns.SecureMacroFor(ns.PickVariant("[exists] /s |cff0070dd|Hitem:1|h[A]|h|r | /s x")) == "/s x")
check("conditions: no conditions in plain actions", not ns.HasConditions("/dance; Hi | Hello"))

-- picking
state.exists = true
check("conditions: with a target the conditioned variant", ns.PickVariant("[exists] /e waves at %t | /wave") == "/e waves at %t")
state.exists = false
check("conditions: without a target the fallback", ns.PickVariant("[exists] /e waves at %t | /wave") == "/wave")
state.exists = true
local seen, count = picks("[exists] /e a | [exists] /e b | /wave | /bow")
check("conditions: holding variants win, random among them", count == 2 and seen["/e a"] and seen["/e b"])
state.exists = false
seen, count = picks("[exists] /e a | [exists] /e b | /wave | /bow")
check("conditions: otherwise random among the fallbacks", count == 2 and seen["/wave"] and seen["/bow"])
state.exists = true
seen, count = picks("[exists] (/e a | /e b) | /wave")
check("conditions: once for a group", count == 2 and seen["/e a"] and seen["/e b"])
check("conditions: a group of steps after conditions", ns.PickVariant("[exists] (/bow; Hi) | x") == "/bow; Hi" and ns.VariantCount("[exists] (/bow; Hi) | x") == 2)
check("conditions: the group's ; does not split the action", #ns.SplitSteps("[exists] (/bow; Hi) | x; /dance") == 2)
state.exists = false
check("conditions: a step with no fallback is skipped", ns.PickVariant("/bow; [exists] /e hi; /dance") == "/bow; /dance")
check("conditions: conditions alone do nothing", ns.PickVariant("[noexists] | /dance") == "" and ns.PickVariant("[exists] | /dance") == "/dance")
state.mounted = true
check("conditions: [a][b] is or", ns.PickVariant("[combat][mounted] A | B") == "A")
check("conditions: [a, b] is and", ns.PickVariant("[combat, mounted] A | B") == "B")
check("conditions: no in front negates", ns.PickVariant("[noexists] A | B") == "A" and ns.PickVariant("[nomounted] A | B") == "B")
state.mounted = false
state.equipped["Fishing Pole"] = true
check("conditions: equipped", ns.PickVariant("[equipped:Fishing Pole] /e casts | /e looks") == "/e casts")
state.equipped["Fishing Pole"] = nil
check("conditions: @unit goes to the game", (function() parsed = {}; ns.PickVariant("[@focus, exists] A | B"); return parsed[1] == "[@focus,exists] 1" end)())
state.exists = true
seen, count = picks("/queue [exists] /e hugs %t | /e waves")
check("conditions: /queue then conditions", count == 1 and seen["/queue /e hugs %t"])
state.exists = false
seen, count = picks("/queue [exists] /e hugs %t | /e waves")
check("conditions: /queue holds for the fallback too", count == 1 and seen["/queue /e waves"])
check("conditions: conditions then /queue", ns.PickVariant("[noexists] /queue /e hi | x") == "/queue /e hi")
check("conditions: /queue then conditions then a group", ns.VariantCount("/queue [noexists] (/bow; Hi) | (/wave; Hello)") == 2
    and ns.PickVariant("/queue [noexists] (/bow; Hi) | (/wave; Hello)") == "/queue /bow; Hi")
check("conditions: /queue A | B queues whichever is picked", (function()
  local s2 = picks("/queue /e a | /e b")
  for p in pairs(s2) do if not p:find("^/queue ") then return false end end
  return true end)())
check("conditions: a label from the first variant", ns.DefaultLabel("[exists] Hello there | Hi") == "Hello there" and ns.DefaultLabel("[combat] | Hi") == "Hi")
for _, action in ipairs({ "[exists] /e waves at %t | /wave", "[exists] (/bow; Hi) | x; /dance", "/queue [exists] (/bow; Hi) | (/wave)",
    "[combat] | /dance", "\\[OOC] brb", "[OOC] brb; /bow" }) do
  check("conditions: Edit action gives back " .. action, ns.LinesToAction(ns.ActionToLines(action)) == action)
end

-- tooltips
local notes = {}
ns.AddActionNotes(notes, "[exists] Hi | /wave")
check("conditions: the item tooltip says so", notes[1]:find("conditions") ~= nil and notes[2]:find("chat text") ~= nil)

-- lazy: decided when the step's turn comes
ns.db.sequencePanel = "RUNNING"
state.exists = true
ns.RunAction("/bow; /wait 3; [exists] /roar | /dance")
check("lazy: the first step runs", last() == "EMOTE:BOW")
check("lazy: the preview shows the variant for now", ns.GetSequence().steps[2].text == "/roar" and ns.GetSequence().steps[2].preview)
state.exists = false
ns.RefreshSequenceState()
check("lazy: the preview follows the game", ns.GetSequence().steps[2].text == "/dance")
timers[#timers].fn()
check("lazy: decided after the pause", last() == "EMOTE:DANCE" and ns.GetSequence().done)
ns.RunAction("/bow; /wait 3; [exists] /roar | /dance")
state.exists = true
timers[#timers].fn()
check("lazy: a target found during the pause counts", last() == "EMOTE:ROAR")

-- using an action again while it runs cuts the running pause short: the next step runs now and
-- the ones after it keep their pauses; once it is done, using it starts it anew
timers = {}
ns.RunAction("/bow; /wait 2; /cheer; /wait 2; /dance")
local bows = 0
for _, line in ipairs(log) do if line == "EMOTE:BOW" then bows = bows + 1 end end
ns.RunAction("/bow; /wait 2; /cheer; /wait 2; /dance")
local bowsAfter = 0
for _, line in ipairs(log) do if line == "EMOTE:BOW" then bowsAfter = bowsAfter + 1 end end
check("again: using it during a pause runs the next step now, not the action anew",
  last() == "EMOTE:CHEER" and bowsAfter == bows and ns.GetSequence().index == 3 and ns.GetSequence().steps[3].status == "waiting")
timers[#timers].fn()
check("again: the step after it keeps its pause", last() == "EMOTE:DANCE" and ns.GetSequence().done)
ns.RunAction("/bow; /wait 2; /cheer; /wait 2; /dance")
check("again: done, using it starts it anew", last() == "EMOTE:BOW" and ns.GetSequence().index == 2)
ns.CancelSequence()

-- a random pick, once shown, stays
state.exists = true
ns.RunAction("/bow; [exists] /e a | [exists] /e b | [exists] /e c")
local first = ns.GetSequence().steps[2].text
local same = true
for _ = 1, 20 do ns.RefreshSequenceState(); if ns.GetSequence().steps[2].text ~= first then same = false end end
check("lazy: the shown variant does not jump", same)
ns.CancelSequence()

-- skipped steps take no time of their own
state.exists = false
timers = {}
ns.RunAction("/bow; [exists] /roar; /dance")
check("skip: shown struck in the panel", ns.GetSequence().steps[2].skipped and CharadesSequencePanel.rows[2].strike.shown)
timers[#timers].fn()
check("skip: the next step follows at once", last() == "EMOTE:DANCE" and ns.GetSequence().done and ns.GetSequence().steps[2].status == "skipped")
timers = {}
ns.RunAction("/bow; /wait 3; [exists] /roar; /wait 5; /dance")
timers[1].fn()
check("skip: the next pause counts from the step before", #timers == 2 and timers[2].d == 2)
timers[2].fn()
check("skip: then the next step", last() == "EMOTE:DANCE")
timers = {}
ns.RunAction("[exists] /roar; /dance")
check("skip: a skipped first step makes the next one first", last() == "EMOTE:DANCE" and #timers == 0)

-- a step that waits for you is decided on the click
state.exists = true
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
ns.RunAction("/bow; [exists] /e waves at %t | /e waves")
timers[#timers].fn()
check("click: the waiting step shows what goes", ns.GetSequence().steps[2].status == "ready" and CharadesSequencePanel.continue.action == "/e waves at %t")
state.exists = false
ns.RefreshSequenceState(); CharadesSequencePanel.scripts.OnUpdate(CharadesSequencePanel, 1)
check("click: it changes while it waits", CharadesSequencePanel.continue.action == "/e waves" and ns.GetSequence().steps[2].status == "ready")
secureClick(CharadesSecureKeys, "Continue")
check("click: the click sends what is shown", last() == "MACRO:/e waves" and ns.GetSequence().done)
state.exists = true
ns.RunAction("/bow; [exists] /e hi | /roar")
timers[#timers].fn()
state.exists = false
ns.ContinueSequence(false)
check("click: an emote instead still runs on the click", last() == "EMOTE:ROAR" and ns.GetSequence().done)
state.exists = true
ns.RunAction("/bow; [exists] /e hi; /dance")
timers[#timers].fn()
state.exists = false
secureClick(CharadesSecureKeys, "Continue")
check("click: nothing left to send skips it, the next pause runs from the click", ns.GetSequence().steps[2].status == "skipped" and timers[#timers].d == 2)
timers[#timers].fn()
check("click: and goes on", last() == "EMOTE:DANCE")
SetBinding("F9"); ns.UpdateSecureKeys()

-- the starting click decides the steps at the very start
SetBinding("F6", "CHARADES_FAV2")
ns.data.favorites[2] = "[exists] Hi there | /wave"; ns.UpdateSecureKeys()
state.exists = true
secureClick(CharadesSecureKeys, "Fav2")
check("start: with a target the chat goes with the click", last() == "MACRO:/s Hi there" and ns.GetSequence().done)
state.exists = false
secureClick(CharadesSecureKeys, "Fav2")
check("start: without one the emote runs", last() == "EMOTE:WAVE" and ns.GetSequence().done)

-- /equip, then a condition that sees it
SecureCmdList.EQUIP = function() end; SLASH_EQUIP1 = "/equip"
ns.data.favorites[2] = "/equip item:6256; [equipped:Fishing Pole] /e casts a line | /e looks for the pole"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("equip: sent with the click", last() == "MACRO:/equip item:6256")
check("equip: the preview still sees no pole", ns.GetSequence().steps[2].text == "/e looks for the pole")
state.equipped["Fishing Pole"] = true
timers[#timers].fn()
check("equip: the next step sees the pole", ns.GetSequence().steps[2].text == "/e casts a line" and ns.GetSequence().steps[2].status == "ready")
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Continue")
check("equip: and sends it", last() == "MACRO:/e casts a line")
state.equipped["Fishing Pole"] = nil
SetBinding("F9"); ns.UpdateSecureKeys()
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys(); ns.CancelSequence()

-- mod: the keys held when the action was used
mods.alt = true
ns.RunAction("/bow; [mod:alt] /roar | /dance")
mods.alt = false
timers[#timers].fn()
check("mod: Alt held at the start counts later", last() == "EMOTE:ROAR")
ns.RunAction("/bow; [mod:alt] /roar | /dance")
mods.alt = true
timers[#timers].fn()
mods.alt = false
check("mod: Alt pressed later does not", last() == "EMOTE:DANCE")
mods.ctrl = true
check("mod: shift/ctrl is either", ns.PickVariant("[mod:shift/ctrl] A | B") == "A" and ns.PickVariant("[mod:shift] A | B") == "B")
check("mod: altctrl needs both", ns.PickVariant("[mod:altctrl] A | B") == "B")
mods.alt = true
check("mod: altctrl with both", ns.PickVariant("[mod:altctrl] A | B") == "A" and ns.PickVariant("[mod] A | B") == "A")
mods.alt, mods.ctrl = false, false
check("mod: nomod", ns.PickVariant("[nomod] A | B") == "A" and ns.PickVariant("[mod] A | B") == "B")
check("mod: with other conditions", (function() state.exists = true; local r = ns.PickVariant("[nomod, exists] A | B"); state.exists = false; return r == "A" and ns.PickVariant("[nomod, exists] A | B") == "B" end)())
mods.shift = true
SetBinding("F6", "CHARADES_FAV2"); ns.data.favorites[2] = "[mod:shift] Hi | /wave"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
mods.shift = false
check("mod: the starting click takes the keys held then", last() == "MACRO:/s Hi")
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys(); ns.CancelSequence()

-- the panel: preview lighter, alternatives in a tooltip
state.exists = true
ns.RunAction("/bow; /wait 2; [exists] /e waves at %t | /e waves")
local row = CharadesSequencePanel.rows[2]
check("panel: a conditional step ahead is lighter", row.text.text == "/e waves at %t" and row.options ~= nil)
local tipLines = {}
GameTooltip.AddLine = function(_, line) table.insert(tipLines, line) end
row.scripts.OnEnter(row)
check("panel: the tooltip lists the variants", #tipLines == 2 and tipLines[1]:find("[exists]", 1, true) ~= nil and tipLines[2]:find("otherwise", 1, true) ~= nil)
local title = ns.DescribeOptions(ns.GetSequence().steps[2].options)
check("panel: tooltip title", title == "Depends on conditions")
ns.CancelSequence()
state.exists = false

-- combat ends: the waiting step looks again
ns.RunAction("/bow; [nocombat] /e hi | /roar")
inCombat = true
timers[#timers].fn()
check("combat: waits for you in combat as a roar", ns.GetSequence().steps[2].text == "/roar")
ns.CancelSequence()
inCombat = false
ns.db.sequencePanel = "NEEDED"

-- review fixes
-- 1. chat text the starting click sent is not sent again
state.exists = false
SetBinding("F6", "CHARADES_FAV2"); ns.data.favorites[2] = "[exists] /e waves at %t; Hello!"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("fix: a skipped first step, the chat after it goes with the click once", last() == "MACRO:/s Hello!" and ns.GetSequence().done)
ns.data.favorites[2] = "/s Hi; /wait 0; /s There"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("fix: two chat steps at the start are both done", log[#log - 1] == "MACRO:/s Hi" and last() == "MACRO:/s There" and ns.GetSequence().done)
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys()
-- 2. a waiting step that turns into an emote still waits, and the panel shows it
ns.db.sequencePanel = "NEEDED"
ns.RunAction("/bow; [nocombat] /s hello | /roar")
timers[#timers].fn()
inCombat = true
ns.RefreshSequence(true); ns.RefreshSequenceState()
check("fix: the waiting step became an emote and still shows", ns.GetSequence().steps[2].status == "ready" and ns.GetSequence().steps[2].note == nil and CharadesSequencePanel.shown)
ns.ContinueSequence(false)
check("fix: Continue runs it", last() == "EMOTE:ROAR" and ns.GetSequence().done)
inCombat = false; ns.RefreshSequence(false)
-- 3. conditions, then /queue and a group
state.exists = true
check("fix: [a] /queue (group) is a group", ns.PickVariant("[exists] /queue (/bow; Hi) | /wave") == "/queue /bow; Hi")
check("fix: /queue[a] without a space", ns.PickVariant("[exists] /queue[exists] /e hi | x") == "/queue /e hi" and ns.VariantCount("/queue[noexists] /e hi | x") == 2)
-- 4. conditions, then a bracket of text
check("fix: [exists] [OOC] brb with a target", ns.SecureMacroFor(ns.PickVariant("[exists] [OOC] brb | /wave")) == "/s [OOC] brb")
state.exists = false
check("fix: [exists] [OOC] brb without one", ns.PickVariant("[exists] [OOC] brb | /wave") == "/wave")
-- 6. @ needs a unit
check("fix: [@Thrall] is text", not ns.HasConditions("[@Thrall] For the Horde!") and ns.SecureMacroFor(ns.PickVariant("[@Thrall] For the Horde!")) == "/s [@Thrall] For the Horde!")
check("fix: units the game knows", ns.HasConditions("[@focus] x") and ns.HasConditions("[@party2, help] x") and ns.HasConditions("[@targettarget] x")
    and ns.HasConditions("[target=raid12] x") and not ns.HasConditions("[target=Bob] x"))
-- 7. Continue before a skipped step's pause ran out
timers = {}
ns.RunAction("/bow; /wait 10; [exists] /s hi; /wait 10; /dance")
ns.ContinueSequence(false)
check("fix: an early Continue keeps the next pause", ns.GetSequence().steps[2].status == "skipped" and timers[#timers].d == 10 and not timers[#timers].cancelled)
ns.CancelSequence()
-- 8. a skipped step of conditions alone shows them
ns.RunAction("/bow; [combat]; /dance")
check("fix: conditions alone show when skipped", ns.GetSequence().steps[2].text == "[combat]" and ns.GetSequence().steps[2].skipped)
ns.CancelSequence()
-- 5. 1.1 actions keep their meaning
check("escape: a condition word in text", ns.EscapeConditions("[Help] Need a healer") == "\\[Help] Need a healer")
check("escape: every place a step starts", ns.EscapeConditions("/bow; [Party] inv | [Raid: 3/10] LFM") == "/bow; \\[Party] inv | \\[Raid: 3/10] LFM")
check("escape: inside groups", ns.EscapeConditions("(/bow; [help] x) | y") == "(/bow; \\[help] x) | y")
check("escape: after /queue", ns.EscapeConditions("/queue [group] go") == "/queue \\[group] go")
check("escape: text brackets stay", ns.EscapeConditions("[OOC] brb; /s look [exists]") == "[OOC] brb; /s look [exists]")
check("escape: the old meaning", ns.SecureMacroFor(ns.PickVariant(ns.EscapeConditions("[Help] Need a healer"))) == "/s [Help] Need a healer")
local unchanged = true
for _, category in ipairs(ns.DefaultCategories) do for _, item in ipairs(category.items) do if ns.EscapeConditions(item.action) ~= item.action then unchanged = false end end end
for _, a in ipairs({ "/dance; Hi | Hello", "(/bow; Hi) | (/wave; Hello)", "/queue (/bow; Hi) | (/wave)", "/e a \\|| b; (OOC: brb; back soon)", "/s |cff0070dd|Hitem:1|h[A]|h|r || /s B" }) do
  if ns.EscapeConditions(a) ~= a then unchanged = false; print("ESCAPE CHANGED", a, ns.EscapeConditions(a)) end
end
check("escape: other actions stay exactly as they are", unchanged)
local json = ns.ExportData({ favorites = { "[Help] x" }, categories = { { title = "T", items = { { label = "L", action = "[Party] inv" } } } } })
local fromOld = ns.ImportData((json:gsub('"version": 3', '"version": 1')))
local fromNew = ns.ImportData(json)
check("escape: an import from 1.1 keeps its meaning", fromOld.categories[1].items[1].action == "\\[Party] inv" and fromOld.favorites[1] == "\\[Help] x")
check("escape: an import from 1.2 stays as it is", fromNew.categories[1].items[1].action == "[Party] inv" and fromNew.favorites[1] == "[Help] x")
CharadesDB = { shared = { version = 9, favorites = { "[Help] hi" }, recent = { "[Help] hi" }, categories = { { title = "T", items = { { label = "H", action = "[Help] hi" }, { label = "D", action = "/dance" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("escape: a 1.1 profile keeps its meaning", ns.data.categories[1].items[1].action == "\\[Help] hi" and ns.data.favorites[1] == "\\[Help] hi"
    and ns.data.recent[1] == "\\[Help] hi" and ns.data.categories[1].items[2].action == "/dance" and ns.data.version == 11)
ns.InitDatabase()
check("escape: only once", ns.data.categories[1].items[1].action == "\\[Help] hi")

-- second review
state.exists = false
check("fix2: /queue[a] (group) keeps the group whole", ns.PickVariant("/queue[exists] (/bow; Hi)") == "" and ns.PickVariant("[exists] /queue[exists] (/bow; Hi)") == ""
    and ns.PickVariant("/queue[noexists] (/bow; Hi)") == "/queue /bow; Hi")
ns.db.sequencePanel = "NEEDED"
ns.RunAction("/bow; [noexists] /s hello; /dance")
timers[#timers].fn()
check("fix2: the step waits for you", ns.GetSequence().steps[2].status == "ready")
state.exists = true
ns.RefreshSequenceState()
check("fix2: once it would be skipped the sequence goes on", ns.GetSequence().steps[2].status == "skipped" and timers[#timers].d == 2)
timers[#timers].fn()
check("fix2: with the next pause in full", last() == "EMOTE:DANCE" and ns.GetSequence().done)
-- third review
state.exists = false
ns.RunAction("/bow; [noexists] /s hello; /dance")
timers[#timers].fn()
state.exists = true
ns.RunAction("/bow; [noexists] /s hello; /dance")
check("fix3: using it again moves past the step that became skipped", ns.GetSequence().index == 3 and ns.GetSequence().steps[2].status == "skipped" and ns.GetSequence().steps[1].status == "done")
state.exists = false
ns.RunAction("/bow; [noexists] /s hi | [combat] /dance")
timers[#timers].fn()
state.exists = true
ns.ContinuesOnUse("/bow; [noexists] /s hi | [combat] /dance")
inCombat = true
local before = #log
ns.RefreshSequenceState()
check("fix3: a waiting step does not run on its own", #log == before and ns.GetSequence().steps[2].status == "ready" and ns.GetSequence().steps[2].text == "/dance")
inCombat = false; state.exists = false; ns.CancelSequence()
-- fourth review
local hugeJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = string.rep("a ", 40000) } } } } })
local huge = ns.ImportData((hugeJson:gsub('"version": 3', '"version": 1')))
check("fix4: a huge 1.1 action is cut", #huge.categories[1].items[1].action <= 750)
-- twice the text takes about twice as long (four times would mean it is quadratic)
local function timeEscape(n)
  local best
  for _ = 1, 3 do
    local started = os.clock()
    ns.EscapeConditions(string.rep("a [x] (b) ", n))
    local took = os.clock() - started
    best = best and math.min(best, took) or took
  end
  return best
end
local small, large = timeEscape(10000), timeEscape(20000)
check("fix4: escaping is linear", large < math.max(small, 0.05) * 3)
-- a 1.1 import escapes at most the 500 characters 1.1 kept
local realEscape, longestEscaped = ns.EscapeOldAction, 0
ns.EscapeOldAction = function(value) longestEscaped = math.max(longestEscaped, #value); return realEscape(value) end
ns.ImportData((hugeJson:gsub('"version": 3', '"version": 1')))
ns.EscapeOldAction = realEscape
check("fix4: a 1.1 import is cut before it is escaped", longestEscaped > 0 and longestEscaped <= 500)
check("fix5: stray bytes count the same when cutting", ns.CutText("\128\128abc", 3) == "\128\128abc")
check("fix6: cutting stays within the limit on broken text", ns.CutText("abc\255\255", 3) == "abc" and ns.CutText("abc\192\128def", 4) == "abc\192\128"
    and #ns.CutText(string.rep("\255", 40000), 500) == 500 and #ns.CutText(string.rep("\128", 40000), 500) <= 2000
    and ns.CharacterCount(ns.CutText("x" .. string.rep("\255", 900), 750)) <= 750)
check("fix7: the byte limit never cuts a character in half", ns.CutText("\128\128\226\130\172", 1) == "\128\128" and ns.CutText("a\226\130\172", 1) == "a")
local spaced = string.rep(" ", 10) .. string.rep("b", 500)
local spacedJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = "x" } } } } }):gsub('"action": "x"', '"action": "' .. spaced .. '"')
check("fix5: a 1.1 import trims before cutting", ns.ImportData((spacedJson:gsub('"version": 3', '"version": 1'))).categories[1].items[1].action == string.rep("b", 500))
state.exists = false; timers = {}
ns.RunAction("[noexists] /s hi; /dance")
check("fix4: the first step waits for you", ns.GetSequence().steps[1].status == "ready")
state.exists = true
local logged = #log
ns.RefreshSequenceState()
check("fix4: once skipped, the next step still gets its pause", #log == logged and timers[#timers].d == 2 and ns.GetSequence().steps[1].status == "skipped")
timers[#timers].fn()
check("fix4: then runs", last() == "EMOTE:DANCE")
state.exists = false
ns.RunAction("/bow; [nocombat] /s hello; /dance")
timers[#timers].fn()
inCombat = true
ns.RefreshSequence(true)
check("fix4: combat start moves past a step that became skipped", ns.GetSequence().steps[2].status == "skipped" and ns.GetSequence().steps[2].note == nil)
inCombat = false; ns.CancelSequence()
check("fix4: characters, not bytes", ns.CharacterCount("čau") == 3 and ns.CutText("čaučau", 4) == "čauč" and ns.CutText("abc", 10) == "abc")
local ru = string.rep("я", 500)
local ruJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = ru } } } } })
check("fix4: a 500-letter 1.1 action in Cyrillic imports whole", ns.ImportData((ruJson:gsub('"version": 3', '"version": 1'))).categories[1].items[1].action == ru)

state.exists = false
check("fix2: an old \\[ stays a backslash and a bracket", ns.SecureMacroFor(ns.PickVariant(ns.EscapeOldAction("/s a :\\[ face"))) == "/s a :\\[ face")
check("fix2: old actions still get their brackets escaped", ns.EscapeOldAction("[Help] x; /s a \\[ b") == "\\[Help] x; /s a \\\\[ b")
check("fix2: more units", ns.HasConditions("[@anyenemy, harm] x") and ns.HasConditions("[@arenapet2] x"))
check("fix2: a unit by name is text", not ns.HasConditions("[@Thrall, help] x") and not ns.HasConditions("[@Thrall] x") and not ns.HasConditions("[target=Bob] x"))
check("fix2: /queue[cond] is escaped for 1.1", ns.EscapeConditions("/queue[group] go") == "/queue\\[group] go" and not ns.HasConditions(ns.EscapeConditions("/queue[group] go")))
local long = string.rep("[party] a; ", 45) .. "end"
local longJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = long } } } } })
local longBack = ns.ImportData((longJson:gsub('"version": 3', '"version": 1')))
check("fix2: a long 1.1 action keeps its end", longBack.categories[1].items[1].action:sub(-3) == "end" and #longBack.categories[1].items[1].action == #long + 45)
local longest = string.rep("\\[", 250)
local longestJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = longest } } } } })
check("fix3: the longest 1.1 action fits after escaping", #ns.ImportData((longestJson:gsub('"version": 3', '"version": 1'))).categories[1].items[1].action == 750)

-- nothing of the action is left: one line in chat
ns.CancelSequence(); timers = {}; log = {}
state.exists = false
ns.RunAction("[exists] /e waves at %t; [exists] /bow")
check("nothing left: a line in chat", last() == "PRINT:|cffffd200Charades:|r its conditions left nothing of this action to do.")
log = {}
ns.RunAction("[exists] /e waves; /wait 1; /bow")
timers[#timers].fn()
check("nothing left: not when a step ran", last() == "EMOTE:BOW")
log = {}
ns.RunAction("/bow; [exists] /e waves")
timers[#timers].fn()
check("nothing left: not when the first step ran", last() == "EMOTE:BOW" and ns.GetSequence().done)
log = {}
local sentRun = ns.NewRun("Hello there; [exists] /bow")
ns.StartMacro(sentRun)
ns.RunAction("Hello there; [exists] /bow", { run = sentRun, sent = true })
timers[#timers].fn()
check("nothing left: not when the click sent the chat text", ns.GetSequence().done and not (last() or ""):find("PRINT", 1, true))
log = {}
ns.RunAction("/wait 1; [exists] /e waves")
ns.CancelSequence()
timers[#timers].fn()
check("nothing left: not when cancelled", #log == 0)
log = {}
ns.RunAction("/wait 1; [exists] /e waves")
check("nothing left: not before the end", #log == 0)
timers[#timers].fn()
check("nothing left: at the end after a pause", last() == "PRINT:|cffffd200Charades:|r its conditions left nothing of this action to do.")
ns.CancelSequence()

end

-- the wheel's modifier on an item with a [mod:...] variant for it: the icons show in the middle,
-- and releasing on the item still uses its variant for the modifier
do
ns.CancelSequence(); timers = {}
local action = "[mod:shift] /cheer | /wave"
local saved = ns.data.favorites
ns.data.favorites = { action }; ns.RefreshAll()
cursor = { 500, 400 }
Charades_Wheel("down")
local item
for _, w in ipairs(all) do
  if rawget(w, "action") == action and w.shown and rawget(w, "parent") == CharadesWheel then item = w end
end
check("mod item: found in the wheel", item ~= nil)
mods.shift = true
item.mouseOver = true; cursor = { 500 + item.x, 400 + item.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("mod item: Shift on it shows the icons", CharadesWheel.arrangeIcon.shown)
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("mod item: releasing with Shift on it uses the mod variant", last() == "EMOTE:CHEER" and not CharadesWheel.shown)
item.mouseOver = nil; mods.shift = false
ns.data.favorites = saved; ns.RefreshAll()
end

-- Conditions of Charades (1.3): [drawn] and [item:...]
do
ns.CancelSequence(); timers = {}
local sheath, equippedItems, gameParsed = 1, {}, {}
local gameExists = false
GetSheathState = function() return sheath end
IsEquippedItem = function(item) return equippedItems[item] == true end
local oldParse = SecureCmdOptionParse
SecureCmdOptionParse = function(text)
  table.insert(gameParsed, text)
  local inside, value = text:match("^%[(.-)%]%s*(.*)$")
  for part in (inside .. ","):gmatch("([^,]*),") do
    part = strtrim(part)
    if part ~= "" and not part:find("^@") then
      if part == "exists" then if not gameExists then return nil end
      elseif part == "noexists" then if gameExists then return nil end
      else return nil end
    end
  end
  return value
end

check("own: recognised", ns.HasConditions("[drawn] x") and ns.HasConditions("[nodrawn] x") and ns.HasConditions("[item:6256] x")
    and ns.HasConditions("[noitem:6256] x") and ns.HasConditions("[item:Fishing Pole] x") and ns.HasConditions("[item: 6256 / 6365] x")
    and ns.HasConditions("[exists, drawn][item:1] x") and ns.HasConditions("[@target, drawn] x") and ns.HasConditions("[DRAWN] x"))
check("own: wrong arguments stay text", not ns.HasConditions("[Item] for sale") and not ns.HasConditions("[item:] x")
    and not ns.HasConditions("[drawn:1] x") and not ns.HasConditions("[nodrawn: sword] x") and not ns.HasConditions("[Items] x"))

sheath = 1
check("own: sheathed is not drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e b" and ns.PickVariant("[nodrawn] /e a | /e b") == "/e a")
sheath = 2
check("own: a melee weapon in hand is drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e a" and ns.PickVariant("[nodrawn] /e a | /e b") == "/e b")
sheath = 3
check("own: a ranged weapon in hand is drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e a")
local savedSheath = GetSheathState; GetSheathState = nil
check("own: without the game function nothing is drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e b")
GetSheathState = savedSheath; sheath = 1

equippedItems[6256] = true
check("own: item by ID", ns.PickVariant("[item:6256] /e a | /e b") == "/e a" and ns.PickVariant("[item:1] /e a | /e b") == "/e b")
check("own: either item", ns.PickVariant("[item:1/6256] /e a | /e b") == "/e a" and ns.PickVariant("[item: 1 / 6256 ] /e a | /e b") == "/e a")
check("own: noitem", ns.PickVariant("[noitem:6256] /e a | /e b") == "/e b" and ns.PickVariant("[noitem:1] /e a | /e b") == "/e a")
equippedItems[6256] = nil; equippedItems["Fishing Pole"] = true
check("own: item by name", ns.PickVariant("[item:Fishing Pole] /e a | /e b") == "/e a")
equippedItems["Fishing Pole"] = nil
local savedEquipped = IsEquippedItem; IsEquippedItem = nil
C_Item = { IsEquippedItem = function(item) return item == 6256 end }
check("own: C_Item.IsEquippedItem where it exists", ns.PickVariant("[item:6256] /e a | /e b") == "/e a")
C_Item = nil; IsEquippedItem = savedEquipped

-- mixed with the game's conditions: Charades checks its own, the game gets the rest
gameParsed = {}; sheath = 2; gameExists = false
check("own: and with a game condition", ns.PickVariant("[drawn, exists] /e a | /e b") == "/e b")
gameExists = true
check("own: and with a game condition that holds", ns.PickVariant("[drawn, exists] /e a | /e b") == "/e a")
local leaked = false
for _, text in ipairs(gameParsed) do if text:lower():find("drawn") or text:lower():find("item") then leaked = true end end
check("own: never sent to the game", not leaked)
sheath = 1; gameExists = false
check("own: or between brackets", ns.PickVariant("[drawn][item:6256] /e a | /e b") == "/e b")
equippedItems[6256] = true
check("own: or between brackets holds", ns.PickVariant("[drawn][item:6256] /e a | /e b") == "/e a")
equippedItems[6256] = nil
sheath = 2
check("own: about you whatever @unit says", ns.PickVariant("[@target, drawn] /e a | /e b") == "/e a")
check("own: [] still holds", ns.PickVariant("[] /e a | /e b") == "/e a")
sheath = 1

-- lazy: checked when the step's turn comes
log = {}
ns.RunAction("/bow; [drawn] /e grips the blade | /e reaches for the blade")
check("own lazy: first step runs", last() == "EMOTE:BOW")
sheath = 2
timers[#timers].fn()
check("own lazy: the step sees the weapon drawn after the start", ns.GetSequence().steps[2].text == "/e grips the blade")
ns.CancelSequence(); sheath = 1

-- 1.2 text that now reads as conditions keeps its meaning
local E = ns.EscapeNewConditions
check("escape new: [Drawn] text", E("[Drawn] blade") == "\\[Drawn] blade")
check("escape new: item", E("[item:6256] fish; /bow") == "\\[item:6256] fish; /bow")
check("escape new: after 1.2 conditions", E("[exists] [drawn] x") == "[exists] \\[drawn] x")
check("escape new: a bracket mixing both", E("[exists, drawn] x") == "\\[exists, drawn] x")
check("escape new: after /queue", E("/queue [item:1] x") == "/queue \\[item:1] x")
check("escape new: in a variant", E("/bow | [drawn] x") == "/bow | \\[drawn] x")
check("escape new: inside a group", E("[exists] ([drawn] a | b); /bow") == "[exists] (\\[drawn] a | b); /bow")
check("escape new: 1.2 conditions stay", E("[exists] /e hi | /wave; [mod:alt] x") == "[exists] /e hi | /wave; [mod:alt] x")
check("escape new: escaped text stays", E("\\[drawn] y") == "\\[drawn] y")
check("escape new: other text stays", E("[Item] for sale; /s [drawn] later") == "[Item] for sale; /s [drawn] later")
check("escape new: the 1.2 meaning", ns.SecureMacroFor(ns.PickVariant(E("[Drawn] blade"))) == "/s [Drawn] blade"
    and ns.SecureMacroFor(ns.PickVariant(E("[exists] [drawn] x"))) == nil)
gameExists = true
check("escape new: the 1.2 meaning after conditions", ns.SecureMacroFor(ns.PickVariant(E("[exists] [drawn] x"))) == "/s [drawn] x")
gameExists = false
check("escape new: a 1.2 group that was not one", E("[drawn] (/bow; x) | y") == "\\[drawn] (/bow; x) | y")
-- first review: /queue
check("escape new: /queue[drawn] keeps its queue", E("/queue[drawn] blade") == "/queue \\[drawn] blade"
    and ns.FirstVariant(E("/queue[drawn] blade")) == ns.FirstVariant("/queue \\[drawn] blade") and not ns.HasConditions(E("/queue[drawn] blade")))
check("escape new: /queue[item:] keeps its queue", E("/queue[item:6256] fish") == "/queue \\[item:6256] fish")
check("escape new: after conditions and /queue", E("[exists] /queue[drawn] x") == "[exists] /queue \\[drawn] x" and E("/queue[exists][drawn] x") == "/queue[exists]\\[drawn] x")
check("escape new: /queue in a later variant", E("/wave | /queue [drawn] blade") == "/wave | /queue \\[drawn] blade"
    and E("/wave | /queue[item:6256] fish") == "/wave | /queue \\[item:6256] fish" and E("/bow | [exists] /queue [drawn] x") == "/bow | [exists] /queue \\[drawn] x")
check("escape new: a 1.2 /queue condition in a later variant stays", E("/wave | /queue [exists] x") == "/wave | /queue [exists] x")
sheath = 2
local seenVariants = {}
for _ = 1, 40 do seenVariants[ns.PickVariant(E("/wave | /queue [drawn] blade"))] = true end
check("escape new: the later variant keeps its 1.2 meaning", seenVariants["/wave"] == true and ns.HasConditions(E("/wave | /queue [drawn] blade")) == false)
sheath = 1
local groupPicks, groupCount = {}, 0
for _ = 1, 60 do local p = ns.PickVariant("/wave | /queue (/bow; Hi)"); if not groupPicks[p] then groupPicks[p] = true; groupCount = groupCount + 1 end end
check("/queue group in a later variant is a group", groupCount == 2 and groupPicks["/wave"] and groupPicks["/queue /bow; Hi"])
local unchangedNew = true
for _, category in ipairs(ns.DefaultCategories) do for _, item in ipairs(category.items) do if E(item.action) ~= item.action then unchangedNew = false end end end
check("escape new: defaults stay", unchangedNew)

-- saved 1.2 data and imports from 1.2
CharadesDB = { shared = { version = 10, favorites = { "[Drawn] hi" }, recent = { "[item:1] x" }, categories = { { title = "T", items = { { label = "H", action = "[exists] [drawn] hi" }, { label = "C", action = "[exists] /e waves" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("migrate 1.2: escaped once", ns.data.favorites[1] == "\\[Drawn] hi" and ns.data.recent[1] == "\\[item:1] x"
    and ns.data.categories[1].items[1].action == "[exists] \\[drawn] hi" and ns.data.categories[1].items[2].action == "[exists] /e waves" and ns.data.version == 11)
ns.InitDatabase()
check("migrate 1.2: only once", ns.data.favorites[1] == "\\[Drawn] hi" and ns.data.categories[1].items[1].action == "[exists] \\[drawn] hi")
CharadesDB = { shared = { version = 9, favorites = { "[Drawn] hi" }, categories = { { title = "T", items = { { label = "H", action = "[exists] [drawn] hi" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("migrate 1.1: everything escaped once", ns.data.favorites[1] == "\\[Drawn] hi" and ns.data.categories[1].items[1].action == "\\[exists] [drawn] hi")
local json12 = ns.ExportData({ favorites = { "[Drawn] x" }, categories = { { title = "T", items = { { label = "L", action = "[exists] [drawn] y" }, { label = "M", action = "[drawn] z" } } } } })
check("export: format 3", json12:find('"version": 3', 1, true) ~= nil)
local from12 = ns.ImportData((json12:gsub('"version": 3', '"version": 2')))
check("import 1.2: escaped", from12.favorites[1] == "\\[Drawn] x" and from12.categories[1].items[1].action == "[exists] \\[drawn] y")
local from13 = ns.ImportData(json12)
check("import 1.3: stays", from13.favorites[1] == "[Drawn] x" and from13.categories[1].items[2].action == "[drawn] z")
local long12 = string.rep("a", 740) .. "; [drawn] end"
local long12Json = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = long12 } } } } })
local long12Back = ns.ImportData((long12Json:gsub('"version": 3', '"version": 2'))).categories[1].items[1].action
check("import 1.2: cut before escaping, not after", long12Back == ns.EscapeNewConditions(ns.CutText(long12, ns.MAX_ACTION)) and long12Back:find("\\[drawn]", 1, true) ~= nil)

SecureCmdOptionParse = oldParse; GetSheathState = nil; IsEquippedItem = nil
end

do
-- Chat the game sends without a key press goes out on its own after its pause (Channels.lua)
timers = {}
ns.RunAction("/bow; /wait 1; /p Ready; /w Thrall Meet me; /s Hello")
check("channels: party chat after a pause does not wait for you", ns.GetSequence().steps[2].status == "waiting" and not ns.GetSequence().steps[2].protected)
timers[1].fn()
check("channels: it is sent directly when its turn comes", IndexOfList(log, "PARTY:Ready") ~= nil)
timers[2].fn()
check("channels: a whisper goes to its target directly", IndexOfList(log, "WHISPER:Meet me") ~= nil)
timers[3].fn()
check("channels: say still waits for a key press", ns.GetSequence().steps[4].status == "ready")
ns.CancelSequence()
-- a channel the game blocks all the same waits for a press from then on
ns.Channels.Send("GUILD", "x")
for _, frame in ipairs(all) do
  if rawget(frame, "events") and frame.events.ADDON_ACTION_BLOCKED then frame.scripts.OnEvent(frame, "ADDON_ACTION_BLOCKED", "Charades", "SendChatMessage()") end
end
check("channels: a blocked channel is remembered", ns.db.blockedChannels and ns.db.blockedChannels.GUILD and ns.Channels.NeedsPress("GUILD"))
check("channels: and its text waits for a press", ns.SecureMacroFor("/g hi") == "/g hi")
ns.Channels.Test("reset")
check("channels: chattest reset forgets it", not ns.Channels.NeedsPress("GUILD"))
runNextFrame()

-- a step the game blocks waits for Continue at once, whether the block comes during the send or after
local function blockNow()
  for _, frame in ipairs(all) do
    if rawget(frame, "events") and frame.events.ADDON_ACTION_BLOCKED then frame.scripts.OnEvent(frame, "ADDON_ACTION_BLOCKED", "Charades", "SendChatMessage()") end
  end
end
for _, during in ipairs({ false, true }) do
  local how = during and " (blocked during the send)" or " (blocked after it)"
  timers = {}
  local oldSend = C_ChatInfo.SendChatMessage
  if during then C_ChatInfo.SendChatMessage = function(m, t) oldSend(m, t); blockNow() end end
  ns.RunAction("/bow; /wait 1; /g Ready; /wave")
  local seq = ns.GetSequence()
  timers[1].fn()
  C_ChatInfo.SendChatMessage = oldSend
  if not during then blockNow() end
  check("channels: a blocked step is not shown waiting before the game is heard" .. how, seq.steps[2].status == "done")
  runNextFrame()
  check("channels: a blocked step waits for Continue at once" .. how, seq.index == 2 and seq.steps[2].status == "ready" and seq.steps[2].protected
    and timers[#timers].cancelled and string.find(log[#log], "press Continue to send it", 1, true) ~= nil)
  check("channels: Continue sends it with the press" .. how, ns.ContinueMacro() == "/g Ready")
  ns.RunAction(seq.action, ns.CONTINUED)
  check("channels: and the sequence goes on" .. how, seq.steps[2].status == "done" and seq.steps[3].status == "waiting")
  timers[#timers].fn()
  check("channels: to its end" .. how, last() == "EMOTE:WAVE" and seq.done)
  ns.Channels.Test("reset")
end
-- the last step of a sequence too, and not when something after it ran already
timers = {}
ns.RunAction("/bow; /wait 1; /g Bye")
local seq = ns.GetSequence()
timers[1].fn()
blockNow(); runNextFrame()
check("channels: a blocked last step brings the finished sequence back", not seq.done and seq.steps[2].status == "ready")
ns.CancelSequence(); ns.Channels.Test("reset")
timers = {}
local mark = #log
ns.RunAction("/bow; /wait 1; /g One; /wait 0; /dance")
seq = ns.GetSequence()
timers[1].fn()
blockNow(); runNextFrame()
local dances = 0
for i = mark + 1, #log do if log[i] == "EMOTE:DANCE" then dances = dances + 1 end end
check("channels: not when a step after it ran already", seq.done and dances == 1 and string.find(log[#log], "from now on it waits", 1, true) ~= nil)
ns.CancelSequence(); ns.Channels.Test("reset")
-- a block reported frames after a send is not about it
timers = {}
ns.RunAction("/bow; /wait 1; /p Late; /wait 5; /dance")
seq = ns.GetSequence()
timers[1].fn()
runNextFrame()
blockNow(); runNextFrame()
check("channels: a block reported later does not blame the chat sent before", not ns.Channels.NeedsPress("PARTY") and seq.index == 3)
ns.CancelSequence(); ns.Channels.Test("reset")
-- one message holds 255 bytes, cut before a letter of several bytes
local sentLong
local oldSend = C_ChatInfo.SendChatMessage
C_ChatInfo.SendChatMessage = function(m) sentLong = m end
ns.Channels.Send("PARTY", string.rep("a", 254) .. "\195\169" .. string.rep("b", 10))
C_ChatInfo.SendChatMessage = oldSend
runNextFrame()
check("channels: a long message is cut to what the game sends, whole letters", sentLong == string.rep("a", 254))
end
