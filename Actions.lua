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
--   "[exists] /e waves at %t | /wave"  macro conditions pick a variant (see Conditions below)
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
    -- Neither client has a battleground chat type any more: it is instance chat
    ["/bg"] = "INSTANCE_CHAT", ["/battleground"] = "INSTANCE_CHAT",
    ["/w"] = "WHISPER", ["/whisper"] = "WHISPER", ["/t"] = "WHISPER", ["/tell"] = "WHISPER", ["/send"] = "WHISPER",
    ["/r"] = "REPLY", ["/reply"] = "REPLY",
}

local function IsChatCommand(command)
    return CHAT_TYPES[command] ~= nil or string.match(command, "^/%d$") ~= nil
end

-- The chat type a chat command sends ("/p" -> "PARTY"; numbered channels -> "CHANNEL"; a reply
-- is a whisper)
local function ChatTypeOf(command)
    local chatType = CHAT_TYPES[command] or (string.match(command, "^/%d$") and "CHANNEL") or nil
    return chatType == "REPLY" and "WHISPER" or chatType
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
local LITERAL_BRACKET = "\005" -- "\[": a "[" that never starts conditions

-- A "|" followed by one of these is the game's own code, not a separator: item and spell links
-- (|H...|h), colours (|c...|r), textures and atlases (|T...|t, |A...|a), names (|K...|k), new line
local GAME_CODES = { c = true, r = true, H = true, h = true, T = true, t = true, A = true, a = true, K = true, k = true, n = true }

-- Conditions -------------------------------------------------------------------------------
-- A variant, a step or a group may start with macro conditions in brackets, written the way
-- macros write them: "[exists] /e waves at %t | /wave". "," is "and", "[a][b]" is "or", "no"
-- in front negates, "@unit" asks about another unit. Variants whose conditions hold win over
-- variants without conditions (the fallback); among equals one is picked at random. A step
-- whose variants all fail and that has no fallback is skipped.
--
-- Brackets count as conditions only when every condition in them is one the game knows, so
-- text such as "[OOC] brb" stays text; "\[" is always a "[" of the text.
--
-- The game evaluates them (SecureCmdOptionParse), except "mod": Charades checks the modifier
-- keys held when the action was used, since a later step comes after you let go of them.
-- Charades adds conditions macros do not have, about you (whatever "@unit" says): "drawn" (a
-- weapon in hand) and "item:6256" (that item equipped; "/" between items is "or").

local KNOWN_CONDITIONS = {}
for name in string.gmatch([[
actionbar bar bonusbar btn button canexitvehicle channeling channel combat cursor dead equipped worn
exists extrabar flyable advflyable flying form stance group harm help indoors known mod modifier mounted
outdoors overridebar party pet petbattle possessbar pvptalent raid resting shapeshift spec stealth
swimming talent unithasvehicleui vehicleui
]], "%S+") do
    KNOWN_CONDITIONS[name] = true
end

-- Conditions of Charades (1.3): true when they take an argument ("item:6256"), false when they
-- take none ("drawn")
local OWN_CONDITIONS = { drawn = false, item = true }

local UNITS = {}
for unit in string.gmatch("player target focus mouseover pet vehicle none cursor npc softenemy softfriend softinteract softtarget anyenemy anyfriend anyinteract", "%S+") do
    UNITS[unit] = true
end

-- A unit the game knows ("focus", "party2", "targettarget"), so "[@Thrall] For the Horde!" stays text
local function IsUnit(unit)
    unit = string.lower(strtrim(unit))
    while #unit > 6 and string.sub(unit, -6) == "target" do
        unit = string.sub(unit, 1, -7)
    end
    return UNITS[unit] or string.find(unit, "^party%d$") or string.find(unit, "^partypet%d$")
        or string.find(unit, "^raid%d%d?$") or string.find(unit, "^raidpet%d%d?$") or string.find(unit, "^arena%d$") or string.find(unit, "^arenapet%d$")
        or string.find(unit, "^boss%d$") or string.find(unit, "^nameplate%d%d?$") or false
end

-- legacy: as 1.2 read it, before the conditions of Charades existed
local function IsKnownCondition(part, legacy)
    part = strtrim(part)
    if part == "" then
        return true -- "[]" always holds, as in macros
    end
    local lower = string.lower(part)
    local unit = string.sub(part, 1, 1) == "@" and string.sub(part, 2) or string.match(lower, "^target%s*=%s*(.*)$")
    if unit then
        return IsUnit(unit) and true or false
    end
    local name, rest = string.match(lower, "^(%a+)(.*)$")
    if not name or (rest ~= "" and not string.find(rest, "^%s*:")) then
        return false
    end
    local own = OWN_CONDITIONS[name]
    if own == nil and string.sub(name, 1, 2) == "no" then
        own = OWN_CONDITIONS[string.sub(name, 3)]
    end
    if own ~= nil then
        if legacy then
            return false
        end
        -- "item" needs its item, "drawn" takes nothing: "[Item] for sale" stays text
        local hasArgument = strtrim(string.match(rest, "^%s*:(.*)$") or "") ~= ""
        return own == hasArgument
    end
    return KNOWN_CONDITIONS[name] or (string.sub(name, 1, 2) == "no" and KNOWN_CONDITIONS[string.sub(name, 3)]) or false
end

-- The position of the last character of the conditions starting at start ("[exists][combat] "
-- with the spaces after them), or nil when no conditions start there. legacy: as 1.2 read them.
local function ConditionEnd(text, start, legacy)
    local index, found = start, false
    -- "[exists] [OOC] brb": the conditions end where a bracket of text starts
    local function Stop()
        return found and index - 1 or nil
    end
    while string.sub(text, index, index) == "[" do
        local close = string.find(text, "]", index + 1, true)
        if not close then
            return Stop()
        end
        local inside = string.sub(text, index + 1, close - 1)
        if string.find(inside, "[%[|;]") then
            return Stop()
        end
        for part in string.gmatch(inside .. ",", "([^,]*),") do
            if not IsKnownCondition(part, legacy) then
                return Stop()
            end
        end
        found = true
        local _, spaces = string.find(text, "^%s*", close + 1)
        index = spaces + 1
    end
    return found and index - 1 or nil
end

-- text without the conditions at its start, and those conditions (nil without any)
local function TakeConditions(text)
    local last = ConditionEnd(text, 1)
    if not last then
        return text, nil
    end
    return strtrim(string.sub(text, last + 1)), strtrim(string.sub(text, 1, last))
end

-- "/queue" as written so far, with conditions before or right after it allowed
local function IsQueueWord(text)
    text = TakeConditions(strtrim(text))
    local rest = string.match(string.lower(text), "^/queue(.*)$")
    if not rest then
        return false
    end
    rest = strtrim(rest)
    return rest == "" or ConditionEnd(rest, 1) == #rest
end

-- Modifier keys -----------------------------------------------------------------------------

local MODIFIER_KEYS = { "lshift", "rshift", "lctrl", "rctrl", "lalt", "ralt", "shift", "ctrl", "alt" }

local function KeyDown(fn)
    return fn and fn() and true or false
end

-- The modifier keys held now
function ns.SnapshotModifiers()
    return {
        shift = KeyDown(IsShiftKeyDown), ctrl = KeyDown(IsControlKeyDown), alt = KeyDown(IsAltKeyDown),
        lshift = KeyDown(IsLeftShiftKeyDown), rshift = KeyDown(IsRightShiftKeyDown),
        lctrl = KeyDown(IsLeftControlKeyDown), rctrl = KeyDown(IsRightControlKeyDown),
        lalt = KeyDown(IsLeftAltKeyDown), ralt = KeyDown(IsRightAltKeyDown),
    }
end

-- "mod" / "mod:shift" / "mod:shift/ctrl" (either) / "mod:altshift" (both) against the keys held
local function ModifierHolds(arg, mods)
    if not arg or arg == "" then
        return mods.shift or mods.ctrl or mods.alt
    end
    for option in string.gmatch(arg, "[^/]+") do
        local rest = string.lower(strtrim(option))
        local holds = rest ~= ""
        while rest ~= "" do
            local matched
            for _, key in ipairs(MODIFIER_KEYS) do
                if string.sub(rest, 1, #key) == key then
                    matched = key
                    break
                end
            end
            if not matched then
                -- A modifier the game names, such as SELFCAST: asked now, the way macros ask it
                -- (the Edit action window's simulation answers from the keys it took instead)
                local ask = mods.modifiedClick or IsModifiedClick
                holds = ask and ask(string.upper(strtrim(option))) and true or false
                break
            end
            holds = holds and mods[matched]
            rest = string.sub(rest, #matched + 1)
        end
        if holds then
            return true
        end
    end
    return false
end

-- A weapon in your hand (1: sheathed, 2: melee weapon drawn, 3: ranged weapon drawn)
local function WeaponDrawn()
    local state = GetSheathState and GetSheathState()
    return type(state) == "number" and state > 1
end

-- "item:6256" / "item:6256/6365" (either) / "item:Fishing Pole": that item is equipped
local function ItemEquipped(arg)
    local isEquipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
    if not isEquipped then
        return false
    end
    for option in string.gmatch(arg, "[^/]+") do
        option = strtrim(option)
        if option ~= "" and isEquipped(tonumber(option) or option) then
            return true
        end
    end
    return false
end

-- A condition Charades checks itself: its name ("mod", "drawn", "item"), whether it is negated
-- and its argument; nil for one the game checks
local function OwnCondition(part)
    local name = string.match(string.lower(part), "^(%a+)")
    if not name then
        return nil
    end
    local negated = false
    if OWN_CONDITIONS[name] == nil and name ~= "mod" and name ~= "modifier" and string.sub(name, 1, 2) == "no" then
        negated = true
        name = string.sub(name, 3)
    end
    if name == "modifier" then
        name = "mod"
    end
    if name ~= "mod" and name ~= "drawn" and name ~= "item" then
        return nil
    end
    local _, colon = string.find(part, ":", 1, true)
    local arg = colon and strtrim(string.sub(part, colon + 1)) or ""
    return name, negated, arg
end

-- A condition Charades checks itself: whether it holds, or nil for one the game checks
local function OwnHolds(part, mods)
    local name, negated, arg = OwnCondition(part)
    if not name then
        return nil
    end
    local holds
    -- In combat as the secure runner has them: their value when combat started (nil: not loaded)
    local frozen
    if name ~= "mod" and ns.CombatCore then
        frozen = ns.CombatCore.Frozen(name .. (arg ~= "" and (":" .. arg) or ""))
    end
    if frozen ~= nil then
        holds = frozen
    elseif name == "mod" then
        holds = ModifierHolds(arg, mods)
    elseif name == "drawn" then
        holds = WeaponDrawn()
    elseif name == "item" then
        holds = ItemEquipped(arg)
    else
        return nil
    end
    if negated then
        holds = not holds
    end
    return holds and true or false
end

-- One "[...]": every condition in it holds
local function BracketHolds(inside, mods)
    local others = {}
    for part in string.gmatch(inside .. ",", "([^,]*),") do
        part = strtrim(part)
        local own
        if part ~= "" then
            own = OwnHolds(part, mods)
        end
        if own == false then
            return false
        elseif own == true then
            -- checked
        elseif part ~= "" then
            table.insert(others, part)
        end
    end
    if #others == 0 then
        return true
    end
    if not SecureCmdOptionParse then
        return false
    end
    return SecureCmdOptionParse("[" .. table.concat(others, ",") .. "] 1") == "1"
end

-- Conditions as written ("[a,b][c]"): any bracket holds
local function ConditionsHold(conditions, mods)
    for inside in string.gmatch(conditions, "%[([^%]]*)%]") do
        if BracketHolds(inside, mods) then
            return true
        end
    end
    return false
end

-- A variant's conditions (a list: "/queue" may add its own) all hold
local function VariantHolds(variant, mods)
    for _, conditions in ipairs(variant.conditions or {}) do
        if not ConditionsHold(conditions, mods) then
            return false
        end
    end
    return true
end

-- The variants that may be picked: those whose conditions hold, else those without conditions
local function Eligible(variants, mods)
    local matched, fallback = {}, {}
    for index, variant in ipairs(variants) do
        if variant.conditions then
            if VariantHolds(variant, mods) then
                table.insert(matched, index)
            end
        else
            table.insert(fallback, index)
        end
    end
    return #matched > 0 and matched or fallback
end

-- A step offers a choice: several variants, or conditions
local function IsChoice(variants)
    return #variants > 1 or variants[1].conditions ~= nil
end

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
-- With escape true, every "[" that would start conditions gets a "\\" in front (see
-- ns.EscapeConditions); with escape "new", only a "[" that 1.2 read as text (ns.EscapeNewConditions).
-- A part written so far is checked for "/queue" (with conditions) only while it has at most this
-- many pieces (characters, or a group or conditions kept whole), so long text is not searched
-- for it again and again (that would make splitting slow on long actions)
local QUEUE_WORD_MAX = 200
local SplitTop
function SplitTop(text, separator, seps, escape)
    local parts, current = {}, {}
    local atStart = true
    -- Where the variant being read starts in current: "/queue" counts from there, as in Parse
    -- ("/wave | /queue [exists] x")
    local variantStart = 1
    local function Flush(sep)
        if seps and sep then
            table.insert(seps, sep)
        end
        table.insert(parts, table.concat(current))
        current = {}
        variantStart = 1
        atStart = true
    end
    -- The variant so far is "/queue" (with conditions): what follows may be a group or conditions
    local function AfterQueueWord()
        return #current - variantStart < QUEUE_WORD_MAX and IsQueueWord(table.concat(current, "", variantStart))
    end
    local index, length = 1, #text
    while index <= length do
        local char = string.sub(text, index, index)
        local nextChar = string.sub(text, index + 1, index + 1)
        -- "/queue (...) | (...)" queues the whole step: a group may follow it, with or without a space
        local afterQueue = char == "(" and not atStart and AfterQueueWord()
        local close = (atStart or afterQueue) and char == "(" and MatchingParen(text, index)
        -- Conditions at the start of a part: a group may still follow them
        -- (or right after "/queue": "/queue[exists] (/bow; Hi)")
        local conditionsEnd = char == "[" and (atStart or AfterQueueWord()) and ConditionEnd(text, index)
        -- escape "new": only where 1.2 read less as conditions (it stopped at oldEnd, or found none)
        local oldEnd = conditionsEnd and escape == "new" and ConditionEnd(text, index, true)
        if conditionsEnd and escape == "new" and oldEnd ~= conditionsEnd then
            if oldEnd then
                table.insert(current, string.sub(text, index, oldEnd))
            end
            -- 1.2 read on from here as text. Right after "/queue" ("/queue[drawn] x") a space
            -- keeps the "/queue": 1.2 read it as "/queue [drawn] x"
            if not oldEnd and not atStart then
                table.insert(current, " ")
            end
            table.insert(current, "\\")
            index = (oldEnd or index - 1) + 1
            atStart = false
        elseif conditionsEnd then
            table.insert(current, (escape == true and "\\" or "") .. string.sub(text, index, conditionsEnd))
            index = conditionsEnd + 1
            if escape == true then
                atStart = false
            end
        elseif close then
            if escape then
                table.insert(current, "(" .. table.concat(SplitTop(string.sub(text, index + 1, close - 1), ";", nil, escape), ";") .. ")")
            else
                table.insert(current, string.sub(text, index, close))
            end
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
            variantStart = #current + 1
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
                if not atStart and AfterQueueWord() then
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
    text = string.gsub(text, "\\%[", LITERAL_BRACKET)
    text = string.gsub(text, "\\%(", LITERAL_OPEN)
    text = string.gsub(text, "\\%)", LITERAL_CLOSE)
    text = string.gsub(text, "%(", LITERAL_OPEN)
    text = string.gsub(text, "%)", LITERAL_CLOSE)
    text = string.gsub(text, ";", LITERAL_SEMICOLON)
    return text
end

-- { steps } where a step is { variants } and a variant is { text = ... } or { group = { steps } }
local Parse

-- A variant's text without its conditions, and the list of those conditions (nil without any):
-- "[a] text", "[a] /queue [b] text" (both must hold) and "/queue [b] text"
local function VariantConditions(text)
    local list = {}
    local conditions
    text, conditions = TakeConditions(text)
    table.insert(list, conditions)
    local queue, rest = string.match(text, "^(/[Qq][Uu][Ee][Uu][Ee])%s*(%[.*)$")
    if queue then
        local after
        after, conditions = TakeConditions(rest)
        if conditions then
            text = "/queue " .. after
            table.insert(list, conditions)
        end
    end
    return text, #list > 0 and list or nil
end

local function ParseVariants(rawStep)
    local variants = {}
    local rawVariants = {}
    for _, rawVariant in ipairs(SplitTop(rawStep, "|")) do
        if strtrim(rawVariant) ~= "" then
            table.insert(rawVariants, strtrim(rawVariant))
        end
    end
    for _, written in ipairs(rawVariants) do
        local text, conditions = VariantConditions(written)
        -- "[exists] /queue (/bow; Hi) | /wave": the group waits for you
        local queuedGroup = string.match(text, "^/[Qq][Uu][Ee][Uu][Ee]%s*(%(.*)$")
        local queued = queuedGroup and ParseVariants(queuedGroup)
        local hasGroup = false
        for _, variant in ipairs(queued or {}) do
            if variant.group then
                hasGroup = true
            end
        end
        if hasGroup then
            queued.queued = true
            text = ""
        end
        local inner = string.sub(text, 1, 1) == "(" and MatchingParen(text, 1) == #text and string.sub(text, 2, -2)
        -- A group holds variants, a command ("(/bow) | (/wave; Hi)"), or steps when it is one
        -- of several variants or any of them is a command ("/bow; (/wave; Hi)"). Text in
        -- parentheses on its own stays text: "(waves)", "(OOC: brb; back soon)".
        local innerSteps = inner and SplitTop(inner, ";")
        local hasVariants = inner and #SplitTop(inner, "|") > 1
        local hasCommand = false
        for _, step in ipairs(innerSteps or {}) do
            if string.find(TakeConditions(strtrim(step)), "^/") then
                hasCommand = true
            end
        end
        local hasSteps = inner and #innerSteps > 1 and (#rawVariants > 1 or hasCommand)
        if hasGroup then
            table.insert(variants, { group = { queued }, conditions = conditions })
        elseif text == "" then
            -- Conditions alone: "[combat] | /dance" does nothing in combat
            table.insert(variants, { group = {}, conditions = conditions })
        elseif hasVariants or hasCommand or hasSteps then
            table.insert(variants, { group = Parse(inner), conditions = conditions })
        else
            table.insert(variants, { text = Literal(text), conditions = conditions })
        end
    end
    return variants
end

-- { steps } where a step is { variants } and a variant is { text = ... } or { group = { steps } },
-- either with conditions = { "[...]", ... }; a step with queued = true was "/queue ...": the
-- picked variant waits for you, whichever it is ("/queue (/bow; Hi) | (/wave; Hello)")
function Parse(action)
    local steps = {}
    for _, rawStep in ipairs(SplitTop(action or "", ";")) do
        local variants
        local queuedStep = string.match(rawStep, "^%s*/[Qq][Uu][Ee][Uu][Ee]([%s%(%[].*)$")
        if queuedStep and strtrim(queuedStep) ~= "" then
            variants = ParseVariants(queuedStep)
            variants.queued = true
        else
            variants = ParseVariants(rawStep)
        end
        if #variants > 0 then
            table.insert(steps, variants)
        end
    end
    return steps
end

local function HasConditions(steps)
    for _, variants in ipairs(steps) do
        for _, variant in ipairs(variants) do
            if variant.conditions or (variant.group and HasConditions(variant.group)) then
                return true
            end
        end
    end
    return false
end

-- The plain steps when each step takes the variant choose(variants) picks (false: none, the
-- step is skipped)
local function Resolve(steps, choose, out)
    out = out or {}
    for _, variants in ipairs(steps) do
        local index = choose(variants)
        local chosen = index and variants[index]
        local first = #out + 1
        if not chosen then
            -- skipped
        elseif chosen.group then
            Resolve(chosen.group, choose, out)
        else
            table.insert(out, chosen.text)
        end
        if chosen and variants.queued then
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
    text = string.gsub(text, LITERAL_BRACKET, "[")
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
        elseif char == LITERAL_BRACKET then
            table.insert(parts, "[")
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

-- The action with every step taking its first variant, whatever its conditions
function ns.FirstVariant(action)
    return table.concat(Resolve(Parse(action), function(variants)
        -- "[combat] | /dance": the first variant that does something
        for index, variant in ipairs(variants) do
            if not (variant.group and #variant.group == 0) then
                return index
            end
        end
        return 1
    end), "; ")
end

-- The action with a variant picked at random for every step, among those whose conditions
-- hold now (see Eligible). Picking a picked action again gives the same action.
function ns.PickVariant(action)
    local mods = ns.SnapshotModifiers()
    return table.concat(Resolve(Parse(action), function(variants)
        if not IsChoice(variants) then
            return 1
        end
        local eligible = Eligible(variants, mods)
        return #eligible > 0 and eligible[math.random(#eligible)] or false
    end), "; ")
end

-- The action with a "\\" before every "[" that would start conditions, so it does what it did
-- before conditions existed: "[Help] Need a healer" stays text (saved data and imports from 1.1)
function ns.EscapeConditions(action)
    return table.concat(SplitTop(action or "", ";", nil, true), ";")
end

-- The action with a "\\" before every "[" that 1.2 read as text and that now starts conditions
-- of Charades ("[drawn]", "[item:...]"), so it does what it did in 1.2 (saved data and imports)
function ns.EscapeNewConditions(action)
    return table.concat(SplitTop(action or "", ";", nil, "new"), ";")
end

-- An action saved before conditions existed, so it does what it did: "\\[" was a backslash
-- and a "[" of the text, and conditions did not exist
function ns.EscapeOldAction(action)
    return ns.EscapeConditions((string.gsub(action, "\\%[", "\\\\[")))
end

-- True when any step has conditions
function ns.HasConditions(action)
    return HasConditions(Parse(action))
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
                -- (the Shortcuts category's commands are no emotes)
                if not emoteByCommand[command] and string.match(command, "^/%a+$") then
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

-- The emote token of a command ("/dance" -> "DANCE"), or nil: for the model in the Edit action window
ns.EmoteTokenFor = EmoteTokenFor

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

local NodeNeedsPress -- below: in combat, whether a step waits for a press whatever it picks

-- "/queue <step>": the step always waits for you; returns the step, or nil
local function QueuedStep(step)
    local inner = string.match(step, "^/[Qq][Uu][Ee][Uu][Ee]%s+(.+)$")
    return inner and strtrim(inner) or nil
end

-- The game's secure commands as WoW Forever's source registers them (Blizzard_ChatFrameBase
-- Shared SlashCommands.lua, CastSequenceManager.lua, CastRandomManager.lua and Mainline
-- SlashCommandsOverrides.lua), by their SLASH_ names: for a client that neither has their list
-- global nor says it through IsSecureCmd
local KNOWN_SECURE_COMMANDS = {}
for name in string.gmatch("ASSIST CANCELAURA CANCELFORM CANCELQUEUEDSPELL CAST CASTRANDOM CASTSEQUENCE"
    .. " CHANGEACTIONBAR CLEARFOCUS CLEARTARGET CLEAR_WORLD_MARKER CLICK DUEL DUEL_CANCEL EQUIP EQUIP_SET"
    .. " EQUIP_TO_SLOT FOCUS GUILD_DEMOTE GUILD_DISBAND GUILD_LEADER GUILD_LEAVE GUILD_PROMOTE GUILD_UNINVITE"
    .. " LOGOUT MAINASSISTOFF MAINASSISTON MAINTANKOFF MAINTANKON PET_AGGRESSIVE PET_ATTACK PET_DEFENSIVE"
    .. " PET_DEFENSIVEASSIST PET_DISMISS PET_FOLLOW PET_MOVE_TO PET_PASSIVE PET_STAY QUIT STARTATTACK"
    .. " STOPATTACK STOPCASTING STOPMACRO STOPSPELLTARGET SWAPACTIONBAR TARGET TARGET_EXACT TARGET_LAST_ENEMY"
    .. " TARGET_LAST_FRIEND TARGET_LAST_TARGET TARGET_NEAREST_ENEMY TARGET_NEAREST_ENEMY_PLAYER"
    .. " TARGET_NEAREST_FRIEND TARGET_NEAREST_FRIEND_PLAYER TARGET_NEAREST_PARTY TARGET_NEAREST_RAID USE"
    .. " USERANDOM WORLD_MARKER"
    -- (Mainline SlashCommandsOverrides.lua)
    .. " ABANDON PET_ASSIST PET_AUTOCASTOFF PET_AUTOCASTON PET_AUTOCASTTOGGLE PING PING_ITEM PING_SPELL USE_TOY", "%S+") do
    KNOWN_SECURE_COMMANDS[name] = true
end

-- Whether command ("/cast") is one of the game's secure commands. Newer clients keep their list
-- to themselves (WoW Forever: only IsSecureCmd tells; retail 12.x may have neither), older ones
-- have it global.
local function IsSecureCommand(command)
    if IsSecureCmd then
        return IsSecureCmd(command) == true
    end
    if type(SecureCmdList) == "table" then
        return (ListHasCommand(SecureCmdList, command))
    end
    return (ListHasCommand(KNOWN_SECURE_COMMANDS, command))
end

-- Commands the game keeps in its plain list though what they call is protected: from our code
-- they are blocked, from the macro of a click or key press they work (/reload: ReloadUI;
-- /enableaddons and /disableaddons reload too)
local PROTECTED_COMMANDS = { RELOAD = true, ENABLE_ADDONS = true, DISABLE_ADDONS = true }

-- Steps that only a secure click may send: chat text, Blizzard's secure commands and the
-- commands above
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
        -- Only the chat types the game sends from a key press (Channels.lua)
        return ns.Channels.NeedsPress(ChatTypeOf(command))
    end
    return IsSecureCommand(command) or ListHasCommand(PROTECTED_COMMANDS, command)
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

-- The line a secure click sends for a step: its chat text or secure command, or the click on
-- the game's button for a window it opens (Shortcuts.ClickLine). nil for the rest.
local function SecureLine(step)
    if NeedsSecure(step) then
        return MacroLine(step)
    end
    return ns.Shortcuts.ClickLine(QueuedStep(step) or step)
end

-- Steps a sequence keeps for a click: chat text and secure commands, and out of combat a window
-- the game's button can open. Our code opening that window would taint the game's panel, so it
-- waits for a click like chat does; in combat no secure click can come, so it opens directly.
local function WaitsForClick(step)
    if NeedsSecure(step) then
        return true
    end
    return not InCombatLockdown() and ns.Shortcuts.ClickLine(QueuedStep(step) or step) ~= nil
end

-- In combat: the runner's line that opens a step's window through the game's button
-- (Shortcuts.CombatClickLine), or nil
local function CombatClickLine(step)
    return ns.Shortcuts.CombatClickLine(QueuedStep(step) or step)
end

-- In combat: whether a step needs a press whichever of its variants it takes (a variant that
-- is chat text or a secure command, a window the runner opens by the game's button, or
-- "/queue"). The secure runner and the sequence both ask this, so they agree on which steps
-- wait for Continue.
function NodeNeedsPress(variants)
    if variants.queued then
        return true
    end
    for _, variant in ipairs(variants) do
        local text = variant.text
        if text and (QueuedStep(text) or (NeedsSecure(text) and MacroLine(text) ~= nil)
                or CombatClickLine(text) ~= nil) then
            return true
        end
    end
    return false
end

local function ExecuteStep(step)
    step = WithPipes(step)
    -- A shortcut opens its window directly: no detour through the chat box
    local window = ns.Shortcuts.FromStep(step)
    if window then
        ns.Shortcuts.Open(window)
        return
    end
    local command, rest = string.match(step, "^(%S+)%s*(.-)$")
    command = string.lower(command)

    local token = EmoteTokenFor(command)
    if token then
        DoEmote(token)
        return
    end

    -- Chat the game sends without a key press goes out directly: the chat box would carry our
    -- taint into the game's own chat code
    if IsChatCommand(command) then
        if rest == "" then
            return
        end
        local chatType, target = ChatTypeOf(command), nil
        if CHAT_TYPES[command] == "WHISPER" then
            target, rest = string.match(rest, "^(%S+)%s*(.-)$")
        elseif CHAT_TYPES[command] == "REPLY" then
            target = ChatEdit_GetLastTellTarget and ChatEdit_GetLastTellTarget() or nil
        end
        if target and target ~= "" and rest ~= "" and ns.Channels.Send(chatType, rest, target) then
            return
        end
        if not target and chatType ~= "WHISPER" and ns.Channels.Send(chatType, rest) then
            return
        end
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
        local line = SecureLine(step)
        if line then
            table.insert(lines, line)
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

-- True when a click on a secure button does more for the action than a plain call: it sends
-- its chat text, or opens its windows the way the game does (no taint)
function ns.WantsSecureClick(action)
    return EachText(Parse(action), function(text)
        return SecureLine(text) ~= nil
    end)
end

-- Sequences --------------------------------------------------------------------------------
-- A running action is a sequence of steps. Emotes and other commands run on their own, after
-- their pause. Chat text and secure commands need a click or key press: the ones at the very
-- start go with the click that starts the action; later ones wait in the sequence until you
-- continue it (Continue in the sequence panel, its key, or using the same action again).
-- "/queue <step>" always waits for you, even when it could run on its own.
--
-- A step's variant (its conditions and the random pick) is decided when its turn comes: after
-- its pause, or for a step that waits for you, on the click that sends it. Until then the
-- sequence holds the steps as they would come out now, so the panel always shows what will
-- happen. A variant once shown stays while it may still be picked, so the preview does not
-- jump between random picks.
--
-- step.status: "pending", "waiting" (its pause runs), "ready" (waits for you), "done",
-- "skipped" (none of its variants could be picked)

ns.CONTINUED = {} -- passed instead of a variant when a secure click continued the sequence
ns.CONTINUE_FAILED = {} -- the same click, but the game did not run its macro: the step keeps waiting

local REFRESH_INTERVAL = 0.25 -- seconds between looking again at the conditions of a running sequence

local sequence

-- What a step waiting for a press says in combat: the Continue key sends it when the secure
-- runner follows this sequence (CombatCore.lua), and so does using the same action again by a
-- favorite's key or the wheel (the runner continues an action it runs), also without that key;
-- otherwise only the end of combat
local function CombatNote()
    if sequence and sequence.run.combat and ns.CombatCore then
        local key = ns.CombatCore.ContinueKey()
        if key then
            return "press " .. key
        end
        if ns.CombatCore.CanUseAgain(sequence.action) then
            return "use it again"
        end
    end
    return "after combat"
end

-- While the secure runner follows the sequence in combat, the panel's Continue button cannot
-- send anything (the panel has no secure button in combat, and moving on from our code would
-- leave the runner behind): what does instead, as CombatNote says it. nil when the button works.
function ns.ContinueOnlyByKey()
    if sequence and not sequence.done and sequence.run.combat and InCombatLockdown() then
        return CombatNote()
    end
    return nil
end

-- The notes of a step that waits and that nothing you can do now sends (the panel marks them
-- as blocked); the others say how to send it
local BLOCKING_NOTES = { ["after combat"] = true, ["needs a click or key"] = true }
function ns.StepNoteBlocks(note)
    return BLOCKING_NOTES[note] == true
end

local function Changed()
    if ns.OnSequenceChanged then
        ns.OnSequenceChanged()
    end
end

-- One use of an action: its parsed steps, the choices decided so far, the variants shown so far
-- and the modifier keys held when it was used
function ns.NewRun(action)
    local tree = Parse(action)
    return {
        action = action,
        tree = tree,
        conditional = HasConditions(tree),
        decided = {},
        shown = {},
        waitedFor = {}, -- choices skipped after waiting for you
        mods = ns.SnapshotModifiers(),
    }
end

-- The variant a step takes now: the decided one, else the one shown before while it may still be
-- picked, else a new random pick. false: none may be picked, the step is skipped.
local function Choose(run, variants)
    local decided = run.decided[variants]
    if decided ~= nil then
        return decided
    end
    if not IsChoice(variants) then
        return 1
    end
    local eligible = Eligible(variants, run.mods)
    if #eligible == 0 then
        return false
    end
    local shown = run.shown[variants]
    for _, index in ipairs(eligible) do
        if index == shown then
            return index
        end
    end
    local index = eligible[math.random(#eligible)]
    run.shown[variants] = index
    return index
end

local function OwnConditions(variants)
    for _, variant in ipairs(variants) do
        if variant.conditions then
            return true
        end
    end
    return false
end

-- The text a step shows when it is skipped: its first step as written
local function FirstText(variants)
    for _, variant in ipairs(variants) do
        if variant.text then
            return QueuedStep(variant.text) or variant.text
        end
        for _, inner in ipairs(variant.group or {}) do
            local text = FirstText(inner)
            if text ~= "" then
                return text
            end
        end
    end
    return ""
end

-- The steps of a run as they would come out now. A step has text, delay (the pause before it),
-- protected, queued, choices (to decide when it runs: the choices met since the step before
-- it), preview (it depends on conditions not decided yet) and options (the choice it comes
-- from, for showing the other variants). A choice with nothing to pick gives a skipped step.
local function Expand(run)
    local steps = {}
    local running = 0 -- steps that are not skipped: the first one has no pause
    local gap -- a /wait for the next step
    local met = {}

    local function Add(step, deps, options)
        step.choices = met
        met = {}
        step.options = options
        for _, choice in ipairs(deps) do
            if run.decided[choice] == nil and OwnConditions(choice) then
                step.preview = true
            end
        end
        -- A skipped step that waited for you counts too: the next step gets its full pause
        if not step.skipped or run.waitedFor[options] then
            running = running + 1
        end
        table.insert(steps, step)
    end

    local function NextDelay()
        local delay = gap or (running == 0 and 0 or DEFAULT_STEP_GAP)
        gap = nil
        return delay
    end

    -- box: { pending = true } while the first step of a queued variant is still to come
    local function Walk(list, deps, box, options)
        for _, variants in ipairs(list) do
            local here, own = deps, options
            if IsChoice(variants) then
                here = { unpack(deps) }
                table.insert(here, variants)
                own = variants
                table.insert(met, variants)
            end
            local queue = box
            if variants.queued and not (box and box.pending) then
                queue = { pending = true }
            end
            local index = Choose(run, variants)
            local chosen = index and variants[index]
            if not chosen then
                local text = FirstText(variants)
                for _, variant in ipairs(variants) do
                    -- "[nocombat]" alone has no text: show its conditions
                    if text == "" and variant.conditions then
                        text = table.concat(variant.conditions, " ")
                    end
                end
                Add({ text = text, delay = NextDelay(), skipped = true, node = variants }, here, own)
            elseif chosen.group then
                Walk(chosen.group, here, queue, own)
            else
                local wait = string.match(chosen.text, "^/wait%s+([%d%.]+)$")
                if wait then
                    gap = tonumber(wait)
                else
                    local inner = QueuedStep(chosen.text)
                    local queued = inner ~= nil
                    if queue and queue.pending then
                        queued = true
                        queue.pending = false
                    end
                    Add({
                        text = inner or chosen.text,
                        delay = NextDelay(),
                        -- In combat the secure runner decides such a step at the press, so the
                        -- step waits for it whichever variant it shows (CombatCore.lua)
                        protected = (run.combat and NodeNeedsPress(variants)) or WaitsForClick(chosen.text),
                        queued = queued,
                        node = variants,
                    }, here, own)
                end
            end
        end
    end

    Walk(run.tree, {}, nil, nil)
    return steps
end

-- Decides the choices a step depends on, as they are now
local function Commit(run, step)
    for _, choice in ipairs(step.choices or {}) do
        if run.decided[choice] == nil then
            run.decided[choice] = Choose(run, choice)
        end
    end
end

local function CurrentStep()
    return sequence and not sequence.done and sequence.steps[sequence.index] or nil
end

local function NeedsYou(step)
    return not step.skipped and (step.queued or step.protected)
end

-- Looks at the conditions again: the steps behind keep what they were, the current step keeps
-- its state (its pause, or waiting for you), the steps after it show what they would be now
local function Refresh()
    if not sequence or sequence.done then
        return
    end
    local fresh = Expand(sequence.run)
    for index = 1, sequence.index - 1 do
        fresh[index] = sequence.steps[index]
    end
    local old, new = sequence.steps[sequence.index], fresh[sequence.index]
    if old and new then
        new.status, new.dueAt = old.status, old.dueAt
        -- A step waiting for you keeps waiting for your click, whatever it turned into; only chat
        -- text and secure commands wait for the end of combat
        new.note = nil
        if new.status == "ready" and new.protected then
            new.note = InCombatLockdown() and CombatNote() or old.note
        end
    end
    -- The chat text and window clicks the starting click sent
    for index = sequence.index, math.min(sequence.sent or 0, #fresh) do
        if fresh[index].protected and not fresh[index].skipped then
            fresh[index].status = "done"
        end
    end
    -- In combat: the steps the secure runner sent
    local sentNodes = sequence.run.sentNodes
    if sentNodes then
        for index = sequence.index, #fresh do
            if fresh[index].node and sentNodes[fresh[index].node] and fresh[index].status ~= "done" then
                fresh[index].status = "done"
                fresh[index].skipped = nil
            end
        end
    end
    sequence.steps = fresh
end

local Advance -- below: runs the steps whose turn has come

-- The step of the sequence that sent chat last, for chat the game blocks after all (below)
local lastRun

-- Runs a step that needs no press, remembering it until the next frame when it sent chat (the
-- game reports a block with the send)
local function RunStep(step)
    local sends = ns.Channels.sends
    local run = { sequence = sequence, index = sequence.index, step = step }
    lastRun = run
    ExecuteStep(step.text)
    if ns.Channels.sends == sends then
        lastRun = nil
    else
        C_Timer.After(0, function()
            if lastRun == run then
                lastRun = nil
            end
        end)
    end
end
local StepSkipped -- below

-- While a sequence with conditions runs, its preview follows what changes in the game
local ticker = CreateFrame("Frame")
ticker:Hide()
local sinceTick = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
    sinceTick = sinceTick + elapsed
    if sinceTick >= REFRESH_INTERVAL then
        sinceTick = 0
        ns.RefreshSequenceState()
    end
end)

local function Signature()
    local parts = {}
    for index = sequence.index, #sequence.steps do
        local step = sequence.steps[index]
        table.insert(parts, (step.skipped and "-" or "+") .. (step.preview and "?" or "") .. (step.queued and "q" or "") .. step.text)
    end
    return table.concat(parts, "\n")
end

-- Looks at the conditions of the running sequence again and redraws it when its steps changed
function ns.RefreshSequenceState()
    if not sequence or sequence.done then
        ticker:Hide()
        return
    end
    local before = Signature()
    Refresh()
    local step = CurrentStep()
    if step and step.status == "ready" and step.skipped then
        -- The step that waited for you has nothing to do any more: the sequence goes on
        Commit(sequence.run, step)
        StepSkipped(step, "reset")
        Advance()
    elseif Signature() ~= before then
        Changed()
    end
end

-- Whether using the action now continues its sequence rather than starting it anew: while it
-- runs. Continuing runs the current step now (its pause cut short, or the step waiting for
-- you); the steps after it keep their pauses. Once it is done, using it starts it again.
function ns.ContinuesOnUse(action)
    Refresh()
    return CurrentStep() ~= nil and sequence.action == action
end

-- The macro for a click that continues the sequence: the current step, when it is chat text, a
-- secure command or a window to open. Its variant is decided now, so the click sends what the panel shows.
function ns.ContinueMacro()
    Refresh()
    local step = CurrentStep()
    if not step or step.skipped then
        return nil
    end
    Commit(sequence.run, step)
    if step.protected then
        return SecureLine(step.text)
    end
    return nil
end

-- The macro for the click that starts this run: the chat text, secure commands and windows of
-- the steps at the very start (no pause before them, not queued), whose variants are decided now. nil
-- when there are none.
function ns.StartMacro(run)
    local lines = {}
    run.immediate = 0
    for index, step in ipairs(Expand(run)) do
        if step.delay > 0 or step.queued then
            break
        end
        run.immediate = index
        Commit(run, step)
        if not step.skipped then
            local line = step.protected and SecureLine(step.text)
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

function ns.GetSequence()
    return sequence
end

-- Lines for a tooltip about a choice: each variant with its conditions
function ns.DescribeOptions(variants)
    local conditional = OwnConditions(variants)
    local lines = {}
    for _, variant in ipairs(variants) do
        local text
        if variant.text then
            text = ns.DisplayStep(QueuedStep(variant.text) or variant.text)
        else
            local steps = Resolve(variant.group, function() return 1 end)
            for index, step in ipairs(steps) do
                steps[index] = QueuedStep(step) or step
            end
            text = #steps > 0 and ns.DisplayStep(table.concat(steps, "; ")) or "|cff999999(nothing)|r"
        end
        local prefix = ""
        if variant.conditions then
            prefix = "|cff66b3ff" .. table.concat(variant.conditions, " ") .. "|r "
        elseif conditional then
            prefix = "|cff999999otherwise|r "
        end
        table.insert(lines, prefix .. text)
    end
    return conditional and "Depends on conditions" or "Picked at random", lines
end

-- Simulation (the Edit action window) --------------------------------------------------------
-- What an action would do now, without running anything: its steps as the sequence would hold
-- them (the same Expand), with what each one is (an emote, chat text and where it goes, a
-- command), whether it would wait for you and why, and its variants with whether their
-- conditions hold now. Nothing here touches the running sequence or the sequence panel.

local CHANNEL_NAMES = {
    SAY = "Says", YELL = "Yells", EMOTE = "Text emote", PARTY = "Party chat", GUILD = "Guild chat",
    OFFICER = "Officer chat", RAID = "Raid chat", RAID_WARNING = "Raid warning",
    INSTANCE_CHAT = "Instance chat", WHISPER = "Whispers",
    REPLY = "Replies to the last whisper",
}

-- A choice as text, so its random pick can be kept while the rest of the action changes
local function ChoiceKey(variants)
    local parts = {}
    for _, variant in ipairs(variants) do
        local body = variant.text
        if not body then
            local inner = {}
            for _, step in ipairs(variant.group) do
                table.insert(inner, ChoiceKey(step))
            end
            body = "(" .. table.concat(inner, ";") .. ")"
        end
        table.insert(parts, table.concat(variant.conditions or {}, "") .. body)
    end
    return (variants.queued and "q:" or "") .. table.concat(parts, "|")
end

-- Every choice of the action (also inside groups) with its key; the same choice written twice
-- gets a number, so each keeps its own pick
local function ChoiceKeys(steps, keys, seen)
    keys, seen = keys or {}, seen or {}
    for _, variants in ipairs(steps) do
        if IsChoice(variants) then
            local key = ChoiceKey(variants)
            seen[key] = (seen[key] or 0) + 1
            keys[variants] = key .. "#" .. seen[key]
        end
        for _, variant in ipairs(variants) do
            if variant.group then
                ChoiceKeys(variant.group, keys, seen)
            end
        end
    end
    return keys
end

-- What a step is: kind ("emote", "chat", "say", "secure", "command", "unknown", "nothing"),
-- and a description for people
local describedSteps = {} -- what DescribeStep found, by text, until ns.ForgetSimulation

local DescribeStepUncached

local function DescribeStep(text)
    -- (a shortcut's window may load later: asked each time, it is cheap)
    if ns.Shortcuts.FromStep(WithPipes(text)) then
        return DescribeStepUncached(text)
    end
    local known = describedSteps[text]
    if not known then
        known = { DescribeStepUncached(text) }
        describedSteps[text] = known
    end
    return known[1], known[2]
end

-- The Edit action window opens: commands may have changed (addons loaded) since last time
function ns.ForgetSimulation()
    describedSteps = {}
end

function DescribeStepUncached(text)
    local plain = WithPipes(text)
    if not string.find(plain, "^/") then
        return "say", "Says aloud (/s)"
    end
    if ns.Shortcuts.FromStep(plain) then
        return ns.Shortcuts.Describe(plain)
    end
    local command, rest = string.match(plain, "^(%S+)%s*(.-)$")
    command = string.lower(command)
    if EmoteTokenFor(command) then
        -- The same table the Edit action window's model plays from; the old list without it
        local anims = ns.EmoteAnimations and ns.EmoteAnimations()
        local animated
        if anims then
            animated = anims[EmoteTokenFor(command)] ~= nil
        else
            animated = ns.AnimatedEmoteCommands and ns.AnimatedEmoteCommands[command]
        end
        return "emote", animated and "Emote with animation" or "Emote"
    end
    if IsChatCommand(command) then
        if rest == "" then
            return "nothing", "Nothing to say"
        end
        local chatType = CHAT_TYPES[command]
        if chatType == "WHISPER" then
            local name = string.match(rest, "^(%S+)")
            return "chat", "Whispers " .. (name or "")
        end
        return "chat", chatType and CHANNEL_NAMES[chatType] or ("Channel " .. string.sub(command, 2))
    end
    if IsSecureCommand(command) or ListHasCommand(PROTECTED_COMMANDS, command) then
        return "secure", "Protected command"
    end
    if ListHasCommand(SlashCmdList, command) then
        return "command", "Command"
    end
    return "unknown", "Unknown command (a typo?)"
end

-- A group that does not close: a variant starting with "(" (after its conditions or /queue)
-- without its ")". Parentheses inside text ("Hi :)", "(waves)") are text and fine.
local function ParenthesesProblem(text)
    for _, step in ipairs(SplitTop(text, ";")) do
        for _, variant in ipairs(SplitTop(step, "|")) do
            local rest = TakeConditions(strtrim(variant))
            rest = string.match(rest, "^/[Qq][Uu][Ee][Uu][Ee]%s*(.*)$") or rest
            rest = TakeConditions(rest)
            if string.sub(rest, 1, 1) == "(" then
                local close = MatchingParen(rest, 1)
                if not close then
                    return "A ( is not closed (write \\( for one in the text)."
                end
                local problem = ParenthesesProblem(string.sub(rest, 2, close - 1))
                if problem then
                    return problem
                end
            end
        end
    end
    return nil
end

-- The variants of a choice for showing: text, conditions, whether they hold now, the picked one
local function VariantsFor(variants, chosen, mods)
    local list = {}
    for index, variant in ipairs(variants) do
        local text
        if variant.text then
            text = ns.DisplayStep(QueuedStep(variant.text) or variant.text)
        else
            local steps = Resolve(variant.group, function() return 1 end)
            for position, step in ipairs(steps) do
                steps[position] = QueuedStep(step) or step
            end
            text = #steps > 0 and ns.DisplayStep(table.concat(steps, "; ")) or "(nothing)"
        end
        local holds -- nil: no conditions of its own
        if variant.conditions then
            holds = VariantHolds(variant, mods)
        end
        table.insert(list, {
            text = text,
            conditions = variant.conditions and table.concat(variant.conditions, " ") or nil,
            holds = holds,
            chosen = index == chosen,
        })
    end
    return list
end

-- The action as it would come out now. picks: a table the caller keeps between calls (the
-- random picks by choice, so changing other parts of the action does not pick again; an empty
-- table picks anew). held: the modifier keys held when the action was "used" (as
-- ns.SnapshotModifiers gives them; missing keys count as not held).
-- Returns { steps = { ... }, warnings = { ... } }; a step has text, delay, kind, description,
-- skipped, preview, waits (why it waits for you, or nil) and variants (or nil).
function ns.SimulateAction(action, picks, held)
    action = action or ""
    picks = picks or {}
    held = held or {}
    local result = { steps = {}, warnings = {} }
    if strtrim(action) == "" then
        return result
    end
    local warned = {}
    local function Warn(message)
        if not warned[message] then
            warned[message] = true
            table.insert(result.warnings, message)
        end
    end
    local run = ns.NewRun(action)
    run.mods = {}
    for _, key in ipairs(MODIFIER_KEYS) do
        run.mods[key] = held[key] and true or false
    end
    -- Game-named modifiers (SELFCAST...) from the keys taken too, not the keys held while typing
    local taken = held.modifiedClick
    run.mods.modifiedClick = function(name) return taken ~= nil and taken[name] == true end
    local keys = ChoiceKeys(run.tree)
    for variants, key in pairs(keys) do
        run.shown[variants] = picks[key]
    end
    local steps = Expand(run)
    for variants, key in pairs(keys) do
        if run.shown[variants] then
            picks[key] = run.shown[variants]
        end
    end

    -- At the start, chat text and protected commands go with the click that starts the action
    -- (ns.StartMacro); after the first pause or /queue they wait for you
    local immediate = true
    for _, step in ipairs(steps) do
        if step.delay > 0 or step.queued then
            immediate = false
        end
        local kind, description = DescribeStep(step.text)
        local waits
        if not step.skipped then
            if step.queued then
                waits = "/queue"
            elseif step.protected and not immediate then
                if kind == "secure" then
                    waits = "a protected command after a pause"
                elseif ns.Shortcuts.FromStep(step.text) then
                    waits = "a window after a pause"
                else
                    waits = "chat after a pause"
                end
            end
        end
        local shownText = ns.DisplayStep(step.text)
        -- The picked variant (none for a skipped step: a pick kept from before may not apply)
        local chosen
        if step.options and not step.skipped then
            chosen = Choose(run, step.options)
        end
        table.insert(result.steps, {
            text = shownText,
            delay = step.delay,
            kind = step.skipped and "skipped" or kind,
            description = step.skipped and "Not now: none of its variants may be picked" or description,
            skipped = step.skipped or false,
            preview = step.preview or false,
            waits = waits,
            variants = step.options and VariantsFor(step.options, chosen, run.mods) or nil,
            random = step.options and not OwnConditions(step.options) or false,
        })
    end

    local problem = ParenthesesProblem(action)
    if problem then
        -- Every ( has its ): then a group has text after its ")" and is read as plain text
        local plain = string.gsub(action, "\\.", "")
        local _, opened = string.gsub(plain, "%(", "")
        local _, closed = string.gsub(plain, "%)", "")
        if opened > 0 and closed >= opened then
            problem = "A group has text after its ): \"( ... ) text\" is read as plain text, not as a group."
        end
        Warn(problem)
    end
    if ns.CharacterCount(action) > ns.MAX_ACTION then
        Warn("Longer than " .. ns.MAX_ACTION .. " characters: the end is cut off when saved.")
    end
    -- Every variant, also the ones not picked now: a typo shows whatever Roll again picks
    EachText(run.tree, function(text)
        text = QueuedStep(text) or text
        -- (/wait N is a pause, not a command)
        if not string.find(text, "^/wait%s+[%d%.]+$") and DescribeStep(text) == "unknown" then
            if ns.Shortcuts.FromStep(WithPipes(text)) then
                -- (a shortcut: the command is fine, its window is not)
                local _, description = DescribeStep(text)
                Warn(description .. ".")
            else
                Warn(string.match(WithPipes(text), "^(%S+)") .. " is not a command this game knows.")
            end
        end
        if string.find(text, "^%[") then
            local brackets = string.match(text, "^(%b[])")
            Warn(brackets and (brackets .. " is text, not conditions: not all of it are conditions the game knows.")
                or "A [ is not closed: the step is text.")
        end
    end)
    return result
end

local function PlayReadySound()
    if ns.db.sequenceSound and PlaySound then
        -- A soft click, the same as ticking a checkbox in the options
        PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856, "SFX")
    end
end

-- The current step ran (or was sent): the next one's pause counts from now
local function StepDone(step)
    step.status = "done"
    step.note = nil
    sequence.index = sequence.index + 1
    sequence.waited = 0
    sequence.due = false
end

-- A skipped step takes no time of its own: the pause before it counts toward the next step's.
-- how: "early" (Continue skipped it before its pause ran out: its pause does not count) or
-- "reset" (it waited for you: the next pause runs in full from now)
function StepSkipped(step, how)
    step.status = "skipped"
    step.note = nil
    sequence.index = sequence.index + 1
    if how == "reset" then
        sequence.waited = 0
        if step.options then
            sequence.run.waitedFor[step.options] = true
        end
    elseif how ~= "early" then
        sequence.waited = math.max(sequence.waited, step.delay)
    end
    sequence.due = false
end

-- Every step of the sequence was skipped: its conditions left nothing to do
local function NothingDone(run)
    if #run.steps == 0 then
        return false
    end
    for _, step in ipairs(run.steps) do
        if step.status ~= "skipped" then
            return false
        end
    end
    return true
end

function Advance()
    while sequence and not sequence.done do
        Refresh()
        local step = sequence.steps[sequence.index]
        if not step then
            sequence.done = true
            sequence.finishedAt = GetTime()
            ticker:Hide()
            if NothingDone(sequence) then
                ns.Print("its conditions left nothing of this action to do.")
            end
        elseif step.status == "done" or step.status == "skipped" then
            sequence.index = sequence.index + 1
        elseif step.status == "waiting" or step.status == "ready" then
            break -- its timer runs, or it waits for you
        elseif not sequence.due and step.delay - sequence.waited > 0 then
            local pause = step.delay - sequence.waited
            step.status = "waiting"
            step.dueAt = GetTime() + pause
            local current = sequence
            local timer
            timer = C_Timer.NewTimer(pause, function()
                if sequence ~= current or current.timer ~= timer then
                    return
                end
                current.timer = nil
                current.waited = current.waited + pause
                current.due = true
                local waiting = CurrentStep()
                if waiting and waiting.status == "waiting" then
                    waiting.status = "pending"
                end
                Advance()
            end)
            sequence.timer = timer
            break
        else
            -- Its turn: its variant is decided now
            if step.skipped then
                Commit(sequence.run, step)
                StepSkipped(step)
            elseif NeedsYou(step) then
                -- Decided on the click that sends it
                sequence.due = true
                step.status = "ready"
                step.note = step.protected and InCombatLockdown() and CombatNote() or nil
                PlayReadySound()
                break
            else
                Commit(sequence.run, step)
                RunStep(step)
                StepDone(step)
            end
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
    ticker:Hide()
    Changed()
end

-- The panel's Cancel button. In combat the secure runner, which follows the sequence, cannot
-- hear of a click on it and would still send the chat to come at the Continue key: only the
-- Cancel key stops both. Without that key the click stops what Lua runs.
function ns.CancelSequenceByClick()
    local key = sequence and sequence.run.combat and InCombatLockdown() and ns.CombatCore and ns.CombatCore.CancelKey()
    if key then
        ns.Print(string.format("in combat, press %s to cancel the action.", key))
        return
    end
    ns.CancelSequence()
end

-- The game refused chat Charades sent directly (Channels.lua): its step waits for Continue at
-- once, so the text is not lost. Looked at the next frame, as the game may report the block
-- while the step still runs. Only while nothing after the step has run, and not while the secure
-- runner follows the sequence in combat: its plan, made when combat started, counts the step
-- as one without a press. done(true) when the step waits again.
function ns.Channels.OnBlocked(done)
    local last = lastRun
    lastRun = nil
    if not last then
        done(false)
        return
    end
    C_Timer.After(0, function()
        if sequence ~= last.sequence or sequence.run.combat or sequence.index ~= last.index + 1
            or sequence.steps[last.index] ~= last.step then
            done(false)
            return
        end
        if sequence.timer then
            sequence.timer:Cancel()
            sequence.timer = nil
        end
        -- Back to the step: its variant stays decided, and as its chat type now needs a press it
        -- waits for one (Expand)
        sequence.index = last.index
        sequence.sent = math.min(sequence.sent or 0, last.index - 1)
        sequence.done, sequence.finishedAt = nil, nil
        sequence.waited, sequence.due = 0, true
        last.step.status = nil
        ticker:SetShown(sequence.run.conditional)
        Advance()
        done(true)
    end)
end

-- clicked: a secure click started it and sent the chat text of the steps at the very start
-- (ns.StartMacro decided them)
local function StartSequence(action, run, clicked)
    if sequence and sequence.timer then
        sequence.timer:Cancel()
    end
    sequence = { action = action, run = run, steps = {}, index = 1, waited = 0, due = false, sent = clicked and run.immediate or 0 }
    Refresh()
    ticker:SetShown(run.conditional)
    Advance()
end

-- Runs the current step now (skipping what is left of its pause). sent: a secure click sent it
-- when it is chat text or a secure command.
function ns.ContinueSequence(sent)
    Refresh()
    local step = CurrentStep()
    if not step then
        return
    end
    local early = sequence.timer ~= nil
    if sequence.timer then
        sequence.timer:Cancel()
        sequence.timer = nil
    end
    if step.skipped then
        Commit(sequence.run, step)
        StepSkipped(step, step.status == "ready" and "reset" or (early and "early" or nil))
        Advance()
        return
    end
    if step.protected and not sent then
        sequence.due = true
        step.status = "ready"
        step.note = InCombatLockdown() and CombatNote() or "needs a click or key"
        Changed()
        return
    end
    Commit(sequence.run, step)
    if not step.protected then
        RunStep(step)
    end
    StepDone(step)
    Advance()
end

-- Combat starts (true) or ends (false): chat text waiting for you can only be sent outside combat
function ns.RefreshSequence(inCombat)
    -- After combat the sequence goes on without the runner
    if sequence and not inCombat then
        sequence.run.combat = nil
    end
    ns.RefreshSequenceState()
    local step = CurrentStep()
    if step and step.status == "ready" and step.protected then
        step.note = inCombat and CombatNote() or nil
    end
    Changed()
end

-- secure: what the secure click did. { run = <ns.NewRun>, sent = true } when it started the
-- action and sent the chat text at the very start (sent = false: the game did not run its
-- macro, so that chat text waits in the sequence), ns.CONTINUED / ns.CONTINUE_FAILED when it
-- continued the sequence, nil without a secure click. A string is a variant already picked
-- (ns.PickVariant) whose chat text at the very start was sent.
-- notRecent: do not remember it in Recent (trying an action in the editor)
function ns.RunAction(action, secure, notRecent)
    if secure == ns.CONTINUED or secure == ns.CONTINUE_FAILED then
        ns.ContinueSequence(secure == ns.CONTINUED)
        return
    end
    -- Using the action again while its sequence runs continues it
    if secure == nil and ns.ContinuesOnUse(action) then
        ns.ContinueSequence(false)
        return
    end
    if not notRecent then
        ns.RecordRecent(action)
    end
    local run, clicked
    if type(secure) == "table" and secure.run then
        run, clicked = secure.run, secure.sent
    elseif type(secure) == "string" then
        run = ns.NewRun(secure)
        ns.StartMacro(run)
        clicked = true
    else
        run = ns.NewRun(action)
    end
    StartSequence(action, run, clicked)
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

-- In combat ---------------------------------------------------------------------------------
-- The secure runner (CombatCore.lua) decides and sends the steps that need a press; the
-- sequence follows what it reports, so the sequence panel shows what really happened.

-- A use of action the runner started: run.decided holds its decisions, sent the steps (their
-- variant tables) whose chat text its press sent
function ns.StartCombatRun(action, run, sent)
    ns.RecordRecent(action)
    run.combat = true
    run.sentNodes = sent
    StartSequence(action, run, false)
end

-- The runner's Continue for action: decided (step -> variant) and sent (the steps it sent now).
-- Sent nothing: it had nothing to send, and Continue does what it does without it.
function ns.FollowCombatContinue(action, decided, sent)
    if not (sequence and not sequence.done and sequence.action == action and sequence.run.combat) then
        return
    end
    local run = sequence.run
    for node, index in pairs(decided) do
        run.decided[node] = index
    end
    if not next(sent) then
        ns.ContinueSequence(false)
        return
    end
    Refresh()
    -- Only while the sequence still holds a step the runner sent (else it went its own way)
    local target
    for index = sequence.index, #sequence.steps do
        local node = sequence.steps[index].node
        if node and sent[node] then
            target = index
            break
        end
    end
    if not target then
        return
    end
    if sequence.timer then
        sequence.timer:Cancel()
        sequence.timer = nil
    end
    -- The steps before it: the runner passed over those that wait for a press (their
    -- conditions did not hold); the others run now, as Continue runs a step before its pause ends
    while sequence.index < target do
        local step = CurrentStep()
        if step.status == "done" or step.status == "skipped" then
            sequence.index = sequence.index + 1
        else
            Commit(run, step)
            if step.skipped or NeedsYou(step) then
                StepSkipped(step, "early")
            else
                RunStep(step)
                StepDone(step)
            end
        end
    end
    run.sentNodes = run.sentNodes or {}
    for node in pairs(sent) do
        run.sentNodes[node] = true
    end
    Refresh()
    -- The next pause counts from the press
    sequence.waited = 0
    sequence.due = false
    Advance()
end

-- When combat starts: the running sequence's action, its run and the steps behind it (done or
-- skipped), for the runner to go on from; nil when nothing runs
function ns.SequenceForCombat()
    if not sequence or sequence.done then
        return nil
    end
    sequence.run.combat = true
    Refresh()
    local behind = {}
    for index, step in ipairs(sequence.steps) do
        if step.node and (index < sequence.index or step.status == "done" or step.status == "skipped") then
            behind[step.node] = true
        end
    end
    Changed()
    return sequence.action, sequence.run, behind
end

-- The parts of the action language the combat compiler needs (CombatPlan.lua)
ns.ActionParts = {
    Parse = Parse,
    IsChoice = IsChoice,
    NodeNeedsPress = NodeNeedsPress,
    QueuedStep = QueuedStep,
    MacroLine = MacroLine,
    CombatClickLine = CombatClickLine,
    WithPipes = WithPipes,
    OwnCondition = OwnCondition,
    OwnHolds = function(part) return OwnHolds(part, {}) end,
    MODIFIER_KEYS = MODIFIER_KEYS,
}
