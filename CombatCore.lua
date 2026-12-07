local _, ns = ...

-- The secure runner: favorites and Continue in combat.
--
-- Out of combat a press on a secure button decides in Lua what it sends (Secure.lua). In combat
-- Lua may not change a secure button any more, so the favorite keys, Continue and Cancel point
-- at this button instead, set up while it still may be: its restricted snippets (code the game
-- runs securely in combat too) decide from the combat plans (CombatPlan.lua) what a press sends
-- and write that into the button's macro before the same press runs it. The pattern is GSE's
-- (one step per press); ConsolePort's rings decide in snippets the same way.
--
-- After each press the runner leaves a report (attribute "report"); the button's PostClick reads
-- it and the sequence follows (Actions.lua: ns.StartCombatRun, ns.FollowCombatContinue), so the
-- sequence panel shows what the runner did. Emotes, chat that needs no press and the pauses
-- stay with the sequence, as out of combat.
--
-- Restricted snippets may not contain the word "function" nor braces, and they cannot return
-- tables: the runner keeps its state in its environment (upper-case names) and its helpers are
-- snippets in attributes, called with RunAttribute.

local Core = {}
ns.CombatCore = Core

local RUNNER = "CharadesCombatRunner"
local MARKER = "/charadessent"

-- The helpers --------------------------------------------------------------------------------

-- Reads a plan (attribute "plan<id>") into PLANS[id]: PLANS[id].top, .nodes[n] with .flags,
-- .count and .vars[i] (.kind, .conds, .payload)
local PARSE = [=[
local id = ...
local text = self:GetAttribute("plan" .. id)
if not text then
    return
end
local plan = newtable()
plan.nodes = newtable()
local index = 0
for record in gmatch(text .. "\030", "([^\030]*)\030") do
    if index == 0 then
        plan.top = record
    else
        local node = newtable()
        node.vars = newtable()
        node.count = 0
        local field = 0
        for part in gmatch(record .. "\031", "([^\031]*)\031") do
            if field == 0 then
                node.flags = part
            else
                local var = newtable()
                local kind, conds, payload = strsplit("\029", part)
                var.kind = kind or "t"
                var.conds = conds or ""
                var.payload = payload or ""
                node.count = node.count + 1
                node.vars[node.count] = var
            end
            field = field + 1
        end
        plan.nodes[index] = node
    end
    index = index + 1
end
PLANS[id] = plan
]=]

-- Whether a modifier option list holds ("shift/alt+ctrl/@SELFCAST"): 1 or nil. The keys are the
-- ones held when the action started (MODS); a name the game knows is asked now, as macros do.
local MOD = [=[
local options = ...
for option in gmatch(options, "[^/]+") do
    if strsub(option, 1, 1) == "@" then
        if IsModifiedClick(strsub(option, 2)) then
            return 1
        end
    else
        local all = 1
        for key in gmatch(option, "[^+]+") do
            if not MODS[key] then
                all = nil
            end
        end
        if all then
            return 1
        end
    end
end
return nil
]=]

-- Whether a variant's conditions hold: 1 or nil. Each list must hold; a list holds when one of
-- its brackets does; Charades' own conditions come from attributes, modifiers from MODS, the
-- rest is asked of the game.
local HOLDS = [=[
local conds = ...
if not conds or conds == "" then
    return 1
end
for list in gmatch(conds .. "\028", "([^\028]*)\028") do
    local any = nil
    for inside in gmatch(list, "%[([^%]]*)%]") do
        if not any then
            local ok, others = 1, ""
            for term in gmatch(inside .. ",", "([^,]*),") do
                if ok and term ~= "" then
                    local negate = strsub(term, 1, 1) == "!"
                    local body = negate and strsub(term, 2) or term
                    local mark = strsub(body, 1, 1)
                    local value = nil
                    if mark == "$" then
                        value = self:GetAttribute("own" .. strsub(body, 2)) == "1"
                    elseif mark == "%" then
                        value = self:RunAttribute("_mod", strsub(body, 2)) == 1
                    end
                    if value == nil then
                        if others == "" then
                            others = term
                        else
                            others = others .. "," .. term
                        end
                    elseif value == negate then
                        ok = nil
                    end
                end
            end
            if ok and others ~= "" then
                ok = SecureCmdOptionParse("[" .. others .. "] 1") == "1"
            end
            if ok then
                any = 1
            end
        end
    end
    if not any then
        return nil
    end
end
return 1
]=]

-- The variant step n takes now (0: none may be taken): the decided one, else among those whose
-- conditions hold (else those without conditions) one at random. With "step" as the second
-- argument, no pick: 1 when it may take a variant that is a step (not a "/wait"), else nil.
local CHOOSE = [=[
local n, question = ...
local node = PLAN.nodes[n]
local picked = PICKS[n]
if picked and not question then
    return picked
end
if not picked and not question and node.count == 1 and node.vars[1].conds == "" then
    return 1
end
-- The pool: the decided one, else the variants whose conditions hold, else those without
local pool, count = newtable(), 0
if picked then
    count, pool[1] = 1, picked
else
    local fallback, fallbackCount = newtable(), 0
    for i = 1, node.count do
        local conds = node.vars[i].conds
        if conds == "" then
            fallbackCount = fallbackCount + 1
            fallback[fallbackCount] = i
        elseif self:RunAttribute("_holds", conds) then
            count = count + 1
            pool[count] = i
        end
    end
    if count == 0 then
        pool, count = fallback, fallbackCount
    end
end
if question then
    for k = 1, count do
        if pool[k] > 0 and node.vars[pool[k]].kind ~= "w" then
            return 1
        end
    end
    return nil
end
if count == 0 then
    return 0
end
return pool[random(count)]
]=]

-- Lays the steps of a list ("1,2,3") out in order into LEAVES (step ids), WAITS (seconds of a
-- plain wait) and QUEUED; a step with groups is decided now and its group laid out in its
-- place. QUEUE_OPEN: a queued group's first step is still to come (it waits for a press).
local WALK = [=[
local ids = ...
for text in gmatch(ids, "%d+") do
    local n = tonumber(text)
    local node = PLAN.nodes[n]
    local wait = strmatch(node.flags, "w([%d%.]+)")
    if wait then
        COUNT = COUNT + 1
        LEAVES[COUNT] = n
        WAITS[COUNT] = tonumber(wait)
    else
        local mine, outer = nil, QGROUP_OPEN
        if strfind(node.flags, "q", 1, true) and not QUEUE_OPEN then
            QUEUE_OPEN = 1
            mine = 1
            -- the leaves of this /queue: its mark passes only among them, as in the sequence
            QGROUP_OPEN = n
        end
        local v = 0
        if strfind(node.flags, "s", 1, true) then
            v = self:RunAttribute("_choose", n)
            PICKS[n] = v
        end
        if v > 0 and node.vars[v].kind == "g" then
            self:RunAttribute("_walk", node.vars[v].payload)
        else
            COUNT = COUNT + 1
            LEAVES[COUNT] = n
            QUEUED[COUNT] = QUEUE_OPEN
            QGROUP[COUNT] = QGROUP_OPEN
            QUEUE_OPEN = nil
        end
        if mine then
            QUEUE_OPEN = nil
            QGROUP_OPEN = outer
        end
    end
end
]=]

-- A new use of plan id: decisions, sent steps and modifier keys start afresh
local BEGIN = [=[
local id = ...
if PLANS_SERIAL ~= self:GetAttribute("planserial") then
    PLANS = newtable()
    PLANS_SERIAL = self:GetAttribute("planserial")
end
if not PLANS[id] then
    self:RunAttribute("_parse", id)
end
PLAN = PLANS[id]
if not PLAN then
    CURRENT = nil
    return
end
CURRENT = id
PICKS, DONE, MODS = newtable(), newtable(), newtable()
LEAVES, WAITS, QUEUED, QGROUP = newtable(), newtable(), newtable(), newtable()
COUNT, QUEUE_OPEN, QGROUP_OPEN = 0, nil, nil
MODS.shift = IsShiftKeyDown()
MODS.ctrl = IsControlKeyDown()
MODS.alt = IsAltKeyDown()
MODS.lshift = IsLeftShiftKeyDown()
MODS.rshift = IsRightShiftKeyDown()
MODS.lctrl = IsLeftControlKeyDown()
MODS.rctrl = IsRightControlKeyDown()
MODS.lalt = IsLeftAltKeyDown()
MODS.ralt = IsRightAltKeyDown()
]=]

-- Combat started while a sequence ran: go on from where it is (attributes set by Lua then)
local RESTORE = [=[
STATE_SERIAL = self:GetAttribute("stateserial")
CURRENT = nil
local id = self:GetAttribute("current")
if not id then
    return
end
self:RunAttribute("_begin", id)
if not CURRENT then
    return
end
-- The keys held when the action started, not now
MODS = newtable()
for key in gmatch(self:GetAttribute("currentmods") or "", "[^,]+") do
    MODS[key] = 1
end
for n, v in gmatch(self:GetAttribute("currentpicks") or "", "(%d+):(%d+)") do
    PICKS[tonumber(n)] = tonumber(v)
end
for n in gmatch(self:GetAttribute("currentdone") or "", "%d+") do
    DONE[tonumber(n)] = 1
end
COUNT = 0
self:RunAttribute("_walk", PLAN.top)
-- The /queue marks the steps behind passed on (no step), as START and CONTINUE did
for i = 1, COUNT do
    local n = LEAVES[i]
    local v = PICKS[n]
    if QUEUED[i] and DONE[n] and v and (v == 0 or PLAN.nodes[n].vars[v].kind == "w") then
        self:RunAttribute("_passqueue", i)
    end
end
]=]

-- Leaf i with its variant v picked (0: nothing holds): no step when nothing holds or v is a
-- "/wait n", which is the pause before the next step, as in the sequence. Then it is decided
-- (when it is one the runner decides) and a /queue mark on it passes on. Returns 1 and the
-- pause (nil: none) when it is no step.
local NO_STEP = [=[
local i, v = ...
local n = LEAVES[i]
local node = PLAN.nodes[n]
if v > 0 and node.vars[v].kind ~= "w" then
    return nil
end
if not DONE[n] then
    if strfind(node.flags, "p", 1, true) or QUEUED[i] then
        PICKS[n] = v
        DONE[n] = 1
    end
    if QUEUED[i] then
        self:RunAttribute("_passqueue", i)
    end
end
return 1, v > 0 and tonumber(node.vars[v].payload) or nil
]=]

-- Where a "/queue" starts, a step that is none (NO_STEP): the next step of the same /queue
-- waits for the press instead (none: the mark is gone), as in the sequence
local PASS_QUEUE = [=[
local i = ...
for j = i + 1, COUNT do
    if not WAITS[j] then
        if QGROUP[j] == QGROUP[i] then
            QUEUED[j] = 1
        end
        return
    end
end
]=]

-- Leaf i after the steps that went with this press (START, CONTINUE), delay the pause before
-- it. A step after a pause is decided when its turn comes, as in the sequence: a /queue step or
-- one with nothing holding now stops the press here, and a /wait picked after a pause waits in
-- PEND to be decided with the step after it, should that one go now. Returns false when the
-- press stops; else the variant, 1 when it is no step, and the pause after it.
local TURN = [=[
local i, delay = ...
local n = LEAVES[i]
local node = PLAN.nodes[n]
if QUEUED[i] and delay > 0 then
    return false
end
local v = self:RunAttribute("_choose", n)
if v == 0 and delay > 0 then
    return false
end
local none = v == 0 or node.vars[v].kind == "w"
if none and delay > 0 then
    NPEND = NPEND + 1
    PEND[NPEND], PENDV[NPEND] = i, v
    return v, 1, tonumber(node.vars[v].payload)
end
if not none and (delay > 0 or QUEUED[i] or node.vars[v].kind == "q") then
    return false
end
for k = 1, NPEND do
    self:RunAttribute("_nostep", PEND[k], PENDV[k])
end
NPEND = 0
if none then
    local _, wait = self:RunAttribute("_nostep", i, v)
    return v, 1, wait
end
return v, nil, nil
]=]

-- The press that starts the current plan: the steps that need a press before the first pause
-- go with it. Returns the macro lines and the sent step ids.
local START = [=[
local lines, sent = "", ""
local running, gap = 0, nil
PEND, PENDV, NPEND = newtable(), newtable(), 0
for i = 1, COUNT do
    if WAITS[i] then
        gap = WAITS[i]
    else
        local n = LEAVES[i]
        local node = PLAN.nodes[n]
        local v, none, wait = self:RunAttribute("_turn", i, gap or ((running == 0) and 0 or 2))
        if not v then
            return lines, sent
        end
        gap = wait
        if not none then
            running = running + 1
            if strfind(node.flags, "p", 1, true) then
                PICKS[n] = v
                DONE[n] = 1
                sent = sent .. n .. ","
                if node.vars[v].payload ~= "" then
                    lines = lines .. node.vars[v].payload .. "\n"
                end
            end
        end
    end
end
return lines, sent
]=]

-- Continue: the next step that needs a press and was not sent (those whose conditions do not
-- hold now are passed over), and with it the ones after it without a pause between
local CONTINUE = [=[
local lines, sent = "", ""
local found, gap = nil, nil
PEND, PENDV, NPEND = newtable(), newtable(), 0
for i = 1, COUNT do
    if WAITS[i] then
        gap = WAITS[i]
    else
        local n = LEAVES[i]
        local node = PLAN.nodes[n]
        local slot = strfind(node.flags, "p", 1, true) or QUEUED[i]
        if not found then
            gap = nil
            if slot and not DONE[n] then
                local v = self:RunAttribute("_choose", n)
                if not self:RunAttribute("_nostep", i, v) then
                    DONE[n] = 1
                    PICKS[n] = v
                    found = 1
                    sent = sent .. n .. ","
                    if node.vars[v].payload ~= "" then
                        lines = lines .. node.vars[v].payload .. "\n"
                    end
                end
            end
        else
            -- After the step found, as in START
            local v, none, wait = self:RunAttribute("_turn", i, gap or 2)
            if not v then
                return lines, sent
            end
            gap = wait
            if not none and slot and not DONE[n] then
                DONE[n] = 1
                PICKS[n] = v
                sent = sent .. n .. ","
                if node.vars[v].payload ~= "" then
                    lines = lines .. node.vars[v].payload .. "\n"
                end
            end
        end
    end
end
return lines, sent
]=]

-- 1 when the current plan still has a step that needs a press and was not sent
local REMAINS = [=[
if not CURRENT then
    return nil
end
for i = 1, COUNT do
    local n = LEAVES[i]
    -- (one left to its turn counts only when it may be a step now: the sequence passes over
    -- one with nothing holding, or a /wait, by itself, and the runner does not hear of it)
    if not WAITS[i] and not DONE[n] and (strfind(PLAN.nodes[n].flags, "p", 1, true) or QUEUED[i])
        and self:RunAttribute("_choose", n, "step") then
        return 1
    end
end
return nil
]=]

-- The press itself (wrapped round the OnClick of the runner and of the other buttons that act
-- for it, before the button runs the macro): self is the button pressed, control the runner.
-- Acts on the release, as the out-of-combat buttons do; the press only clears the macro (and
-- the wheel key's press opens the wheel, CombatWheel.lua).
local CLICK = [=[
self:SetAttribute("type", nil)
self:SetAttribute("typerelease", nil)
self:SetAttribute("macrotext", nil)
if down then
    if strsub(button or "", 1, 5) == "Wheel" then
        control:RunAttribute("_wdown", button)
    end
    return
end
if STATE_SERIAL ~= control:GetAttribute("stateserial") then
    control:RunAttribute("_restore")
end
-- "N": Continue with nothing for the runner; "-": nothing at all
local kind, lines, sent = (button == "Continue") and "N" or "-", "", ""
local fav = strmatch(button or "", "^Fav(%d+)$")
local id = fav and control:GetAttribute("fav" .. fav)
if strsub(button or "", 1, 5) == "Wheel" then
    id = control:RunAttribute("_wrelease", button)
end
if button == "Cancel" then
    CURRENT = nil
    kind = "X"
elseif button == "Continue" or (id and id == CURRENT and control:RunAttribute("_remains")) then
    if CURRENT then
        kind = "C"
        lines, sent = control:RunAttribute("_continue")
    end
elseif id then
    control:RunAttribute("_begin", id)
    if CURRENT then
        kind = "S"
        COUNT = 0
        control:RunAttribute("_walk", PLAN.top)
        lines, sent = control:RunAttribute("_start")
    end
end
TOKEN = (TOKEN or 0) + 1
local token = "c" .. TOKEN
if lines ~= "" then
    self:SetAttribute("type", "macro")
    self:SetAttribute("typerelease", "macro")
    self:SetAttribute("macrotext", lines .. "]=] .. MARKER .. [=[ " .. token)
end
local picks = ""
if PICKS and CURRENT then
    for n, v in pairs(PICKS) do
        picks = picks .. n .. ":" .. v .. ","
    end
end
control:SetAttribute("report", kind .. "\031" .. (CURRENT or "") .. "\031" .. picks .. "\031" .. (sent or "") .. "\031" .. token)
]=]

-- A key the runner took for a while (the open wheel, a gamepad pair) back to what it is bound to
-- for the combat (a favorite, Continue, Cancel, the wheel: "ownkeys"), or to nothing (its own
-- binding).
-- What a gamepad pair bound to it (CombatPairs.lua's PBOUND) is then no longer known.
local OWN_KEY = [=[
local key = ...
if PBOUND then
    PBOUND[key] = "?"
end
local own = ";" .. (self:GetAttribute("ownkeys") or "")
local at = strfind(own, ";" .. key .. "=", 1, true)
if at then
    self:SetBindingClick(true, key, self, strmatch(own, "^[^;]*", at + strlen(key) + 2))
else
    self:ClearBinding(key)
end
]=]

Core.SNIPPETS = {
    _ownkey = OWN_KEY,
    _parse = PARSE, _mod = MOD, _holds = HOLDS, _choose = CHOOSE, _walk = WALK, _begin = BEGIN,
    _restore = RESTORE, _start = START, _continue = CONTINUE, _remains = REMAINS, _passqueue = PASS_QUEUE, _nostep = NO_STEP, _turn = TURN,
}
Core.CLICK = CLICK

-- Other parts of the runner (CombatWheel.lua): a table with snippets (name -> body, set on the
-- runner) and functions, each optional:
--   create(runner): makes its frames; may return a button that acts for the runner, and a
--     snippet to run before CLICK when it is pressed (to name its buttons)
--   load(add, runner): sets its attributes when combat starts; add(action) loads an action's
--     plan and gives its id
--   bind(runner): binds its keys to the runner, after the runner's own
--   unload(runner): after combat
--   sync(runner): after each press of the runner (down or up), before the sequence follows it
local parts = {}

-- Loading before combat ----------------------------------------------------------------------

local runner
local actionsById = {} -- plan id -> action, as loaded for this combat
local lastToken -- the report last followed
local bound = false

local function KeysOf(binding)
    local keys = {}
    for _, key in ipairs({ GetBindingKey(binding) }) do
        table.insert(keys, key)
    end
    return keys
end

-- The key that continues the sequence in combat, for the sequence panel; nil when none
function Core.ContinueKey()
    if not bound then
        return nil
    end
    local key = GetBindingKey("CHARADES_CONTINUE")
    return key and (GetBindingText and GetBindingText(key) or key) or nil
end

-- Charades' own conditions as loaded when combat started ("drawn", "item:Name" -> true/false),
-- so that the sequence agrees with the runner; nil out of combat
local frozen

-- The actions a key may use again in this combat: a favorite with a key, what the wheel holds
-- when it has a key (action -> true)
local reachable = {}

-- Whether using action again in combat reaches the runner (which then continues it)
function Core.CanUseAgain(action)
    return bound and reachable[action] == true or false
end

-- Whether one of Charades' own conditions held when combat started, nil when not loaded
function Core.Frozen(term)
    if bound and frozen then
        return frozen[term]
    end
    return nil
end

-- The key that cancels the sequence in combat; nil when none
function Core.CancelKey()
    if not bound then
        return nil
    end
    local key = GetBindingKey("CHARADES_CANCEL")
    return key and (GetBindingText and GetBindingText(key) or key) or nil
end

-- Loads the plans of the favorites and of the running sequence, the values of Charades' own
-- conditions and where the running sequence is, then points the keys at the runner. Runs when
-- combat starts, the last moment Lua may do this.
function Core.Load()
    if not runner or not ns.data or InCombatLockdown() then
        return
    end
    ns.Shortcuts.BeginCombat()
    local own = {}
    local ids = {}
    actionsById = {}
    local function Add(action)
        if type(action) ~= "string" or action == "" then
            return nil
        end
        if not ids[action] then
            table.insert(actionsById, action)
            ids[action] = #actionsById
            runner:SetAttribute("plan" .. #actionsById, ns.CombatPlan.Compile(action, own))
        end
        return ids[action]
    end
    reachable = {}
    for index = 1, ns.FAVORITE_BINDINGS do
        local favorite = ns.data.favorites[index]
        runner:SetAttribute("fav" .. index, Add(favorite))
        if favorite and #KeysOf("CHARADES_FAV" .. index) > 0 then
            reachable[favorite] = true
        end
    end
    local wheelKeyed = #KeysOf("CHARADES_WHEEL") > 0
    for _, part in ipairs(parts) do
        if part.load then
            part.load(function(action)
                if wheelKeyed and type(action) == "string" and action ~= "" then
                    reachable[action] = true
                end
                return Add(action)
            end, runner)
        end
    end
    local action, run, behind = ns.SequenceForCombat()
    local current = action and Add(action)
    frozen = {}
    for index, value in ipairs(ns.CombatPlan.OwnValues(own)) do
        runner:SetAttribute("own" .. index, value)
        frozen[own[index]] = value == "1"
    end
    runner:SetAttribute("planserial", (runner:GetAttribute("planserial") or 0) + 1)
    -- Where the running sequence is (the runner reads it at its next press)
    local picks, done, mods = "", "", {}
    if current then
        picks, done = ns.CombatPlan.Describe(run.tree, run.decided, behind)
        for key, held in pairs(run.mods or {}) do
            if held == true then
                table.insert(mods, key)
            end
        end
    end
    runner:SetAttribute("current", current)
    runner:SetAttribute("currentpicks", picks)
    runner:SetAttribute("currentdone", done)
    runner:SetAttribute("currentmods", table.concat(mods, ","))
    runner:SetAttribute("stateserial", (runner:GetAttribute("stateserial") or 0) + 1)
    -- The keys: every favorite (so the runner knows each use), Continue and Cancel. Priority
    -- bindings, above the out-of-combat ones of Secure.lua.
    -- "ownkeys" lists them (the wheel adds its own), for giving back a key taken for a while: by the
    -- open wheel, by a gamepad pair (CombatPairs.lua).
    ClearOverrideBindings(runner)
    local ownKeys = {}
    local function Bind(binding, button)
        for _, key in ipairs(KeysOf(binding)) do
            SetOverrideBindingClick(runner, true, key, RUNNER, button)
            table.insert(ownKeys, key .. "=" .. button)
        end
    end
    for index = 1, ns.FAVORITE_BINDINGS do
        if ns.data.favorites[index] then
            Bind("CHARADES_FAV" .. index, "Fav" .. index)
        end
    end
    Bind("CHARADES_CONTINUE", "Continue")
    Bind("CHARADES_CANCEL", "Cancel")
    runner:SetAttribute("ownkeys", table.concat(ownKeys, ";"))
    for _, part in ipairs(parts) do
        if part.bind then
            part.bind(runner)
        end
    end
    bound = true
end

-- After combat the keys go back to Secure.lua's buttons and their normal bindings
function Core.Unload()
    if not runner or InCombatLockdown() then
        return
    end
    ClearOverrideBindings(runner)
    bound = false
    frozen = nil
    for _, part in ipairs(parts) do
        if part.unload then
            part.unload(runner)
        end
    end
end

-- After a press: the sequence follows the runner's report
local function Follow(self)
    local report = self:GetAttribute("report")
    local kind, id, decided, sentIds, token = ns.CombatPlan.ReadReport(report)
    if not token or token == lastToken then
        return
    end
    lastToken = token
    local action = id and actionsById[id]
    local macroRan = not next(sentIds) or ns.SentMarker() == token
    if not macroRan then
        ns.Print("the game did not run the step (chat text or a command).")
    end
    if kind == "X" then
        ns.CancelSequence()
    elseif kind == "S" and action then
        local run = ns.NewRun(action)
        local byStep, sent = ns.CombatPlan.ByStep(run.tree, decided, sentIds)
        run.decided = byStep
        ns.StartCombatRun(action, run, sent)
    elseif kind == "C" and action then
        local sequence = ns.GetSequence()
        if sequence and sequence.action == action and sequence.run.combat then
            local byStep, sent = ns.CombatPlan.ByStep(sequence.run.tree, decided, sentIds)
            ns.FollowCombatContinue(action, byStep, sent)
        elseif not next(sentIds) then
            -- The sequence is not the runner's (started from the menu in combat): Continue as
            -- without the runner
            ns.ContinueSequence(false)
        end
    elseif kind == "N" then
        -- Nothing for the runner (Continue without a sequence it knows): Continue as without it
        ns.ContinueSequence(false)
    end
end

local function Synced(self)
    for _, part in ipairs(parts) do
        if part.sync then
            part.sync(self)
        end
    end
end

local function OnPostClick(_, _, down)
    Synced(runner)
    if not down then
        Follow(runner)
    end
end

local function CreatePart(part)
    for name, body in pairs(part.snippets or {}) do
        runner:SetAttribute(name, body)
    end
    local button, prefix = nil, nil
    if part.create then
        button, prefix = part.create(runner)
    end
    if button then
        SecureHandlerWrapScript(button, "OnClick", runner, (prefix or "") .. CLICK)
        button:SetScript("PostClick", OnPostClick)
    end
end

-- Buttons that act for the runner (Core.Forward): { button, prefix, done }
local forwards = {}

local function ApplyForwards()
    if not runner or InCombatLockdown() then
        return
    end
    for _, forward in ipairs(forwards) do
        if not forward.done then
            forward.done = true
            SecureHandlerWrapScript(forward.button, "OnClick", runner, forward.prefix .. CLICK)
            forward.button:HookScript("PostClick", function(_, mouseButton, down)
                if InCombatLockdown() then
                    OnPostClick(nil, mouseButton, down)
                end
            end)
        end
    end
end

local function Create()
    ApplyForwards()
    if runner or InCombatLockdown() or not SecureHandlerWrapScript then
        return
    end
    runner = CreateFrame("Button", RUNNER, UIParent, "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
    runner:RegisterForClicks("AnyUp", "AnyDown")
    runner:SetAttribute("useOnKeyDown", false)
    for name, body in pairs(Core.SNIPPETS) do
        runner:SetAttribute(name, body)
    end
    SecureHandlerWrapScript(runner, "OnClick", runner, CLICK)
    runner:SetScript("PostClick", OnPostClick)
    runner:Hide()
    for _, part in ipairs(parts) do
        CreatePart(part)
    end
    ApplyForwards()
end

-- Another button acts for the runner when prefix (a snippet run first) lets it: prefix ends
-- with a plain return for a click the button handles itself. Done when the runner is made
-- (after combat, should the button come during a /reload in combat).
function Core.Forward(button, prefix)
    table.insert(forwards, { button = button, prefix = prefix })
    ApplyForwards()
end

function Core.AddPart(part)
    table.insert(parts, part)
    if runner then
        CreatePart(part)
    end
end

Create()
ns.OnCombatStart(Core.Load)
ns.OnCombatEnd(function()
    -- (a /reload in combat could not create it)
    Create()
    Core.Unload()
end)
