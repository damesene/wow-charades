-- The Edit action window: a simulation of what an action does, the guide, nothing runs
local oldParse = SecureCmdOptionParse
local inCombatNow = false
SecureCmdOptionParse = function(text)
  local inside, value = text:match("^%[(.-)%]%s*(.*)$")
  for part in (inside .. ","):gmatch("([^,]*),") do
    part = strtrim(part)
    if part == "combat" then if not inCombatNow then return nil end
    elseif part == "nocombat" then if inCombatNow then return nil end
    elseif part ~= "" then return nil end
  end
  return value
end
ns.CancelSequence()
local logBefore = #log
local function sim(action, picks, held) return ns.SimulateAction(action, picks or {}, held) end

local r = sim("/dance; Hi")
check("sim: an emote, then text said aloud", #r.steps == 2 and r.steps[1].kind == "emote" and r.steps[1].description == "Emote with animation"
    and r.steps[2].kind == "say" and r.steps[2].delay == 2)
check("sim: text after a pause waits for you", r.steps[2].waits == "chat after a pause" and r.steps[1].waits == nil)
r = sim("Hi; /dance")
check("sim: text at the start goes with the click", r.steps[1].waits == nil and r.steps[2].kind == "emote")
r = sim("/wave; /queue /e Nice to meet you")
check("sim: /queue waits, a text emote", r.steps[2].waits == "/queue" and r.steps[2].kind == "chat" and r.steps[2].description == "Text emote")
r = sim("/bow; /wait 3; /wave")
check("sim: /wait sets the pause", #r.steps == 2 and r.steps[2].delay == 3)
r = sim("/w Thrall Meet me; /p Ready; /2 Hi; /p")
check("sim: where chat goes", r.steps[1].description == "Whispers Thrall" and r.steps[2].description == "Party chat"
    and r.steps[3].description == "Channel 2" and r.steps[4].kind == "nothing")
r = sim("/cast Fireball")
check("sim: a protected command", r.steps[1].kind == "secure")
r = sim("/dnace")
check("sim: an unknown command is reported", r.steps[1].kind == "unknown" and #r.warnings == 1 and r.warnings[1]:find("/dnace", 1, true) ~= nil)
check("sim: a group that does not close", sim("(/bow; Hi").warnings[1]:find("not closed") ~= nil and #sim("/s a) b").warnings == 0
    and #sim("/s a \\) b").warnings == 0)
check("sim: smileys and text in parentheses are fine", #sim("/s Hello :)").warnings == 0 and #sim("Sad :(").warnings == 0 and #sim("(waves)").warnings == 0
    and sim("Hi | (/bow; Hey").warnings[1]:find("not closed") ~= nil and sim("[combat] (/bow; (/wave; Hi)").warnings[1]:find("not closed") ~= nil)
check("sim: empty chat after a pause still waits, as in the game", sim("/bow; /s").steps[2].waits == "chat after a pause")
check("sim: party chat after a pause goes on its own", sim("/bow; /p Ready").steps[2].waits == nil)
do
  local always = true
  for _ = 1, 15 do
    local found = false
    for _, warning in ipairs(sim("/dance | /wvae").warnings) do if warning:find("/wvae", 1, true) then found = true end end
    if not found then always = false end
  end
  check("sim: a typo in a variant not picked is reported too", always)
end
check("sim: text after ) is named", sim("(/bow; Hi) extra | /wave").warnings[1]:find("text after its )", 1, true) ~= nil
    and sim("(/bow; Hi").warnings[1]:find("not closed", 1, true) ~= nil)
do
  local realModified = IsModifiedClick
  IsModifiedClick = function(name) return name == "SELFCAST" end
  check("sim: game-named modifiers from the keys taken, not held now", sim("[mod:SELFCAST] /roar | /wave").steps[1].text == "/wave"
      and sim("[mod:SELFCAST] /roar | /wave", {}, { modifiedClick = { SELFCAST = true } }).steps[1].text == "/roar")
  IsModifiedClick = realModified
end
check("sim: /wait is a pause, no warning", #sim("/dance; /wait 4; /bow").warnings == 0 and #sim("/wave; /wait 0.5; /bow").warnings == 0)
check("sim: animated as the model plays it", sim("/dance").steps[1].description == "Emote with animation"
    and sim("/silly").steps[1].description == (ns.EmoteAnimations and ns.EmoteAnimations().SILLY and "Emote with animation" or "Emote"))
check("sim: an unclosed [ while typing", sim("[combat").warnings[1]:find("not closed") ~= nil)
check("sim: a warning once", #sim("/dnace; /dnace; /dnace").warnings == 1)
check("sim: too long", sim(string.rep("a", 760)).warnings[1]:find("750", 1, true) ~= nil)
check("sim: brackets that stay text", sim("[OOC] brb").warnings[1]:find("is text", 1, true) ~= nil and #sim("\\[OOC] brb").warnings == 0)
check("sim: nothing typed", #sim("").steps == 0 and #sim("   ").warnings == 0)

-- conditions: as the game says now; Alt can be pretended
r = sim("[combat] /roar | /wave")
check("sim: conditions now", r.steps[1].text == "/wave" and r.steps[1].variants[1].holds == false and r.steps[1].variants[2].holds == nil
    and r.steps[1].variants[2].chosen and not r.steps[1].random)
inCombatNow = true
check("sim: conditions follow the game", sim("[combat] /roar | /wave").steps[1].text == "/roar")
inCombatNow = false
check("sim: keys held when used", sim("[mod:alt] /roar | /wave", {}, { alt = true }).steps[1].text == "/roar" and sim("[mod:alt] /roar | /wave").steps[1].text == "/wave"
    and sim("[mod:lalt] /roar | /wave", {}, { alt = true, lalt = true }).steps[1].text == "/roar")
r = sim("[mod:alt] /roar")
check("sim: nothing to pick is skipped", r.steps[1].skipped and r.steps[1].kind == "skipped")
do
  local kept = {}
  local holdsNow = sim("[mod:alt] /roar | [mod:alt] /bow", kept, { alt = true })
  local later = sim("[mod:alt] /roar | [mod:alt] /bow", kept)
  local marked = false
  for _, v in ipairs(later.steps[1].variants) do if v.chosen then marked = true end end
  check("sim: a skipped step marks no variant as picked", holdsNow.steps[1].skipped == false and later.steps[1].skipped and not marked)
end

-- random picks stay while the rest of the action changes
local picks = {}
local first = sim("/bow; a | b | c | d | e | f", picks).steps[2].text
local same = true
for _ = 1, 20 do
  if sim("/dance; /wait 1; a | b | c | d | e | f", picks).steps[2].text ~= first then same = false end
end
check("sim: a random pick stays while typing", same and sim("/bow; a | b | c | d | e | f", picks).steps[2].variants ~= nil and sim("/bow; a | b | c | d | e | f", picks).steps[2].random)
check("sim: nothing ran", #log == logBefore and (ns.GetSequence() == nil or ns.GetSequence().done))

-- every guide example is well formed
local badExample
for _, topic in ipairs(ns.ACTION_GUIDE) do
  for _, entry in ipairs(topic.entries) do
    for _, example in ipairs(entry.examples or {}) do
      for _, warning in ipairs(sim(example).warnings) do
        if not warning:find("not a command this game knows", 1, true) and not warning:find("is text", 1, true) then badExample = example end
      end
    end
  end
end
check("guide: six topics, examples well formed", #ns.ACTION_GUIDE == 6 and badExample == nil)

-- the window on its own (/charades actions): Close only
SlashCmdList.CHARADES("actions")
local w = CharadesActionEditor
check("window: /charades actions opens it on its own", w.shown and w.closeButton.shown and not w.doneButton.shown and not w.cancelButton.shown)
-- typing: the simulation follows after a short pause
local realGetTime = GetTime
local now = 7000
GetTime = function() return now end
w.input:SetText("/dance\nHi %t")
now = now + 1; w.scripts.OnUpdate(w, 1)
local row1, row2 = w.simRows[1], w.simRows[2]
check("window: the simulation follows typing", row1.shown and row1.text.text == "/dance" and row1.delay.text == "start" and row2.delay.text == "+2 s")
check("window: %t is shown as your target", row2.text.text:find("your target", 1, true) ~= nil)
check("window: a step that waits for you is marked", row2.icon.shown and row2.detail.text:find("Waits for you", 1, true) ~= nil and not row1.icon.shown)
check("window: the counter", w.counter.text == "13 / " .. ns.MAX_ACTION)
w.input:SetText("[nocombat] |")
ns.RefreshActionEditor()
check("window: an action that does nothing now", w.simEmpty.shown and w.simEmpty.text == "Does nothing right now.")
w.input:SetText("/kept")
SlashCmdList.CHARADES("actions")
check("window: /charades actions keeps what is open", w.input.text == "/kept")
-- pretend Alt
w.input:SetText("[mod:alt] /roar | /wave")
ns.RefreshActionEditor()
check("window: without Alt", w.simRows[1].text.text == "/wave" and w.keysLabel.text:find("Keys held: none", 1, true) == 1)
mods.alt = true
ns.RefreshActionEditor()
check("window: holding Alt while typing changes nothing", w.simRows[1].text.text == "/wave")
w.rollButton.scripts.OnClick(w.rollButton)
mods.alt = false
ns.RefreshActionEditor()
check("window: Alt held at Roll again counts, as when using it", w.simRows[1].text.text == "/roar" and w.keysLabel.text:find("Keys held: Alt", 1, true) == 1)
w.rollButton.scripts.OnClick(w.rollButton)
check("window: Roll again without keys", w.simRows[1].text.text == "/wave")
-- Roll again picks anew
local oldPicks = w.picks
w.rollButton.scripts.OnClick(w.rollButton)
check("window: Roll again", w.picks ~= oldPicks)
-- the divider shares the height between the field and the simulation
do
  local d = w.divider
  local simBox = w.simScroll:GetParent()
  cursor = { 500, 300 }
  d.scripts.OnMouseDown(d)
  cursor = { 500, 360 }
  d.scripts.OnUpdate(d)
  d.scripts.OnMouseUp(d)
  check("divider: dragging it up gives the simulation more", ns.db.actionEditorSimHeight == 240)
  d.scripts.OnMouseDown(d)
  cursor = { 500, -2000 }
  d.scripts.OnUpdate(d)
  d.scripts.OnMouseUp(d)
  check("divider: the simulation keeps a least height", ns.db.actionEditorSimHeight == 100)
  d.scripts.OnMouseDown(d)
  cursor = { 500, 5000 }
  d.scripts.OnUpdate(d)
  d.scripts.OnMouseUp(d)
  check("divider: and leaves the field its least height", ns.db.actionEditorSimHeight < 640 - 72 - 44 - 70 - 79)
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d); cursor = { 500, 300 - (ns.db.actionEditorSimHeight - 180) }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
  check("divider: back to the usual height", ns.db.actionEditorSimHeight == 180)
  -- a smaller window takes what it cannot hold, a bigger one gives it back
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d, "LeftButton"); cursor = { 500, 400 }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
  local wanted = ns.db.actionEditorSimHeight
  w:SetSize(900, 540); w.scripts.OnSizeChanged(w)
  local small = simBox.h
  w:SetSize(900, 640); w.scripts.OnSizeChanged(w)
  check("divider: the dragged height comes back with room", wanted == 280 and small < wanted and simBox.h == wanted)
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d, "RightButton"); cursor = { 500, 500 }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
  check("divider: only the left button drags", simBox.h == wanted)
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d, "LeftButton"); cursor = { 500, 200 }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
end
-- scroll bars: shown only when the content does not fit
w.input:SetText("/dance")
ns.RefreshActionEditor(); w.simBar.Update()
check("window: no scroll bar when all fits", not w.simBar.shown)
w.input:SetText(string.rep("/dance\n", 30))
ns.RefreshActionEditor(); w.simBar.Update()
check("window: a scroll bar for a long simulation", w.simBar.shown and w.simBar.thumb.h ~= nil and w.simBar.thumb.h >= 20)
w.simBar.thumb.scripts.OnMouseDown(w.simBar.thumb)
check("window: the thumb can be dragged", type(w.simBar.thumb.scripts.OnUpdate) == "function")
w.simBar.thumb.scripts.OnMouseUp(w.simBar.thumb)
-- a long action turns the counter red and warns
w.input:SetText(string.rep("b", 800))
ns.RefreshActionEditor()
check("window: too long", w.counter.text == "800 / " .. ns.MAX_ACTION and w.simWarnings.shown)
-- Insert: the example on a new line after the cursor's line, one step per line
w.input:SetText("/bow")
ns.ShowActionGuideTopic(3)
local insert
for _, b in ipairs(w.guidePool.button) do if b.shown and b.example == "(/bow; Well met) | (/wave; Hi)" then insert = b end end
check("window: the Random topic has its examples", insert ~= nil)
insert.scripts.OnClick(insert)
check("window: Insert adds the example on lines of its own", w.input.text == "/bow\n" .. ns.ActionToLines("(/bow; Well met) | (/wave; Hi)"))
w.input:SetText("")
ns.ShowActionGuideTopic(1)
for _, b in ipairs(w.guidePool.button) do if b.shown and b.example == "/dance" then insert = b end end
insert.scripts.OnClick(insert)
check("window: Insert into an empty field", w.input.text == "/dance")
GetTime = realGetTime
w.closeButton.scripts.OnClick(w.closeButton)
check("window: Close", not w.shown)
-- the "?" next to the Action field opens it for the editor's action
ns.OpenEditor()
ns.editor.actionInput:SetText("/bow; Hi")
ns.editor.actionHelp.scripts.OnClick(ns.editor.actionHelp)
check("window: the ? opens it with the action", w.shown and w.input.text == "/bow\nHi" and w.doneButton.shown)
-- opened again from the editor while open: what is written stays
w.input:SetText("/bow\nHi\n/wave")
ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
check("window: opening it again keeps what is written", w.input.text == "/bow\nHi\n/wave")
-- Done when another item is selected in the options: refused, the window stays
local savedFirst = ns.data.categories[1]
ns.data.categories[1] = { title = "Two", items = { { label = "A", action = "/wave" }, { label = "B", action = "/bow" } } }
ns.RefreshAll()
local catRow = ns.editor.categoryRows[2]
catRow.scripts.OnClick(catRow)
local rowA, rowB = ns.editor.itemRows[1], ns.editor.itemRows[2]
if rowA.index and rowB.index then
  w.cancelButton.scripts.OnClick(w.cancelButton)
  rowA.scripts.OnClick(rowA)
  local actionA = ns.editor.actionInput.text
  ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
  w.input:SetText("/changed")
  rowB.scripts.OnClick(rowB)
  local actionB = ns.editor.actionInput.text
  w.doneButton.scripts.OnClick(w.doneButton)
  check("window: Done refuses when another item is selected", w.shown and w.hint.text:find("Another item", 1, true) ~= nil and ns.editor.actionInput.text == actionB)
  rowA.scripts.OnClick(rowA)
  w.doneButton.scripts.OnClick(w.doneButton)
  check("window: and puts it back once it is selected again", not w.shown and ns.editor.actionInput.text == "/changed" and actionA ~= "/changed")
  ns.editor.clearButton.scripts.OnClick(ns.editor.clearButton)
else
  check("window: the category has two items to test with", false)
end
ns.data.categories[1] = savedFirst
ns.RefreshAll()
w.cancelButton.scripts.OnClick(w.cancelButton)
check("window: the Action field has no tooltip of its own", ns.editor.actionInput.scripts.OnEnter == nil)
ns.editor.actionInput:SetText("")
-- the model plays the simulation: animations from the game's tables, chat as a bubble
check("anims: the table from the game", ns.EMOTE_ANIMS.forever.DANCE[1] == 69 and ns.EMOTE_ANIMS.forever.DANCE[2] == "loop"
    and ns.EMOTE_ANIMS.forever.WAVE[1] == 67 and ns.EMOTE_ANIMS.forever.WAVE[2] == "once" and ns.EMOTE_ANIMS.forever.SIT[2] == "state"
    and ns.EMOTE_ANIMS.mainline.DANCE ~= nil and ns.EMOTE_ANIMS.forever.STAND[1] == 0 and ns.EMOTE_ANIMS.forever.STAND[2] == "state")
do
  local realGetTime = GetTime
  local now = 9000
  GetTime = function() return now end
  local played = {}
  rawset(w.model, "SetAnimation", function(_, id) table.insert(played, id) end)
  local function tick(seconds) now = now + seconds; w.scripts.OnUpdate(w, seconds) end
  SlashCmdList.CHARADES("actions")
  w.input:SetText("/dance\n/wait 1\n/wave\nHi")
  ns.RefreshActionEditor()
  played = {}
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  check("play: the first emote plays its animation", played[#played] == 69 and w.simRows[1].highlight.shown)
  tick(1)
  check("play: the next one after its pause", played[#played] == 67 and w.simRows[2].highlight.shown and not w.simRows[1].highlight.shown)
  tick(3.1)
  check("play: after a one-off animation the model stands", played[#played] == 0)
  tick(2)
  check("play: a step that would wait for you waits for Continue", w.playButton.text == "Continue" and not w.bubble.shown and w.simRows[3].highlight.shown)
  w.playButton.scripts.OnClick(w.playButton)
  check("play: Continue shows the chat as a bubble", w.bubble.shown and w.bubble.text.text:find("says: Hi", 1, true) ~= nil)
  tick(2.1)
  check("play: the end", w.playButton.text == "Play" and not w.simRows[3].highlight.shown)
  -- a skipped step takes no time: the next one comes its own pause after the last that ran
  w.input:SetText("/dance\n[mod:alt] /roar\n/wave")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  tick(1.9)
  local beforeTwo = played[#played]
  tick(0.15)
  tick(0.01)
  check("play: a skipped step takes no time, as in the game", beforeTwo == 69 and played[#played] == 67)
  w.stopButton.scripts.OnClick(w.stopButton)
  -- a click right after typing only updates (the steps may have moved)
  w.input:SetText("/bow\n/dance\n/wave")
  local beforeClick = #played
  w.simRows[1].scripts.OnMouseUp(w.simRows[1], "LeftButton")
  check("play from a step: a click right after typing only updates", #played == beforeClick and w.playButton.text == "Play")
  w.input:SetText("/dance\n/wait 1\n/wave\nHi")
  ns.RefreshActionEditor()
  -- a click on a step plays from there: at once, the steps after it with their pauses
  w.simRows[2].scripts.OnMouseUp(w.simRows[2], "LeftButton")
  tick(0.01)
  check("play from a step: it runs at once", played[#played] == 67 and w.simRows[2].highlight.shown and not w.simRows[1].highlight.shown)
  tick(2)
  check("play from a step: the next one waits for you as before", w.playButton.text == "Continue" and w.simRows[3].highlight.shown)
  w.stopButton.scripts.OnClick(w.stopButton)
  local countBefore = #played
  w.simRows[3].scripts.OnMouseUp(w.simRows[3], "RightButton")
  tick(0.01)
  check("play from a step: only the left button", w.playButton.text == "Play" and #played == countBefore and not w.simRows[3].highlight.shown)
  w.simRows[3].scripts.OnMouseUp(w.simRows[3], "LeftButton")
  check("play from a step: a click on a step that waits is the go", w.bubble.shown and w.bubble.text.text:find("says: Hi", 1, true) ~= nil
      and w.playButton.text ~= "Continue" and w.simRows[3].highlight.shown and not w.simRows[2].highlight.shown)
  w.stopButton.scripts.OnClick(w.stopButton)
  w.simRows[1].scripts.OnMouseUp(w.simRows[1], "LeftButton")
  check("play from a step: the first one at once too", played[#played] == 69)
  w.stopButton.scripts.OnClick(w.stopButton)
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  w.input:SetText("/bow")
  check("play: typing stops it", played[#played] == 0 and w.playButton.text == "Play")
  w.input:SetText("/dance")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  tick(1)
  check("play: a lasting animation (dance, sitting) keeps going", played[#played] == 69)
  tick(5)
  check("play: after the end the model stands up", played[#played] == 0 and w.playButton.text == "Play")
  w.input:SetText("/wave")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  tick(2.1)
  check("play: a one-off animation at the end is not cut short", played[#played] == 67 and w.playButton.text == "Play")
  tick(1)
  check("play: and stands when it is done", played[#played] == 0)
  w.stopButton.scripts.OnClick(w.stopButton)
  check("play: Stop stands up", played[#played] == 0)
  w.input:SetText("")
  ns.RefreshActionEditor()
  check("play: nothing to play, Play is off", w.playButton.enabled == false)
  local before = #played
  SlashCmdList.CHARADES("anim 69x")
  check("play: /charades anim wants a plain number", #played == before and last():find("anim", 1, true) ~= nil)
  logBefore = #log -- (the usage line went to chat)
  -- the guide's search: each topic shows what matches, the tabs how much, Emotes lists the game's
  ns.ShowActionGuideTopic(1)
  w.guideSearch:SetText("wait")
  local tabs = w.guideTabs
  check("search: the tabs count what matches", tabs[2].text:find("Sequences (", 1, true) == 1 and tabs[2].alpha == 1
      and tabs[1].text == "Basics (0)" and tabs[1].alpha == 0.5 and #tabs == 8)
  local note
  for _, label in ipairs(w.guidePool.text) do if label.shown and label.text:find("Nothing here", 1, true) then note = label end end
  check("search: an empty topic says where to look", note ~= nil and note.text:find("Sequences", 1, true) ~= nil)
  ns.ShowActionGuideTopic(2)
  local syntaxShown = 0
  for _, label in ipairs(w.guidePool.syntax) do if label.shown then syntaxShown = syntaxShown + 1 end end
  check("search: a topic shows only what matches", syntaxShown > 0 and syntaxShown < #ns.ACTION_GUIDE[2].entries)
  w.guideSearch:SetText("dan")
  ns.ShowActionGuideTopic(7)
  local names = {}
  for _, b in ipairs(w.guidePool.emote) do if b.shown then table.insert(names, b.command) end end
  check("emotes: the tab lists the game's emotes that match", #names == 1 and names[1] == "/dance" and tabs[7].text == "Emotes (1)")
  local nameButton
  for _, b in ipairs(w.guidePool.emote) do if b.shown then nameButton = b end end
  nameButton.scripts.OnClick(nameButton)
  check("emotes: a click shows it on the model", played[#played] == 69)
  w.input:SetText("")
  for _, b in ipairs(w.guidePool.button) do if b.shown and b.example == "/dance" then b.scripts.OnClick(b) end end
  check("emotes: Insert adds it as a step", w.input.text == "/dance")
  -- Shortcuts, right of Emotes: the game's windows this client has
  w.guideSearch:SetText("map")
  ns.ShowActionGuideTopic(8)
  local mapRows = 0
  for _, label in ipairs(w.guidePool.example) do if label.shown and label.text:find("/charades open map", 1, true) then mapRows = mapRows + 1 end end
  check("shortcuts tab: lists the windows that match", mapRows == 1 and tabs[8].text == "Shortcuts (1)" and tabs[7].text == "Emotes (0)")
  w.input:SetText("")
  for _, b in ipairs(w.guidePool.button) do if b.shown and b.example == "/charades open map" then b.scripts.OnClick(b) end end
  check("shortcuts tab: Insert adds it as a step", w.input.text == "/charades open map")
  w.guideSearch:SetText("dan")
  ns.ShowActionGuideTopic(7)
  w.guideClear.scripts.OnClick(w.guideClear)
  local all = 0
  for _, b in ipairs(w.guidePool.emote) do if b.shown then all = all + 1 end end
  check("search: x clears it", w.guideSearch.text == "" and all == #ns.GetEmoteList() and tabs[7].text == "Emotes (" .. #ns.GetEmoteList() .. ")")
  -- Animated only (off by default) and the emote's voice for your race and sex
  w.guideSearch:SetText("")
  ns.ShowActionGuideTopic(7)
  local function shownEmotes() local n = 0 for _, b in ipairs(w.guidePool.emote) do if b.shown then n = n + 1 end end return n end
  local animatedCount = 0
  for _, emote in ipairs(ns.GetEmoteList()) do if ns.EmoteAnimations()[emote.token] then animatedCount = animatedCount + 1 end end
  check("emotes: Animated only is off by default", ns.db.guideAnimatedOnly == false and w.animatedOnly.shown and shownEmotes() == #ns.GetEmoteList())
  w.animatedOnly:SetChecked(true); w.animatedOnly.scripts.OnClick(w.animatedOnly)
  check("emotes: Animated only", ns.db.guideAnimatedOnly == true and shownEmotes() == animatedCount and animatedCount < #ns.GetEmoteList()
      and tabs[7].text == "Emotes (" .. animatedCount .. ")")
  w.animatedOnly:SetChecked(false); w.animatedOnly.scripts.OnClick(w.animatedOnly)
  ns.ShowActionGuideTopic(1)
  check("emotes: the filter only in the Emotes tab", not w.animatedOnly.shown)
  local realRace, realSex, realSound = UnitRace, UnitSex, PlaySound
  local sounds = {}
  UnitRace = function() return "Orc", "Orc", 2 end
  UnitSex = function() return 3 end
  local stopped = {}
  local realStop = StopSound
  PlaySound = function(kit) table.insert(sounds, kit); return true, 100 + #sounds end
  StopSound = function(handle) table.insert(stopped, handle) end
  w.input:SetText("/cheer")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  check("play: the emote's voice for your race and sex", sounds[#sounds] == ns.EMOTE_SOUNDS.forever.CHEER[2][2] and sounds[#sounds] > 0)
  w.stopButton.scripts.OnClick(w.stopButton)
  check("play: Stop ends the voice too", stopped[#stopped] == 100 + #sounds)
  -- sounds in the animation itself (claps), at their times, from your race's model
  do
    local saved = ns.EMOTE_ANIM_SOUNDS
    ns.EMOTE_ANIM_SOUNDS = { forever = { models = { [777] = { [69] = { { 4321, 0, 500 } } } }, races = { [2] = { 888, 777 } } } }
    sounds = {}
    w.input:SetText("/dance")
    ns.RefreshActionEditor()
    w.playButton.scripts.OnClick(w.playButton)
    tick(0.01)
    tick(0.01)
    local first = #sounds
    tick(0.6)
    check("play: the animation's own sounds at their times", sounds[first] == 4321 and sounds[#sounds] == 4321 and #sounds == first + 1)
    w.playButton.scripts.OnClick(w.playButton)
    tick(0.01)
    w.stopButton.scripts.OnClick(w.stopButton)
    local afterStop = #sounds
    tick(1)
    check("play: Stop drops the ones still to come", #sounds == afterStop)
    ns.EMOTE_ANIM_SOUNDS = saved
  end
  UnitRace, UnitSex, PlaySound, StopSound = realRace, realSex, realSound, realStop
  -- a search the filter hides says so
  ns.db.guideAnimatedOnly = true
  ns.ShowActionGuideTopic(7)
  w.guideSearch:SetText("joke2")
  local hiddenNote
  for _, label in ipairs(w.guidePool.text) do if label.shown and label.text:find("Animated only is on", 1, true) then hiddenNote = label end end
  check("emotes: a match hidden by Animated only is mentioned", ns.EmoteAnimations().SILLY ~= nil or hiddenNote ~= nil)
  ns.db.guideAnimatedOnly = false
  w.guideSearch:SetText("")
  w.guideSearch:SetText("joke2")
  ns.ShowActionGuideTopic(7)
  local aliasFound
  for _, b in ipairs(w.guidePool.emote) do if b.shown and b.command == "/silly" then aliasFound = true end end
  check("search: an emote's other names count too", aliasFound == true)
  check("search: a bad topic number is ignored", pcall(ns.ShowActionGuideTopic, nil) and pcall(ns.ShowActionGuideTopic, 2.5))
  w.closeButton.scripts.OnClick(w.closeButton)
  SlashCmdList.CHARADES("actions")
  check("search: a fresh open starts without it", w.guideSearch.text == "")
  ns.ShowActionGuideTopic(1)
  SlashCmdList.CHARADES("anim 115")
  check("play: /charades anim plays a number on the model", played[#played] == 115 and w.bubble.text.text:find("115", 1, true) ~= nil)
  w.closeButton.scripts.OnClick(w.closeButton)
  GetTime = realGetTime
end
check("window: nothing ran while it was open", #log == logBefore)
SecureCmdOptionParse = oldParse
