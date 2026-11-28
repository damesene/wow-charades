local _, ns = ...

-- Radial menu: inner ring = categories (Favorites first and open by default),
-- outer ring = items of the open category fanned out around it.
-- Hold the key, point at a category to open it, point further out at an item, release to use it.

local NODE_WIDTH, NODE_HEIGHT = 104, 22
local ITEM_WIDTH, ITEM_HEIGHT = 124, 24
local MAX_NODES = 14 -- Favorites, 12 categories and Recent
-- Always 12, so a category does not vanish from the wheel when Recent gets its first item
ns.WHEEL_MAX_CATEGORIES = 12
local MAX_ITEMS = 24
local FAN_SELECT_TOLERANCE = 30 -- degrees; pointing further from the fan selects nothing
-- A category opens as soon as the cursor moves slowly over its node (or stops on it); a quick
-- flick across it on the way to an item does not switch, unless it stays this long
local HOVER_DELAY = 0.1
local SWITCH_SPEED = 700 -- UI units per second
local DEAD_ZONE = 26
-- Holding Shift shows this icon in the middle instead of the text; using it opens Arrange
local ARRANGE_ICON = "@arrange" -- bundled icon, resolved by ns.IconPath
local ARRANGE_ICON_SIZE = 32
local ARRANGE_ICON_Y = 0 -- right in the middle of the dark hub
-- ...and below it a small round button that opens the Charades options
local SETTINGS_ICON = "@settings"
local SETTINGS_ICON_SIZE = 22
local SETTINGS_ICON_Y = -(DEAD_ZONE + 4 + SETTINGS_ICON_SIZE / 2) -- just below the hub
local NODE_HOVER_PADDING = 6

local wheel
local catcher -- invisible full-screen frame under the wheel that receives clicks outside the boxes
-- Secure full-screen button over the wheel, out of combat only: takes every click and the
-- release of the wheel key, so chat text in the chosen item can be sent (Secure.lua)
local secureCatcher
local nodes, items = {}, {}
local sources = {}
local openIndex
local selectedItem
local innerRadius, outerRadius = 70, 180
local itemCount = 0
local hoverNode, hoverSince -- the category node under the cursor and since when
local lastX, lastY, lastTime -- cursor in the previous frame, for its speed
local arranging = false -- the wheel is open to drag categories along the ring
local previewing = false -- the wheel is open only to look at it (Preview on the General page)
local dragNode
local itemDrag -- the item being dragged to a new place in its category while arranging
local UpdateDrag, UpdateItemDrag -- defined with the arranging code below

-- Style ------------------------------------------------------------------

-- Colours and frames come from the theme (Themes.lua)
local function ApplyStyle(box, active)
    local theme = ns.Theme()
    local style = theme.styles[box.style] or theme.styles.normal
    local bg = active and style.activeBg or style.bg
    box:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    if active then
        local border = theme.activeBorder
        box:SetBackdropBorderColor(border[1], border[2], border[3], border[4])
    else
        box:SetBackdropBorderColor(style.border[1], style.border[2], style.border[3], style.border[4])
    end
    -- Themes without a border mark the active box with a stripe on its left
    local stripe = theme.activeStripe
    if active and stripe then
        box.stripe:SetColorTexture(stripe[1], stripe[2], stripe[3], stripe[4])
        box.stripe:Show()
    else
        box.stripe:Hide()
    end
    -- The theme's text colour, or the font's own
    if style.text then
        box.label:SetTextColor(style.text[1], style.text[2], style.text[3], style.text[4])
    elseif box.fontObject then
        box.label:SetFontObject(box.fontObject)
    end
end

local function CreateBox(width, height)
    local box = CreateFrame("Button", nil, wheel, "BackdropTemplate")
    box:SetSize(width, height)
    box:SetBackdrop(ns.Theme().box)
    box.style = "normal"

    local stripe = box:CreateTexture(nil, "OVERLAY")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(3)
    stripe:Hide()
    box.stripe = stripe

    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ns.ICON_SIZE, ns.ICON_SIZE)
    icon:SetPoint("LEFT", 6, 0)
    box.icon = icon

    -- Icon on the left, text on the right
    local text = box:CreateFontString(nil, "OVERLAY")
    text:SetJustifyH("RIGHT")
    text:SetWordWrap(false)
    box.label = text
    return box
end

-- The star slot and the icon slot are always reserved, so labels line up in every box
local function SetBoxContent(box, style, text, icon, iconColor)
    box.style = style
    ns.SetIcon(box.icon, icon, iconColor)
    box.fontObject = style == "favorite" and ns.fonts.favorite or ns.fonts.button
    box.label:SetFontObject(box.fontObject)
    box.label:ClearAllPoints()
    box.label:SetPoint("LEFT", ns.TextOffset(8), 0)
    box.label:SetPoint("RIGHT", -8, 0)
    box.label:SetText(text)
    ApplyStyle(box, false)
end

-- Geometry ---------------------------------------------------------------

local function Overlaps(radius, angleA, angleB, width, height)
    local dx = radius * (math.cos(math.rad(angleA)) - math.cos(math.rad(angleB)))
    local dy = radius * (math.sin(math.rad(angleA)) - math.sin(math.rad(angleB)))
    return math.abs(dx) < width + 4 and math.abs(dy) < height + 4
end

-- Smallest radius at which neighbouring boxes do not overlap
local function FitRadius(angles, width, height, minimum, closed)
    for radius = minimum, 420, 4 do
        local fits = true
        for index = 1, #angles - 1 do
            if Overlaps(radius, angles[index], angles[index + 1], width, height) then
                fits = false
                break
            end
        end
        if fits and closed and #angles > 2 and Overlaps(radius, angles[#angles], angles[1], width, height) then
            fits = false
        end
        if fits then
            return radius
        end
    end
    return 420
end

local function AngleDistance(a, b)
    local difference = math.abs(a - b) % 360
    return difference > 180 and 360 - difference or difference
end

-- Fans -------------------------------------------------------------------
-- Items of the open category stand in a column beside it that follows the curve of the wheel:
-- one above the other with even gaps, each at the same distance from the middle. The column is
-- on the category's side of the wheel (Favorites left, Recent right), around its height, top to
-- bottom. Up to COLUMN_MAX items per column; more go to a further column. The columns keep
-- clear of the ring and of every category.

local COLUMN_MAX = 8
ns.WHEEL_COLUMN_SIZE = COLUMN_MAX -- the editor marks where a new column starts
local STEP_X = ITEM_WIDTH + 6
local STEP_Y = ITEM_HEIGHT + 6
local MAX_FAN_RADIUS = 900

local function Slot(x, y)
    return { angle = math.deg(math.atan2(y, x)), radius = math.sqrt(x * x + y * y) }
end

local function BoxesTouch(ax, ay, aw, ah, bx, by, bw, bh)
    return math.abs(ax - bx) < (aw + bw) / 2 + 4 and math.abs(ay - by) < (ah + bh) / 2 + 4
end

-- Positions of a column of count items on a circle of this radius, centred on centerY
-- fixedTop: start at this height instead of centring the column on centerY
local function ArcColumn(count, radius, centerY, direction, fixedTop)
    local height = (count - 1) * STEP_Y
    local limit = radius - ITEM_HEIGHT -- keep the column off the very top and bottom of the circle
    local top = math.max(math.min(fixedTop or (centerY + height / 2), limit), -limit + height)
    local points = {}
    for index = 1, count do
        local y = top - (index - 1) * STEP_Y
        local x = direction * math.sqrt(math.max(0, radius * radius - y * y))
        points[index] = { x = x, y = y }
    end
    return points
end

local function TouchesNodes(points)
    for _, point in ipairs(points) do
        for index = 1, #sources do
            local node = nodes[index]
            if node:IsShown() and BoxesTouch(point.x, point.y, ITEM_WIDTH, ITEM_HEIGHT, node.x, node.y, NODE_WIDTH, NODE_HEIGHT) then
                return true
            end
        end
    end
    return false
end

-- Angle and radius of every item, in order; side: nil, "left" or "right" (Favorites, Recent)
local function PlaceFan(count, node, ringRadius, side)
    local slots = {}
    if count == 0 then
        return slots
    end
    local direction
    if side == "left" then
        direction = -1
    elseif side == "right" then
        direction = 1
    else
        direction = node.x > 0.5 and 1 or -1
    end
    -- Columns fill up one after another (never rebalanced), and later columns start level with
    -- the first: a new item only appears at the end, nothing else moves
    local columns = math.ceil(count / COLUMN_MAX)
    local firstColumn = math.min(count, COLUMN_MAX)
    -- The first column clears the ring; a tall column needs a circle tall enough for it
    local radius = math.max(ringRadius + NODE_WIDTH / 2 + 10 + ITEM_WIDTH / 2, (firstColumn - 1) * STEP_Y / 2 + ITEM_HEIGHT * 2)
    local placed = 0
    local firstTop
    for column = 1, columns do
        local inColumn = math.min(COLUMN_MAX, count - placed)
        local points = ArcColumn(inColumn, radius, node.y, direction, firstTop)
        while radius < MAX_FAN_RADIUS and TouchesNodes(points) do
            radius = radius + 4
            points = ArcColumn(inColumn, radius, node.y, direction, firstTop)
        end
        firstTop = firstTop or points[1].y
        for _, point in ipairs(points) do
            placed = placed + 1
            slots[placed] = Slot(point.x, point.y)
        end
        radius = radius + STEP_X
    end
    return slots
end

local function Place(box, angle, radius)
    box.angle = angle
    box.radius = radius
    box.x = math.cos(math.rad(angle)) * radius
    box.y = math.sin(math.rad(angle)) * radius
    box:ClearAllPoints()
    box:SetPoint("CENTER", wheel, "CENTER", box.x, box.y)
end

local function ResizeWheel()
    local extent = math.max(outerRadius, innerRadius) + ITEM_WIDTH
    wheel:SetSize(extent * 2, extent * 2)
end

-- Content ----------------------------------------------------------------

local function BuildSources()
    sources = {}
    -- The star is the Favorites node's icon; its items show their own icons
    local favorites = { title = "Favorites", icon = ns.STAR_TEXTURE, style = "favorite", entries = {} }
    for _, action in ipairs(ns.data.favorites) do
        table.insert(favorites.entries, { label = ns.LabelFor(action), action = action, icon = ns.IconFor(action), iconColor = ns.IconColorFor(action) })
    end
    table.insert(sources, favorites)

    local recent
    local recentActions = ns.RecentActions()
    if #recentActions > 0 then
        recent = { title = "Recent", icon = ns.RECENT_ICON, style = "recent", entries = {} }
        for _, action in ipairs(recentActions) do
            table.insert(recent.entries, { label = ns.LabelFor(action), action = action, icon = ns.IconFor(action), iconColor = ns.IconColorFor(action) })
        end
    end

    for _, category in ipairs(ns.data.categories) do
        if #sources >= 1 + ns.WHEEL_MAX_CATEGORIES then
            break
        end
        local source = { title = category.title, icon = category.icon, iconColor = category.iconColor, style = "normal", category = category, entries = {} }
        for _, item in ipairs(category.items) do
            table.insert(source.entries, { label = item.label, action = item.action, icon = item.icon, iconColor = item.iconColor })
        end
        table.insert(sources, source)
    end

    -- Last: OpenWheel places it next to Favorites, off the ring
    if recent then
        table.insert(sources, recent)
    end
end

local function UpdateCenterText()
    if selectedItem then
        wheel.center:SetText(selectedItem.labelText)
    elseif openIndex then
        local source = sources[openIndex]
        wheel.center:SetText(#source.entries > 0 and source.title or (source.title .. ": empty"))
    end
end

local function SelectItem(item)
    if selectedItem == item then
        return
    end
    if selectedItem then
        ApplyStyle(selectedItem, false)
    end
    selectedItem = item
    if item then
        ApplyStyle(item, true)
    end
    UpdateCenterText()
end

local function OpenCategory(index)
    openIndex = index
    selectedItem = nil
    for nodeIndex = 1, #sources do
        ApplyStyle(nodes[nodeIndex], nodeIndex == index)
    end

    local source = sources[index]
    local count = math.min(#source.entries, MAX_ITEMS)

    -- With Recent at the top, Favorites fans to the left and Recent to the right
    local side
    if sources[#sources].style == "recent" then
        if source.style == "favorite" then
            side = "left"
        elseif source.style == "recent" then
            side = "right"
        end
    end
    -- Measured from the open node, which is further out than the ring for Favorites and Recent
    local slots = PlaceFan(count, nodes[index], innerRadius, side)
    outerRadius = innerRadius
    for _, slot in ipairs(slots) do
        outerRadius = math.max(outerRadius, slot.radius)
    end

    for itemIndex = 1, MAX_ITEMS do
        local item = items[itemIndex]
        local entry = source.entries[itemIndex]
        if itemIndex <= count then
            item.action = entry.action
            item.labelText = entry.label
            item.listIndex = itemIndex
            SetBoxContent(item, source.style, entry.label, entry.icon, entry.iconColor)
            Place(item, slots[itemIndex].angle, slots[itemIndex].radius)
            item:Show()
        else
            item:Hide()
        end
    end
    itemCount = count
    ResizeWheel()
    UpdateCenterText()
end

local function NodeUnderCursor(dx, dy)
    for index = 1, #sources do
        local node = nodes[index]
        if math.abs(dx - node.x) <= NODE_WIDTH / 2 + NODE_HOVER_PADDING
            and math.abs(dy - node.y) <= NODE_HEIGHT / 2 + NODE_HOVER_PADDING then
            return index
        end
    end
    return nil
end

-- Cursor position relative to the middle of the wheel
local function CursorOffset()
    local scale = wheel:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    local centerX, centerY = wheel:GetCenter()
    return cursorX / scale - centerX, cursorY / scale - centerY
end

-- Exactly on the icon, not just near the middle
local function OnArrangeIcon()
    if not wheel.arrangeIcon:IsShown() then
        return false
    end
    local dx, dy = CursorOffset()
    dy = dy - ARRANGE_ICON_Y
    return math.abs(dx) <= ARRANGE_ICON_SIZE / 2 and math.abs(dy) <= ARRANGE_ICON_SIZE / 2
end

-- Exactly on the round settings button
local function OnSettingsIcon()
    if not wheel.settingsIcon:IsShown() then
        return false
    end
    local dx, dy = CursorOffset()
    dy = dy - SETTINGS_ICON_Y
    return dx * dx + dy * dy <= (SETTINGS_ICON_SIZE / 2) * (SETTINGS_ICON_SIZE / 2)
end

local MODIFIER_DOWN = {
    SHIFT = function() return IsShiftKeyDown() end,
    CTRL = function() return IsControlKeyDown() end,
    ALT = function() return IsAltKeyDown() end,
}

local function ModifierDown()
    if ns.db.wheelModifierIcons == false then
        return false
    end
    local check = MODIFIER_DOWN[ns.db.wheelModifier] or MODIFIER_DOWN.SHIFT
    return check() and true or false
end

-- Holding the modifier swaps the text in the middle for the two icons. Not in combat: arranging
-- and the options are not available there.
local function UpdateModifierHint()
    local show = not arranging and not InCombatLockdown() and ModifierDown()
    wheel.arrangeIcon:SetShown(show)
    wheel.arrangeLabel:SetShown(false)
    wheel.settingsIcon:SetShown(show)
    wheel.center:SetShown(not show)
    if show then
        -- The icon under the cursor lights up gold, and the caption says what it does
        local onArrange, onSettings = OnArrangeIcon(), OnSettingsIcon()
        for icon, hovered in pairs({ [wheel.arrangeIcon] = onArrange, [wheel.settingsIcon] = onSettings }) do
            icon:SetAlpha(hovered and 1 or 0.65)
            if hovered then
                icon:SetVertexColor(1, 0.82, 0)
            else
                icon:SetVertexColor(1, 1, 1)
            end
        end
        -- Above the hub, only while the cursor is on one of the icons
        wheel.arrangeLabel:SetShown(onArrange or onSettings)
        wheel.arrangeLabel:SetText(onSettings and "Options" or "Arrange")
        if onArrange or onSettings then
            wheel.arrangeLabel:SetTextColor(1, 0.82, 0)
        else
            wheel.arrangeLabel:SetTextColor(0.8, 0.8, 0.8)
        end
    end
end

local function OnUpdate()
    if arranging then
        if dragNode then
            UpdateDrag()
        elseif itemDrag then
            UpdateItemDrag()
        end
        return
    end
    UpdateModifierHint()
    local dx, dy = CursorOffset()

    -- How fast the cursor moves
    local now = GetTime()
    local speed = math.huge
    if lastTime and now > lastTime then
        local mx, my = dx - lastX, dy - lastY
        speed = math.sqrt(mx * mx + my * my) / (now - lastTime)
    end
    lastX, lastY, lastTime = dx, dy, now

    -- Moving slowly over a category (or resting on it) opens it; a quick flick across does not
    local nodeIndex = NodeUnderCursor(dx, dy)
    if nodeIndex then
        if nodeIndex ~= openIndex then
            if hoverNode ~= nodeIndex then
                hoverNode, hoverSince = nodeIndex, now
            end
            if speed < SWITCH_SPEED or now - hoverSince >= HOVER_DELAY then
                OpenCategory(nodeIndex)
            end
        end
        SelectItem(nil)
        return
    end
    hoverNode = nil

    local distance = math.sqrt(dx * dx + dy * dy)
    if distance < math.max(DEAD_ZONE, innerRadius + NODE_HEIGHT) or itemCount == 0 then
        SelectItem(nil)
        return
    end

    -- The item nearest to the cursor, so rows work too; pointing well away from the fan
    -- selects nothing
    local best, bestDistance
    for index = 1, itemCount do
        local item = items[index]
        local ix, iy = item.x - dx, item.y - dy
        local itemDistance = ix * ix + iy * iy
        if not bestDistance or itemDistance < bestDistance then
            best, bestDistance = item, itemDistance
        end
    end
    -- Selected when the cursor is near it, or points its way from the middle
    local angle = math.deg(math.atan2(dy, dx))
    if best and bestDistance > ITEM_WIDTH * ITEM_WIDTH and AngleDistance(angle, best.angle) > FAN_SELECT_TOLERANCE then
        best = nil
    end
    SelectItem(best)
end

local function ReleaseSecureCatcher()
    if secureCatcher and not InCombatLockdown() then
        secureCatcher:Hide()
    end
end

-- secureVariant: the variant the secure catcher picked and sent the chat text of
local function CloseWheel(runSelected, secureVariant)
    if not wheel:IsShown() then
        return
    end
    local action = runSelected and selectedItem and selectedItem.action
    selectedItem = nil
    wheel:Hide()
    catcher:Hide()
    ReleaseSecureCatcher()
    if action then
        ns.RunAction(action, secureVariant)
    end
end

local function ItemUnderMouse()
    for index = 1, itemCount do
        if items[index]:IsMouseOver() then
            return items[index]
        end
    end
    return nil
end

-- What a click on the secure catcher, or the release of the wheel key, does
local function DecideSecureClick(_, mouseButton)
    if arranging then
        -- Arrange ends with Done or Escape, not with the wheel key
        return nil
    end
    if previewing then
        return { close = true }
    end
    -- The modifier icons: a click, or (without click-to-confirm) releasing the key right on one
    local usesIcon = mouseButton == "LeftButton" or (mouseButton == "WheelKey" and not ns.db.wheelConfirmClick)
    if usesIcon and OnArrangeIcon() then
        return { arrange = true }
    end
    if usesIcon and OnSettingsIcon() then
        return { options = true }
    end
    if mouseButton == "WheelKey" then
        -- With click-to-confirm, releasing the key only closes the wheel
        local run = not ns.db.wheelConfirmClick and selectedItem ~= nil
        return { close = true, run = run, action = run and selectedItem.action or nil }
    elseif mouseButton == "RightButton" then
        if ns.db.wheelRightClickCancels then
            return { close = true }
        end
    elseif mouseButton == "LeftButton" then
        local item = ItemUnderMouse()
        if item then
            SelectItem(item)
        end
        -- A click on an item uses it; with click-to-confirm a click anywhere uses the selected one
        if selectedItem and (item or ns.db.wheelConfirmClick) then
            return { close = true, run = true, action = selectedItem.action }
        end
    end
    return nil
end

local function FinishSecureClick(_, _, plan, secureVariant)
    if plan.arrange then
        ns.ArrangeWheel()
    elseif plan.options then
        CloseWheel(false)
        ns.OpenEditor()
    elseif plan.close then
        CloseWheel(plan.run, secureVariant)
    end
end

local function ShowSecureCatcher()
    if secureCatcher and not InCombatLockdown() then
        secureCatcher:Show()
    end
end

-- Mouse buttons while the wheel is open (on a box or anywhere else on screen)
local function OnWheelMouseDown(mouseButton)
    if previewing then
        CloseWheel(false)
        return
    end
    if mouseButton == "RightButton" then
        if ns.db.wheelRightClickCancels then
            CloseWheel(false)
        end
    elseif mouseButton == "LeftButton" and ns.db.wheelConfirmClick and selectedItem then
        CloseWheel(true)
    end
end

-- Layout -----------------------------------------------------------------
-- Favorites sits at the top; with Recent, the two share the top spot side by side, centred.
-- Saved places (category.wheelAngle) read like a clock: 0 at the top, clockwise. The drawing
-- uses the maths way round (0 to the right, anticlockwise); this turns one into the other.
local function ClockToMath(degrees)
    return (90 - degrees) % 360
end
local MathToClock = ClockToMath -- the same turn both ways

-- Categories sit on the ring: at the angle saved by arranging the wheel (category.wheelAngle,
-- a multiple of SLOT), otherwise evenly spread on the same slots, moved to the nearest free slot when
-- an arranged category already takes their place. The ring widens until nothing overlaps.

local SLOT = 15
local MAX_RADIUS = 420
local PAIR_OFFSET = (NODE_WIDTH + 8) / 2
-- The ring is never smaller than this, so a few categories do not crowd the middle; arranging
-- uses exactly the same ring as the wheel itself
local RING_MIN_RADIUS = 150
local arrangeRadius -- the ring's size when arranging started; it keeps it while you drag

local function PlaceAt(box, x, y)
    Place(box, math.deg(math.atan2(y, x)), math.sqrt(x * x + y * y))
end

-- Where each node sits at this radius; onlySaved leaves out categories placed automatically
local function Positions(layout, radius, onlySaved)
    local positions = {}
    for index = 1, layout.count do
        if index == 1 then
            positions[index] = { x = layout.hasRecent and -PAIR_OFFSET or 0, y = radius }
        elseif layout.hasRecent and index == layout.count then
            positions[index] = { x = PAIR_OFFSET, y = radius }
        elseif layout.angles[index] and (not onlySaved or layout.saved[index]) then
            local angle = math.rad(layout.angles[index])
            positions[index] = { x = math.cos(angle) * radius, y = math.sin(angle) * radius }
        end
    end
    return positions
end

local function BoxesOverlap(a, b)
    return math.abs(a.x - b.x) < NODE_WIDTH + 4 and math.abs(a.y - b.y) < NODE_HEIGHT + 4
end

-- Would a category at this angle overlap a placed node (other than itself)?
local function AngleIsFree(layout, radius, angle, self, onlySaved)
    local positions = Positions(layout, radius, onlySaved)
    local candidate = { x = math.cos(math.rad(angle)) * radius, y = math.sin(math.rad(angle)) * radius }
    for index, position in pairs(positions) do
        if index ~= self and BoxesOverlap(candidate, position) then
            return false
        end
    end
    return true
end

local function AnyOverlap(layout, radius)
    local positions = Positions(layout, radius)
    for a = 1, layout.count do
        for b = a + 1, layout.count do
            if positions[a] and positions[b] and BoxesOverlap(positions[a], positions[b]) then
                return true
            end
        end
    end
    return false
end

local function ComputeLayout()
    local count = #sources
    local hasRecent = sources[count].style == "recent"
    local ringCount = hasRecent and count - 1 or count
    local layout = { count = count, hasRecent = hasRecent, angles = {}, saved = {} }

    -- The even spread of Favorites and the categories, on the same SLOT grid that dragging snaps
    -- to, so Reset layout and dragging use the same positions (at most 14 nodes are 25 degrees
    -- or more apart, so no two land on the same slot)
    local even = {}
    for index = 1, ringCount do
        even[index] = math.floor((90 - (index - 1) * 360 / ringCount) / SLOT + 0.5) * SLOT
    end
    local radius = math.max(RING_MIN_RADIUS, ringCount > 1 and FitRadius(even, NODE_WIDTH, NODE_HEIGHT, 70, true) or 70)
    if arranging and arrangeRadius then
        -- Keeps its size while you drag, so a drop does not push the other nodes outwards
        radius = math.max(radius, arrangeRadius)
    end

    -- Arranged categories first; an angle that can never fit (taken twice, or under the
    -- top pair) is ignored
    local pending = {}
    for index = 2, ringCount do
        local saved = sources[index].category and sources[index].category.wheelAngle
        if type(saved) == "number" then
            saved = ClockToMath(saved)
        end
        if type(saved) == "number" and AngleIsFree(layout, MAX_RADIUS, saved, index) then
            layout.angles[index] = saved
            layout.saved[index] = true
        else
            table.insert(pending, index)
        end
    end
    -- The others: their even place if it is free, otherwise the nearest free slot
    for _, index in ipairs(pending) do
        local wanted = even[index]
        local chosen
        if AngleIsFree(layout, radius, wanted, index) then
            chosen = wanted
        else
            local best
            for slot = 0, 360 - SLOT, SLOT do
                if AngleIsFree(layout, radius, slot, index) then
                    local distance = AngleDistance(slot, wanted)
                    if not best or distance < best then
                        best, chosen = distance, slot
                    end
                end
            end
        end
        layout.angles[index] = chosen or wanted
    end

    while radius < MAX_RADIUS and AnyOverlap(layout, radius) do
        radius = radius + 4
    end
    layout.radius = radius
    return layout
end

local layout

local function ApplyLayout()
    layout = ComputeLayout()
    innerRadius = layout.radius
    ResizeWheel()
    local positions = Positions(layout, layout.radius)
    for index = 1, MAX_NODES do
        local node = nodes[index]
        if index <= layout.count then
            SetBoxContent(node, sources[index].style, sources[index].title, sources[index].icon, sources[index].iconColor)
            PlaceAt(node, positions[index].x, positions[index].y)
            node:Show()
        else
            node:Hide()
        end
    end
end

-- Arranging --------------------------------------------------------------
-- The wheel opens in the middle of the screen without items; categories are dragged along the
-- ring and snap to SLOT degrees. Each drop is saved at once.

local function HideItems()
    for index = 1, MAX_ITEMS do
        items[index]:Hide()
    end
    itemCount = 0
    outerRadius = innerRadius
    openIndex = nil
    selectedItem = nil
end

local function CursorAngle()
    local scale = wheel:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    local centerX, centerY = wheel:GetCenter()
    return math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
end

function UpdateDrag()
    local angle = (math.floor(CursorAngle() / SLOT + 0.5) * SLOT) % 360
    if angle == dragNode.dropAngle then
        return
    end
    -- Only the top pair and arranged categories block a slot. The others move out of the way
    -- right away, so what you see while dragging is what you get when you drop.
    if AngleIsFree(layout, layout.radius, angle, dragNode.index, true) then
        dragNode.dropAngle = angle
        sources[dragNode.index].category.wheelAngle = MathToClock(angle)
        ApplyLayout()
        ApplyStyle(dragNode, true)
    end
end

-- Closes the items opened while arranging; nodes go back to their normal look
local function CloseArrangeItems()
    HideItems()
    for index = 1, #sources do
        ApplyStyle(nodes[index], false)
    end
    wheel.center:SetText("Drag the categories")
end

local function StartDrag(node)
    local source = sources[node.index]
    if not arranging then
        return
    end
    CloseArrangeItems()
    if not (source and source.category) then
        return
    end
    dragNode = node
    node.dropAngle = false
    ApplyStyle(node, true)
end

-- When a node was last dropped: a click arriving with the drop is not a click
local droppedAt = setmetatable({}, { __mode = "k" })

local function StopDrag(node)
    droppedAt[node] = GetTime()
    if dragNode ~= node then
        return
    end
    dragNode = nil
    if node.dropAngle then
        sources[node.index].category.wheelAngle = MathToClock(node.dropAngle)
    end
    ApplyLayout()
end

-- Clicking a category while arranging shows its items, to drag them into a new order; clicking it
-- again closes them. Favorites and Recent only show their place, not their items.
local function ToggleArrangeItems(node)
    if droppedAt[node] and GetTime() - droppedAt[node] < 0.1 then
        return
    end
    local source = sources[node.index]
    if openIndex == node.index or not (source and source.category) then
        CloseArrangeItems()
        return
    end
    OpenCategory(node.index)
    if itemCount > 1 then
        wheel.center:SetText("Drag the actions")
    end
end

local function StartItemDrag(item)
    local source = openIndex and sources[openIndex]
    if not arranging or not (source and source.category) then
        return
    end
    itemDrag = item
    ApplyStyle(item, true)
end

-- The dragged item moves to the place nearest the cursor; the others make room. Only the order
-- is kept, in the category's list (the menu and the editor show the same order).
function UpdateItemDrag()
    local dx, dy = CursorOffset()
    local best, bestDistance
    for index = 1, itemCount do
        local item = items[index]
        local x, y = item.x - dx, item.y - dy
        local distance = x * x + y * y
        if not bestDistance or distance < bestDistance then
            best, bestDistance = index, distance
        end
    end
    local from = itemDrag.listIndex
    if not best or best == from then
        return
    end
    local category = sources[openIndex].category
    local entry = table.remove(category.items, from)
    table.insert(category.items, best, entry)
    BuildSources()
    OpenCategory(openIndex)
    wheel.center:SetText("Drag the actions")
    itemDrag = items[best]
    ApplyStyle(itemDrag, true)
end

local function StopItemDrag()
    if not itemDrag then
        return
    end
    ApplyStyle(itemDrag, false)
    itemDrag = nil
    ns.RefreshAll()
end

local function ResetArrangement()
    if arranging then
        CloseArrangeItems()
    end
    -- Built-in categories go back to their default places, the player's own are spread out
    for _, category in ipairs(ns.data.categories) do
        local default = ns.FindDefaultCategory(category.defaultId)
        category.wheelAngle = default and default.wheelAngle or nil
    end
    ns.ResetSequencePanelPosition()
    if arranging then
        BuildSources()
        ApplyLayout()
    end
end

local function OpenWheel()
    if not ns.data then
        return
    end
    arranging = false
    wheel.arrangeBar:Hide()
    hoverNode, lastTime = nil, nil
    BuildSources()
    ApplyLayout()

    -- Open the wheel so the Favorites node sits right under the cursor: its items fan out
    -- just above, so a short flick up picks one
    local scale = UIParent:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cursorX / scale - nodes[1].x, cursorY / scale - nodes[1].y)

    OpenCategory(1)
    catcher:Show()
    wheel:Show()
    ShowSecureCatcher()
end

-- The options window is hidden while arranging, so it does not cover the wheel, and comes
-- back when arranging ends
local restoreOptions = false

local function OptionsWindow()
    return SettingsPanel or InterfaceOptionsFrame
end

-- Opens the wheel in the middle of the screen just to look at it; any click or Escape closes it
function ns.PreviewWheel()
    if not wheel or not ns.data then
        return
    end
    if InCombatLockdown() then
        ns.Print("the wheel preview is not available in combat.")
        return
    end
    if wheel:IsShown() then
        CloseWheel(false)
    end
    arranging = false
    wheel.arrangeBar:Hide()
    hoverNode, lastTime = nil, nil
    BuildSources()
    ApplyLayout()
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    OpenCategory(1)
    previewing = true
    catcher:Show()
    wheel:Show()
end

-- What the editor shows about the wheel's limits
ns.WHEEL_MAX_ITEMS = MAX_ITEMS
function ns.WheelCategoryLimit()
    return ns.WHEEL_MAX_CATEGORIES
end

-- Opens the wheel in the middle of the screen to drag its categories along the ring
function ns.ArrangeWheel()
    if not wheel or not ns.data then
        return
    end
    if InCombatLockdown() then
        ns.Print("the wheel cannot be arranged in combat.")
        return
    end
    if wheel:IsShown() then
        CloseWheel(false)
    end
    local options = OptionsWindow()
    if options and options:IsShown() then
        restoreOptions = true
        if HideUIPanel then
            HideUIPanel(options)
        else
            options:Hide()
        end
    end
    BuildSources()
    HideItems()
    arranging = true
    arrangeRadius = nil
    ApplyLayout()
    arrangeRadius = layout.radius
    ResizeWheel()
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    wheel.center:SetText("Drag the categories")
    wheel.arrangeBar:Show()
    -- The sequence panel shows too, to be moved
    ns.SetSequencePanelArranging(true)
    UpdateModifierHint()
    wheel:Show()
end

function ns.ResetWheelArrangement()
    ResetArrangement()
end

-- Called from the key binding with keystate "down" or "up". Out of combat the wheel key clicks
-- the secure catcher instead (Secure.lua), so this binding only runs in combat.
function Charades_Wheel(keystate)
    if not wheel then
        return
    end
    if keystate == "down" then
        OpenWheel()
    else
        -- With click-to-confirm, releasing the key only closes the wheel: nothing runs by accident
        CloseWheel(not ns.db.wheelConfirmClick)
    end
end

function ns.CreateWheel()
    catcher = CreateFrame("Frame", "CharadesWheelCatcher", UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetFrameLevel(1)
    catcher:EnableMouse(true)
    catcher:SetScript("OnMouseDown", function(_, mouseButton) OnWheelMouseDown(mouseButton) end)
    catcher:Hide()

    wheel = CreateFrame("Frame", "CharadesWheel", UIParent)
    wheel:SetFrameStrata("FULLSCREEN_DIALOG")
    wheel:SetFrameLevel(10)
    wheel:Hide()
    wheel:SetScript("OnUpdate", OnUpdate)
    wheel:SetScript("OnHide", function()
        catcher:Hide()
        ReleaseSecureCatcher()
        if arranging then
            ns.SetSequencePanelArranging(false)
        end
        arranging = false
        previewing = false
        if itemDrag then
            itemDrag = nil
            ns.RefreshAll()
        end
        dragNode = nil
        wheel.arrangeBar:Hide()
        if restoreOptions then
            restoreOptions = false
            -- On the next frame: reopening in the same frame the options were closed can land
            -- on the client's general options page
            C_Timer.After(0, function()
                if not InCombatLockdown() then
                    ns.OpenEditor()
                end
            end)
        end
    end)
    -- Escape closes the wheel without doing anything
    table.insert(UISpecialFrames, "CharadesWheel")

    local hub = wheel:CreateTexture(nil, "BACKGROUND")
    hub:SetSize(DEAD_ZONE * 2, DEAD_ZONE * 2)
    hub:SetPoint("CENTER")
    hub:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    wheel.hub = hub

    local center = wheel:CreateFontString(nil, "OVERLAY")
    center:SetFontObject(ns.fonts.wheelCenter)
    center:SetPoint("CENTER")
    wheel.center = center

    local arrangeIcon = wheel:CreateTexture(nil, "OVERLAY")
    arrangeIcon:SetSize(ARRANGE_ICON_SIZE, ARRANGE_ICON_SIZE)
    arrangeIcon:SetPoint("CENTER", 0, ARRANGE_ICON_Y)
    arrangeIcon:SetTexture(ns.IconPath(ARRANGE_ICON))
    arrangeIcon:Hide()
    wheel.arrangeIcon = arrangeIcon
    -- Caption above the hub: what the icon under the cursor does
    local arrangeLabel = wheel:CreateFontString(nil, "OVERLAY")
    arrangeLabel:SetFontObject(ns.fonts.small)
    arrangeLabel:SetPoint("BOTTOM", wheel, "CENTER", 0, DEAD_ZONE + 4)
    arrangeLabel:SetText("Arrange")
    arrangeLabel:Hide()
    wheel.arrangeLabel = arrangeLabel
    local settingsIcon = wheel:CreateTexture(nil, "OVERLAY")
    settingsIcon:SetSize(SETTINGS_ICON_SIZE, SETTINGS_ICON_SIZE)
    settingsIcon:SetPoint("CENTER", 0, SETTINGS_ICON_Y)
    settingsIcon:SetTexture(ns.IconPath(SETTINGS_ICON))
    settingsIcon:Hide()
    wheel.settingsIcon = settingsIcon

    -- Buttons under the centre text while arranging
    local arrangeBar = CreateFrame("Frame", nil, wheel)
    -- Done above the centre text, Reset layout below it
    arrangeBar:SetAllPoints(wheel)
    arrangeBar:Hide()
    local function BarButton(text, width, onClick)
        return ns.CreateThemedButton(arrangeBar, text, width, onClick)
    end
    arrangeBar.done = BarButton("Done", 70, function() wheel:Hide() end)
    arrangeBar.done:SetPoint("BOTTOM", center, "TOP", 0, 8)
    arrangeBar.reset = BarButton("Reset layout", 120, ResetArrangement)
    arrangeBar.reset:SetPoint("TOP", center, "BOTTOM", 0, -8)
    wheel.arrangeBar = arrangeBar

    for index = 1, MAX_NODES do
        local node = CreateBox(NODE_WIDTH, NODE_HEIGHT)
        node.index = index
        node:SetScript("OnClick", function(self)
            if arranging then
                ToggleArrangeItems(self)
            else
                OpenCategory(self.index)
            end
        end)
        node:SetScript("OnMouseDown", function(_, mouseButton)
            if mouseButton == "RightButton" and not arranging then
                OnWheelMouseDown(mouseButton)
            end
        end)
        node:RegisterForDrag("LeftButton")
        node:SetScript("OnDragStart", StartDrag)
        node:SetScript("OnDragStop", StopDrag)
        node:Hide()
        nodes[index] = node
    end

    for index = 1, MAX_ITEMS do
        local item = CreateBox(ITEM_WIDTH, ITEM_HEIGHT)
        -- Clicking works too, for people who prefer it over releasing the key
        item:SetScript("OnClick", function(self)
            if arranging then
                return
            end
            if previewing then
                CloseWheel(false)
                return
            end
            SelectItem(self)
            CloseWheel(true)
        end)
        item:SetScript("OnMouseDown", function(_, mouseButton)
            if mouseButton == "RightButton" then
                OnWheelMouseDown(mouseButton)
            end
        end)
        item:RegisterForDrag("LeftButton")
        item:SetScript("OnDragStart", StartItemDrag)
        item:SetScript("OnDragStop", StopItemDrag)
        item:Hide()
        items[index] = item
    end

    -- The theme's look, now and whenever the theme changes
    local function SkinWheel()
        local theme = ns.Theme()
        hub:SetVertexColor(theme.hub[1], theme.hub[2], theme.hub[3], theme.hub[4])
        for _, list in ipairs({ nodes, items }) do
            for _, box in ipairs(list) do
                box:SetBackdrop(theme.box)
                ApplyStyle(box, (list == nodes and box.index == openIndex) or box == selectedItem)
            end
        end
    end
    SkinWheel()
    ns.OnThemeChanged(SkinWheel)

    secureCatcher = ns.CreateSecureButton("CharadesSecureWheel", DecideSecureClick, FinishSecureClick,
        function(_, mouseButton)
            -- Pressing the wheel key opens the wheel; key repeat does not reopen it
            if mouseButton == "WheelKey" and not wheel:IsShown() then
                Charades_Wheel("down")
            end
        end)
    secureCatcher:SetAllPoints(UIParent)
    secureCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
    secureCatcher:SetFrameLevel(100)
    secureCatcher:Hide()
    -- In combat the wheel works without it, from its normal binding. A wheel that is open when
    -- combat starts closes: the release of its key would not reach it any more.
    ns.OnCombatStart(function()
        CloseWheel(false)
        ReleaseSecureCatcher()
    end)

    ns.wheel = wheel
    ns.UpdateSecureKeys()
end
