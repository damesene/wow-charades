local _, ns = ...

-- An action is what an item does when used:
--   "/dance"             emote (with its animation)
--   "/any command args"  any slash command, including other addons' commands
--   "/e waves happily"   chat commands (/s, /y, /e) send their text
--   "Hello there"        text without a slash is said aloud (/say)
--   "/bow; /wait 1; Hi"  steps separated by ";", /wait N changes the pause before the next step
--   "/dance; Hi | Hello" variants of a step, separated by "|": one is picked at random each time;
--   "(/bow; Hi) | (/wave; Hello)"  whole sequences as variants (see Variants below);
--                        "/queue (/bow; Hi) | (/wave; Hello)" queues the picked one
--   "/queue /e Hello"    the step waits until you continue the sequence (see Sequences below)
--
-- Chat text and Blizzard's secure commands (/cast, /target, ...) are protected: only a click or
-- key press on a secure button may send them, the way a macro does (see Secure.lua).

local DEFAULT_STEP_GAP = 2

-- Chat commands: the game only sends them from a click or key press, so they go through the
-- secure button like a macro (numbered channels /1 to /9 too, see IsChatCommand)
local CHAT_TYPES = {
    ["/s"] = "SAY", ["/say"] = "SAY",
    ["/y"] = "YELL", ["/yell"] = "YELL", ["/sh"] = "YELL", ["/shout"] = "YELL",
    ["/e"] = "EMOTE", ["/em"] = "EMOTE", ["/me"] = "EMOTE", ["/emote"] = "EMOTE",
    ["/p"] = "PARTY", ["/party"] = "PARTY",
    ["/g"] = "GUILD", ["/guild"] = "GUILD",
    ["/o"] = "OFFICER", ["/officer"] = "OFFICER",
    ["/ra"] = "RAID", ["/raid"] = "RAID",
    ["/rw"] = "RAID_WARNING", ["/raidwarning"] = "RAID_WARNING",
    ["/i"] = "INSTANCE_CHAT", ["/instance"] = "INSTANCE_CHAT",
    ["/bg"] = "BATTLEGROUND", ["/battleground"] = "BATTLEGROUND",
    ["/w"] = "WHISPER", ["/whisper"] = "WHISPER", ["/t"] = "WHISPER", ["/tell"] = "WHISPER", ["/send"] = "WHISPER",
    ["/r"] = "REPLY", ["/reply"] = "REPLY",
}

local function IsChatCommand(command)
    return CHAT_TYPES[command] ~= nil or string.match(command, "^/%d$") ~= nil
end

local emoteList
local emoteByCommand

-- Variants ---------------------------------------------------------------------------------
-- An action is steps separated by ";". A step may offer variants separated by "|": one of them
-- is picked at random each time ("/dance; /wait 5; Hello | Hi | Hey"). A variant in
-- parentheses that holds steps is a whole sequence ("(/bow; Hi) | (/wave; Hello)"); the picked
-- one takes the step's place. Parentheses around variants alone ("(Hi | Hello)") group them too. "\|", "\(" and "\)" are those characters inside the text.
--
-- Picking gives a "resolved" action: plain steps without any choice left. In it, literal pipes
-- and parentheses are kept as the bytes below, so resolving it again changes nothing; they turn
-- back into text only when the step is sent or shown.

local LITERAL_PIPE = "\001"
local LITERAL_OPEN, LITERAL_CLOSE = "\002", "\003"
local LITERAL_SEMICOLON = "\004" -- a ";" inside text kept in parentheses, such as "(OOC: brb; back soon)"

-- A "|" followed by one of these is the game's own code, not a separator: item and spell links
-- (|H...|h), colours (|c...|r), textures and atlases (|T...|t, |A...|a), names (|K...|k), new line
local GAME_CODES = { c = true, r = true, H = true, h = true, T = true, t = true, A = true, a = true, K = true, k = true, n = true }

-- The ")" closing the "(" at position start, or nil when it is never closed. It must end a part
-- (the text, a step or a variant ends after it), so a smiley inside does not close the group
-- early: "(/bow; Hi :)) | x". Of those, the first that balances the "(" wins, else the first
-- one ("(/bow; Hi :( ) | x").
local function MatchingParen(text, start)
    local depth, index = 0, start
    local fallback
    while index <= #text do
        local char = string.sub(text, index, index)
        if char == "\\" and string.find(string.sub(text, index + 1, index + 1), "^[|()]") then
            index = index + 2
        else
            if char == "(" then
                depth = depth + 1
            elseif char == ")" then
                depth = depth - 1
                local following = string.sub(text, index + 1)
                if string.find(following, "^%s*$") or string.find(following, "^%s*;")
                    or (string.find(following, "^%s*|") and not string.find(following, "^%s*|[crHhTtAaKkn]")) then
                    if depth <= 0 then
                        return index
                    end
                    fallback = fallback or index
                end
            end
            index = index + 1
        end
    end
    return fallback
end

-- Splits on ";" (separator ";") or on variant pipes (separator "|") at the top level: a "(" at
-- the start of a part opens a group that is kept whole. Edit boxes return a typed "|" doubled,
-- so "||" and a lone "|" both separate variants; "\|" (typed "\||") and the game's codes do not.
-- With seps (a table), variants keep their text exactly as written and seps gets each separator.
local function SplitTop(text, separator, seps)
    local parts, current = {}, {}
    local atStart = true
    local function Flush(sep)
        if seps and sep then
            table.insert(seps, sep)
        end
        table.insert(parts, table.concat(current))
        current = {}
        atStart = true
    end
    local index, length = 1, #text
    while index <= length do
        local char = string.sub(text, index, index)
        local nextChar = string.sub(text, index + 1, index + 1)
        -- "/queue (...) | (...)" queues the whole step: a group may follow it, with or without a space
        local afterQueue = char == "(" and not atStart and string.lower(strtrim(table.concat(current))) == "/queue"
        local close = (atStart or afterQueue) and char == "(" and MatchingParen(text, index)
        if close then
            table.insert(current, string.sub(text, index, close))
            index = close + 1
            atStart = false
        elseif char == "\\" and (nextChar == "|" or nextChar == "(" or nextChar == ")") then
            local escaped = string.sub(text, index, index + 1)
            index = index + 2
            -- a typed "\|" comes back as "\||"; steps keep it as written, variants drop the double
            if nextChar == "|" and string.sub(text, index, index) == "|" then
                index = index + 1
                if separator == ";" or seps then
                    escaped = "\\||"
                end
            end
            table.insert(current, escaped)
            atStart = false
        elseif separator == ";" and char == ";" then
            Flush()
            index = index + 1
        elseif separator == ";" and char == "|" and not GAME_CODES[nextChar] then
            -- a variant separator: the next variant may start with a group
            if nextChar == "|" then
                table.insert(current, "||")
                index = index + 2
            else
                table.insert(current, "|")
                index = index + 1
            end
            atStart = true
        elseif separator == "|" and char == "|" and nextChar == "|" then
            Flush("||")
            index = index + 2
        elseif separator == "|" and char == "|" and GAME_CODES[nextChar] then
            table.insert(current, "|" .. nextChar)
            index = index + 2
            atStart = false
        elseif separator == "|" and char == "|" then
            Flush("|")
            index = index + 1
        else
            table.insert(current, char)
            if string.match(char, "%s") then
                if not atStart and string.lower(strtrim(table.concat(current))) == "/queue" then
                    atStart = true
                end
            else
                atStart = false
            end
            index = index + 1
        end
    end
    Flush()
    return parts
end

-- Text of a variant as it stays in a resolved action: escapes and plain parentheses become the
-- literal bytes
local function Literal(text)
    text = string.gsub(text, "\\|", LITERAL_PIPE)
    text = string.gsub(text, "\\%(", LITERAL_OPEN)
    text = string.gsub(text, "\\%)", LITERAL_CLOSE)
    text = string.gsub(text, "%(", LITERAL_OPEN)
    text = string.gsub(text, "%)", LITERAL_CLOSE)
    text = string.gsub(text, ";", LITERAL_SEMICOLON)
    return text
end

-- { steps } where a step is { variants } and a variant is { text = ... } or { group = { steps } }
local Parse

local function ParseVariants(rawStep)
    local variants = {}
    local rawVariants = {}
    for _, rawVariant in ipairs(SplitTop(rawStep, "|")) do
        if strtrim(rawVariant) ~= "" then
            table.insert(rawVariants, strtrim(rawVariant))
        end
    end
    for _, text in ipairs(rawVariants) do
        local inner = string.sub(text, 1, 1) == "(" and MatchingParen(text, 1) == #text and string.sub(text, 2, -2)
        -- A group holds variants, a command ("(/bow) | (/wave; Hi)"), or steps when it is one
        -- of several variants or any of them is a command ("/bow; (/wave; Hi)"). Text in
        -- parentheses on its own stays text: "(waves)", "(OOC: brb; back soon)".
        local innerSteps = inner and SplitTop(inner, ";")
        local hasVariants = inner and #SplitTop(inner, "|") > 1
        local hasCommand = false
        for _, step in ipairs(innerSteps or {}) do
            if string.find(step, "^%s*/") then
                hasCommand = true
            end
        end
        local hasSteps = inner and #innerSteps > 1 and (#rawVariants > 1 or hasCommand)
        if hasVariants or hasCommand or hasSteps then
            table.insert(variants, { group = Parse(inner) })
        else
            table.insert(variants, { text = Literal(text) })
        end
    end
    return variants
end

local function HasGroup(variants)
    for _, variant in ipairs(variants) do
        if variant.group then
            return true
        end
    end
    return false
end

-- { steps } where a step is { variants } and a variant is { text = ... } or { group = { steps } };
-- a step with queued = true was "/queue (...) | (...)": the picked variant waits for you
function Parse(action)
    local steps = {}
    for _, rawStep in ipairs(SplitTop(action or "", ";")) do
        local variants = ParseVariants(rawStep)
        local queuedStep = string.match(rawStep, "^%s*/[Qq][Uu][Ee][Uu][Ee]%s*(%(.*)$")
        if queuedStep then
            local queuedVariants = ParseVariants(queuedStep)
            if HasGroup(queuedVariants) then
                variants = queuedVariants
                variants.queued = true
            end
        end
        if #variants > 0 then
            table.insert(steps, variants)
        end
    end
    return steps
end

-- The plain steps when each step takes the variant pick(count) chooses
local function Resolve(steps, pick, out)
    out = out or {}
    for _, variants in ipairs(steps) do
        local chosen = variants[pick(#variants)]
        local first = #out + 1
        if chosen.group then
            Resolve(chosen.group, pick, out)
        else
            table.insert(out, chosen.text)
        end
        if variants.queued then
            -- the first step that is not a pause waits for you
            while out[first] and string.match(out[first], "^/wait%s+[%d%.]+$") do
                first = first + 1
            end
            if out[first] then
                out[first] = "/queue " .. out[first]
            end
        end
    end
    return out
end

local function CountChoices(steps)
    local total = 1
    for _, variants in ipairs(steps) do
        local options = 0
        for _, variant in ipairs(variants) do
            options = options + (variant.group and CountChoices(variant.group) or 1)
        end
        total = total * options
    end
    return total
end

local function EachText(steps, fn)
    for _, variants in ipairs(steps) do
        for _, variant in ipairs(variants) do
            if variant.group then
                if EachText(variant.group, fn) then
                    return true
                end
            elseif fn(variant.text) then
                return true
            end
        end
    end
    return false
end

-- Text as it is sent: literal pipes doubled (the way the chat box sends a typed one) and
-- literal parentheses back
local function WithPipes(text)
    text = string.gsub(text, LITERAL_PIPE, "||")
    text = string.gsub(text, LITERAL_OPEN, "(")
    text = string.gsub(text, LITERAL_CLOSE, ")")
    text = string.gsub(text, LITERAL_SEMICOLON, ";")
    return text
end

-- A step as text a font string shows as written: literal and stray pipes appear as "|", the
-- game's codes (links, colours) work as in chat
function ns.DisplayStep(text)
    local parts = {}
    local index, length = 1, #text
    while index <= length do
        local char = string.sub(text, index, index)
        local nextChar = string.sub(text, index + 1, index + 1)
        if char == LITERAL_PIPE then
            table.insert(parts, "||")
        elseif char == LITERAL_OPEN then
            table.insert(parts, "(")
        elseif char == LITERAL_CLOSE then
            table.insert(parts, ")")
        elseif char == LITERAL_SEMICOLON then
            table.insert(parts, ";")
        elseif char == "|" and GAME_CODES[nextChar] then
            table.insert(parts, "|" .. nextChar)
            index = index + 1
        elseif char == "|" then
            table.insert(parts, "||")
        else
            table.insert(parts, char)
        end
        index = index + 1
    end
    return table.concat(parts)
end

-- How many different ways the action can come out (1 without variants)
function ns.VariantCount(action)
    return CountChoices(Parse(action))
end

-- The action with every step taking its first variant
function ns.FirstVariant(action)
    return table.concat(Resolve(Parse(action), function() return 1 end), "; ")
end

-- The action with a variant picked at random for every step. Picking a picked action again
-- gives the same action.
function ns.PickVariant(action)
    return table.concat(Resolve(Parse(action), function(count) return math.random(count) end), "; ")
end

-- The variants of a step exactly as written (groups kept whole) and the separators between them
-- (each separator with the spaces around it, so joining them gives the step back exactly)
function ns.SplitVariants(step)
    local seps = {}
    local variants = SplitTop(step or "", "|", seps)
    for index, variant in ipairs(variants) do
        local before, text, after = string.match(variant, "^(%s*)(.-)(%s*)$")
        variants[index] = text
        if index > 1 then
            seps[index - 1] = seps[index - 1] .. before
        end
        if index < #variants then
            seps[index] = after .. seps[index]
        end
    end
    return variants, seps
end

ns.MatchingParen = MatchingParen

-- The text inside a variant's parentheses when they make it a sequence of several steps, else nil
function ns.GroupInner(variant)
    if string.sub(variant, 1, 1) == "(" and MatchingParen(variant, 1) == #variant then
        local inner = string.sub(variant, 2, -2)
        if #ns.SplitSteps(inner) > 1 then
            return inner
        end
    end
    return nil
end

-- The top-level steps of an action as written (groups kept whole), for showing them one per line
function ns.SplitSteps(action)
    local steps = {}
    for _, part in ipairs(SplitTop(action or "", ";")) do
        local step = strtrim(part)
        if step ~= "" then
            table.insert(steps, step)
        end
    end
    return steps
end

-- The client defines every emote as EMOTE<n>_TOKEN with its commands in EMOTE<n>_CMD1..4
local function BuildEmoteList()
    emoteList = {}
    emoteByCommand = {}
    local listed = {}
    for index = 1, 1000 do
        local token = _G["EMOTE" .. index .. "_TOKEN"]
        if type(token) == "string" then
            local aliases = {}
            for commandIndex = 1, 4 do
                local command = _G["EMOTE" .. index .. "_CMD" .. commandIndex]
                if type(command) == "string" then
                    command = string.lower(command)
                    -- Some clients define the same command under two tokens: the first one wins
                    if not emoteByCommand[command] then
                        emoteByCommand[command] = token
                    end
                    table.insert(aliases, command)
                end
            end
            local primary = _G["EMOTE" .. index .. "_CMD1"]
            if type(primary) == "string" and not listed[string.lower(primary)] then
                primary = string.lower(primary)
                listed[primary] = true
                table.insert(emoteList, { token = token, command = primary, aliases = aliases })
            end
        end
    end

    -- Fallback when the client does not expose the list: at least the built-in emotes
    if #emoteList == 0 then
        for _, category in ipairs(ns.DefaultCategories) do
            for _, item in ipairs(category.items) do
                local command = string.lower(item.action)
                if not emoteByCommand[command] then
                    local token = string.upper(string.sub(command, 2))
                    emoteByCommand[command] = token
                    table.insert(emoteList, { token = token, command = command, aliases = { command } })
                end
            end
        end
    end

    table.sort(emoteList, function(a, b) return a.command < b.command end)
end

function ns.GetEmoteList()
    if not emoteList then
        BuildEmoteList()
    end
    return emoteList
end

local function EmoteTokenFor(command)
    if not emoteByCommand then
        BuildEmoteList()
    end
    return emoteByCommand[command]
end

local function ListHasCommand(list, command)
    if type(list) ~= "table" then
        return false
    end
    for key in pairs(list) do
        local index = 1
        while true do
            local alias = _G["SLASH_" .. key .. index]
            if not alias then
                break
            end
            if string.lower(alias) == command then
                return true, key
            end
            index = index + 1
        end
    end
    return false
end

-- "/queue <step>": the step always waits for you; returns the step, or nil
local function QueuedStep(step)
    local inner = string.match(step, "^/[Qq][Uu][Ee][Uu][Ee]%s+(.+)$")
    return inner and strtrim(inner) or nil
end

-- Steps that only a secure click may send: chat text and Blizzard's secure commands
local function NeedsSecure(step)
    step = QueuedStep(step) or step
    if string.match(step, "^/wait%s+[%d%.]+$") then
        return false
    end
    if not string.find(step, "^/") then
        return true
    end
    local command = string.lower(string.match(step, "^(%S+)"))
    if IsChatCommand(command) then
        return true
    end
    return (ListHasCommand(SecureCmdList, command))
end

-- The step as a macro line; text without a slash is said aloud
local function MacroLine(step)
    step = QueuedStep(step) or step
    if not string.find(step, "^/") then
        return "/s " .. WithPipes(step)
    end
    local command, rest = string.match(step, "^(%S+)%s*(.-)$")
    if IsChatCommand(string.lower(command)) and rest == "" then
        return nil -- nothing to say
    end
    return WithPipes(step)
end

-- Lets the chat box handle the command exactly as if it was typed
local function SendViaChatBox(text)
    if not (ChatEdit_ChooseBoxForSend and ChatEdit_SendText) then
        return false
    end
    local editBox = ChatEdit_ChooseBoxForSend()
    if not editBox then
        return false
    end
    editBox:SetText(text)
    ChatEdit_SendText(editBox, 0)
    return true
end

local function ExecuteStep(step)
    step = WithPipes(step)
    local command, rest = string.match(step, "^(%S+)%s*(.-)$")
    command = string.lower(command)

    local token = EmoteTokenFor(command)
    if token then
        DoEmote(token)
        return
    end

    if SendViaChatBox(step) then
        return
    end

    local found, key = ListHasCommand(SlashCmdList, command)
    if found then
        SlashCmdList[key](rest, DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
        return
    end

    ns.Print("unknown command: " .. command)
end

-- The macro a secure button runs for one variant (see ns.PickVariant): its chat text and
-- secure commands, in order. nil when it has none, so it can run without a secure button.
function ns.SecureMacroFor(variant)
    local lines = {}
    for _, step in ipairs(ns.SplitSteps(variant)) do
        if NeedsSecure(step) then
            local line = MacroLine(step)
            if line then
                table.insert(lines, line)
            end
        end
    end
    if #lines == 0 then
        return nil
    end
    return table.concat(lines, "\n")
end

-- True when any variant of any step has chat text or secure commands
function ns.HasProtectedSteps(action)
    return EachText(Parse(action), function(text)
        return NeedsSecure(text) and MacroLine(text) ~= nil
    end)
end

-- Sequences --------------------------------------------------------------------------------
-- A running action is a sequence of steps. Emotes and other commands run on their own, after
-- their pause. Chat text and secure commands need a click or key press: the ones at the very
-- start go with the click that starts the action; later ones wait in the sequence until you
-- continue it (Continue in the sequence panel, its key, or using the same action again).
-- "/queue <step>" always waits for you, even when it could run on its own.
--
-- step.status: "pending", "waiting" (its pause runs), "ready" (waits for you), "done"

ns.CONTINUED = {} -- passed instead of a variant when a secure click continued the sequence
ns.CONTINUE_FAILED = {} -- the same click, but the game did not run its macro: the step keeps waiting

local sequence

local function Changed()
    if ns.OnSequenceChanged then
        ns.OnSequenceChanged()
    end
end

local function ParseSteps(variant)
    local steps = {}
    local gap
    for _, text in ipairs(ns.SplitSteps(variant)) do
        local wait = string.match(text, "^/wait%s+([%d%.]+)$")
        if wait then
            gap = tonumber(wait)
        else
            local inner = QueuedStep(text)
            local delay = gap or (#steps == 0 and 0 or DEFAULT_STEP_GAP)
            gap = nil
            table.insert(steps, {
                text = inner or text,
                delay = delay,
                protected = NeedsSecure(text),
                queued = inner ~= nil,
                status = "pending",
            })
        end
    end
    return steps
end

-- The steps at the very start (no pause before them, not queued)
local function ImmediateSteps(steps)
    local list = {}
    for _, step in ipairs(steps) do
        if step.delay > 0 or step.queued then
            break
        end
        table.insert(list, step)
    end
    return list
end

-- The macro for the click that starts this variant: its chat text and secure commands at the
-- very start. nil when there are none.
function ns.StartMacro(variant)
    local lines = {}
    for _, step in ipairs(ImmediateSteps(ParseSteps(variant))) do
        if step.protected then
            local line = MacroLine(step.text)
            if line then
                table.insert(lines, line)
            end
        end
    end
    if #lines == 0 then
        return nil
    end
    return table.concat(lines, "\n")
end

local function CurrentStep()
    return sequence and not sequence.done and sequence.steps[sequence.index] or nil
end

local function NeedsYou(step)
    return step.queued or step.protected
end

-- The sequence of this action waits for you, now or after the pause that runs
function ns.IsWaitingFor(action)
    local step = CurrentStep()
    return step ~= nil and sequence.action == action
        and (step.status == "ready" or (step.status == "waiting" and NeedsYou(step)))
end

-- The macro for a click that continues the sequence: the current step, when it is chat text or
-- a secure command
function ns.ContinueMacro()
    local step = CurrentStep()
    if step and step.protected then
        return MacroLine(step.text)
    end
    return nil
end

function ns.GetSequence()
    return sequence
end

local function PlayReadySound()
    if ns.db.sequenceSound and PlaySound then
        -- A soft click, the same as ticking a checkbox in the options
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856, "SFX")
    end
end

local function Advance()
    while sequence and not sequence.done do
        local step = sequence.steps[sequence.index]
        if not step then
            sequence.done = true
            sequence.finishedAt = GetTime()
        elseif step.status == "done" then
            sequence.index = sequence.index + 1
        elseif step.status == "waiting" then
            break -- its timer runs
        elseif step.status == "pending" and step.delay > 0 then
            step.status = "waiting"
            step.dueAt = GetTime() + step.delay
            local current = sequence
            sequence.timer = C_Timer.NewTimer(step.delay, function()
                if sequence ~= current or step.status ~= "waiting" then
                    return
                end
                sequence.timer = nil
                step.delay = 0
                step.status = "pending"
                Advance()
            end)
            break
        elseif NeedsYou(step) then
            if step.status ~= "ready" then
                step.status = "ready"
                step.note = step.protected and InCombatLockdown() and "after combat" or nil
                PlayReadySound()
            end
            break
        else
            ExecuteStep(step.text)
            step.status = "done"
            sequence.index = sequence.index + 1
        end
    end
    Changed()
end

function ns.CancelSequence()
    if not sequence then
        return
    end
    if sequence.timer then
        sequence.timer:Cancel()
    end
    sequence = nil
    Changed()
end

-- clicked: a secure click started it and sent the chat text at the very start
local function StartSequence(action, variant, clicked)
    if sequence and sequence.timer then
        sequence.timer:Cancel()
    end
    local steps = ParseSteps(variant)
    if clicked then
        for _, step in ipairs(ImmediateSteps(steps)) do
            if step.protected then
                step.status = "done"
            end
        end
    end
    sequence = { action = action, variant = variant, steps = steps, index = 1 }
    Advance()
end

-- Runs the current step now (skipping what is left of its pause). sent: a secure click sent it
-- when it is chat text or a secure command.
function ns.ContinueSequence(sent)
    local step = CurrentStep()
    if not step then
        return
    end
    if sequence.timer then
        sequence.timer:Cancel()
        sequence.timer = nil
    end
    if step.protected and not sent then
        step.status = "ready"
        step.delay = 0
        step.note = InCombatLockdown() and "after combat" or "needs a click or key"
        Changed()
        return
    end
    if not step.protected then
        ExecuteStep(step.text)
    end
    step.status = "done"
    step.note = nil
    sequence.index = sequence.index + 1
    Advance()
end

-- Combat starts (true) or ends (false): chat text waiting for you can only be sent outside combat
function ns.RefreshSequence(inCombat)
    local step = CurrentStep()
    if step and step.status == "ready" and step.protected then
        step.note = inCombat and "after combat" or nil
    end
    Changed()
end

-- secureVariant: the variant a secure click picked (it sent the chat text at the very start),
-- ns.CONTINUED when a secure click continued the sequence, nil without a secure click.
-- notRecent: do not remember it in Recent (trying an action in the editor)
function ns.RunAction(action, secureVariant, notRecent)
    if secureVariant == ns.CONTINUED or secureVariant == ns.CONTINUE_FAILED then
        ns.ContinueSequence(secureVariant == ns.CONTINUED)
        return
    end
    -- Using the action again while its sequence waits for you continues it
    if secureVariant == nil and ns.IsWaitingFor(action) then
        ns.ContinueSequence(false)
        return
    end
    if not notRecent then
        ns.RecordRecent(action)
    end
    -- A table: the variant the click picked, but the game did not run its macro, so its chat
    -- text waits in the sequence instead of counting as sent
    local clicked = type(secureVariant) == "string"
    local variant = clicked and secureVariant or (type(secureVariant) == "table" and secureVariant.variant) or ns.PickVariant(action)
    StartSequence(action, variant, clicked)
end

-- Used by the menu: runs the action and hides the menu when "hide after use" is on
function ns.PerformAction(action, secureVariant)
    ns.RunAction(action, secureVariant)
    if ns.db.hideAfterUse and ns.panel then
        ns.panel:Hide()
    end
end

-- Key bindings; out of combat the Continue key clicks a secure button instead (Secure.lua)
function Charades_ContinueSequence()
    ns.ContinueSequence(false)
end

function Charades_CancelSequence()
    ns.CancelSequence()
end

-- Without a secure button for its key (in combat, or nothing protected in it)
function Charades_RunFavorite(index)
    local action = ns.data and ns.data.favorites[index]
    if action then
        ns.RunAction(action)
    end
end
