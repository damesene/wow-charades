-- Drag and drop on the options page (Editor.lua): rows reorder items, favorites or categories;
-- an item dropped onto a category on the left moves there, onto Favorites it becomes a favorite.
local _, ns = ...

local Logic = ns.EditorLogic
local state, FAVORITES = Logic.state, Logic.FAVORITES

local Drag = {}
ns.EditorDrag = Drag

local editor -- the page, from Drag.CreateVisuals
local drag
local AUTO_SCROLL_INTERVAL = 0.12

local function CursorInEditorSpace()
    local scale = editor:GetEffectiveScale()
    local x, y = GetCursorPosition()
    return x / scale, y / scale
end

local function IsOverRow(row, x, y)
    return row:IsShown() and x >= row:GetLeft() and x <= row:GetRight() and y >= row:GetBottom() - 1 and y <= row:GetTop() + 1
end

local function ClearDropHighlights()
    editor.dropLine:Hide()
    for _, row in ipairs(editor.categoryRows) do
        row.dropTarget:Hide()
    end
end

-- Returns the insertion index (1..#list + 1) for the cursor within a column of rows.
-- rowIndexOf(row) gives the list index shown by that row, or nil for rows that cannot be targets.
local function FindInsertion(rows, x, y, rowIndexOf, listLength)
    local first, last
    for _, row in ipairs(rows) do
        local index = row:IsShown() and rowIndexOf(row)
        if index then
            first = first or row
            last = row
            if x >= row:GetLeft() - 10 and x <= row:GetRight() + 10 then
                local top, bottom = row:GetTop(), row:GetBottom()
                if y <= top + 1 and y >= bottom - 1 then
                    if y > (top + bottom) / 2 then
                        return index, row, "TOP", 0
                    end
                    return index + 1, row, "BOTTOM", 0
                end
            end
        end
    end
    if not first or x < first:GetLeft() - 10 or x > first:GetRight() + 10 then
        return nil
    end
    if y > first:GetTop() then
        return rowIndexOf(first), first, "TOP", -1
    end
    if y < last:GetBottom() then
        return math.min(rowIndexOf(last) + 1, listLength + 1), last, "BOTTOM", 1
    end
    return nil
end

local function ShowDropLine(row, edge)
    editor.dropLine:ClearAllPoints()
    editor.dropLine:SetPoint("LEFT", row, edge .. "LEFT", 0, 0)
    editor.dropLine:SetPoint("RIGHT", row, edge .. "RIGHT", 0, 0)
    editor.dropLine:Show()
end

local function AutoScroll(direction, isCategory)
    if direction == 0 or GetTime() - (drag.lastScroll or 0) < AUTO_SCROLL_INTERVAL then
        return
    end
    drag.lastScroll = GetTime()
    if isCategory then
        state.categoryOffset = state.categoryOffset + direction
    else
        state.itemOffset = state.itemOffset + direction
    end
    ns.RefreshEditor()
end

local function OnDragUpdate()
    local x, y = CursorInEditorSpace()
    local uiScale = UIParent:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    editor.dragGhost:ClearAllPoints()
    editor.dragGhost:SetPoint("LEFT", UIParent, "BOTTOMLEFT", cursorX / uiScale + 14, cursorY / uiScale)

    ClearDropHighlights()
    drag.target = nil

    if drag.kind == "item" then
        -- Dropping onto a category row on the left
        for _, row in ipairs(editor.categoryRows) do
            if IsOverRow(row, x, y) then
                local index = row.categoryIndex
                local valid = drag.fromCategory ~= FAVORITES and index ~= drag.fromCategory
                if valid then
                    row.dropTarget:Show()
                    drag.target = { type = "category", index = index }
                end
                return
            end
        end
        local list = drag.list
        local insertAt, row, edge, scroll = FindInsertion(editor.itemRows, x, y, function(r) return r.index end, #list)
        if insertAt then
            ShowDropLine(row, edge)
            drag.target = { type = "insert", index = insertAt }
            AutoScroll(scroll, false)
        end
    else
        local categories = ns.data.categories
        local insertAt, row, edge, scroll = FindInsertion(editor.categoryRows, x, y, function(r)
            -- The Favorites row stays on top; dropping on it means "first position"
            if r.categoryIndex == FAVORITES then
                return 1
            end
            return r.categoryIndex
        end, #categories)
        if insertAt then
            if row.categoryIndex == FAVORITES then
                edge = "BOTTOM"
            end
            ShowDropLine(row, edge)
            drag.target = { type = "insert", index = math.max(1, insertAt) }
            AutoScroll(scroll, true)
        end
    end
end

local function MoveWithin(list, from, to)
    if to > from then
        to = to - 1
    end
    if to == from then
        return
    end
    local entry = table.remove(list, from)
    table.insert(list, to, entry)
end


local function FinishDrag()
    if not drag then
        return
    end
    -- A change waiting for the dragged item counts in the checks of where it goes; a refused one
    -- stops the drop (it stays to be fixed or reverted)
    local finished = drag
    local saved = true
    if finished.entry and finished.entry == state.itemEntry then
        saved = Logic.FlushPending()
        if not saved then
            Logic.SetStatus("Not moved: fix the selected item's action first, or Revert it.", true)
        end
    end
    drag = nil
    editor:SetScript("OnUpdate", nil)
    editor.dragGhost:Hide()
    ClearDropHighlights()

    local target = finished.target
    if not target or not saved then
        ns.RefreshEditor()
        return
    end

    if finished.kind == "category" then
        local selected = Logic.SelectedCategory()
        MoveWithin(ns.data.categories, finished.from, target.index)
        state.category = selected and Logic.IndexOf(ns.data.categories, selected) or state.category
    elseif target.type == "insert" then
        local selected = state.item and finished.list[state.item]
        MoveWithin(finished.list, finished.from, target.index)
        state.item = selected and Logic.IndexOf(finished.list, selected) or nil
    elseif target.index == FAVORITES then
        local action = finished.entry.action
        if ns.IsFavorite(action) then
            Logic.SetStatus("\"" .. finished.entry.label .. "\" is already a favorite.", true)
        else
            table.insert(ns.data.favorites, action)
            Logic.SetStatus("\"" .. finished.entry.label .. "\" added to favorites.")
        end
    else
        local destination = ns.data.categories[target.index]
        for _, item in ipairs(destination.items) do
            if item.action == finished.entry.action then
                Logic.SetStatus("\"" .. destination.title .. "\" already contains this action.", true)
                ns.RefreshEditor()
                return
            end
        end
        table.remove(finished.list, finished.from)
        table.insert(destination.items, finished.entry)
        -- The selected item moved away: the form empties; another item's move leaves it
        if finished.entry == state.itemEntry then
            Logic.ClearItemForm()
        end
        Logic.SetStatus("Moved \"" .. finished.entry.label .. "\" to \"" .. destination.title .. "\".")
    end
    ns.RefreshAll()
end

local function StartDrag(row, kind)
    if drag then
        return
    end
    if kind == "category" then
        if not row.categoryIndex or row.categoryIndex == FAVORITES then
            return
        end
        drag = { kind = "category", from = row.categoryIndex }
        editor.dragGhost.label:SetText(ns.data.categories[row.categoryIndex].title)
    else
        if not row.index then
            return
        end
        local list = Logic.CurrentList()
        local entry = list[row.index]
        local isFavorites = state.category == FAVORITES
        drag = {
            kind = "item",
            list = list,
            from = row.index,
            fromCategory = state.category,
            entry = not isFavorites and entry or nil,
        }
        editor.dragGhost.label:SetText(isFavorites and ns.LabelFor(entry) or entry.label)
    end
    editor.dragGhost:Show()
    editor:SetScript("OnUpdate", OnDragUpdate)
end

function Drag.EnableRow(row, kind)
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function(self) StartDrag(self, kind) end)
    row:SetScript("OnDragStop", FinishDrag)
end

function Drag.CreateVisuals(frame)
    editor = frame
    local line = editor:CreateTexture(nil, "OVERLAY")
    line:SetHeight(2)
    line:SetColorTexture(1, 0.82, 0, 1)
    line:Hide()
    editor.dropLine = line

    local ghost = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    ghost:SetSize(170, 22)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    ghost:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    ghost:SetBackdropBorderColor(1, 0.82, 0, 1)
    ghost.label = ghost:CreateFontString(nil, "OVERLAY")
    ghost.label:SetFontObject(ns.fonts.buttonHighlight)
    ghost.label:SetPoint("LEFT", 8, 0)
    ghost.label:SetPoint("RIGHT", -8, 0)
    ghost.label:SetWordWrap(false)
    ghost:Hide()
    editor.dragGhost = ghost
end

-- The options close while dragging: nothing is dropped
function Drag.Cancel()
    if drag then
        drag.target = nil
        FinishDrag()
    end
end
