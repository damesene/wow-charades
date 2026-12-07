local _, ns = ...

-- The combat compiler: an action as data for the secure runner (CombatCore.lua), and the way
-- back from what the runner reports to the action's own steps.
--
-- In combat only secure code may decide what a key press sends, and secure code cannot read the
-- action language. So before combat each action the runner may start is turned into a plan: its
-- steps (Actions.lua's parse tree) as plain text records the runner reads with string functions.
-- The runner decides from it what the original code decides out of combat: variants by
-- conditions and at random, which steps need a press, which go with the press that starts the
-- action. Only the conditions Charades checks itself ([drawn], [item:]) cannot be asked in secure
-- code: they take the value they had when combat started.
--
-- Records, separated by RECORD:
--   1. the ids of the top-level steps, "1,2,3"
--   2... one per step (its id is its place, counted from 1): FIELD-separated, first its flags,
--        then one field per variant
-- Flags: "s" a variant is a group (decided when the action starts), "p" needs a press whatever
-- it picks (NodeNeedsPress), "q" the step was "/queue ...", "w<n>" a plain "/wait n".
-- A variant: kind, conditions, payload separated by PART. Kinds: "t" text (payload: the macro
-- line, "" for none), "q" text that was "/queue ..." (the same), "w" a wait (payload: seconds),
-- "g" a group (payload: the ids of its top-level steps).
-- Conditions: several lists (all must hold) separated by LIST, each as written ("[a,b][c]"),
-- with the conditions Charades checks rewritten: "%shift+alt/ctrl" a modifier held when the
-- action started ("@NAME" a modifier the game names), "$3" Charades' condition number 3 (see
-- OwnTerms), "!" in front negates.

local Plan = {}
ns.CombatPlan = Plan

Plan.RECORD, Plan.FIELD, Plan.PART, Plan.LIST = "\030", "\031", "\029", "\028"

local function Parts()
    return ns.ActionParts
end

-- The separators never appear in the text of a step: they would break the records
local function Clean(text)
    return (string.gsub(text or "", "[\028-\031]", " "))
end

-- Every step of a parse tree, in one fixed order: the ids of the plan. A step's id is its place
-- in this list; the runner's reports name steps by these ids.
function Plan.Steps(tree)
    local list = {}
    local function Walk(steps)
        for _, variants in ipairs(steps) do
            table.insert(list, variants)
            for _, variant in ipairs(variants) do
                if variant.group then
                    Walk(variant.group)
                end
            end
        end
    end
    Walk(tree)
    return list
end

-- "shift/ctrl", "altshift", "" (any), "SELFCAST" as the runner's options: "shift/ctrl",
-- "alt+shift", "shift/ctrl/alt", "@SELFCAST"
local function ModifierOptions(arg)
    if arg == "" then
        return "shift/ctrl/alt"
    end
    local options = {}
    for option in string.gmatch(arg, "[^/]+") do
        local rest = string.lower(strtrim(option))
        local keys = {}
        while rest ~= "" do
            local matched
            for _, key in ipairs(Parts().MODIFIER_KEYS) do
                if string.sub(rest, 1, #key) == key then
                    matched = key
                    break
                end
            end
            if not matched then
                keys = nil
                break
            end
            table.insert(keys, matched)
            rest = string.sub(rest, #matched + 1)
        end
        if keys and #keys > 0 then
            table.insert(options, table.concat(keys, "+"))
        elseif strtrim(option) ~= "" then
            table.insert(options, "@" .. string.upper(strtrim(option)))
        end
    end
    return table.concat(options, "/")
end

-- One "[...]" with Charades' conditions rewritten (own: the list of Charades' conditions met so
-- far, term -> number)
local function Bracket(inside, own)
    local terms = {}
    for part in string.gmatch(inside .. ",", "([^,]*),") do
        part = strtrim(part)
        if part ~= "" then
            local name, negated, arg = Parts().OwnCondition(part)
            local prefix = negated and "!" or ""
            if name == "mod" then
                table.insert(terms, prefix .. "%" .. ModifierOptions(arg))
            elseif name then
                local term = name .. (arg ~= "" and (":" .. arg) or "")
                if not own[term] then
                    table.insert(own, term)
                    own[term] = #own
                end
                table.insert(terms, prefix .. "$" .. own[term])
            else
                table.insert(terms, part)
            end
        end
    end
    return "[" .. table.concat(terms, ",") .. "]"
end

local function Conditions(list, own)
    if not list then
        return ""
    end
    local out = {}
    for _, conditions in ipairs(list) do
        local brackets = {}
        for inside in string.gmatch(conditions, "%[([^%]]*)%]") do
            table.insert(brackets, Bracket(inside, own))
        end
        -- cleaned one by one: the separator between the lists must stay
        table.insert(out, Clean(table.concat(brackets)))
    end
    return table.concat(out, Plan.LIST)
end

local function PlainWait(variants)
    if #variants ~= 1 or variants[1].conditions or not variants[1].text then
        return nil
    end
    return string.match(variants[1].text, "^/wait%s+([%d%.]+)$")
end

-- The plan of an action. own: Charades' conditions met so far (shared by every plan loaded
-- together, so their numbers are the same for all of them); a new table when nil.
function Plan.Compile(action, own)
    own = own or {}
    local parts = Parts()
    local tree = parts.Parse(action)
    local steps = Plan.Steps(tree)
    local ids = {}
    for index, variants in ipairs(steps) do
        ids[variants] = index
    end
    local function IdList(list)
        local out = {}
        for _, variants in ipairs(list) do
            table.insert(out, ids[variants])
        end
        return table.concat(out, ",")
    end
    local records = { IdList(tree) }
    for _, variants in ipairs(steps) do
        local flags = ""
        local fields = {}
        local wait = PlainWait(variants)
        for _, variant in ipairs(variants) do
            local kind, payload
            if variant.group then
                kind, payload = "g", IdList(variant.group)
                if not string.find(flags, "s", 1, true) then
                    flags = flags .. "s"
                end
            else
                local seconds = string.match(variant.text, "^/wait%s+([%d%.]+)$")
                if seconds then
                    kind, payload = "w", seconds
                else
                    kind = parts.QueuedStep(variant.text) and "q" or "t"
                    -- (a window: the click on the game's button that opens it)
                    local line = parts.CombatClickLine(variant.text) or parts.MacroLine(variant.text)
                    -- A step that needs no press runs out of the runner's hands, unless it is
                    -- queued: then the press runs it through the macro too (an emote, a command)
                    payload = line and parts.WithPipes(line) or ""
                end
            end
            table.insert(fields, kind .. Plan.PART .. Conditions(variant.conditions, own) .. Plan.PART .. Clean(payload))
        end
        if parts.NodeNeedsPress(variants) then
            flags = flags .. "p"
        end
        if variants.queued then
            flags = flags .. "q"
        end
        if wait then
            flags = flags .. "w" .. wait
        end
        table.insert(records, flags .. Plan.FIELD .. table.concat(fields, Plan.FIELD))
    end
    return table.concat(records, Plan.RECORD)
end

-- Whether each of Charades' own conditions holds now: "1" or "" by number, for loading as the
-- runner's attributes when combat starts
function Plan.OwnValues(own)
    local values = {}
    for index, term in ipairs(own) do
        values[index] = Parts().OwnHolds(term) and "1" or ""
    end
    return values
end

-- What the runner reports, read back: kind ("S" started, "C" continued, "X" cancelled, "N"
-- nothing), the action's plan id, its decisions (step id -> variant, 0 none), the step ids it
-- sent and its token (for the marker that tells the macro ran)
function Plan.ReadReport(report)
    local kind, id, picks, sent, token = strsplit(Plan.FIELD, report or "")
    local decided, sentIds = {}, {}
    for step, variant in string.gmatch(picks or "", "(%d+):(%d+)") do
        decided[tonumber(step)] = tonumber(variant)
    end
    for step in string.gmatch(sent or "", "%d+") do
        sentIds[tonumber(step)] = true
    end
    return kind, tonumber(id), decided, sentIds, token
end

-- The decisions and sent steps by step id, as the tree's own tables (for the sequence)
function Plan.ByStep(tree, decided, sentIds)
    local steps = Plan.Steps(tree)
    local byStep, sent = {}, {}
    for id, variant in pairs(decided) do
        if steps[id] then
            byStep[steps[id]] = variant > 0 and variant or false
        end
    end
    for id in pairs(sentIds) do
        if steps[id] then
            sent[steps[id]] = true
        end
    end
    return byStep, sent
end

-- The other way, when combat starts while a sequence runs: its decisions as "id:variant,..." and
-- the steps behind it as "id,..."
function Plan.Describe(tree, decided, behind)
    local picks, done = {}, {}
    for id, variants in ipairs(Plan.Steps(tree)) do
        local variant = decided[variants]
        if variant ~= nil then
            table.insert(picks, id .. ":" .. (variant or 0))
        end
        if behind[variants] then
            table.insert(done, id)
        end
    end
    return table.concat(picks, ","), table.concat(done, ",")
end
