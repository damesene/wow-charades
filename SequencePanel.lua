local _, ns = ...

-- Sequence panel: the running action step by step, with the step that waits for you and
-- Continue / Cancel. Shown always, while an action runs, or only when an action has a step that
-- waits for you (General page). It is moved while arranging the wheel; its place is kept
-- relative to the nearest corner of the screen, so it stays put on any monitor width,
-- resolution and UI scale.

local WIDTH = 270
local ROW_HEIGHT = 18
local MAX_ROWS = 6
local HEADER_HEIGHT = 26
local FOOTER_HEIGHT = 32
local PADDING = 8
local DONE_SHOWN = 3 -- seconds "Done" stays visible
local DEFAULT_POSITION = { point = "TOPLEFT", x = 24, y = -200 }

local ICONS = {
    done = "Interface\\RaidFrame\\ReadyCheck-Ready",
    ready = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    blocked = "Interface\\RaidFrame\\ReadyCheck-NotReady",
}

-- Shown while arranging, when no action runs
local PREVIEW = {
    label = "Example",
    index = 2,
    steps = {
        { text = "/wave", status = "done" },
        { text = "/e Nice to meet you.", status = "ready", protected = true },
        { text = "/bow", status = "pending" },
    },
}

local panel
local arranging = false
local sinceUpdate = 0

-- Visibility ---------------------------------------------------------------------------------

local function StepNeedsYou(step)
    return not step.skipped and (step.queued or step.protected)
end

-- A step from here on that waits for you
local function NeedsYouAhead(sequence)
    for index = sequence.index, #sequence.steps do
        local step = sequence.steps[index]
        if step.status ~= "done" and step.status ~= "skipped" and (StepNeedsYou(step) or step.status == "ready") then
            return true
        end
    end
    return false
end

local function RecentlyDone(sequence)
    return sequence.done and sequence.finishedAt and GetTime() - sequence.finishedAt < DONE_SHOWN
end

local function ShouldShow(sequence)
    if arranging then
        return true
    end
    local mode = ns.db.sequencePanel
    if mode == "ALWAYS" then
        return true
    end
    if not sequence then
        return false
    end
    if mode == "RUNNING" then
        return not sequence.done or RecentlyDone(sequence)
    end
    -- "NEEDED": from the start of an action that has a step waiting for you, until that step
    -- is behind you
    return not sequence.done and NeedsYouAhead(sequence)
end

-- Drawing ------------------------------------------------------------------------------------

local function KeyHint()
    local key = GetBindingKey("CHARADES_CONTINUE")
    if key then
        return " (" .. (GetBindingText and GetBindingText(key) or key) .. ")"
    end
    return ""
end

-- A line through the text of a skipped step
local function DrawStrike(text, strike, shown)
    strike:SetShown(shown)
    if shown then
        local width = text:GetStringWidth()
        local room = text:GetWidth()
        if type(width) ~= "number" then
            width = 0
        end
        if type(room) == "number" and room > 0 then
            width = math.min(width, room)
        end
        strike:SetWidth(math.max(1, width))
    end
end

-- How a step's text looks here and in the Edit action window's simulation: a step that would be
-- skipped now is grey and struck through, one that depends on conditions not decided yet is
-- lighter, the current one bright
function ns.PaintStepText(text, strike, step, current)
    if step.skipped then
        text:SetTextColor(0.45, 0.45, 0.45)
    elseif step.preview and not current then
        text:SetTextColor(0.6, 0.6, 0.6)
    else
        text:SetTextColor(current and 1 or 0.8, current and 1 or 0.8, current and 1 or 0.8)
    end
    DrawStrike(text, strike, step.skipped == true)
end

-- The mark of a step that waits for you (the panel's "Ready")
ns.STEP_WAITS_ICON = ICONS.ready

-- Steps after the current one show what they would be now; a step that depends on conditions
-- not decided yet is lighter, and one that would be skipped now is struck through
local function DrawRow(row, step, current)
    row.text:SetText(ns.DisplayStep and ns.DisplayStep(step.text) or step.text)
    row.right:SetText("")
    row.icon:Hide()
    -- The other variants of the step, in a tooltip
    row.options = step.options
    row:EnableMouse(step.options ~= nil and not arranging)
    if step.status == "skipped" then
        row.right:SetText("skipped")
        row.right:SetTextColor(0.5, 0.5, 0.5)
        row.text:SetTextColor(0.45, 0.45, 0.45)
    elseif step.status == "done" then
        row.icon:SetTexture(ICONS.done)
        row.icon:Show()
        row.text:SetTextColor(0.55, 0.55, 0.55)
    elseif step.status == "ready" then
        if step.note and ns.StepNoteBlocks(step.note) then
            row.icon:SetTexture(ICONS.blocked)
            row.right:SetText(step.note)
            row.right:SetTextColor(1, 0.35, 0.35)
        elseif step.note then
            -- (it waits for you, and the note says how: "press F9")
            row.icon:SetTexture(ICONS.ready)
            row.right:SetText(step.note)
            row.right:SetTextColor(1, 0.82, 0)
        else
            row.icon:SetTexture(ICONS.ready)
            row.right:SetText("Ready")
            row.right:SetTextColor(1, 0.82, 0)
        end
        row.icon:Show()
        row.text:SetTextColor(1, 0.82, 0)
    elseif step.status == "waiting" then
        local left = math.max(0, (step.dueAt or GetTime()) - GetTime())
        row.right:SetText(string.format("%.1f s", left))
        row.right:SetTextColor(0.8, 0.8, 0.8)
        row.text:SetTextColor(1, 1, 1)
    else
        ns.PaintStepText(row.text, row.strike, step, current)
        return
    end
    DrawStrike(row.text, row.strike, step.skipped == true)
end

-- A button hidden under the mouse never gets OnLeave, so its tooltip would stay on screen
local function HideTooltipOf(...)
    for index = 1, select("#", ...) do
        local widget = select(index, ...)
        if GameTooltip.IsOwned and GameTooltip:IsOwned(widget) then
            GameTooltip:Hide()
        end
    end
end

local function Render()
    local sequence = ns.GetSequence()
    local shown = ShouldShow(sequence)
    if not shown then
        HideTooltipOf(panel.continue, panel.cancel, unpack(panel.rows))
    end
    panel:SetShown(shown)
    if not shown then
        return
    end

    local display = sequence
    if arranging and not display then
        display = PREVIEW
    end
    local idle = not display or (display.done and not RecentlyDone(display))

    if idle then
        panel.title:SetText("Charades")
        panel.state:SetText("Idle")
        panel.state:SetTextColor(0.6, 0.6, 0.6)
    else
        panel.title:SetText(display.label or ns.LabelFor(display.action))
        local current = not display.done and display.steps[display.index]
        if display.done then
            panel.state:SetText("Done")
            panel.state:SetTextColor(0.4, 1, 0.4)
        elseif current and current.status == "ready" then
            panel.state:SetText("Waiting for you")
            panel.state:SetTextColor(1, 0.82, 0)
        else
            panel.state:SetText("Running")
            panel.state:SetTextColor(0.8, 0.8, 0.8)
        end
    end
    panel.moveHint:SetShown(arranging)

    -- The current step, the one before it and what follows
    local rows = 0
    if not idle then
        local first = math.max(1, math.min(display.index - 1, #display.steps - MAX_ROWS + 1))
        for index = first, math.min(#display.steps, first + MAX_ROWS - 1) do
            rows = rows + 1
            local row = panel.rows[rows]
            DrawRow(row, display.steps[index], index == display.index)
            row:Show()
        end
    end
    for index = rows + 1, MAX_ROWS do
        HideTooltipOf(panel.rows[index])
        panel.rows[index]:Hide()
    end

    local active = not idle and not display.done
    if not active then
        HideTooltipOf(panel.continue, panel.cancel)
    end
    panel.continue:SetShown(active)
    panel.cancel:SetShown(active)
    if active then
        local current = display.steps[display.index]
        panel.continue:SetText("Continue" .. KeyHint())
        panel.continue.action = current and current.text or nil
        -- (in combat the runner's keys move it on: the tooltip says which)
        panel.continue:SetEnabled(current ~= nil and display ~= PREVIEW and not ns.ContinueOnlyByKey())
        panel.cancel:SetEnabled(display ~= PREVIEW)
        -- The step under the mouse may have changed to chat text: let the secure button cover it
        if panel.continue:IsMouseOver() and display ~= PREVIEW then
            ns.CoverWithSecureButton(panel.continue, panel.continue.onSecureClick)
        end
    end

    local height = HEADER_HEIGHT + rows * ROW_HEIGHT + (active and FOOTER_HEIGHT or 0) + (rows > 0 and PADDING or 0)
    panel:SetHeight(height)
end

function ns.RefreshSequencePanel()
    if panel then
        Render()
    end
end

-- Position -----------------------------------------------------------------------------------

local function ApplyPosition()
    local position = ns.db.sequencePanelPosition or DEFAULT_POSITION
    panel:ClearAllPoints()
    panel:SetPoint(position.point, UIParent, position.point, position.x, position.y)
end

-- Kept relative to the nearest corner of the screen
local function SavePosition()
    local left, bottom = panel:GetLeft(), panel:GetBottom()
    local width, height = panel:GetWidth(), panel:GetHeight()
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    if not (left and bottom and screenWidth and screenHeight) then
        return
    end
    local horizontal = left + width / 2 < screenWidth / 2 and "LEFT" or "RIGHT"
    local vertical = bottom + height / 2 > screenHeight / 2 and "TOP" or "BOTTOM"
    ns.db.sequencePanelPosition = {
        point = vertical .. horizontal,
        x = horizontal == "LEFT" and left or left + width - screenWidth,
        y = vertical == "TOP" and bottom + height - screenHeight or bottom,
    }
    ApplyPosition()
end

-- For the gamepad wheel's button hints, which keep off the panel
function ns.SequencePanelFrame()
    return panel
end

function ns.ResetSequencePanelPosition()
    if not panel then
        return
    end
    ns.db.sequencePanelPosition = nil
    ApplyPosition()
end

-- While arranging the wheel, the panel shows (an example if nothing runs) and can be dragged
function ns.SetSequencePanelArranging(on)
    if not panel then
        return
    end
    arranging = on and true or false
    ns.SkinPanel(panel)
    if arranging then
        -- A gold frame shows the panel can be moved
        panel:SetBackdropBorderColor(1, 0.82, 0, 1)
    end
    Render()
end

-- Frames -------------------------------------------------------------------------------------

-- Tooltips of the panel's buttons go outside the panel, so they do not hide the steps: below it,
-- or above it when the panel sits in the lower half of the screen
local function PlaceTooltip(tooltip)
    local bottom = panel:GetBottom() or 0
    local top = panel:GetTop() or 0
    if (bottom + top) / 2 > (UIParent:GetHeight() or 0) / 2 then
        tooltip:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, -4)
    else
        tooltip:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 0, 4)
    end
end

local function CreateRow(index)
    local row = CreateFrame("Frame", nil, panel)
    row:SetSize(WIDTH - 2 * PADDING, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", PADDING, -HEADER_HEIGHT - (index - 1) * ROW_HEIGHT)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetPoint("LEFT")
    row.right = row:CreateFontString(nil, "OVERLAY")
    row.right:SetFontObject(ns.fonts.small)
    row.right:SetPoint("RIGHT")
    row.right:SetJustifyH("RIGHT")
    row.text = row:CreateFontString(nil, "OVERLAY")
    row.text:SetFontObject(ns.fonts.buttonHighlight)
    row.text:SetPoint("LEFT", 20, 0)
    row.text:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.strike = row:CreateTexture(nil, "OVERLAY")
    row.strike:SetColorTexture(0.6, 0.6, 0.6, 0.9)
    row.strike:SetHeight(1)
    row.strike:SetPoint("LEFT", row.text, "LEFT", 0, 0)
    row.strike:Hide()
    row:EnableMouse(false)
    row:SetScript("OnEnter", function(self)
        if not self.options then
            return
        end
        local title, lines = ns.DescribeOptions(self.options)
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        PlaceTooltip(GameTooltip)
        GameTooltip:SetText(title)
        for _, line in ipairs(lines) do
            GameTooltip:AddLine(line, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:Hide()
    return row
end

local function CreateButton(text, width, onClick)
    return ns.CreateThemedButton(panel, text, width, onClick)
end

function ns.CreateSequencePanel()
    panel = CreateFrame("Frame", "CharadesSequencePanel", UIParent, "BackdropTemplate")
    panel:SetSize(WIDTH, HEADER_HEIGHT)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    ns.SkinPanel(panel)
    ns.OnThemeChanged(function()
        ns.SkinPanel(panel)
        if arranging then
            panel:SetBackdropBorderColor(1, 0.82, 0, 1)
        end
    end)
    panel:SetScript("OnDragStart", function(self)
        if arranging then
            self:StartMoving()
        end
    end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if arranging then
            SavePosition()
        end
    end)

    local icon = panel:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("TOPLEFT", PADDING, -5)
    icon:SetTexture(ns.ICON)
    panel.title = panel:CreateFontString(nil, "OVERLAY")
    panel.title:SetFontObject(ns.fonts.gold)
    panel.title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    panel.title:SetWidth(140)
    panel.title:SetJustifyH("LEFT")
    panel.title:SetWordWrap(false)
    panel.state = panel:CreateFontString(nil, "OVERLAY")
    panel.state:SetFontObject(ns.fonts.small)
    panel.state:SetPoint("TOPRIGHT", -PADDING, -8)
    panel.moveHint = panel:CreateFontString(nil, "OVERLAY")
    panel.moveHint:SetFontObject(ns.fonts.small)
    panel.moveHint:SetPoint("BOTTOM", panel, "TOP", 0, 3)
    panel.moveHint:SetText("Drag to move the sequence panel")
    panel.moveHint:Hide()

    panel.rows = {}
    for index = 1, MAX_ROWS do
        panel.rows[index] = CreateRow(index)
    end

    -- Continue: a secure button covers it when the step is chat text (Secure.lua)
    local function ContinueClicked(_, _, secureVariant)
        ns.ContinueSequence(secureVariant == ns.CONTINUED)
    end
    panel.continue = CreateButton("Continue", 160, function(self) ContinueClicked(self) end)
    panel.continue:SetPoint("BOTTOMLEFT", PADDING, PADDING)
    panel.continue.isContinue = true
    -- (off in combat, it still shows its tooltip, which says what moves the action on)
    panel.continue:SetMotionScriptsWhileDisabled(true)
    panel.continue.onSecureClick = function(owner, mouseButton, secureVariant)
        if mouseButton == "LeftButton" then
            ContinueClicked(owner, mouseButton, secureVariant)
        end
    end
    ns.AddTooltip(panel.continue, "Continue", function()
        local how = ns.ContinueOnlyByKey()
        if not how then
            return { "Runs the waiting step now.", "Using the same action again, or the Continue key, does the same." }
        end
        local lines = { "In combat the game does not let this button run the action." }
        local key = string.match(how, "^press (.+)$")
        if key then
            table.insert(lines, "Press " .. key .. " (the Continue key).")
        elseif how == "use it again" then
            table.insert(lines, "Use the same action again: its favorite's key or the wheel.")
        else
            table.insert(lines, "No key reaches this action in this combat: what waits for you runs after combat.")
        end
        return lines
    end, PlaceTooltip)
    panel.continue:HookScript("OnEnter", function(self)
        ns.CoverWithSecureButton(self, self.onSecureClick)
    end)
    panel.cancel = CreateButton("Cancel", 80, function() ns.CancelSequenceByClick() end)
    panel.cancel:SetPoint("BOTTOMRIGHT", -PADDING, PADDING)
    ns.AddTooltip(panel.cancel, "Cancel", { "Stops the sequence.", "In combat the Cancel key does it." }, PlaceTooltip)

    -- Countdowns, and "Done" going away (changes of the sequence redraw it at once)
    panel:SetScript("OnUpdate", function(_, elapsed)
        sinceUpdate = sinceUpdate + elapsed
        if sinceUpdate >= 0.1 then
            sinceUpdate = 0
            Render()
        end
    end)

    ns.OnSequenceChanged = Render
    ApplyPosition()
    Render()
end
