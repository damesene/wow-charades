local _, ns = ...

-- The Edit action window: write an action one step per line, see what it would do right now
-- (a simulation: nothing runs in the game, the sequence panel stays as it is) and read the guide
-- with examples to insert. Opened by the button next to the editor's Action field (Done puts the
-- action back), by the "?" there, and by /charades actions (on its own: only Close).
--
--   +--------------------------------------+-------------------+
--   | Action, one step per line            | Guide (topics)    |
--   |                                      |  syntax           |
--   | 46 / 750                             |  text             |
--   | What it does now        [Roll again] |  example [Insert] |
--   |  steps ...                           |                   |
--   | Keys held: none (Roll again) [model] |                   |
--   |                       [Play] [Stop]  |                   |
--   |                                      |   [Done] [Cancel] |
--   +--------------------------------------+-------------------+

local DEFAULT_WIDTH, DEFAULT_HEIGHT = 960, 640
local MIN_WIDTH, MIN_HEIGHT = 860, 540
local MAX_WIDTH, MAX_HEIGHT = 1400, 1100
local PADDING = 20
local TOP = 72 -- below the title and the hint (up to two lines)
local GUIDE_WIDTH = 310
local BUTTONS_HEIGHT = 44
local SIM_HEIGHT = 180 -- the simulation's (and the model's) height unless dragged otherwise
local MIN_SIM_HEIGHT, MIN_FIELD_HEIGHT = 100, 80 -- the divider keeps both parts at least this tall
local MODEL_WIDTH = 170 -- the model of your character beside the simulation
-- Under the action field: counter, the simulation's header, the simulation, the modifier row
local BELOW_SIM = 18 + 24 + 28 -- under the field and around the simulation: counter, title, keys
local simHeight = SIM_HEIGHT -- the simulation's height now (what the window has room for)
local wantedSimHeight = SIM_HEIGHT -- as dragged with the divider; a smaller window gives it back later
local dividerDragY, dividerStartHeight -- while the divider is dragged: where it started
local LINE_HEIGHT = 14
local UPDATE_DELAY = 0.15 -- after typing, before the simulation follows
local REFRESH_INTERVAL = 0.5 -- the game may change (target, combat, mount): look again

local window
local guideTopic = 1
local heldMods -- the modifier keys held at the last Roll again (nil: none)
local editingAction = false -- opened for the editor's Action field (Done puts it back)
local dirty, dirtyAt = false, 0 -- typed since the last simulation, and when
local play -- the playback on the model: { steps, current, next, nextAt, waiting, doneAt }
local UpdatePlayButton -- below, with the playback
local pendingSounds = {} -- sounds of the animation playing on the model, still to come: { at, kit }
local StartPlayback -- below, with the playback: StartPlayback(from) plays from that step

local function Number(value, fallback)
    return type(value) == "number" and value or fallback
end

-- A width the client may not have worked out yet (0 before the first layout)
local function Width(frame, fallback)
    local width = frame:GetWidth()
    return (type(width) == "number" and width > 0) and width or fallback
end

local function CreateTextButton(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function Label(parent, font, text)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(font)
    label:SetJustifyH("LEFT")
    if text then
        label:SetText(text)
    end
    return label
end

-- A font string's height after wrapping (an estimate when the client gives none)
local function HeightOf(label, lines)
    return math.max(LINE_HEIGHT, Number(label:GetStringHeight(), (lines or 1) * LINE_HEIGHT))
end

-- Simulation ---------------------------------------------------------------------------------

-- Pool of rows: a row is a frame with its widgets, reused on every redraw
local function SimRow(index)
    local rows = window.simRows
    if rows[index] then
        return rows[index]
    end
    local row = CreateFrame("Frame", nil, window.simContent)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetPoint("TOPLEFT", 0, -1)
    row.delay = Label(row, ns.fonts.small)
    row.delay:SetPoint("TOPLEFT", 18, -2)
    row.delay:SetWidth(38)
    row.text = Label(row, ns.fonts.buttonHighlight)
    row.text:SetPoint("TOPLEFT", 60, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.text:SetWordWrap(false)
    row.strike = row:CreateTexture(nil, "OVERLAY")
    row.strike:SetColorTexture(0.6, 0.6, 0.6, 0.9)
    row.strike:SetHeight(1)
    row.strike:SetPoint("LEFT", row.text, "LEFT", 0, 0)
    row.strike:Hide()
    row.detail = Label(row, ns.fonts.small)
    row.detail:SetPoint("TOPLEFT", 60, -16)
    row.detail:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.detail:SetWordWrap(true)
    -- The step playing on the model
    row.highlight = row:CreateTexture(nil, "BACKGROUND")
    row.highlight:SetAllPoints()
    row.highlight:SetColorTexture(1, 0.82, 0, 0.15)
    row.highlight:Hide()
    -- A click plays the action on the model from this step on
    local hover = row:CreateTexture(nil, "BACKGROUND")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.06)
    hover:Hide()
    row:EnableMouse(true)
    row:SetScript("OnEnter", function() hover:Show() end)
    row:SetScript("OnLeave", function() hover:Hide() end)
    row:SetScript("OnHide", function() hover:Hide() end)
    row:SetScript("OnMouseUp", function(self, button)
        if (button == nil or button == "LeftButton") and self.stepIndex then
            StartPlayback(self.stepIndex, true)
        end
    end)
    rows[index] = row
    return row
end

local function Colored(color, text)
    return "|cff" .. color .. text .. "|r"
end

-- "%t" is filled in by the game: shown as it is, with what it means
local function WithTarget(text)
    return (string.gsub(text, "%%t", "%%t" .. Colored("999999", " (your target)")))
end

-- The lines under a step: what it is, why it waits, its variants
local function DetailLines(step)
    local lines = {}
    local kindColor = step.kind == "unknown" and "ff6666" or "aaaaaa"
    table.insert(lines, Colored(kindColor, step.description))
    if step.waits then
        table.insert(lines, Colored("ffd200", "Waits for you: " .. step.waits))
    end
    if step.variants then
        if step.random then
            local parts = {}
            for _, variant in ipairs(step.variants) do
                table.insert(parts, variant.chosen and Colored("ffffff", WithTarget(variant.text)) or Colored("888888", WithTarget(variant.text)))
            end
            table.insert(lines, Colored("aaaaaa", "Random: ") .. table.concat(parts, Colored("666666", "  |  ")))
        else
            for _, variant in ipairs(step.variants) do
                local state
                if variant.holds == nil then
                    state = Colored("888888", "otherwise")
                elseif variant.holds then
                    state = Colored("55dd55", "holds now")
                else
                    state = Colored("dd7755", "not now")
                end
                local prefix = variant.conditions and (Colored("66b3ff", variant.conditions) .. " ") or ""
                local mark = variant.chosen and Colored("ffffff", "> ") or "   "
                table.insert(lines, mark .. prefix .. WithTarget(variant.text) .. "  " .. state)
            end
        end
    end
    return lines
end

local function DelayText(step, index)
    if index == 1 and step.delay == 0 then
        return "start"
    end
    return "+" .. string.format("%g", step.delay) .. " s"
end

local function RenderSimulation()
    local result = window.result or { steps = {}, warnings = {} }
    local width = Width(window.simScroll, 400) - 4
    window.simContent:SetWidth(width)
    local y = 0
    local used = 0
    -- Warnings first, one per line
    window.simWarnings:ClearAllPoints()
    window.simWarnings:SetPoint("TOPLEFT", 0, 0)
    window.simWarnings:SetWidth(width)
    if #result.warnings > 0 then
        local lines = {}
        for _, warning in ipairs(result.warnings) do
            table.insert(lines, Colored("ff9933", "! " .. warning))
        end
        window.simWarnings:SetText(table.concat(lines, "\n"))
        window.simWarnings:Show()
        y = y + HeightOf(window.simWarnings, #lines) + 6
    else
        window.simWarnings:SetText("")
        window.simWarnings:Hide()
    end
    if #result.steps == 0 then
        local typed = strtrim(window.input:GetText() or "") ~= ""
        window.simEmpty:SetText(typed and "Does nothing right now." or "Type an action to see what it does.")
        window.simEmpty:Show()
        window.simEmpty:ClearAllPoints()
        window.simEmpty:SetPoint("TOPLEFT", 0, -y)
    else
        window.simEmpty:Hide()
    end
    for index, step in ipairs(result.steps) do
        used = index
        local row = SimRow(index)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetWidth(width)
        row.stepIndex = index
        row.delay:SetText(DelayText(step, index))
        row.text:SetText(WithTarget(step.text))
        local playing = play ~= nil and play.current == index
        ns.PaintStepText(row.text, row.strike, step, playing)
        row.highlight:SetShown(playing)
        row.icon:SetShown(step.waits ~= nil)
        if step.waits then
            row.icon:SetTexture(ns.STEP_WAITS_ICON)
        end
        local lines = DetailLines(step)
        row.detail:SetWidth(width - 60)
        row.detail:SetText(table.concat(lines, "\n"))
        local height = 16 + HeightOf(row.detail, #lines) + 6
        row:SetHeight(height)
        row:Show()
        y = y + height
    end
    for index = used + 1, #window.simRows do
        window.simRows[index]:Hide()
    end
    window.simContent:SetHeight(math.max(1, y))
    local maximum = math.max(0, y - Number(window.simScroll:GetHeight(), simHeight - 12))
    if Number(window.simScroll:GetVerticalScroll(), 0) > maximum then
        window.simScroll:SetVerticalScroll(maximum)
    end
end

local function CurrentAction()
    return ns.LinesToAction(window.input:GetText() or "")
end

local function UpdateCounter(action)
    local count = ns.CharacterCount(action)
    window.counter:SetText(count .. " / " .. ns.MAX_ACTION)
    if count > ns.MAX_ACTION then
        window.counter:SetTextColor(1, 0.35, 0.35)
    else
        window.counter:SetTextColor(0.6, 0.6, 0.6)
    end
end

local function Simulate()
    if not window then
        return
    end
    dirty = false
    local action = CurrentAction()
    UpdateCounter(action)
    window.result = ns.SimulateAction(action, window.picks, heldMods)
    RenderSimulation()
    UpdatePlayButton()
end

-- Guide --------------------------------------------------------------------------------------

local function GuideWidget(kind, index)
    local pool = window.guidePool[kind]
    if pool[index] then
        return pool[index]
    end
    local widget
    if kind == "button" then
        widget = CreateTextButton(window.guideContent, "Insert", 56, nil)
        widget:SetHeight(18)
    elseif kind == "emote" then
        -- An emote's command: a click shows it on the model
        widget = CreateFrame("Button", nil, window.guideContent)
        widget:SetHeight(18)
        widget.label = Label(widget, ns.fonts.buttonHighlight)
        widget.label:SetPoint("LEFT", 0, 0)
        local highlight = widget:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(1, 1, 1, 0.1)
    else
        local fonts = { heading = ns.fonts.title, syntax = ns.fonts.gold, text = ns.fonts.small, example = ns.fonts.buttonHighlight, mark = ns.fonts.small }
        widget = Label(window.guideContent, fonts[kind])
        widget:SetWordWrap(true)
    end
    pool[index] = widget
    return widget
end

local InsertExample -- below
local PreviewEmote -- with the playback: an emote on the model

-- Search: one field over the topics; each topic shows what matches in it, the tabs how much
local guideQuery = ""

local function Fold(text)
    return ns.Fold and ns.Fold(text) or string.lower(text or "")
end

local function EntryMatches(entry, query)
    if query == "" then
        return true
    end
    if entry.heading then
        return false
    end
    local parts = { entry.syntax or "", entry.text or "" }
    for _, example in ipairs(entry.examples or {}) do
        table.insert(parts, example)
    end
    return string.find(Fold(table.concat(parts, "\n")), query, 1, true) ~= nil
end

local function EmoteMatches(emote, query)
    if query == "" or string.find(Fold(emote.command), query, 1, true) or string.find(Fold(emote.token), query, 1, true) then
        return true
    end
    -- Other names of the same emote (/lol, /rofl for laugh)
    for _, alias in ipairs(emote.aliases or {}) do
        if string.find(Fold(alias), query, 1, true) then
            return true
        end
    end
    return false
end

-- In the Emotes tab: matches the search, and has an animation when only those are wanted
local function EmoteShown(emote, query, anims)
    if ns.db.guideAnimatedOnly and not anims[emote.token] then
        return false
    end
    return EmoteMatches(emote, query)
end

-- The topics: the guide's, then all the emotes the game knows, then the game's windows
local function EmotesTab()
    return #ns.ACTION_GUIDE + 1
end

local function ShortcutsTab()
    return #ns.ACTION_GUIDE + 2
end

-- In the Shortcuts tab: a window of this client whose name or word matches the search
local function ShortcutMatches(shortcut, query)
    return query == "" or string.find(Fold(shortcut.name), query, 1, true) ~= nil
        or string.find(Fold(ns.Shortcuts.StepFor(shortcut.id)), query, 1, true) ~= nil
end

local function Matches(index, query)
    local count = 0
    if index == EmotesTab() then
        local anims = ns.EmoteAnimations and ns.EmoteAnimations() or {}
        for _, emote in ipairs(ns.GetEmoteList()) do
            if EmoteShown(emote, query, anims) then
                count = count + 1
            end
        end
    elseif index == ShortcutsTab() then
        for _, shortcut in ipairs(ns.Shortcuts.AvailableWindows()) do
            if ShortcutMatches(shortcut, query) then
                count = count + 1
            end
        end
    else
        for _, entry in ipairs(ns.ACTION_GUIDE[index].entries) do
            if not entry.heading and EntryMatches(entry, query) then
                count = count + 1
            end
        end
    end
    return count
end

local function TopicTitle(index)
    if index == EmotesTab() then
        return "Emotes"
    elseif index == ShortcutsTab() then
        return "Shortcuts"
    end
    return ns.ACTION_GUIDE[index].title
end

-- The tabs: the open one highlighted; while searching, how much each has (none: faded)
local function UpdateTabs()
    for index, tab in ipairs(window.guideTabs) do
        local title = TopicTitle(index)
        if (index == EmotesTab() or index == ShortcutsTab()) and guideQuery == "" then
            title = title .. " (" .. Matches(index, "") .. ")"
        end
        local count = guideQuery ~= "" and Matches(index, guideQuery) or nil
        if count then
            title = title .. " (" .. count .. ")"
        end
        tab:SetText(title)
        tab:SetAlpha(count == 0 and 0.5 or 1)
        if index == guideTopic then
            tab:LockHighlight()
        else
            tab:UnlockHighlight()
        end
    end
end

local function RenderGuide()
    UpdateTabs()
    local query = guideQuery
    local width = Width(window.guideScroll, GUIDE_WIDTH - 32) - 6
    window.guideContent:SetWidth(width)
    local counts = { heading = 0, syntax = 0, text = 0, example = 0, button = 0, emote = 0, mark = 0 }
    local y = 0
    local function Place(kind, text, indent, gap, room)
        counts[kind] = counts[kind] + 1
        local label = GuideWidget(kind, counts[kind])
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", indent or 0, -y)
        label:SetWidth(room or (width - (indent or 0)))
        label:SetText(text)
        label:Show()
        local height = HeightOf(label)
        y = y + height + (gap or 2)
        return label, height
    end
    local function InsertButton(top, text)
        counts.button = counts.button + 1
        local button = GuideWidget("button", counts.button)
        button:ClearAllPoints()
        button:SetPoint("TOPRIGHT", window.guideContent, "TOPLEFT", width, -top + 2)
        button:SetScript("OnClick", function() InsertExample(text) end)
        button.example = text
        button:Show()
    end
    local shown = 0
    if guideTopic == EmotesTab() then
        -- Only the emotes with an animation, or all (off by default)
        local check = window.animatedOnly
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", 0, -y)
        check:SetChecked(ns.db.guideAnimatedOnly and true or false)
        check:Show()
        y = y + 24
        if query == "" then
            Place("text", "Click an emote to see it on your character.", 0, 6)
        end
        local anims = ns.EmoteAnimations and ns.EmoteAnimations() or {}
        local hidden = 0
        for _, emote in ipairs(ns.GetEmoteList()) do
            if not EmoteShown(emote, query, anims) and EmoteMatches(emote, query) then
                hidden = hidden + 1
            end
            if EmoteShown(emote, query, anims) then
                shown = shown + 1
                local top = y
                counts.emote = counts.emote + 1
                local name = GuideWidget("emote", counts.emote)
                name:ClearAllPoints()
                name:SetPoint("TOPLEFT", 0, -top)
                name:SetWidth(width - 62 - 70)
                name.label:SetText(emote.command)
                name.command = emote.command
                name:SetScript("OnClick", function() PreviewEmote(emote.command) end)
                name:Show()
                counts.mark = counts.mark + 1
                local mark = GuideWidget("mark", counts.mark)
                mark:ClearAllPoints()
                mark:SetPoint("TOPLEFT", width - 62 - 66, -top - 3)
                mark:SetWidth(62)
                mark:SetText(anims[emote.token] and Colored("88cc88", "animated") or Colored("777777", "text only"))
                mark:Show()
                InsertButton(top, emote.command)
                y = top + 22
            end
        end
        -- The filter hides some that match: say so, or a search would seem to find nothing
        if hidden > 0 and query ~= "" then
            Place("text", Colored("aaaaaa", hidden .. " more without an animation (Animated only is on)."), 0, 4)
            shown = shown + 1
        end
    elseif guideTopic == ShortcutsTab() then
        if query == "" then
            Place("text", "Opens one of the game's windows, in combat too. The game does not let addons open "
                .. "the ones marked in combat: they only say so in chat.", 0, 8)
        end
        for _, shortcut in ipairs(ns.Shortcuts.AvailableWindows()) do
            if ShortcutMatches(shortcut, query) then
                shown = shown + 1
                local step = ns.Shortcuts.StepFor(shortcut.id)
                local text = shortcut.name .. "  " .. Colored("9fd0ff", step)
                if shortcut.protected then
                    text = text .. "  " .. Colored("777777", "not in combat")
                end
                local top = y
                local _, height = Place("example", text, 0, 4, width - 62)
                InsertButton(top, step)
                y = math.max(y, top + math.max(height, 18) + 4)
            end
        end
    else
        for _, entry in ipairs(ns.ACTION_GUIDE[guideTopic].entries) do
            -- While searching, headings go (what they head may not show)
            if entry.heading and query == "" then
                y = y + 6
                Place("heading", entry.heading, 0, 6)
            elseif not entry.heading and EntryMatches(entry, query) then
                shown = shown + 1
                if entry.syntax then
                    Place("syntax", ns.DisplayStep(entry.syntax), 0, 2)
                end
                if entry.text then
                    Place("text", entry.text, 0, 4)
                end
                for _, example in ipairs(entry.examples or {}) do
                    local top = y
                    local _, height = Place("example", Colored("9fd0ff", ns.DisplayStep(example)), 8, 4, width - 8 - 62)
                    InsertButton(top, example)
                    y = math.max(y, top + math.max(height, 18) + 4)
                end
                y = y + 8
            end
        end
    end
    -- Nothing in this topic: where there is something
    if query ~= "" and shown == 0 then
        local elsewhere = {}
        for index = 1, #window.guideTabs do
            local count = Matches(index, query)
            if index ~= guideTopic and count > 0 then
                table.insert(elsewhere, TopicTitle(index) .. " (" .. count .. ")")
            end
        end
        Place("text", #elsewhere > 0 and ("Nothing here: see " .. table.concat(elsewhere, ", ") .. ".")
            or "Nothing found.", 0, 4)
    end
    for kind, pool in pairs(window.guidePool) do
        for index = counts[kind] + 1, #pool do
            pool[index]:Hide()
        end
    end
    if guideTopic ~= EmotesTab() then
        window.animatedOnly:Hide()
    end
    window.guideContent:SetHeight(math.max(1, y))
    window.guideScroll:SetVerticalScroll(0)
end

local function ShowTopic(index)
    guideTopic = index
    RenderGuide()
end

-- The example on lines of its own after the line with the cursor (converted to one step per
-- line, as the field shows the action)
function InsertExample(example)
    local lines = ns.ActionToLines(example)
    local text = window.input:GetText() or ""
    local position = Number(window.input:GetCursorPosition(), #text)
    local lineEnd = string.find(text, "\n", position + 1, true) or (#text + 1)
    local before = string.sub(text, 1, lineEnd - 1)
    local after = string.sub(text, lineEnd)
    local insert = (strtrim(before) == "" and "" or "\n") .. lines
    window.input:SetText(before .. insert .. after)
    window.input:SetCursorPosition(#before + #insert)
    window.input:SetFocus()
    Simulate()
end

-- Model and playback -------------------------------------------------------------------------
-- Play walks the simulated steps in real time on a model of your character: emotes play their
-- animation (ns.EMOTE_ANIMS, generated from the game's tables), chat shows as a bubble, other
-- commands as a note. A step that would wait for you waits for Continue here. Nothing is sent.

local STAND = 0 -- the model's standing animation
local MODEL_ZOOM = 1.3 -- camera distance: 1 is the game's own, more is further away
local ONCE_FALLBACK = 3 -- seconds: a one-off animation goes back to standing at the latest then
local DONE_HOLD = 2 -- seconds the last step stays marked after the end
local BUBBLE_TIME = 4

local pose = STAND -- a lasting animation (a dance, sitting) the model keeps until the next emote
local onceUntil -- when a one-off animation goes back to the pose at the latest

-- Which client's tables apply: retail (12.x) or WoW Forever, decided once
local flavor
local function Flavor()
    if not flavor then
        local build = GetBuildInfo and select(4, GetBuildInfo())
        flavor = (type(build) == "number" and build >= 120000) and "mainline" or "forever"
    end
    return flavor
end

local function Anims()
    return (ns.EMOTE_ANIMS or {})[Flavor()] or {}
end

ns.EmoteAnimations = Anims

-- The emote's voice for your character's race and sex, played with it (only some emotes have one).
-- One at a time: a new emote or Stop ends the one that plays.
local voiceHandle

local function StopVoice()
    pendingSounds = {}
    if voiceHandle and StopSound then
        StopSound(voiceHandle)
    end
    voiceHandle = nil
end

-- Sounds in the animation itself (the claps of /applaud), from your character's model: played at
-- their times from the start of the animation; a new emote or Stop drops the ones still to come

local function AnimSounds(anim)
    local data = (ns.EMOTE_ANIM_SOUNDS or {})[Flavor()]
    if not data or not UnitRace then
        return nil
    end
    local _, _, race = UnitRace("player")
    local pair = type(race) == "number" and data.races and data.races[race]
    local model = pair and pair[UnitSex and UnitSex("player") == 3 and 2 or 1]
    local byAnim = model and data.models and data.models[model]
    return byAnim and byAnim[anim]
end

local function ScheduleAnimSounds(anim)
    pendingSounds = {}
    local now = GetTime()
    for _, event in ipairs(AnimSounds(anim) or {}) do
        for index = 2, #event do
            table.insert(pendingSounds, { at = now + event[index] / 1000, kit = event[1] })
        end
    end
end

local function PlayDueSounds()
    if #pendingSounds == 0 or not PlaySound then
        return
    end
    local now = GetTime()
    for index = #pendingSounds, 1, -1 do
        local sound = pendingSounds[index]
        if now >= sound.at then
            table.remove(pendingSounds, index)
            PlaySound(sound.kit, "SFX")
        end
    end
end

local function PlayVoice(token)
    StopVoice()
    local voices = (ns.EMOTE_SOUNDS or {})[Flavor()]
    local byRace = voices and token and voices[token]
    if not byRace or not PlaySound or not UnitRace then
        return
    end
    local _, _, race = UnitRace("player")
    local kits = type(race) == "number" and byRace[race]
    -- UnitSex: 2 male, 3 female
    local kit = kits and kits[UnitSex and UnitSex("player") == 3 and 2 or 1]
    if type(kit) == "number" and kit > 0 then
        -- Character speech: the Dialog channel, as the game plays emote voices
        local _, handle = PlaySound(kit, "Dialog")
        voiceHandle = handle
    end
end

local function SetModelAnimation(id)
    if window.model.SetAnimation then
        window.model:SetAnimation(id)
    end
end

local function ShowBubble(text, color)
    local bubble = window.bubble
    bubble.text:SetText(text)
    bubble.text:SetTextColor(color[1], color[2], color[3])
    -- At most as tall as the model's box (a long text is cut short)
    bubble:SetHeight(math.min(HeightOf(bubble.text) + 10, simHeight - 12))
    bubble:Show()
    bubble.hideAt = GetTime() + BUBBLE_TIME
end

-- The colour the chat frame gives that kind of chat (white without it)
local function ChatColor(chatType)
    local info = ChatTypeInfo and ChatTypeInfo[chatType]
    if info and info.r then
        return { info.r, info.g, info.b }
    end
    return { 1, 1, 1 }
end

local CHAT_LABELS = {
    ["/p"] = { "PARTY", "Party" }, ["/party"] = { "PARTY", "Party" }, ["/g"] = { "GUILD", "Guild" }, ["/guild"] = { "GUILD", "Guild" },
    ["/o"] = { "OFFICER", "Officer" }, ["/officer"] = { "OFFICER", "Officer" }, ["/ra"] = { "RAID", "Raid" }, ["/raid"] = { "RAID", "Raid" },
    ["/rw"] = { "RAID_WARNING", "Raid Warning" }, ["/raidwarning"] = { "RAID_WARNING", "Raid Warning" },
    ["/i"] = { "INSTANCE_CHAT", "Instance" }, ["/instance"] = { "INSTANCE_CHAT", "Instance" },
    ["/bg"] = { "BATTLEGROUND", "Battleground" }, ["/battleground"] = { "BATTLEGROUND", "Battleground" },
}

-- What a step does on the model: an animation, a bubble or a note
local function Perform(step)
    if step.skipped then
        return
    end
    local name = UnitName and UnitName("player") or "You"
    if type(name) ~= "string" then
        name = "You"
    end
    local text = step.text
    local command, rest = string.match(text, "^(/%S+)%s*(.-)$")
    command = command and string.lower(command)
    if step.kind == "emote" then
        local token = ns.EmoteTokenFor and ns.EmoteTokenFor(command)
        PlayVoice(token)
        local anim = Anims()[token or ""]
        if anim then
            SetModelAnimation(anim[1])
            ScheduleAnimSounds(anim[1])
            if anim[2] == "once" then
                -- As in the game: a wave ends a dance or gets you up; then you stand
                -- (at the latest after its last sound: some claps come after 3 s)
                local last = 0
                for _, event in ipairs(AnimSounds(anim[1]) or {}) do
                    last = math.max(last, event[#event] / 1000)
                end
                pose, onceUntil = STAND, GetTime() + math.max(ONCE_FALLBACK, last + 0.5)
            else
                pose, onceUntil = anim[1], nil
            end
        else
            ShowBubble(text .. "  (no animation)", { 0.7, 0.7, 0.7 })
        end
        return
    end
    -- Chat and commands keep the pose: talking does not get you up in the game either
    if step.kind == "say" then
        ShowBubble(name .. " says: " .. text, ChatColor("SAY"))
    elseif step.kind == "chat" then
        if command == "/s" or command == "/say" then
            ShowBubble(name .. " says: " .. rest, ChatColor("SAY"))
        elseif command == "/y" or command == "/yell" or command == "/sh" or command == "/shout" then
            ShowBubble(name .. " yells: " .. rest, ChatColor("YELL"))
        elseif command == "/e" or command == "/em" or command == "/me" or command == "/emote" then
            ShowBubble(name .. " " .. rest, ChatColor("EMOTE"))
        elseif CHAT_LABELS[command] then
            ShowBubble("[" .. CHAT_LABELS[command][2] .. "] " .. name .. ": " .. rest, ChatColor(CHAT_LABELS[command][1]))
        elseif command == "/w" or command == "/whisper" or command == "/t" or command == "/tell" or command == "/send" then
            local target, message = string.match(rest, "^(%S+)%s*(.-)$")
            ShowBubble("To " .. (target or "?") .. ": " .. (message or ""), ChatColor("WHISPER_INFORM"))
        elseif command == "/r" or command == "/reply" then
            ShowBubble("Reply: " .. rest, ChatColor("WHISPER_INFORM"))
        else
            ShowBubble("[" .. string.sub(command, 2) .. "] " .. name .. ": " .. rest, ChatColor("CHANNEL"))
        end
    elseif step.kind == "nothing" then
        return
    else
        ShowBubble("Runs " .. text, { 0.7, 0.7, 0.7 })
    end
end

function UpdatePlayButton()
    if play and play.waiting then
        window.playButton:SetText("Continue")
    else
        window.playButton:SetText(play and not play.doneAt and "Playing..." or "Play")
    end
    local steps = window.result and window.result.steps or {}
    window.playButton:SetEnabled((not play and #steps > 0) or (play ~= nil and (play.waiting or play.doneAt ~= nil)))
    window.stopButton:SetEnabled(play ~= nil or pose ~= STAND)
end

local function StopPlayback()
    play = nil
    StopVoice()
    pose, onceUntil = STAND, nil
    if window then
        SetModelAnimation(STAND)
        window.bubble:Hide()
        UpdatePlayButton()
        RenderSimulation()
    end
end

-- The step after the current one: its pause runs, or the end
local function Advance()
    play.next = play.current + 1
    local following = play.steps[play.next]
    -- As in the game: a skipped step takes no time of its own; its pause counts toward the next
    -- one's, so the next step comes its own pause after the last step that ran
    local ran = play.steps[play.current]
    if ran and ran.skipped then
        play.sinceRun = (play.sinceRun or 0) + (play.lastWait or 0)
    else
        play.sinceRun = 0
    end
    if following then
        play.lastWait = math.max(0, following.delay - play.sinceRun)
        play.nextAt = GetTime() + play.lastWait
    else
        play.doneAt = GetTime() + DONE_HOLD
    end
    UpdatePlayButton()
    RenderSimulation()
end

-- Runs the step whose turn has come; one that waits for you waits for Continue
local function RunNext()
    local step = play.steps[play.next]
    play.current = play.next
    if step.waits and not play.waiting and play.go ~= play.next then
        play.waiting = true
        UpdatePlayButton()
        RenderSimulation()
        return
    end
    play.waiting = false
    Perform(step)
    Advance()
end

-- from: the step to start with, the first one without it. clicked: a click on that step in the
-- simulation: it runs at once (no pause, and the click is your go if it would wait for you). The
-- model starts standing; the steps after it keep their pauses.
function StartPlayback(from, clicked)
    -- Typed just now: play what the field holds, not the simulation from before. A click on a
    -- step only updates then (the steps may have moved: the one clicked may be another now).
    if dirty then
        Simulate()
        if clicked then
            return
        end
    end
    local steps = window.result and window.result.steps or {}
    if #steps == 0 then
        return
    end
    from = math.max(1, math.min(#steps, tonumber(from) or 1))
    pose, onceUntil = STAND, nil
    StopVoice()
    SetModelAnimation(STAND)
    window.bubble:Hide()
    local wait = clicked and 0 or steps[from].delay
    play = { steps = steps, current = 0, next = from, nextAt = GetTime() + wait, lastWait = wait, sinceRun = 0 }
    if clicked then
        play.go = from
        RunNext()
    else
        UpdatePlayButton()
        RenderSimulation()
    end
end

local function PlayClicked()
    if play and play.waiting then
        RunNext()
    elseif not play or play.doneAt then
        StartPlayback()
    end
end

-- Every frame while the window is open
local function TickPlayback()
    PlayDueSounds()
    local now = GetTime()
    if onceUntil and now >= onceUntil then
        onceUntil = nil
        pendingSounds = {}
        SetModelAnimation(pose)
    end
    if window.bubble:IsShown() and window.bubble.hideAt and now >= window.bubble.hideAt then
        window.bubble:Hide()
    end
    if not play then
        return
    end
    if play.doneAt then
        if now >= play.doneAt then
            -- The end: a lasting animation (a dance, sitting) would go on for ever: stand up. A
            -- one-off one (a wave) finishes by itself, with its claps.
            play = nil
            if pose ~= STAND then
                pose = STAND
                pendingSounds = {}
                SetModelAnimation(STAND)
            end
            UpdatePlayButton()
            RenderSimulation()
        end
    elseif not play.waiting and now >= play.nextAt then
        RunNext()
    end
end

-- An emote from the guide on the model (stops what plays)
function PreviewEmote(command)
    StopPlayback()
    Perform({ kind = "emote", text = command, skipped = false })
    UpdatePlayButton()
end

-- The model: your character, turned with the mouse, zoomed with the wheel
local function CreateModel(box)
    local model = CreateFrame("PlayerModel", nil, box)
    model:SetPoint("TOPLEFT", 4, -4)
    model:SetPoint("BOTTOMRIGHT", -4, 4)
    model.facing = 0
    -- A little further than the game's default, so a raised arm (/wave, /cheer) stays in the box
    model.zoom = MODEL_ZOOM
    model:EnableMouse(true)
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseDown", function(self)
        self.dragX = GetCursorPosition()
    end)
    model:SetScript("OnMouseUp", function(self)
        self.dragX = nil
    end)
    -- Closed while dragging: the mouse-up never comes
    model:SetScript("OnHide", function(self)
        self.dragX = nil
    end)
    model:SetScript("OnUpdate", function(self)
        if self.dragX then
            local x = GetCursorPosition()
            self.facing = self.facing + (x - self.dragX) * 0.02
            self.dragX = x
            if self.SetFacing then
                self:SetFacing(self.facing)
            end
        end
    end)
    model:SetScript("OnMouseWheel", function(self, delta)
        self.zoom = math.max(0.5, math.min(2, self.zoom - delta * 0.1))
        if self.SetCamDistanceScale then
            self:SetCamDistanceScale(self.zoom)
        end
    end)
    -- A one-off animation loops on a model: back to the pose when it has played once
    model:SetScript("OnAnimFinished", function()
        if onceUntil then
            onceUntil = nil
            pendingSounds = {}
            SetModelAnimation(pose)
        end
    end)
    return model
end

-- Shows the model with your character as it looks now
local function ShowModel()
    local model = window.model
    if model.SetUnit then
        model:SetUnit("player")
    end
    if model.SetFacing then
        model:SetFacing(model.facing)
    end
    if model.SetCamDistanceScale then
        model:SetCamDistanceScale(model.zoom)
    end
    SetModelAnimation(pose)
end

-- Window -------------------------------------------------------------------------------------

local function SaveSize()
    ns.db.actionEditorWidth = math.floor(Number(window:GetWidth(), DEFAULT_WIDTH) + 0.5)
    ns.db.actionEditorHeight = math.floor(Number(window:GetHeight(), DEFAULT_HEIGHT) + 0.5)
end

local function ScrollToCursor(y, height)
    local scroll = window.scroll
    local top = -Number(y, 0)
    local view = Number(scroll:GetHeight(), 0)
    if view <= 0 then
        -- Not laid out yet (just opened): the text starts at the top
        return
    end
    local current = Number(scroll:GetVerticalScroll(), 0)
    if top < current then
        scroll:SetVerticalScroll(top)
    elseif top + Number(height, LINE_HEIGHT) > current + view then
        scroll:SetVerticalScroll(top + Number(height, LINE_HEIGHT) - view)
    end
end

local function WheelScroll(scroll, child)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, Number(child:GetHeight(), 0) - Number(self:GetHeight(), 0))
        self:SetVerticalScroll(math.max(0, math.min(maximum, Number(self:GetVerticalScroll(), 0) - delta * 40)))
    end)
end

-- A scroll bar like the one of the editor's action list: a thin dark track with a gold thumb
-- sized by how much shows. Drag the thumb, click the track for a page; hidden when all fits.
-- bar.Update() follows the scroll position and the content's height.
local function AddScrollBar(box, scroll, child)
    -- Beside the part that scrolls (in the guide: under the topic tabs, not beside them)
    local bar = CreateFrame("Frame", nil, box)
    bar:SetWidth(8)
    bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 5, 0)
    bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 5, 0)
    bar:EnableMouse(true)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.45)
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetWidth(8)
    local thumbTexture = thumb:CreateTexture(nil, "ARTWORK")
    thumbTexture:SetAllPoints()
    thumbTexture:SetColorTexture(1, 0.82, 0, 0.6)
    local thumbHighlight = thumb:CreateTexture(nil, "HIGHLIGHT")
    thumbHighlight:SetAllPoints()
    thumbHighlight:SetColorTexture(1, 1, 1, 0.25)
    bar.thumb = thumb

    local function Range()
        return math.max(0, Number(child:GetHeight(), 0) - Number(scroll:GetHeight(), 0))
    end
    local function ScrollTo(offset)
        scroll:SetVerticalScroll(math.max(0, math.min(Range(), offset)))
        bar.Update()
    end
    function bar.Update()
        local range = Range()
        local view = Number(scroll:GetHeight(), 0)
        if range <= 0 or view <= 0 then
            bar:Hide()
            return
        end
        bar:Show()
        local trackHeight = Number(bar:GetHeight(), view)
        local thumbHeight = math.max(20, trackHeight * view / (view + range))
        local offset = math.min(range, Number(scroll:GetVerticalScroll(), 0))
        thumb:SetHeight(thumbHeight)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", bar, "TOP", 0, -(trackHeight - thumbHeight) * offset / range)
    end
    thumb:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        self.dragStartY = cursorY / self:GetEffectiveScale()
        self.dragStartOffset = Number(scroll:GetVerticalScroll(), 0)
        self:SetScript("OnUpdate", function()
            local _, y = GetCursorPosition()
            y = y / self:GetEffectiveScale()
            local travel = Number(bar:GetHeight(), 0) - Number(self:GetHeight(), 0)
            if travel > 0 then
                ScrollTo(self.dragStartOffset + (self.dragStartY - y) / travel * Range())
            end
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    thumb:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    bar:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        cursorY = cursorY / self:GetEffectiveScale()
        local page = Number(scroll:GetHeight(), 100)
        local current = Number(scroll:GetVerticalScroll(), 0)
        if cursorY > Number(thumb:GetTop(), 0) then
            ScrollTo(current - page)
        elseif cursorY < Number(thumb:GetBottom(), 0) then
            ScrollTo(current + page)
        end
    end)
    bar:Hide()
    return bar
end

local function Box(parent)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    box:SetBackdropColor(0, 0, 0, 0.6)
    box:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    return box
end

local function CreateWindow()
    wantedSimHeight = tonumber(ns.db.actionEditorSimHeight) or SIM_HEIGHT
    simHeight = wantedSimHeight
    window = CreateFrame("Frame", "CharadesActionEditor", UIParent, "BackdropTemplate")
    -- A size saved before the model was added may be narrower than the window can be now
    window:SetSize(math.max(MIN_WIDTH, ns.db.actionEditorWidth or DEFAULT_WIDTH), math.max(MIN_HEIGHT, ns.db.actionEditorHeight or DEFAULT_HEIGHT))
    -- Over the options window it is opened from
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:SetPoint("CENTER")
    ns.ApplyDialogBackdrop(window)
    -- The dialog texture lets the game show through: a dark layer under it, inside the border
    -- (in a frame of its own one level lower, so it is always under the dialog texture)
    local shadeFrame = CreateFrame("Frame", nil, window)
    shadeFrame:SetPoint("TOPLEFT", 11, -12)
    shadeFrame:SetPoint("BOTTOMRIGHT", -12, 11)
    shadeFrame:SetFrameLevel(math.max(0, window:GetFrameLevel() - 1))
    local shade = shadeFrame:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0.05, 0.05, 0.06, 0.85)
    ns.MakeMovable(window)
    window:SetResizable(true)
    if window.SetResizeBounds then
        window:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
    else
        window:SetMinResize(MIN_WIDTH, MIN_HEIGHT)
        window:SetMaxResize(MAX_WIDTH, MAX_HEIGHT)
    end
    window:Hide()
    -- Escape closes this window first, the options stay open
    table.insert(UISpecialFrames, "CharadesActionEditor")
    window.picks = {}
    window.result = { steps = {}, warnings = {} }
    window.simRows = {}
    window.guidePool = { heading = {}, syntax = {}, text = {}, example = {}, button = {}, emote = {}, mark = {} }

    window.title = Label(window, ns.fonts.title, "Edit action")
    window.title:SetPoint("TOP", 0, -16)
    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)
    window.hint = Label(window, ns.fonts.small)
    window.hint:SetPoint("TOPLEFT", PADDING, -40)
    window.hint:SetPoint("RIGHT", window, "RIGHT", -PADDING - GUIDE_WIDTH - 10, 0)
    window.hint:SetWordWrap(true)

    -- The action, one step per line, in a dark area that scrolls
    local area = Box(window)
    area:SetPoint("TOPLEFT", PADDING, -TOP)
    area:SetPoint("BOTTOMRIGHT", -(PADDING + GUIDE_WIDTH + 10), BUTTONS_HEIGHT + BELOW_SIM + simHeight)
    window.area = area
    local scroll = CreateFrame("ScrollFrame", nil, area)
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -18, 8)
    window.scroll = scroll
    local input = CreateFrame("EditBox", nil, scroll)
    input:SetMultiLine(true)
    input:SetAutoFocus(false)
    input:SetMaxLetters(0)
    input:SetFontObject(ns.fonts.buttonHighlight)
    -- As wide as the area (the window's width less the guide), also after a resize
    window.FitInput = function()
        input:SetWidth(math.max(100, Width(window, DEFAULT_WIDTH) - GUIDE_WIDTH - 2 * PADDING - 40))
    end
    window.FitInput()
    input:SetTextInsets(2, 2, 2, 2)
    input:SetScript("OnEscapePressed", function() window:Hide() end)
    input:SetScript("OnCursorChanged", function(_, _, y, _, height) ScrollToCursor(y, height) end)
    input:SetScript("OnTextChanged", function()
        dirty = true
        dirtyAt = GetTime()
        -- What plays is the action as it was: any change stops it
        if play then
            StopPlayback()
        end
    end)
    scroll:SetScrollChild(input)
    window.input = input
    area:EnableMouse(true)
    area:SetScript("OnMouseDown", function() input:SetFocus() end)
    WheelScroll(scroll, input)
    window.inputBar = AddScrollBar(area, scroll, input)

    window.counter = Label(window, ns.fonts.small)
    window.counter:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, -5)

    -- The divider: drag it up or down to share the height between the field and the simulation
    local divider = CreateFrame("Frame", nil, window)
    divider:SetHeight(8)
    divider:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, 4)
    divider:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", -60, 4)
    divider:EnableMouse(true)
    local grip = divider:CreateTexture(nil, "OVERLAY")
    grip:SetSize(60, 2)
    grip:SetPoint("CENTER", 0, -1)
    grip:SetColorTexture(0.6, 0.6, 0.6, 0.6)
    divider:SetScript("OnEnter", function() grip:SetColorTexture(1, 0.82, 0, 0.9) end)
    divider:SetScript("OnLeave", function(self)
        if not dividerDragY then
            grip:SetColorTexture(0.6, 0.6, 0.6, 0.6)
        end
    end)
    divider:SetScript("OnMouseDown", function(self, button)
        if button and button ~= "LeftButton" then
            return
        end
        local _, y = GetCursorPosition()
        dividerDragY = y / Number(self:GetEffectiveScale(), 1)
        dividerStartHeight = simHeight
    end)
    local function EndDrag(self)
        if not dividerDragY then
            return
        end
        dividerDragY = nil
        grip:SetColorTexture(0.6, 0.6, 0.6, 0.6)
        ns.db.actionEditorSimHeight = wantedSimHeight
    end
    divider:SetScript("OnMouseUp", EndDrag)
    divider:SetScript("OnUpdate", function(self)
        if dividerDragY then
            local _, y = GetCursorPosition()
            y = y / Number(self:GetEffectiveScale(), 1)
            -- Up gives the simulation more, down gives the field more
            window.SetSimHeight(dividerStartHeight + (y - dividerDragY), true)
        end
    end)
    -- Closed while dragging (Escape): the drag ends as on a mouse-up
    divider:SetScript("OnHide", EndDrag)
    window.divider = divider
    window.counter:SetJustifyH("RIGHT")

    -- What it does now
    local simTitle = Label(window, ns.fonts.gold, "What it does now")
    simTitle:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, -20)
    -- As using the item: new random picks, and the modifier keys held now count for [mod:]
    -- (in the game they are taken once, when you use it; typing does not change them here)
    local roll = CreateTextButton(window, "Roll again", 100, function()
        StopPlayback()
        window.picks = {}
        heldMods = ns.SnapshotModifiers()
        heldMods.modifiedClick = {}
        for list in string.gmatch(CurrentAction(), "[Mm][Oo][Dd]%a*:%s*([%w/]+)") do
            for name in string.gmatch(list, "[^/]+") do
                name = string.upper(name)
                heldMods.modifiedClick[name] = IsModifiedClick and IsModifiedClick(name) and true or false
            end
        end
        window.ShowKeys()
        Simulate()
    end)
    roll:SetHeight(20)
    roll:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, -18)
    ns.AddTooltip(roll, "Roll again", {
        "Picks the random variants again, as using the action would.",
        "Hold Alt, Ctrl or Shift while clicking to see [mod:] variants: the keys held when you use an action count.",
    })
    window.rollButton = roll
    local simNote = Label(window, ns.fonts.small, "Click a step to play it here; nothing is sent.")
    simNote:SetPoint("LEFT", simTitle, "RIGHT", 10, 0)
    simNote:SetPoint("RIGHT", roll, "LEFT", -8, 0)
    simNote:SetWordWrap(false)
    simNote:SetTextColor(0.6, 0.6, 0.6)

    local simBox = Box(window)
    simBox:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, -42)
    simBox:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", -(MODEL_WIDTH + 6), -42)
    simBox:SetHeight(simHeight)
    -- The simulation's height (and so the field's): kept within what the window has room for
    -- dragged: the height chosen with the divider (kept as the wish when the window is smaller)
    window.SetSimHeight = function(height, dragged)
        local room = Number(window:GetHeight(), DEFAULT_HEIGHT) - TOP - BUTTONS_HEIGHT - BELOW_SIM - MIN_FIELD_HEIGHT
        local before = simHeight
        simHeight = math.floor(math.max(MIN_SIM_HEIGHT, math.min(room, height)) + 0.5)
        if dragged then
            wantedSimHeight = simHeight
        end
        simBox:SetHeight(simHeight)
        area:SetPoint("BOTTOMRIGHT", -(PADDING + GUIDE_WIDTH + 10), BUTTONS_HEIGHT + BELOW_SIM + simHeight)
        -- A bubble on the model fits the box; both parts keep their scroll in range
        local bubble = window.bubble
        if bubble then
            if bubble.text.SetMaxLines then
                bubble.text:SetMaxLines(math.max(1, math.floor((simHeight - 22) / LINE_HEIGHT)))
            end
            if bubble:IsShown() then
                bubble:SetHeight(math.min(HeightOf(bubble.text) + 10, simHeight - 12))
            end
        end
        local fieldRange = math.max(0, Number(window.input:GetHeight(), 0) - Number(window.scroll:GetHeight(), 0))
        if Number(window.scroll:GetVerticalScroll(), 0) > fieldRange then
            window.scroll:SetVerticalScroll(fieldRange)
        end
        -- (redrawn only when the height changed: a held divider calls this every frame)
        if window.simContent and simHeight ~= before then
            RenderSimulation()
        end
    end
    local simScroll = CreateFrame("ScrollFrame", nil, simBox)
    simScroll:SetPoint("TOPLEFT", 8, -6)
    simScroll:SetPoint("BOTTOMRIGHT", -18, 6)
    window.simScroll = simScroll
    local simContent = CreateFrame("Frame", nil, simScroll)
    simContent:SetSize(400, 1)
    simScroll:SetScrollChild(simContent)
    window.simContent = simContent
    WheelScroll(simScroll, simContent)
    window.simBar = AddScrollBar(simBox, simScroll, simContent)
    window.simWarnings = Label(simContent, ns.fonts.small)
    window.simWarnings:SetWordWrap(true)
    window.simEmpty = Label(simContent, ns.fonts.small, "Type an action to see what it does.")
    window.simEmpty:SetTextColor(0.6, 0.6, 0.6)

    -- The modifier keys the simulation counts for [mod:]: the ones held at the last Roll again
    window.keysLabel = Label(window, ns.fonts.small)
    window.keysLabel:SetPoint("TOPLEFT", simBox, "BOTTOMLEFT", 0, -8)
    window.keysLabel:SetPoint("RIGHT", simBox, "RIGHT", 0, 0)
    window.keysLabel:SetWordWrap(true)

    -- Your character, beside the simulation; Play and Stop under it
    local modelBox = Box(window)
    modelBox:SetPoint("TOPLEFT", simBox, "TOPRIGHT", 6, 0)
    modelBox:SetPoint("BOTTOMLEFT", simBox, "BOTTOMRIGHT", 6, 0)
    modelBox:SetWidth(MODEL_WIDTH)
    window.model = CreateModel(modelBox)
    -- How to turn and zoom it, faint at its feet (over the model, like the bubble)
    local hintFrame = CreateFrame("Frame", nil, modelBox)
    hintFrame:SetAllPoints()
    hintFrame:SetFrameLevel(window.model:GetFrameLevel() + 4)
    local modelHint = Label(hintFrame, ns.fonts.small, "Drag to turn, wheel to zoom")
    modelHint:SetPoint("BOTTOM", 0, 4)
    modelHint:SetTextColor(0.5, 0.5, 0.5)
    local bubble = CreateFrame("Frame", nil, modelBox, "BackdropTemplate")
    bubble:SetPoint("TOPLEFT", 6, -6)
    bubble:SetPoint("TOPRIGHT", -6, -6)
    bubble:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    bubble:SetBackdropColor(0, 0, 0, 0.75)
    bubble:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.8)
    bubble:SetFrameLevel(window.model:GetFrameLevel() + 5)
    bubble.text = Label(bubble, ns.fonts.small)
    bubble.text:SetPoint("TOPLEFT", 5, -5)
    bubble.text:SetPoint("TOPRIGHT", -5, -5)
    bubble.text:SetWordWrap(true)
    if bubble.text.SetMaxLines then
        bubble.text:SetMaxLines(math.floor((simHeight - 22) / LINE_HEIGHT))
    end
    bubble:Hide()
    window.bubble = bubble
    window.playButton = CreateTextButton(window, "Play", MODEL_WIDTH / 2 - 2, PlayClicked)
    window.playButton:SetPoint("TOPLEFT", modelBox, "BOTTOMLEFT", 0, -4)
    window.stopButton = CreateTextButton(window, "Stop", MODEL_WIDTH / 2 - 2, StopPlayback)
    window.stopButton:SetPoint("TOPRIGHT", modelBox, "BOTTOMRIGHT", 0, -4)
    window.ShowKeys = function()
        local held = {}
        local mods = heldMods or {}
        for _, key in ipairs({ "alt", "ctrl", "shift" }) do
            if mods[key] then
                table.insert(held, key == "alt" and "Alt" or key == "ctrl" and "Ctrl" or "Shift")
            end
        end
        window.keysLabel:SetText("Keys held: " .. (#held > 0 and table.concat(held, " + ") or "none")
            .. Colored("888888", "  (hold Alt, Ctrl or Shift while clicking Roll again for [mod:] variants)"))
    end

    -- The guide: topics as tabs, then the entries of the chosen one
    local guide = Box(window)
    guide:SetPoint("TOPRIGHT", -PADDING, -40)
    guide:SetPoint("BOTTOMRIGHT", -PADDING, BUTTONS_HEIGHT)
    guide:SetWidth(GUIDE_WIDTH)
    -- Search over all the topics: each shows what matches in it
    local search = CreateFrame("EditBox", nil, guide, "InputBoxTemplate")
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", 12, -6)
    search:SetPoint("TOPRIGHT", -32, -6)
    search:SetAutoFocus(false)
    search:SetScript("OnTextChanged", function(self)
        guideQuery = Fold(strtrim(self:GetText() or ""))
        RenderGuide()
    end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    window.guideSearch = search
    local searchHint = Label(search, ns.fonts.small, "Search")
    searchHint:SetPoint("LEFT", 2, 0)
    searchHint:SetTextColor(0.5, 0.5, 0.5)
    search:HookScript("OnTextChanged", function(self) searchHint:SetShown((self:GetText() or "") == "") end)
    local clear = CreateTextButton(guide, "x", 22, function()
        search:SetText("")
        search:ClearFocus()
    end)
    clear:SetHeight(20)
    clear:SetPoint("LEFT", search, "RIGHT", 4, 0)
    window.guideClear = clear

    window.guideTabs = {}
    -- Two columns, so a title still fits with the count of a search ("Text & escapes (3)")
    local COLUMNS = 2
    local tabWidth = math.floor((GUIDE_WIDTH - 14) / COLUMNS)
    local tabsTop = 32
    for index = 1, ShortcutsTab() do
        local tab
        if index <= #ns.ACTION_GUIDE then
            tab = CreateTextButton(guide, ns.ACTION_GUIDE[index].title, tabWidth, function() ShowTopic(index) end)
            local column, line = (index - 1) % COLUMNS, math.floor((index - 1) / COLUMNS)
            tab:SetPoint("TOPLEFT", 6 + column * (tabWidth + 2), -tabsTop - line * 22)
        else
            -- All the emotes the game knows on the left, the game's windows on the right, in a
            -- line under the topics
            local column = index - #ns.ACTION_GUIDE - 1
            tab = CreateTextButton(guide, TopicTitle(index), tabWidth, function() ShowTopic(index) end)
            tab:SetPoint("TOPLEFT", 6 + column * (tabWidth + 2), -tabsTop - math.ceil(#ns.ACTION_GUIDE / COLUMNS) * 22)
        end
        tab:SetHeight(20)
        window.guideTabs[index] = tab
    end
    local rows = math.ceil(#ns.ACTION_GUIDE / COLUMNS) + 1
    local guideScroll = CreateFrame("ScrollFrame", nil, guide)
    guideScroll:SetPoint("TOPLEFT", 8, -tabsTop - 6 - rows * 22)
    guideScroll:SetPoint("BOTTOMRIGHT", -18, 6)
    window.guideScroll = guideScroll
    local guideContent = CreateFrame("Frame", nil, guideScroll)
    guideContent:SetSize(GUIDE_WIDTH - 22, 1)
    guideScroll:SetScrollChild(guideContent)
    window.guideContent = guideContent
    local animatedOnly = CreateFrame("CheckButton", nil, guideContent, "UICheckButtonTemplate")
    animatedOnly:SetSize(22, 22)
    animatedOnly:SetChecked(false)
    animatedOnly:SetScript("OnClick", function(self)
        ns.db.guideAnimatedOnly = self:GetChecked() and true or false
        RenderGuide()
    end)
    local animatedLabel = Label(animatedOnly, ns.fonts.small, "Animated only")
    animatedLabel:SetPoint("LEFT", animatedOnly, "RIGHT", 0, 0)
    animatedOnly:Hide()
    window.animatedOnly = animatedOnly
    WheelScroll(guideScroll, guideContent)
    window.guideBar = AddScrollBar(guide, guideScroll, guideContent)

    -- Done / Cancel when editing the editor's action; Close on its own
    window.cancelButton = CreateTextButton(window, CANCEL or "Cancel", 100, function() window:Hide() end)
    window.cancelButton:SetPoint("BOTTOMRIGHT", -PADDING - 16, 14)
    window.doneButton = CreateTextButton(window, "Done", 100, function()
        local onDone = window.onDone
        local action = CurrentAction()
        -- The editor may refuse it (another item is selected there now): the window stays
        if onDone then
            local accepted, message = onDone(action)
            if accepted == false then
                window.hint:SetText("|cffff5555" .. (message or "The action could not be put back.") .. "|r")
                return
            end
        end
        window.onDone = nil
        window:Hide()
    end)
    window.doneButton:SetPoint("RIGHT", window.cancelButton, "LEFT", -6, 0)
    window.closeButton = CreateTextButton(window, CLOSE or "Close", 100, function() window:Hide() end)
    window.closeButton:SetPoint("BOTTOMRIGHT", -PADDING - 16, 14)

    local grip = CreateFrame("Button", nil, window)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -8, 8)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function()
        -- Opened in the middle of the screen, the window hangs on its centre: sizing from there
        -- would first make it jump. Pin its top left corner where it is, then size from the corner.
        local left, top = window:GetLeft(), window:GetTop()
        if type(left) == "number" and type(top) == "number" then
            window:ClearAllPoints()
            window:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
        window:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnMouseUp", function()
        window:StopMovingOrSizing()
        SaveSize()
    end)
    ns.AddTooltip(grip, "Resize", { "Drag to change the window size." })

    window:SetScript("OnSizeChanged", function(self)
        window.FitInput()
        -- A smaller window may not hold the simulation's height; a bigger one gives it back
        window.SetSimHeight(wantedSimHeight)
        -- (the width changed too: the simulation's lines wrap anew)
        if self:IsShown() then
            RenderSimulation()
        end
    end)
    -- The simulation follows typing (after a short pause) and the game (target, combat...)
    local sinceRefresh = 0
    window:SetScript("OnUpdate", function(_, elapsed)
        window.inputBar.Update()
        window.simBar.Update()
        window.guideBar.Update()
        TickPlayback()
        sinceRefresh = sinceRefresh + elapsed
        if dirty and GetTime() - dirtyAt >= UPDATE_DELAY then
            Simulate()
            sinceRefresh = 0
        elseif sinceRefresh >= REFRESH_INTERVAL and not play then
            -- (while it plays, the steps it walks stay as they were when Play was clicked)
            sinceRefresh = 0
            Simulate()
        end
    end)
    window:SetScript("OnHide", function()
        window.onDone = nil
        StopPlayback()
        local onClose = window.onClose
        window.onClose = nil
        if onClose then
            onClose()
        end
    end)
end

-- Opens the window with an action. onDone(action) gets the action back on Done; without it the
-- window stands on its own (Close only). options.guide: the "?" opened it, for reading the guide.
function ns.ShowActionEditor(action, onDone, options)
    if not window then
        CreateWindow()
    end
    options = options or {}
    -- Already open with an action being written: keep it, only bring the window to the front
    -- (/charades actions, the "?" or the button next to the Action field once more)
    local draft = not editingAction and strtrim(window.input:GetText() or "") ~= ""
    if window:IsShown() and (options.keepOpen or (onDone ~= nil and editingAction) or (options.guide and draft)) then
        window:Raise()
        return false
    end
    editingAction = onDone ~= nil
    ns.ForgetSimulation()
    -- A search from last time would leave the guide filtered without a reason in sight
    window.guideSearch:SetText("")
    -- (one opened for something else and now replaced is closed for it)
    local onClose = window.onClose
    window.onClose = options.onClose
    if onClose and onClose ~= options.onClose then
        onClose()
    end
    window.onDone = onDone
    local editing = onDone ~= nil
    window.doneButton:SetShown(editing)
    window.cancelButton:SetShown(editing)
    window.closeButton:SetShown(not editing)
    if editing then
        window.hint:SetText("One step per line. Done puts the action into the Action field and saves it (a new item is created then).")
    else
        window.hint:SetText("Try an action here: one step per line. To keep it, write it in the options under Charades.")
    end
    window.picks = {}
    -- No keys held until Roll again is clicked with some
    heldMods = nil
    window.ShowKeys()
    window.input:SetText(ns.ActionToLines(action or ""))
    window.scroll:SetVerticalScroll(0)
    window:Show()
    window:Raise()
    window.FitInput()
    window.SetSimHeight(wantedSimHeight)
    ShowModel()
    UpdatePlayButton()
    RenderGuide()
    Simulate()
    if not options.guide then
        window.input:SetFocus()
    end
    return true
end

-- For the tests and for anything that changes what the simulation depends on
function ns.RefreshActionEditor()
    if window and window:IsShown() then
        Simulate()
    end
end

function ns.ShowActionGuideTopic(index)
    if window and type(index) == "number" and index % 1 == 0 and index >= 1 and index <= ShortcutsTab() then
        ShowTopic(index)
    end
end

-- /charades anim <id>: plays a game animation on the model, to check the table (sitting, sleeping...)
function ns.PlayModelAnimation(id)
    ns.ShowActionEditor("", nil, { keepOpen = true })
    StopPlayback()
    pose, onceUntil = id, nil
    SetModelAnimation(id)
    ShowBubble("Animation " .. id, { 1, 0.82, 0 })
    UpdatePlayButton()
end
