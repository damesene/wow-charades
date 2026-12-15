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
-- The ring wheel (WheelRing.lua): its hub holds the icons, a node or item is its sector
local Ring = ns.WheelRing
local RING_BOX_WIDTH, RING_BOX_HEIGHT = 56, 46 -- the icon and label in the middle of a sector
local RING_ICON_SIZE = 20
-- The text size of the General page: the wheel's fonts, its icons and (Boxes) the boxes grow
-- with it; textSize.Apply sets them when the wheel opens
local textSize = { scale = 1 }
local RING_ARRANGE_ICON_Y = 4
local RING_SETTINGS_ICON_Y = -27
-- On the way out to an item over a neighbouring category (ring), that category only opens after
-- the cursor rests on it this long
local RING_REST_DELAY = 0.3
-- ...but only beyond this share of the sector's depth (from its inner edge); closer to the
-- middle, moving onto it switches at once
local RING_ON_THE_WAY = 0.65
local RING_STILL_REACH = 3 -- UI units; moving less than this from where it stopped is resting

local wheel
local catcher -- invisible full-screen frame under the wheel that receives clicks outside the boxes
-- Secure full-screen button over the wheel, out of combat only: takes every click and the
-- release of the wheel key, so chat text in the chosen item can be sent (Secure.lua)
local secureCatcher
-- The mouse's clicks on the open wheel go to their own secure button: a click on the button the
-- wheel key is bound to made the game drop the key's release (seen in game: the wheel stayed
-- open after a left click, picking by direction)
local secureClicks
local nodes, items = {}, {}
local sources = {}
local openIndex
local selectedItem
local innerRadius, outerRadius = 70, 180
local itemCount = 0
local itemPlaces = 0 -- the places of the open category's items around the whole circle (0: in arcs)
local itemFree = false -- some of those places are free (a number of places set, more than the items)
local layout -- where the nodes are now (ApplyLayout)
local hoverNode, hoverSince -- the category node under the cursor and since when
local stillSince, stillX, stillY -- since when and where the cursor has been resting (ring)
local lastX, lastY, lastTime -- cursor in the previous frame, for its speed
local arranging = false -- the wheel is open to drag categories along the ring
local previewing = false -- the wheel is open only to look at it (Preview on the General page)
local dragNode
local itemDrag -- the item being dragged to a new place in its category while arranging
local UpdateDrag, UpdateItemDrag -- defined with the arranging code below
local ring -- the ring wheel's textures (WheelRing.lua)
local RefreshRing -- below: draws the ring wheel from what is open and selected
-- The wheel opened with a gamepad button: only the direction of the stick counts. Two phases:
-- "categories" (the stick points at a category; its items show faintly around the whole
-- circle) and "items" (the stick points at one of the open category's items). The enter button
-- enters a category or uses an item; with the stick in the middle it goes back to the
-- categories, and so does the back button. Only letting go of the wheel button closes it.
-- on: the wheel is in gamepad mode; pointed: the category pointed at; item: the item pointed at
-- The gamepad helpers below live on this table too (pad.Update, ...): Wheel.lua is near the
-- limit of top-level locals
-- mouse: the gamepad wheel's rules driven by the mouse (the General page's Pick by: Direction):
-- the cursor's direction from the middle is the stick, a left click the enter button
local pad = { on = false, mouse = false, phase = "categories", PREVIEW_ALPHA = 0.45, pressed = {}, placeCache = {} }
-- What the mouse picks by its direction past the categories (aim.Toward, aim.ItemAt)
local aim = {}
-- The wheel in combat, drawn from what the secure wheel decides (CombatWheel.lua). on: the wheel
-- open now is that one.
local combat = { on = false }

-- The ring unless Boxes was chosen (also for a value the addon does not know)
local function IsRing()
    return ns.db ~= nil and ns.db.wheelStyle ~= "BOXES"
end

-- The wheel size from the General page (1 = 100 %), within the ring's limits
local function WheelScale()
    local scale = tonumber(ns.db and ns.db.wheelScale) or 1
    return math.max(Ring.MIN_SCALE, math.min(Ring.MAX_SCALE, scale))
end
ns.WheelScale = WheelScale

-- The General page's Pick by: Direction (only the direction from the middle counts, as with
-- a gamepad) rather than Place
function aim.ByDirection()
    return ns.db ~= nil and ns.db.wheelPick == "DIRECTION"
end

-- The items around the whole circle: in the gamepad wheel (also driven by the mouse), and while
-- arranging a wheel that picks by direction (arranged as it shows them)
function aim.Circle()
    return pad.on or (arranging and aim.ByDirection())
end

-- The middle of the wheel, where the mouse points at nothing: the ring's hub, the boxes' dead zone
function aim.Middle()
    return IsRing() and Ring.HUB_RADIUS or DEAD_ZONE
end

-- Favorites has a place in the wheel unless turned off on the General page; empty, it is still there
local function ShowsFavorites()
    return ns.db ~= nil and ns.db.wheelShowFavorites ~= false
end

-- How many places the ring has (the editor's "Category slots"; a category's "Action slots" for
-- its items around the whole circle; the code says places)
local placeRules = {}

-- In combat the secure wheel keeps the places it got when combat started, so the wheel on screen
-- keeps them too, whatever the settings say meanwhile (Freeze: at the start of combat)
function placeRules.Freeze()
    local frozen = { inner = ns.db.wheelCategorySlots, favorites = ns.data.favoritesWheelSlots, categories = {} }
    for _, category in ipairs(ns.data.categories) do
        frozen.categories[category] = category.wheelSlots or false
    end
    placeRules.frozen = frozen
end

function placeRules.Frozen()
    return InCombatLockdown() and placeRules.frozen or nil
end

-- The category places setting: a number, or "AUTO" (frozen in combat as it was at the start)
function placeRules.InnerSetting()
    local frozen = placeRules.Frozen()
    if frozen then
        return frozen.inner
    end
    return ns.db and ns.db.wheelCategorySlots
end

-- How many categories the ring takes besides Favorites and Recent: a number of places set is the
-- most (with 2 set, two places in all), Auto takes up to the 12 places
function placeRules.InnerLimit(taken)
    local setting = tonumber(placeRules.InnerSetting())
    return math.max(0, math.min(setting or Ring.MAX_INNER_SLOTS, Ring.MAX_INNER_SLOTS) - taken)
end

-- The category places for count categories (with Favorites and Recent): the number set (count
-- never has more, InnerLimit), or Auto: as many as count
function placeRules.Inner(count)
    local frozen = placeRules.Frozen()
    if frozen and frozen.innerSlots then
        -- The places the secure wheel got, also on Auto when categories come or go meanwhile (one
        -- added then has no place until combat ends: the secure wheel does not know it either)
        return frozen.innerSlots
    end
    local setting = placeRules.InnerSetting()
    if setting == "AUTO" then
        return count
    end
    return math.max(tonumber(setting) or Ring.MAX_INNER_SLOTS, count)
end

-- The number of places a source's items take around the whole circle, nil for Auto (as many as
-- its items): a category's own, Favorites' in the profile; Recent always Auto
function placeRules.ItemSetting(source)
    local frozen = placeRules.Frozen()
    if source.category then
        if frozen then
            return frozen.categories[source.category] or nil
        end
        return source.category.wheelSlots
    end
    if source.style == "favorite" then
        if frozen then
            return frozen.favorites
        end
        return ns.data and ns.data.favoritesWheelSlots
    end
    return nil
end

-- Whether a source's items leave free places around the circle: only when a number of places is
-- set and it is more than the items (Auto never does, also for one item, which gets the texture
-- of 2 places with nothing in the other)
-- How many of count items show around the whole circle: a number of places set is the most (the
-- others show only in the arcs of the mouse picking by place)
function placeRules.CircleCount(count, setting)
    return math.min(count, tonumber(setting) or count)
end

function placeRules.HasFree(count, setting)
    return count > 0 and (tonumber(setting) or 0) > count
end

-- How far from an item's direction the stick (or the mouse picking by direction) still picks it:
-- with free places in the ring half a place, so pointing at a free one picks nothing; otherwise
-- the nearest counts
function placeRules.ItemReach(free, around)
    if IsRing() and free then
        return Ring.CircleWidth(around) / 2
    end
    return 180
end

-- The wheel opens with Favorites under the cursor (and open), otherwise with the cursor in the middle
local function OpensOnFavorites()
    return ShowsFavorites() and ns.db.wheelOpenFavorites ~= false
end

-- Style ------------------------------------------------------------------

-- Colours and frames come from the theme (Themes.lua)
local function ApplyStyle(box, active)
    local theme = ns.Theme()
    local style = theme.styles[box.style] or theme.styles.normal
    if IsRing() then
        -- The sector carries the colours; the box only holds the icon and the label
        if box.sector then
            Ring.PaintSector(box.sector, Ring.Look(box.style, active, box.opensFurther))
        end
        box.stripe:Hide()
        box.lip:Hide()
        if style.text then
            box.label:SetTextColor(style.text[1], style.text[2], style.text[3], style.text[4])
        elseif box.fontObject then
            box.label:SetFontObject(box.fontObject)
        end
        return
    end
    local bg = active and style.activeBg or style.bg
    box:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    -- A category that opens further: the bar on its outer edge (not while it is open)
    local lips = theme.ring and theme.ring.lip
    local lip = box.opensFurther and not active and lips and (lips[box.style] or lips.normal)
    if lip then
        box.lip:SetColorTexture(lip[1], lip[2], lip[3], lip[4])
        box.lip:Show()
    else
        box.lip:Hide()
    end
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
    box.boxWidth, box.boxHeight = width, height
    -- In the ring wheel: its sector, place and direction (false otherwise)
    box.sector, box.slot, box.clock, box.band, box.place = false, false, false, false, false
    box.ringStyled = false
    box:SetBackdrop(ns.Theme().box)
    box.style = "normal"

    local stripe = box:CreateTexture(nil, "OVERLAY")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(3)
    stripe:Hide()
    box.stripe = stripe

    -- Boxes: the bar on the outer edge of a category that opens further (PlaceBoxLip)
    local lip = box:CreateTexture(nil, "OVERLAY")
    lip:Hide()
    box.lip = lip
    box.opensFurther = false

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
    box.label:ClearAllPoints()
    box.icon:ClearAllPoints()
    if IsRing() then
        -- The icon and the label in the sector (LayoutRingContent places them), without a box
        box:SetBackdrop(nil)
        box.ringStyled = true
        box:SetSize(RING_BOX_WIDTH, RING_BOX_HEIGHT)
        box.icon:SetSize(RING_ICON_SIZE, RING_ICON_SIZE)
        box.icon:SetPoint("CENTER")
        ns.SetIcon(box.icon, icon, iconColor)
        box.fontObject = style == "favorite" and ns.fonts.ringFavorite or ns.fonts.ring
        box.label:SetFontObject(box.fontObject)
        box.label:SetJustifyH("CENTER")
        box.label:SetWordWrap(false)
        box.label:SetPoint("CENTER")
    else
        local fromRing = box.ringStyled
        if fromRing then
            box:SetBackdrop(ns.Theme().box)
            box.ringStyled = false
        end
        box:SetSize(box.boxWidth, box.boxHeight)
        local iconSize = math.floor(ns.ICON_SIZE * textSize.scale + 0.5)
        box.icon:SetSize(iconSize, iconSize)
        box.icon:SetPoint("LEFT", 6, 0)
        -- Upright again before SetIcon crops the icon, so the crop stays however the client turns
        if fromRing then
            ns.SetIconRotation(box.icon, 0)
        end
        ns.SetIcon(box.icon, icon, iconColor)
        box.fontObject = style == "favorite" and ns.fonts.wheelBoxFavorite or ns.fonts.wheelBox
        box.label:SetFontObject(box.fontObject)
        box.label:SetJustifyH("RIGHT")
        box.label:SetWidth(0)
        box.label:SetHeight(0)
        box.label:SetWordWrap(false)
        if fromRing and box.label.SetMaxLines then
            box.label:SetMaxLines(0)
        end
        -- The icon's slot grows with it, so the label never runs into it
        box.label:SetPoint("LEFT", 8 + (ns.IconsEnabled() and math.floor(ns.ICON_SLOT * textSize.scale + 0.5) or 0), 0)
        box.label:SetPoint("RIGHT", -8, 0)
    end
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

-- Where the gamepad's items go (clock degrees in, { angle, radius, clock } out). In the ring:
-- around the arc's middle. In Boxes: on an ellipse around the categories, wider than high as
-- screens are, the smallest where no box touches another or a category, and of those the one
-- whose boxes are the most evenly apart in direction; the stick picks by the direction each box
-- really has. Nothing fits: the largest ellipse the screen allows.
function pad.CirclePlaces(clocks, band, around)
    local places = {}
    if band then
        for k, clock in ipairs(clocks) do
            places[k] = { angle = Ring.ClockToMath(clock), radius = Ring.BandMiddle(band), clock = clock }
        end
        return places
    end
    -- Kept while the wheel is open: the categories do not move, and the search takes a moment
    -- (around: the number of places the clocks are of, by default as many as the clocks)
    around = around or #clocks
    local key = #clocks .. ":" .. around
    local cached = pad.placeCache[key]
    if cached then
        return cached
    end
    local obstacles = {}
    for index = 1, #sources do
        local node = nodes[index]
        if node:IsShown() and node.x then
            table.insert(obstacles, node)
        end
    end
    local width, height = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    local maxX = (width > 0 and width / 2 or 683) - ITEM_WIDTH / 2 - 8
    -- (the wheel is moved up by half the room the button hints keep under it)
    local maxY = (height > 0 and height / 2 or 384) - (pad.hintReserve or 0) / 2 - ITEM_HEIGHT / 2 - 8
    local function Ellipse(rx, ry)
        local points = {}
        for k, clock in ipairs(clocks) do
            local angle = math.rad(Ring.ClockToMath(clock))
            local x, y = rx * math.cos(angle), ry * math.sin(angle)
            local mathAngle = math.deg(math.atan2(y, x)) % 360
            points[k] = { angle = mathAngle, radius = math.sqrt(x * x + y * y), clock = Ring.ClockToMath(mathAngle), x = x, y = y }
        end
        return points
    end
    local function Fits(points)
        for i, a in ipairs(points) do
            for j = i + 1, #points do
                local b = points[j]
                if math.abs(a.x - b.x) < ITEM_WIDTH + 4 and math.abs(a.y - b.y) < ITEM_HEIGHT + 4 then
                    return false
                end
            end
            for _, node in ipairs(obstacles) do
                if math.abs(a.x - node.x) < (ITEM_WIDTH + NODE_WIDTH) / 2 + 4
                    and math.abs(a.y - node.y) < (ITEM_HEIGHT + NODE_HEIGHT) / 2 + 4 then
                    return false
                end
            end
        end
        return true
    end
    -- The smallest gap in direction between neighbours: the narrowest place for the stick
    local function SmallestGap(points)
        local gap = 360
        for k = 1, #points do
            local nextPoint = points[k % #points + 1]
            gap = math.min(gap, (nextPoint.clock - points[k].clock) % 360)
        end
        return #points > 1 and gap or 360
    end
    local best, bestGap
    local start = innerRadius + NODE_HEIGHT
    for ry = start, maxY, 12 do
        for rx = math.max(ry, start), maxX, 12 do
            local points = Ellipse(rx, ry)
            if Fits(points) then
                local gap = SmallestGap(points)
                if not bestGap or gap > bestGap + 0.5 then
                    best, bestGap = points, gap
                end
                break
            end
        end
        -- As evenly apart as a circle: no ellipse does better
        if bestGap and bestGap >= 360 / around - 0.5 then
            break
        end
    end
    pad.placeCache[key] = best or Ellipse(maxX, maxY)
    return pad.placeCache[key]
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

-- In the ring wheel: the icon near the inner edge of the box's sector, the level label towards
-- the outer edge, as wide as the sector allows there (several words wrap to two lines, longer
-- text is cut short with "...")
local function LayoutRingContent(box, r1, r2, width)
    -- As big as the text size asks, as long as the sector has room for it
    local iconSize = Ring.IconSizeFor(r1, r2, width, RING_ICON_SIZE * textSize.scale)
    box.icon:SetSize(iconSize, iconSize)
    local content = Ring.Content(box.clock, r1, r2, width, box.icon:IsShown(), iconSize)
    local middle = (r1 + r2) / 2
    local angle = math.rad(box.clock)
    local sin, cos = math.sin(angle), math.cos(angle)
    box.icon:ClearAllPoints()
    box.icon:SetPoint("CENTER", box, "CENTER", (content.iconRadius - middle) * sin, (content.iconRadius - middle) * cos)
    -- One line, or two when the text has several words and does not fit on one (wrapped at
    -- spaces, in a box the sector has room for, so it never runs out of it)
    local radius, labelWidth, lines = content.labelRadius, content.labelWidth, 1
    box.label:SetWordWrap(false)
    box.label:SetWidth(0)
    local text = box.label:GetText() or ""
    local textWidth = box.label:GetStringWidth()
    if type(textWidth) == "number" and textWidth > labelWidth and string.find(strtrim(text), " ", 1, true)
        and 2 * content.twoLineWidth > labelWidth then
        -- Only when every word fits a line of the two-line box (in a slanted sector that box is
        -- much narrower; one cut-short line reads better than two)
        local wordsFit = true
        for word in string.gmatch(text, "%S+") do
            box.label:SetText(word)
            local wordWidth = box.label:GetStringWidth()
            if type(wordWidth) ~= "number" or wordWidth > content.twoLineWidth then
                wordsFit = false
                break
            end
        end
        box.label:SetText(text)
        if wordsFit then
            radius, labelWidth, lines = content.twoLineRadius, content.twoLineWidth, 2
        end
    end
    box.label:SetWordWrap(lines == 2)
    box.label:SetHeight(lines * Ring.LINE_HEIGHT)
    -- Never more lines than the box holds (the rest is cut short with "...")
    if box.label.SetMaxLines then
        box.label:SetMaxLines(lines)
    end
    box.label:ClearAllPoints()
    box.label:SetPoint("CENTER", box, "CENTER", (radius - middle) * sin, (radius - middle) * cos)
    -- The icon lines up with its sector: upright at the top, bottom and sides, turned a little
    -- in between (by the sector's direction, folded to -45..45 degrees)
    ns.SetIconRotation(box.icon, -math.rad(Ring.Turn45(box.clock)))
    box.label:SetWidth(labelWidth)
    box.label:SetShown(labelWidth > 0)
end

local function ResizeWheel()
    if IsRing() then
        local size = Ring.Size(itemCount, itemPlaces > 0 and itemCount > 0 and Ring.CircleBand(itemPlaces) or nil)
        wheel:SetSize(size, size)
        return
    end
    local extent = math.max(outerRadius, innerRadius) + ITEM_WIDTH
    wheel:SetSize(extent * 2, extent * 2)
end

-- Content ----------------------------------------------------------------

local function BuildSources()
    sources = {}
    -- The star is the Favorites node's icon; its items show their own icons
    if ShowsFavorites() then
        local favorites = { title = "Favorites", icon = ns.STAR_TEXTURE, style = "favorite", entries = {} }
        for _, action in ipairs(ns.data.favorites) do
            table.insert(favorites.entries, { label = ns.LabelFor(action), action = action, icon = ns.IconFor(action), iconColor = ns.IconColorFor(action) })
        end
        table.insert(sources, favorites)
    end

    local recent
    -- In combat Recent stays as it was when combat started: the secure wheel knows only those
    local recentActions = (ns.CombatWheel and ns.CombatWheel.Recent()) or ns.RecentActions()
    if #recentActions > 0 then
        recent = { title = "Recent", icon = ns.RECENT_ICON, style = "recent", entries = {} }
        for _, action in ipairs(recentActions) do
            table.insert(recent.entries, { label = ns.LabelFor(action), action = action, icon = ns.IconFor(action), iconColor = ns.IconColorFor(action) })
        end
    end

    for index, category in ipairs(ns.data.categories) do
        if index > ns.WheelCategoryLimit() then
            break
        end
        local source = { title = category.title, icon = category.icon, iconColor = category.iconColor, style = "normal", category = category, entries = {} }
        for _, item in ipairs(category.items) do
            table.insert(source.entries, { label = item.label, action = item.action, icon = item.icon, iconColor = item.iconColor })
        end
        -- One action only: the category is the action itself, used right from the ring
        source.direct = #source.entries == 1 and source.entries[1].action or nil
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
        if source.direct then
            -- Its name only while it is selected: pointing away from it uses nothing
            wheel.center:SetText("")
        else
            wheel.center:SetText(#source.entries > 0 and source.title or (source.title .. ": empty"))
        end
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

-- Shown as open or under the cursor: an open category (one that is its action only while it is
-- the selected one, so pointing away from it shows nothing selected)
local function NodeActive(node)
    local source = sources[node.index]
    if node == selectedItem or node == dragNode then
        return true
    end
    return node.index == openIndex and not (source and source.direct)
end

-- Where the items of category index go for the mouse (count of them): angle, radius and, in the
-- ring, their arc and place. Also what the secure wheel in combat picks from (CombatWheel.lua).
function combat.MouseSlots(index, count)
    local slots = {}
    if IsRing() then
        -- Arcs of up to 8 sectors centred over the category, one further out for each 8 more
        local center = nodes[index].clock
        for k = 1, count do
            local band, place, clock = Ring.ItemPlace(center, count, k)
            slots[k] = { angle = Ring.ClockToMath(clock), radius = Ring.BandMiddle(band), clock = clock, band = band, place = place }
        end
        return slots
    end
    -- With Recent at the top beside Favorites, Favorites fans to the left and Recent to the right
    -- (Recent alone at the top fans out straight; a moved Favorites fans by where it is)
    local source = sources[index]
    local side
    if sources[1].style == "favorite" and sources[#sources].style == "recent" and not layout.favoritesMoved then
        if source.style == "favorite" then
            side = "left"
        elseif source.style == "recent" then
            side = "right"
        end
    end
    -- Measured from the open node, which is further out than the ring for Favorites and Recent
    return PlaceFan(count, nodes[index], innerRadius, side)
end

local function OpenCategory(index)
    openIndex = index
    -- Any category opening ends what Back closed (aim.Back)
    aim.shut = nil
    selectedItem = nil
    local source = sources[index]
    for nodeIndex = 1, #sources do
        ApplyStyle(nodes[nodeIndex], nodeIndex == index and not source.direct)
    end

    -- A category of one action shows no items: the category itself is the action
    local count = source.direct and 0 or math.min(#source.entries, MAX_ITEMS)

    local slots = {}
    outerRadius = innerRadius
    itemPlaces, itemFree = 0, false
    if aim.Circle() then
        -- The gamepad: around the whole circle, the first item at the top (only the direction
        -- of the stick counts, so every direction is as easy to reach), in the category's places
        -- (as many items as those places)
        local setting = placeRules.ItemSetting(source)
        count = placeRules.CircleCount(count, setting)
        local around = Ring.CirclePlaces(count, setting)
        itemPlaces, itemFree = around, placeRules.HasFree(count, setting)
        local band = IsRing() and count > 0 and Ring.CircleBand(around)
        local clocks = {}
        for k = 1, count do
            clocks[k] = ns.Gamepad.CircleClock(k, around)
        end
        local places = pad.CirclePlaces(clocks, band, around)
        for k = 1, count do
            local place = places[k]
            slots[k] = { angle = place.angle, radius = place.radius, clock = place.clock, band = band, place = k, circle = around }
            outerRadius = math.max(outerRadius, band and innerRadius or place.radius)
        end
    else
        slots = combat.MouseSlots(index, count)
        outerRadius = innerRadius
        for _, slot in ipairs(slots) do
            if not IsRing() then
                outerRadius = math.max(outerRadius, slot.radius)
            end
        end
    end

    for itemIndex = 1, MAX_ITEMS do
        local item = items[itemIndex]
        local entry = source.entries[itemIndex]
        if itemIndex <= count then
            item.action = entry.action
            item.labelText = entry.label
            item.listIndex = itemIndex
            local slot = slots[itemIndex]
            item.clock, item.band, item.place = slot.clock or false, slot.band or false, slot.place or false
            if IsRing() then
                item.sector = slot.circle and Ring.CircleSector(ring, slot.circle, slot.place) or ring.bands[slot.band][slot.place]
            else
                item.sector = false
            end
            SetBoxContent(item, source.style, entry.label, entry.icon, entry.iconColor)
            item:SetAlpha(pad.on and pad.phase == "categories" and pad.PREVIEW_ALPHA or 1)
            Place(item, slot.angle, slot.radius)
            if IsRing() then
                local r1, r2 = Ring.BandRadii(slot.band)
                LayoutRingContent(item, r1, r2, slot.circle and Ring.CircleWidth(slot.circle) or Ring.ItemWidth(slot.band))
            else
                item.label:Show()
            end
            item:Show()
        else
            item.sector = false
            item:Hide()
        end
    end
    itemCount = count
    ResizeWheel()
    RefreshRing()
    UpdateCenterText()
end

local function NodeUnderCursor(dx, dy)
    if IsRing() then
        local clock, distance = Ring.Polar(dx, dy)
        if distance < Ring.HUB_RADIUS or distance >= Ring.ITEM_REACH then
            return nil
        end
        local slot = Ring.InnerSlot(clock)
        for index = 1, #sources do
            if nodes[index].slot == slot then
                return index
            end
        end
        return nil
    end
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

-- Past the categories only the direction counts: the category in the cursor's direction (ring:
-- in that place, nil for a free one; boxes: the one nearest in direction)
function aim.Toward(dx, dy)
    if IsRing() then
        local slot = Ring.InnerSlot((Ring.Polar(dx, dy)))
        for index = 1, #sources do
            if nodes[index].slot == slot then
                return index
            end
        end
        return nil
    end
    local angle = math.deg(math.atan2(dy, dx))
    local best, bestAway
    for index = 1, #sources do
        local away = AngleDistance(angle, nodes[index].angle or 0)
        if not bestAway or away < bestAway then
            best, bestAway = index, away
        end
    end
    return best
end

-- Where the categories end: past this distance only the direction counts
function aim.From()
    return IsRing() and Ring.ITEM_REACH or math.max(DEAD_ZONE, innerRadius + NODE_HEIGHT)
end

-- Past the categories (and the free places between them): opens the category the cursor's
-- direction calls for and returns what it selects there (an item, or a category of one action),
-- or nil. What pointing there selects is also what a click there uses.
function aim.Past(dx, dy)
    if dx * dx + dy * dy < aim.From() ^ 2 then
        return nil
    end
    -- With nothing open, or a category with no items to keep (one action, or empty), the
    -- category in that direction opens (a quick flick out of the middle skips the categories)
    local toward = aim.Toward(dx, dy)
    if not openIndex and toward and toward == aim.shut then
        return nil
    end
    if toward and toward ~= openIndex and (not openIndex or itemCount == 0) then
        OpenCategory(toward)
    end
    local open = openIndex and sources[openIndex]
    if not open then
        return nil
    end
    if open.direct then
        -- A category of one action is selected as far out as the cursor points its way
        return toward == openIndex and nodes[openIndex] or nil
    end
    local item = aim.ItemAt(dx, dy)
    if not item and toward and sources[toward].direct then
        -- Pointing away from the open category's items, at a category of one action: that action
        OpenCategory(toward)
        return nodes[toward]
    end
    -- Else just past the end of an arc, the item at that end
    return item or aim.ItemAt(dx, dy, Ring.END_SLACK)
end

-- The open category's item the cursor points at past the categories, or nil. Ring: by direction
-- (and distance only to tell its arcs apart); slack: past an arc's end, as Ring.ItemAt. Boxes:
-- the nearest, when the cursor is near it or points its way from the middle.
function aim.ItemAt(dx, dy, slack)
    if itemCount == 0 or not openIndex then
        return nil
    end
    if IsRing() then
        local clock, distance = Ring.Polar(dx, dy)
        local k = Ring.ItemNear(nodes[openIndex].clock, itemCount, clock, distance, slack)
        return k and items[k] or nil
    elseif slack then
        return nil -- (the boxes' fan has its own tolerance)
    end
    local best, bestDistance
    for index = 1, itemCount do
        local item = items[index]
        local ix, iy = item.x - dx, item.y - dy
        local itemDistance = ix * ix + iy * iy
        if not bestDistance or itemDistance < bestDistance then
            best, bestDistance = item, itemDistance
        end
    end
    local angle = math.deg(math.atan2(dy, dx))
    if best and bestDistance > ITEM_WIDTH * ITEM_WIDTH and AngleDistance(angle, best.angle) > FAN_SELECT_TOLERANCE then
        return nil
    end
    return best
end

-- Where the two icons sit: in the ring wheel both fit inside its larger hub
local function ArrangeIconY()
    return IsRing() and RING_ARRANGE_ICON_Y or ARRANGE_ICON_Y
end

local function SettingsIconY()
    return IsRing() and RING_SETTINGS_ICON_Y or SETTINGS_ICON_Y
end

-- Exactly on the icon, not just near the middle
local function OnArrangeIcon()
    if not wheel.arrangeIcon:IsShown() then
        return false
    end
    local dx, dy = CursorOffset()
    dy = dy - ArrangeIconY()
    return math.abs(dx) <= ARRANGE_ICON_SIZE / 2 and math.abs(dy) <= ARRANGE_ICON_SIZE / 2
end

-- Exactly on the round settings button
local function OnSettingsIcon()
    if not wheel.settingsIcon:IsShown() then
        return false
    end
    local dx, dy = CursorOffset()
    dy = dy - SettingsIconY()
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

-- The cursor in the middle of the wheel: nothing is open or selected there, so releasing the
-- key does nothing; pointing at a category opens it again
local function ShowNothingOpen()
    SelectItem(nil)
    for index = 1, MAX_ITEMS do
        items[index].sector = false
        items[index]:Hide()
    end
    itemCount, itemPlaces, itemFree = 0, 0, false
    openIndex = nil
    for index = 1, #sources do
        ApplyStyle(nodes[index], false)
    end
    outerRadius = innerRadius
    ResizeWheel()
    RefreshRing()
    wheel.center:SetText("")
end

local function CloseOpenCategory()
    if openIndex then
        ShowNothingOpen()
    end
end

-- The right button as Back (General page), picking by place: the open category closes and
-- stays closed while the cursor is on it or points its way past the categories, so another
-- category can be reached by direction alone. Another category or the middle ends that. The
-- secure wheel in combat does the same ("SHUT" in CombatWheel.lua). It never closes the wheel,
-- as the gamepad's back. False: nothing was open.
function aim.Back()
    if not openIndex then
        return false
    end
    local shut = openIndex
    ShowNothingOpen()
    aim.shut = shut
    return true
end

-- Gamepad mode ---------------------------------------------------------------------------
-- What the stick picks and what the buttons do is decided in Gamepad.lua (pure rules shared
-- with a future secure wheel); here only what the wheel shows.

-- Where the categories are, as clock degrees by source index (only those shown)
function pad.CategoryClocks()
    local clocks = {}
    for index = 1, #sources do
        local node = nodes[index]
        if node:IsShown() then
            clocks[index] = IsRing() and node.clock or Ring.ClockToMath(node.angle or 0)
        end
    end
    return clocks
end

-- The wheel button let go without its release reaching the wheel (the game kept it from the
-- binding): the gamepad says it is up, so close as letting go would, a moment later in case
-- the release is only late. Without the secure click, chat text and secure commands wait (and
-- windows open without the game's button), so for such an action the release gets longer: a
-- trigger may count as up for the gamepad's state before its binding sees it let go.
pad.RELEASE_WAIT, pad.SECURE_RELEASE_WAIT = 0.15, 1
function pad.CheckRelease()
    if pad.mouse or InCombatLockdown() or ns.Gamepad.WheelButtonHeld() ~= false then
        pad.upSince = nil
        return false
    end
    pad.upSince = pad.upSince or GetTime()
    local plan = pad.Plan("release")
    local wait = (plan and plan.run and ns.WantsSecureClick(plan.action)) and pad.SECURE_RELEASE_WAIT or pad.RELEASE_WAIT
    if GetTime() - pad.upSince < wait then
        return false
    end
    pad.upSince = nil
    ns.Gamepad.Debug("the release did not come as a click: closing from the gamepad's state")
    pad.OnButton("release")
    return true
end

-- How far from the middle the direction indicator goes: in the ring just inside the hub's
-- edge; in Boxes as far, unless a category box comes closer
function pad.IndicatorRadius()
    if IsRing() then
        return Ring.HUB_RADIUS - 6
    end
    local boxes = {}
    for index = 1, #sources do
        local node = nodes[index]
        if node:IsShown() and node.x then
            table.insert(boxes, { x = node.x, y = node.y, halfWidth = NODE_WIDTH / 2, halfHeight = NODE_HEIGHT / 2 })
        end
    end
    return ns.GamepadIndicator.ClearRadius(46, boxes, 8, 20)
end

-- The stick: the gamepad's, or picking by direction with the mouse, the cursor's direction
-- from the middle (length 1; 0 in the middle, where it points at nothing)
function pad.Stick()
    if not pad.mouse then
        return ns.Gamepad.StickState()
    end
    local dx, dy = CursorOffset()
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance < aim.Middle() then
        return 0, 0, 0
    end
    return dx / distance, dy / distance, 1
end

-- The direction indicator for the mouse picking by place, in the ring (the gamepad's, as the
-- Gamepad page sets it): the cursor's direction from the middle, hidden in the hub. It shows
-- which way counts past the categories, and which category Back keeps closed. Not in Boxes.
function aim.StartIndicator()
    aim.indicator = IsRing() and ns.GamepadIndicator.Kind() ~= nil
    if aim.indicator then
        -- (the name in the middle keeps its width: the indicator may pass over its ends)
        pad.indicatorRadius = pad.IndicatorRadius()
    end
end

function aim.ShowIndicator(dx, dy)
    if not aim.indicator then
        return
    end
    local clock = nil
    if dx * dx + dy * dy >= aim.Middle() ^ 2 then
        clock = math.deg(math.atan2(dx, dy)) % 360
    end
    ns.GamepadIndicator.Update(wheel.indicator, clock, pad.indicatorRadius)
end

function pad.Update()
    local x, y, length = pad.Stick()
    local clock = ns.Gamepad.StickClock(x, y, length, ns.Gamepad.DeadZone())
    ns.GamepadIndicator.Update(wheel.indicator, clock, pad.indicatorRadius)
    if pad.phase == "items" then
        local clocks = {}
        for k = 1, itemCount do
            clocks[k] = items[k].clock
        end
        pad.item = ns.Gamepad.PickNearest(clock, clocks, pad.item, placeRules.ItemReach(itemFree, itemPlaces), ns.Gamepad.HYSTERESIS)
        SelectItem(pad.item and items[pad.item] or nil)
        return
    end
    -- In the ring a free place picks nothing; boxes have no free places, the nearest counts
    local reach = IsRing() and Ring.INNER_WIDTH / 2 or 180
    local index = ns.Gamepad.PickNearest(clock, pad.CategoryClocks(), pad.pointed, reach, ns.Gamepad.HYSTERESIS)
    if index ~= pad.pointed then
        pad.pointed = index
        if index then
            OpenCategory(index)
        else
            ShowNothingOpen()
        end
    end
    -- A category of one action is that action
    local source = index and sources[index]
    SelectItem(source and source.direct and nodes[index] or nil)
end

-- How faint a category is: while the stick picks the items of an open category, the other
-- categories step back as the items do while it picks a category. nil: as usual.
function pad.CategoryFade(index)
    if pad.on and pad.phase == "items" and index ~= openIndex then
        return pad.PREVIEW_ALPHA
    end
    return nil
end

function pad.FadeCategories()
    for index = 1, #nodes do
        nodes[index]:SetAlpha(pad.CategoryFade(index) or 1)
    end
end

-- The phase changes: the items of a category, or back to the categories
function pad.ShowPhase(phase, index)
    pad.phase, pad.item = phase, nil
    if phase == "items" then
        pad.pointed = index
        OpenCategory(index)
    else
        pad.pointed = nil
        ShowNothingOpen()
    end
    pad.FadeCategories()
    RefreshRing()
    pad.UpdateHint()
end

-- What the buttons' rules (ns.Gamepad.Plan) and the button hints read
function pad.State()
    local source = pad.pointed and sources[pad.pointed]
    local selectedLabel = pad.phase == "items" and selectedItem and selectedItem.labelText
    return {
        phase = pad.phase,
        pointed = pad.pointed,
        pointedAction = source and source.direct or nil,
        selectedAction = selectedItem and selectedItem.action or nil,
        confirmClick = ns.db.wheelConfirmClick,
        pointedTitle = source and source.title or nil,
        actionLabel = selectedLabel or (source and source.direct and source.entries[1].label) or nil,
    }
end

-- The plan for a gamepad button (see ns.Gamepad.Plan)
function pad.Plan(kind)
    if not pad.on then
        return nil
    end
    return ns.Gamepad.Plan(kind, pad.State())
end

-- Button hints (GamepadHints.lua) -------------------------------------------------------

-- How far the wheel's content can reach above and below its middle while it is open: the
-- largest category's items decide, so the hints stay put whichever category is pointed at
function pad.Extents()
    -- Each category's items in its places (circles: count and places of each)
    local circles, most, band = {}, 0, nil
    for _, source in ipairs(sources) do
        local setting = placeRules.ItemSetting(source)
        local count = placeRules.CircleCount(source.direct and 0 or math.min(#source.entries, MAX_ITEMS), setting)
        if count > 0 then
            local around = Ring.CirclePlaces(count, setting)
            table.insert(circles, { count = count, around = around })
            most = math.max(most, count)
            band = math.max(band or 1, Ring.CircleBand(around))
        end
    end
    if IsRing() then
        local radius = Ring.Size(most, band) / 2
        return radius, -radius
    end
    local top, bottom = innerRadius, -innerRadius
    for index = 1, #sources do
        local node = nodes[index]
        if node:IsShown() and node.y then
            top, bottom = math.max(top, node.y + NODE_HEIGHT / 2), math.min(bottom, node.y - NODE_HEIGHT / 2)
        end
    end
    for _, circle in ipairs(circles) do
        local clocks = {}
        for k = 1, circle.count do
            clocks[k] = ns.Gamepad.CircleClock(k, circle.around)
        end
        for _, place in ipairs(pad.CirclePlaces(clocks, nil, circle.around)) do
            top, bottom = math.max(top, place.y + ITEM_HEIGHT / 2), math.min(bottom, place.y - ITEM_HEIGHT / 2)
        end
    end
    return top, bottom
end

-- The sequence panel, when shown, as a rectangle from the middle of the screen
local function SequencePanelRect()
    local panel = ns.SequencePanelFrame and ns.SequencePanelFrame()
    if not (panel and panel:IsShown() and panel:GetLeft()) then
        return nil
    end
    local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local midX, midY = (UIParent:GetWidth() or 0) / 2, (UIParent:GetHeight() or 0) / 2
    return { left = panel:GetLeft() * scale - midX, right = panel:GetRight() * scale - midX,
        bottom = panel:GetBottom() * scale - midY, top = panel:GetTop() * scale - midY }
end

-- The room the button hints keep under the gamepad wheel in Boxes (its items' ellipse is that
-- much lower); hintOn: the hints are shown
function pad.HintReserve(hintOn)
    local Hints = ns.GamepadHints
    return hintOn and not IsRing() and (Hints.HEIGHT + Hints.GAP + Hints.MARGIN) or 0
end

-- Where the gamepad wheel goes, and the hints under it (or over it, or nowhere when there is
-- no room without covering the wheel or the sequence panel). Before the phase is shown, the
-- room for the hints is kept, so the boxes' circle stays above it.
function pad.PrepareHint()
    pad.hintOn = ns.db.gamepadHints ~= false
    pad.hintReserve = pad.HintReserve(pad.hintOn)
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "CENTER", 0, pad.hintReserve / 2)
    wheel.hint:Hide()
end

function pad.PlaceHint()
    if not pad.hintOn then
        return
    end
    local Hints = ns.GamepadHints
    local top, bottom = pad.Extents()
    local placement = Hints.Placement(UIParent:GetHeight() or 768, top, bottom, pad.hintReserve / 2,
        SequencePanelRect(), Hints.MaxWidth())
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "CENTER", 0, placement.shift)
    pad.hintButtons = Hints.Buttons()
    wheel.hint.shownKey, wheel.hint.stateKey = nil, nil
    wheel.hint.barTop = placement.barTop -- (for the tests)
    if placement.shown then
        wheel.hint:ClearAllPoints()
        wheel.hint:SetPoint("TOP", UIParent, "CENTER", 0, placement.barTop)
        wheel.hint:Show()
        pad.UpdateHint()
    end
end

-- Called every frame: the text is worked out again only when what is pointed at changed
function pad.UpdateHint()
    if not wheel.hint:IsShown() then
        return
    end
    local key = pad.phase .. ":" .. tostring(pad.pointed) .. ":" .. tostring(selectedItem)
    if wheel.hint.stateKey ~= key then
        wheel.hint.stateKey = key
        ns.GamepadHints.Show(wheel.hint, ns.GamepadHints.Slots(pad.State(), pad.hintButtons))
    end
end

-- The wheel in combat: open category and selection as the secure wheel decides them, for where
-- the cursor is now (CombatWheel.lua)
function combat.Update()
    local dx, dy = CursorOffset()
    aim.ShowIndicator(dx, dy)
    local open, selected = ns.CombatWheel.Display(dx, dy)
    if open ~= openIndex then
        if open and sources[open] then
            OpenCategory(open)
        else
            ShowNothingOpen()
        end
    end
    if selected == -1 and openIndex then
        SelectItem(nodes[openIndex])
    elseif selected and selected > 0 and selected <= itemCount then
        SelectItem(items[selected])
    else
        SelectItem(nil)
    end
end

-- The gamepad wheel in combat: the phase as the secure wheel has it, and what the stick points
-- at by the secure wheel's rules
function combat.PadUpdate()
    -- The secure wheel closed without a press (a release the runner missed, CombatPairs.lua)
    if not ns.CombatWheel.IsOpen() then
        ns.ShowCombatWheel(false)
        return
    end
    local phase, entered = ns.CombatWheel.PadPhase()
    if phase ~= pad.phase or (phase == "items" and entered ~= openIndex) then
        if phase == "items" and entered and sources[entered] then
            pad.ShowPhase("items", entered)
        else
            pad.ShowPhase("categories")
        end
    end
    local x, y, length = pad.Stick()
    ns.GamepadIndicator.Update(wheel.indicator, ns.Gamepad.StickClock(x, y, length, ns.Gamepad.DeadZone()), pad.indicatorRadius)
    local pointed, selected = ns.CombatWheel.PadDisplay(x, y, length)
    if pointed and not sources[pointed] then
        pointed = nil
    end
    if pad.phase == "items" then
        pad.item = selected > 0 and selected <= itemCount and selected or nil
        SelectItem(pad.item and items[pad.item] or nil)
    else
        if pointed ~= pad.pointed then
            pad.pointed = pointed
            if pointed then
                OpenCategory(pointed)
            else
                ShowNothingOpen()
            end
        end
        SelectItem(selected == -1 and pointed and nodes[pointed] or nil)
    end
    pad.UpdateHint()
end

local function OnUpdate()
    if combat.on then
        if pad.on then
            combat.PadUpdate()
        else
            combat.Update()
        end
        return
    end
    if pad.on then
        if pad.CheckRelease() then
            return
        end
        if pad.mouse then
            UpdateModifierHint()
        end
        pad.Update()
        pad.UpdateHint()
        return
    end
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
    aim.ShowIndicator(dx, dy)

    -- How fast the cursor moves
    local now = GetTime()
    local speed = math.huge
    if lastTime and now > lastTime then
        local mx, my = dx - lastX, dy - lastY
        speed = math.sqrt(mx * mx + my * my) / (now - lastTime)
    end
    lastX, lastY, lastTime = dx, dy, now
    -- A slight tremor of the hand still counts as resting
    if not stillSince or (dx - stillX) ^ 2 + (dy - stillY) ^ 2 > RING_STILL_REACH ^ 2 then
        stillSince, stillX, stillY = now, dx, dy
    end

    -- Moving slowly over a category (or resting on it) opens it; a quick flick across does not
    local nodeIndex = NodeUnderCursor(dx, dy)
    if nodeIndex and nodeIndex == aim.shut then
        -- Closed with Back: it stays closed while the cursor is on it
        hoverNode = nil
        SelectItem(nil)
        return
    end
    if nodeIndex then
        if nodeIndex ~= openIndex then
            if hoverNode ~= nodeIndex then
                hoverNode, hoverSince = nodeIndex, now
                stillSince, stillX, stillY = now, dx, dy
            end
            -- In the ring, the open category's items stand over its neighbours too. In the
            -- outer part of a neighbour (past RING_ON_THE_WAY of its depth), under the open arc,
            -- the cursor is on its way to an item: the neighbour opens only when the cursor rests
            -- on it. Closer to the middle, moving along the ring switches as usual.
            local clock, distance = Ring.Polar(dx, dy)
            local onTheWayFrom = Ring.INNER_RADIUS1 + RING_ON_THE_WAY * (Ring.INNER_RADIUS2 - Ring.INNER_RADIUS1)
            local onTheWay = IsRing() and openIndex and itemCount > 0 and distance > onTheWayFrom
                and math.abs(Ring.Relative(clock, nodes[openIndex].clock)) <= math.min(itemCount, Ring.BAND_ITEMS) * Ring.ItemWidth(1) / 2
            if onTheWay then
                if now - stillSince >= RING_REST_DELAY then
                    OpenCategory(nodeIndex)
                end
            elseif not openIndex or speed < SWITCH_SPEED or now - hoverSince >= HOVER_DELAY then
                -- With nothing open (after the middle) there is nothing to keep: open at once
                OpenCategory(nodeIndex)
            end
        else
            -- Back on the open category: a later visit to a neighbour starts afresh
            hoverNode = nil
        end
        -- On a category that is its action only: that action is the selected one
        local open = openIndex and sources[openIndex]
        SelectItem(nodeIndex == openIndex and open and open.direct and nodes[openIndex] or nil)
        return
    end
    hoverNode = nil

    -- In the middle (the ring's hub, the boxes' dead zone): nothing open
    if dx * dx + dy * dy < (IsRing() and Ring.HUB_RADIUS or DEAD_ZONE) ^ 2 then
        CloseOpenCategory()
        aim.shut = nil
        return
    end

    -- Past the categories (and the free places between them) only the direction counts
    SelectItem(aim.Past(dx, dy))
end

local function ReleaseSecureCatcher()
    if secureCatcher and not InCombatLockdown() then
        secureClicks:Hide()
        -- The gamepad's enter and back buttons (ns.Gamepad.BindButtons)
        ClearOverrideBindings(secureCatcher)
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

local DirectNodeUnderMouse -- below: a category of one action under the cursor
local OpenItemUnderMouse -- below: what a click on the open category's items uses

local function ItemUnderMouse()
    -- An item of the open category first: its edge may overlap a neighbouring node's hit area
    local item = OpenItemUnderMouse()
    if item then
        return item
    end
    return DirectNodeUnderMouse()
end

function OpenItemUnderMouse()
    if IsRing() then
        -- Past the categories a click uses what pointing there selects: only the direction
        -- counts there (an item, or a category of one action). In the gap just inside, an item
        -- of the open category.
        local dx, dy = CursorOffset()
        local _, distance = Ring.Polar(dx, dy)
        if distance >= Ring.ITEM_REACH then
            return aim.Past(dx, dy)
        elseif distance >= Ring.BAND_RADIUS1 - Ring.BAND_GAP then
            return aim.ItemAt(dx, dy)
        end
        return nil
    end
    for index = 1, itemCount do
        if items[index]:IsMouseOver() then
            return items[index]
        end
    end
    return nil
end

function DirectNodeUnderMouse()
    if arranging then
        return nil
    end
    local index = NodeUnderCursor(CursorOffset())
    local source = index and sources[index]
    if source and source.direct then
        return nodes[index]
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
    ns.Gamepad.Debug("click up " .. tostring(mouseButton) .. (pad.on and " (gamepad wheel)" or ""))
    if mouseButton == "PadEnter" or mouseButton == "PadBack" then
        if not pad.pressed[mouseButton] then
            return nil
        end
        pad.pressed[mouseButton] = nil
        return pad.Plan(mouseButton == "PadEnter" and "enter" or "back")
    end
    if mouseButton == "WheelPad" then
        if pad.on and not pad.mouse then
            return pad.Plan("release")
        end
        -- Opened with a gamepad button but no gamepad in use: as the wheel key
        mouseButton = "WheelKey"
    end
    -- The modifier icons: a click, or (without click-to-confirm) releasing the key right on one
    local usesIcon = mouseButton == "LeftButton" or (mouseButton == "WheelKey" and not ns.db.wheelConfirmClick)
    if usesIcon and OnArrangeIcon() then
        return { arrange = true }
    end
    if usesIcon and OnSettingsIcon() then
        return { options = true }
    end
    if pad.mouse then
        -- Picking by direction: the gamepad's rules, with a left click as its enter button and
        -- the right button (unless it closes the wheel) as its back button
        if mouseButton == "WheelKey" then
            return pad.Plan("release")
        elseif mouseButton == "LeftButton" then
            return pad.Plan("enter")
        elseif mouseButton == "RightButton" then
            -- Back (as the gamepad's, it never closes the wheel)
            return ns.db.wheelRightClickCancels and { close = true } or pad.Plan("back")
        end
        return nil
    end
    if mouseButton == "WheelKey" then
        -- With click-to-confirm, releasing the key only closes the wheel
        local run = not ns.db.wheelConfirmClick and selectedItem ~= nil
        return { close = true, run = run, action = run and selectedItem.action or nil }
    elseif mouseButton == "RightButton" then
        if ns.db.wheelRightClickCancels then
            return { close = true }
        elseif not pad.on then
            -- Back: the open category closes (never the wheel, as the gamepad's back)
            return openIndex and { shut = true } or nil
        end
    elseif mouseButton == "LeftButton" and not pad.on then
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
    if plan.enter then
        pad.ShowPhase("items", plan.enter)
    elseif plan.back then
        pad.ShowPhase("categories")
    elseif plan.shut then
        aim.Back()
    elseif plan.arrange then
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
        secureClicks:Show()
    end
end

-- Mouse buttons while the wheel is open (on a box or anywhere else on screen)
local function OnWheelMouseDown(mouseButton)
    if previewing then
        CloseWheel(false)
        return
    end
    -- In gamepad mode the stick points; a left click would find items by the mouse's layout.
    -- Picking by direction with the mouse, a left click is the gamepad's enter button.
    if pad.on and mouseButton == "LeftButton" then
        if pad.mouse then
            pad.OnButton("enter")
        end
        return
    end
    if mouseButton == "RightButton" then
        if ns.db.wheelRightClickCancels then
            CloseWheel(false)
        elseif pad.mouse then
            -- Back (as the gamepad's, it never closes the wheel)
            pad.OnButton("back")
        elseif not pad.on and not arranging then
            aim.Back()
        end
    elseif mouseButton == "LeftButton" and ns.db.wheelConfirmClick and selectedItem then
        CloseWheel(true)
    elseif mouseButton == "LeftButton" and IsRing() and not arranging then
        -- In the ring a click anywhere on an item's sector uses it, and one on a category opens it
        local item = ItemUnderMouse()
        if item then
            SelectItem(item)
            CloseWheel(true)
        else
            local nodeIndex = NodeUnderCursor(CursorOffset())
            if nodeIndex then
                OpenCategory(nodeIndex)
            end
        end
    end
end

-- Layout -----------------------------------------------------------------
-- Favorites sits at the top; with Recent, the two share the top spot side by side, centred.
-- Without Favorites (turned off on the General page), Recent has the top spot alone.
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

-- Boxes: the bar of a category that opens further sits inside the box, along the middle of the
-- edge that faces away from the middle of the wheel (inside the theme's border)
local LIP_LENGTH, LIP_THICKNESS = 12, 2
local function PlaceBoxLip(box)
    local look = ns.Theme().box
    local inset = (look.insets and look.insets.left) or look.edgeSize or 0
    local lip = box.lip
    lip:ClearAllPoints()
    local dx, dy = box.x or 0, box.y or 0
    if math.abs(dx) * NODE_HEIGHT > math.abs(dy) * NODE_WIDTH then
        lip:SetSize(LIP_THICKNESS, LIP_LENGTH)
        lip:SetPoint(dx > 0 and "RIGHT" or "LEFT", box, dx > 0 and "RIGHT" or "LEFT", dx > 0 and -inset or inset, 0)
    else
        lip:SetSize(LIP_LENGTH, LIP_THICKNESS)
        lip:SetPoint(dy > 0 and "TOP" or "BOTTOM", box, dy > 0 and "TOP" or "BOTTOM", 0, dy > 0 and -inset or inset)
    end
end

-- Where each node sits at this radius; onlySaved leaves out categories placed automatically.
-- Favorites stays at the top (beside Recent) unless it was moved (layout.favoritesMoved).
local function Positions(layout, radius, onlySaved)
    local positions = {}
    local pair = layout.hasFavorites and not layout.favoritesMoved
    for index = 1, layout.count do
        if index == 1 and pair then
            positions[index] = { x = layout.hasRecent and -PAIR_OFFSET or 0, y = radius }
        elseif layout.hasRecent and index == layout.count then
            positions[index] = { x = pair and PAIR_OFFSET or 0, y = radius }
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

-- What the wheel holds: how many nodes, whether Favorites is the first and Recent the last
local function NewLayout()
    local count = #sources
    local hasFavorites = count > 0 and sources[1].style == "favorite"
    local hasRecent = count > 0 and sources[count].style == "recent"
    return { count = count, hasFavorites = hasFavorites, hasRecent = hasRecent, first = hasFavorites and 2 or 1 },
        hasRecent and count - 1 or count
end

local function ComputeLayout()
    local layout, ringCount = NewLayout()
    layout.angles, layout.saved = {}, {}
    local hasRecent = layout.hasRecent

    -- Favorites moved from the top: at its place if that is free (of Recent, alone at the top
    -- then), otherwise back at the top
    local favoritesAngle = layout.hasFavorites and ns.data.favoritesWheelAngle
    if type(favoritesAngle) == "number" then
        layout.favoritesMoved = true
        local angle = ClockToMath(favoritesAngle)
        if AngleIsFree(layout, MAX_RADIUS, angle, 1) then
            layout.angles[1], layout.saved[1] = angle, true
        else
            layout.favoritesMoved = false
        end
    end

    -- The even spread of Favorites (at the top) and the categories, on the same SLOT grid that
    -- dragging snaps to, so Reset layout and dragging use the same positions (at most 14 nodes
    -- are 25 degrees or more apart, so no two land on the same slot). Recent alone at the top
    -- (no Favorites there) takes the first place of the spread; a moved Favorites takes none.
    local order = {}
    if hasRecent and not (layout.hasFavorites and not layout.favoritesMoved) then
        table.insert(order, false)
    end
    for index = 1, ringCount do
        if not (index == 1 and layout.favoritesMoved) then
            table.insert(order, index)
        end
    end
    local spread = #order
    local even, fit = {}, {}
    for position = 1, spread do
        fit[position] = math.floor((90 - (position - 1) * 360 / spread) / SLOT + 0.5) * SLOT
        if order[position] then
            even[order[position]] = fit[position]
        end
    end
    -- The wheel size spreads the boxes further apart or closer (never so close that they overlap)
    local radius = math.max(RING_MIN_RADIUS * WheelScale(), spread > 1 and FitRadius(fit, NODE_WIDTH, NODE_HEIGHT, 70, true) or 70)
    if arranging and arrangeRadius then
        -- Keeps its size while you drag, so a drop does not push the other nodes outwards
        radius = math.max(radius, arrangeRadius)
    end

    -- Arranged categories first; an angle that can never fit (taken twice, or under the
    -- top pair) is ignored
    local pending = {}
    for index = layout.first, ringCount do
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

-- The ring wheel has 12 fixed places (Ring.INNER_SLOTS), Favorites at the top (when shown: turned
-- off, its place is free like any other, and turned on again it takes it back, the category or
-- Recent there moves on to the next free place). Recent takes a
-- place last, among those left free: its own (dragged there while arranging, kept in the
-- profile as recentWheelAngle), else next to Favorites (right, then left), else the nearest
-- free one. So the categories never move when Recent appears or goes. Arranged categories keep their place on the nearest of them (in clockwise
-- order, so neighbours stay neighbours: a taken place sends a category to the next free one
-- clockwise); the others take the free place nearest their even spread.
local function ComputeRingLayout()
    local layout, ringCount = NewLayout()
    local count, hasRecent = layout.count, layout.hasRecent
    -- (Recent turned on counts before it has its first item, as the category limit counts it, so
    -- the categories do not move when it appears)
    Ring.SetInnerSlots(placeRules.Inner(count + ((ns.db.showRecent and not hasRecent) and 1 or 0)))
    layout.slots, layout.saved, layout.radius = {}, {}, Ring.INNER_MIDDLE
    local used = {}
    local function Take(index, slot)
        layout.slots[index] = slot
        used[slot] = index
    end
    -- Favorites first: at its place when it was moved, otherwise at the top
    local favoritesSlot = 0
    if layout.hasFavorites then
        local moved = ns.data.favoritesWheelAngle
        if type(moved) == "number" then
            favoritesSlot = Ring.SlotFor(moved)
            layout.saved[1] = true
        end
        Take(1, favoritesSlot)
    end
    local function NextFree(slot)
        for step = 0, Ring.INNER_SLOTS - 1 do
            local candidate = (slot + step) % Ring.INNER_SLOTS
            if not used[candidate] then
                return candidate
            end
        end
    end
    local arranged, pending = {}, {}
    for index = layout.first, ringCount do
        local saved = sources[index].category and sources[index].category.wheelAngle
        if type(saved) == "number" then
            table.insert(arranged, { index = index, angle = saved % 360 })
        else
            table.insert(pending, index)
        end
    end
    table.sort(arranged, function(a, b)
        if a.angle ~= b.angle then
            return a.angle < b.angle
        end
        return a.index < b.index
    end)
    -- Arranged categories on the nearest place (halfway between two, the earlier one); a taken
    -- place sends a category to the next free one clockwise, so neighbours stay neighbours. One
    -- saved on Favorites' place (arranged there while Favorites was off) waits until the others
    -- have theirs, so it pushes none of them out of its place.
    local displaced = {}
    local function Arrange(entry, slot)
        local free = NextFree(slot)
        if free then
            Take(entry.index, free)
            layout.saved[entry.index] = true
        else
            table.insert(pending, entry.index)
        end
    end
    for _, entry in ipairs(arranged) do
        local slot = Ring.SlotFor(entry.angle)
        if layout.hasFavorites and slot == favoritesSlot then
            table.insert(displaced, entry)
        else
            Arrange(entry, slot)
        end
    end
    for _, entry in ipairs(displaced) do
        Arrange(entry, favoritesSlot)
    end
    for _, index in ipairs(pending) do
        local wanted = (index - 1) * 360 / ringCount
        local best, bestDistance
        for slot = 0, Ring.INNER_SLOTS - 1 do
            if not used[slot] then
                local distance = AngleDistance(Ring.InnerClock(slot), wanted)
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = slot, distance
                end
            end
        end
        if best then
            Take(index, best)
        end
    end
    if hasRecent then
        local own = ns.data and ns.data.recentWheelAngle
        local ownSlot, exact
        if type(own) == "number" then
            ownSlot, exact = Ring.SlotFor(own)
        end
        local wanted = {}
        if exact then
            table.insert(wanted, ownSlot)
        end
        -- Without Favorites the top place is Recent's first choice, as in Boxes; otherwise beside
        -- Favorites, wherever it is
        if not layout.hasFavorites then
            table.insert(wanted, 0)
        end
        local besideRight = (favoritesSlot + 1) % Ring.INNER_SLOTS
        table.insert(wanted, besideRight)
        table.insert(wanted, (favoritesSlot - 1) % Ring.INNER_SLOTS)
        local slot
        for _, candidate in ipairs(wanted) do
            if not used[candidate] then
                slot = candidate
                break
            end
        end
        if not slot then
            local bestDistance
            for candidate = 0, Ring.INNER_SLOTS - 1 do
                if not used[candidate] then
                    local distance = AngleDistance(Ring.InnerClock(candidate), Ring.InnerClock(besideRight))
                    if not bestDistance or distance < bestDistance then
                        slot, bestDistance = candidate, distance
                    end
                end
            end
        end
        if slot then
            Take(count, slot)
            -- Only a place it was given counts as arranged; a fallback place is not kept
            layout.saved[count] = exact and slot == ownSlot or false
        end
    end
    return layout
end

local function ApplyLayout()
    -- The items around the whole circle keep clear of the categories where they are now
    pad.placeCache = {}
    if IsRing() then
        layout = ComputeRingLayout()
        innerRadius = layout.radius
    else
        layout = ComputeLayout()
        innerRadius = layout.radius
    end
    ResizeWheel()
    local positions = not IsRing() and Positions(layout, layout.radius)
    for index = 1, MAX_NODES do
        local node = nodes[index]
        local slot = IsRing() and index <= layout.count and layout.slots[index]
        if index <= layout.count and (not IsRing() or slot) then
            if IsRing() then
                node.slot, node.clock = slot, Ring.InnerClock(slot)
                node.sector = ring.inner[slot + 1]
            else
                node.slot, node.clock, node.sector = false, false, false
            end
            SetBoxContent(node, sources[index].style, sources[index].title, sources[index].icon, sources[index].iconColor)
            -- What using it does: open its items, or run its one action (the hub shows its name)
            node.opensFurther = not sources[index].direct
            node.action = sources[index].direct
            node.labelText = sources[index].title
            ApplyStyle(node, NodeActive(node))
            if IsRing() then
                Place(node, Ring.ClockToMath(node.clock), Ring.INNER_MIDDLE)
                LayoutRingContent(node, Ring.INNER_RADIUS1, Ring.INNER_RADIUS2, Ring.INNER_WIDTH)
            else
                PlaceAt(node, positions[index].x, positions[index].y)
                PlaceBoxLip(node)
                node.label:Show()
            end
            node:Show()
        else
            node.slot, node.clock, node.sector = false, false, false
            node:Hide()
        end
    end
    if not IsRing() then
        textSize.FitBoxCenter()
    end
    RefreshRing()
end

-- Done and Reset layout while arranging the ring: below it, or above it when the items of a
-- category in the lower half are open (they would be under the buttons)
local function PlaceRingArrangeButtons()
    local bar = wheel.arrangeBar
    local y = Ring.INNER_RADIUS2 + 14
    -- Any open item sector reaching into the place below the wheel where the buttons go?
    local above = false
    if aim.Circle() and itemCount > 0 then
        -- Items around the whole circle (arranging a wheel that picks by direction): below them
        local _, outer = Ring.BandRadii(Ring.CircleBand(itemPlaces))
        y = outer + 10
    else
        for k = 1, itemCount do
            local item = items[k]
            if item.clock and item.band then
                local r1, r2 = Ring.BandRadii(item.band)
                for _, r in ipairs({ r1, (r1 + r2) / 2, r2 }) do
                    local half = Ring.ItemWidth(item.band) / 2
                    for _, offset in ipairs({ -half, 0, half }) do
                        local angle = math.rad(item.clock + offset)
                        local x, py = math.sin(angle) * r, math.cos(angle) * r
                        if py < -(y - 4) and math.abs(x) < 130 then
                            above = true
                        end
                    end
                end
            end
        end
    end
    bar.done:ClearAllPoints()
    bar.reset:ClearAllPoints()
    if above then
        bar.done:SetPoint("BOTTOMRIGHT", wheel, "CENTER", -4, y)
        bar.reset:SetPoint("BOTTOMLEFT", wheel, "CENTER", 4, y)
    else
        bar.done:SetPoint("TOPRIGHT", wheel, "CENTER", -4, -y)
        bar.reset:SetPoint("TOPLEFT", wheel, "CENTER", 4, -y)
    end
end

-- Draws the ring wheel: every category place (free ones faint), the open category's items, the
-- hub. Without the ring style it hides the ring and shows the boxes' hub.
function RefreshRing()
    if not ring then
        return
    end
    if not IsRing() then
        Ring.HideAll(ring)
        wheel.hub:Show()
        return
    end
    wheel.hub:Hide()
    Ring.PaintHub(ring, true)
    PlaceRingArrangeButtons()
    local nodeAt = {}
    for index = 1, (layout and layout.count or 0) do
        if nodes[index].slot then
            nodeAt[nodes[index].slot] = nodes[index]
        end
    end
    for slot = 0, Ring.INNER_SLOTS - 1 do
        local sector = ring.inner[slot + 1]
        Ring.PlaceSector(sector, Ring.InnerClock(slot))
        local node = nodeAt[slot]
        if node then
            Ring.PaintSector(sector, Ring.Look(node.style, NodeActive(node), node.opensFurther), pad.CategoryFade(node.index))
        else
            Ring.PaintSector(sector, Ring.EmptyLook())
        end
    end
    Ring.HideItems(ring)
    for k = 1, itemCount do
        local item = items[k]
        if item.sector then
            Ring.PlaceSector(item.sector, item.clock)
            Ring.PaintSector(item.sector, Ring.Look(item.style, item == selectedItem or item == itemDrag),
                pad.on and pad.phase == "categories" and pad.PREVIEW_ALPHA or nil)
        end
    end
    -- The circle's free places (a category set to more places than it has items)
    if itemCount > 0 and itemFree then
        for k = itemCount + 1, itemPlaces do
            local sector = Ring.CircleSector(ring, itemPlaces, k)
            Ring.PlaceSector(sector, ns.Gamepad.CircleClock(k, itemPlaces))
            Ring.PaintSector(sector, Ring.EmptyLook(), pad.on and pad.phase == "categories" and pad.PREVIEW_ALPHA or nil)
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
    itemCount, itemPlaces, itemFree = 0, 0, false
    outerRadius = innerRadius
    openIndex = nil
    selectedItem = nil
    RefreshRing()
end

local function CursorAngle()
    local scale = wheel:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    local centerX, centerY = wheel:GetCenter()
    return math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
end

-- Where a node's place is kept: its category's wheelAngle, Favorites' or Recent's in the profile
local function RingPlace(index)
    local source = sources[index]
    if source and source.category then
        return source.category.wheelAngle
    end
    if source and source.style == "favorite" then
        return ns.data and ns.data.favoritesWheelAngle
    end
    return ns.data and ns.data.recentWheelAngle
end

local function SetRingPlace(index, clock)
    local source = sources[index]
    if source and source.category then
        source.category.wheelAngle = clock
    elseif source and source.style == "favorite" and ns.data then
        -- (at the top it is not moved: its usual place, the same in both styles)
        ns.data.favoritesWheelAngle = clock ~= 0 and clock or nil
    elseif source and source.style == "recent" and ns.data then
        ns.data.recentWheelAngle = clock
    end
end

function UpdateDrag()
    if IsRing() then
        -- Onto one of the places. Whatever stands there (a category, Favorites or Recent) swaps
        -- places with the dragged one.
        local slot = Ring.InnerSlot(Ring.Polar(CursorOffset()))
        if slot == dragNode.lastSlot or not dragNode.startAngles then
            return
        end
        dragNode.lastSlot = slot
        -- Back to the places at the start of the drag
        for index, angle in pairs(dragNode.startAngles) do
            SetRingPlace(index, angle or nil)
        end
        if slot == dragNode.startSlot then
            dragNode.dropSlot = false
            ApplyLayout()
            ApplyStyle(dragNode, true)
            return
        end
        -- Arranged categories (and Recent) take the exact angle of the place they show on (a
        -- saved 75 shows on the place at 90), then the dragged one swaps with the one at slot
        for index, place in pairs(dragNode.startPlaces) do
            if place then
                SetRingPlace(index, Ring.InnerClock(place))
            end
        end
        -- The one that stood at slot when the drag began (arranged or not) takes the dragged
        -- one's place, and so becomes arranged there
        local swapWith = dragNode.startOccupants[slot]
        if swapWith and swapWith ~= dragNode.index then
            SetRingPlace(swapWith, Ring.InnerClock(dragNode.startSlot))
        end
        dragNode.dropSlot = slot
        SetRingPlace(dragNode.index, Ring.InnerClock(slot))
        ApplyLayout()
        ApplyStyle(dragNode, true)
        return
    end
    local angle = (math.floor(CursorAngle() / SLOT + 0.5) * SLOT) % 360
    if angle == dragNode.dropAngle then
        return
    end
    -- Favorites back at the top: beside Recent again, as it was before it moved
    if sources[dragNode.index].style == "favorite" and angle == 90 then
        dragNode.dropAngle = angle
        ns.data.favoritesWheelAngle = nil
        ApplyLayout()
        ApplyStyle(dragNode, true)
        return
    end
    -- Only the top pair and arranged categories block a slot. The others move out of the way
    -- right away, so what you see while dragging is what you get when you drop. (Favorites: also
    -- where the layout will keep it, clear of Recent alone at the top, ComputeLayout)
    local favoritesFits = sources[dragNode.index].style ~= "favorite"
        or AngleIsFree({ count = layout.count, hasFavorites = true, hasRecent = layout.hasRecent, favoritesMoved = true,
            angles = {}, saved = {} }, MAX_RADIUS, angle, dragNode.index)
    if favoritesFits and AngleIsFree(layout, layout.radius, angle, dragNode.index, true) then
        dragNode.dropAngle = angle
        SetRingPlace(dragNode.index, MathToClock(angle))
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
    -- Categories and Favorites move; in the ring Recent moves too
    if not (source and (source.category or source.style == "favorite" or (IsRing() and source.style == "recent"))) then
        return
    end
    dragNode = node
    node.dropAngle = false
    node.dropSlot = false
    if IsRing() then
        -- The places as they were when the drag began, so a drop swaps with the category there
        -- whatever the dragged one passed on the way
        node.startSlot, node.lastSlot = node.slot, node.slot
        node.startAngles, node.startPlaces, node.startOccupants = {}, {}, {}
        for index = 1, layout.count do
            node.startAngles[index] = RingPlace(index) or false
            node.startPlaces[index] = layout.saved[index] and layout.slots[index] or false
            if layout.slots[index] then
                node.startOccupants[layout.slots[index]] = index
            end
        end
    end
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
    node.startAngles, node.startPlaces, node.startOccupants = nil, nil, nil
    if node.dropSlot then
        SetRingPlace(node.index, Ring.InnerClock(node.dropSlot))
    elseif node.dropAngle then
        SetRingPlace(node.index, MathToClock(node.dropAngle))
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
    if openIndex == node.index or not (source and source.category) or source.direct then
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
    -- Favorites back at the top, Recent back next to it in the ring
    if ns.data then
        ns.data.favoritesWheelAngle = nil
        ns.data.recentWheelAngle = nil
    end
    ns.ResetSequencePanelPosition()
    if arranging then
        BuildSources()
        ApplyLayout()
    end
end

-- In the ring, the wheel decides by angle and distance what a click hits (the boxes there are
-- smaller than their sectors and overlap at the edges); its boxes take the mouse only to be
-- dragged while arranging
local function UpdateBoxMouse()
    local enabled = arranging or not IsRing()
    for _, list in ipairs({ nodes, items }) do
        for _, box in ipairs(list) do
            box:EnableMouse(enabled)
        end
    end
end

-- Sizes for the text size of the General page: the fonts, the ring's lines and (Boxes) the
-- boxes, whose layout then keeps them apart as it does at 100 %
function textSize.Apply()
    local scale = ns.WheelTextScale()
    if scale == textSize.scale then
        return
    end
    textSize.scale = scale
    ns.ApplyWheelTextScale(scale)
    Ring.SetTextScale(scale)
    NODE_WIDTH, NODE_HEIGHT = math.floor(104 * scale + 0.5), math.floor(22 * scale + 0.5)
    ITEM_WIDTH, ITEM_HEIGHT = math.floor(124 * scale + 0.5), math.floor(24 * scale + 0.5)
    STEP_X, STEP_Y = ITEM_WIDTH + 6, ITEM_HEIGHT + 6
    PAIR_OFFSET = (NODE_WIDTH + 8) / 2
    for _, node in ipairs(nodes) do
        node.boxWidth, node.boxHeight = NODE_WIDTH, NODE_HEIGHT
    end
    for _, item in ipairs(items) do
        item.boxWidth, item.boxHeight = ITEM_WIDTH, ITEM_HEIGHT
    end
end

-- A line of the text in the middle
function textSize.CenterLineHeight()
    return math.ceil(15 * textSize.scale * 1.2)
end

-- The text in the middle inside a circle of radius: as wide and as many lines as it has room for
function textSize.FitCenterIn(radius)
    local width, lines = Ring.CenterText(radius, textSize.CenterLineHeight())
    wheel.center:SetWidth(math.max(1, width))
    wheel.center:SetWordWrap(lines > 1)
    if wheel.center.SetMaxLines then
        wheel.center:SetMaxLines(lines)
    end
end

-- Boxes: one line in the middle, as wide as the categories beside it leave room for
function textSize.FitBoxCenter()
    if pad.on then
        return -- the gamepad keeps it inside the circle of its direction indicator
    end
    local half = 200
    local reach = textSize.CenterLineHeight() / 2 + NODE_HEIGHT / 2
    for index = 1, #sources do
        local node = nodes[index]
        if node:IsShown() and node.x and math.abs(node.y) < reach then
            half = math.min(half, math.abs(node.x) - NODE_WIDTH / 2 - 6)
        end
    end
    wheel.center:SetWidth(math.max(1, math.floor(2 * half)))
    wheel.center:SetWordWrap(false)
    if wheel.center.SetMaxLines then
        wheel.center:SetMaxLines(1)
    end
end

-- The hub, its icons and texts and the Arrange buttons for the wheel style
local function ApplyWheelStyle()
    textSize.Apply()
    local ringStyle = IsRing()
    -- The ring's distances and textures follow the wheel size (icons and text keep theirs)
    Ring.SetScale(WheelScale())
    UpdateBoxMouse()
    wheel.arrangeIcon:ClearAllPoints()
    wheel.arrangeIcon:SetPoint("CENTER", 0, ArrangeIconY())
    wheel.settingsIcon:ClearAllPoints()
    wheel.settingsIcon:SetPoint("CENTER", 0, SettingsIconY())
    wheel.arrangeLabel:ClearAllPoints()
    wheel.center:ClearAllPoints()
    wheel.center:SetPoint("CENTER")
    local bar = wheel.arrangeBar
    bar.done:ClearAllPoints()
    bar.reset:ClearAllPoints()
    if ringStyle then
        -- Inside the hub: the caption above the icons, the text kept to the hub's width
        wheel.arrangeLabel:SetPoint("CENTER", wheel, "CENTER", 0, 34)
        textSize.FitCenterIn(Ring.HUB_RADIUS - 2)
        PlaceRingArrangeButtons()
    else
        wheel.arrangeLabel:SetPoint("BOTTOM", wheel, "CENTER", 0, DEAD_ZONE + 4)
        bar.done:SetPoint("BOTTOM", wheel.center, "TOP", 0, 8)
        bar.reset:SetPoint("TOP", wheel.center, "BOTTOM", 0, -8)
    end
    RefreshRing()
end

-- A gamepad button of the wheel, in combat (out of combat they are secure clicks)
function pad.OnButton(kind)
    local plan = pad.Plan(kind)
    if plan then
        FinishSecureClick(nil, nil, plan)
    end
end

-- The gamepad's rules for the mouse (Pick by: Direction), the wheel's middle at the cursor:
-- on Favorites' items when it opens on Favorites, else on the categories
function pad.StartMouse()
    pad.on, pad.mouse = true, true
    pad.hintOn, pad.hintReserve = false, 0
    pad.indicatorRadius = pad.IndicatorRadius()
    textSize.FitCenterIn(pad.indicatorRadius - 6)
    if OpensOnFavorites() and layout.hasFavorites then
        pad.ShowPhase("items", 1)
    else
        pad.ShowPhase("categories")
    end
end

-- fromPad: opened with a gamepad button; with a gamepad in use the stick points then.
-- byDirection: the mouse picks by direction (nil: as the General page says; the secure wheel in
-- combat says what it does)
local function OpenWheel(fromPad, byDirection)
    if not ns.data then
        return
    end
    ApplyWheelStyle()
    arranging = false
    wheel.arrangeBar:Hide()
    wheel.hint:Hide()
    hoverNode, lastTime, stillSince = nil, nil, nil
    aim.shut, aim.indicator = nil, false
    pad.on, pad.mouse, pad.phase, pad.pointed, pad.item, pad.pressed, pad.placeCache = false, false, "categories", nil, nil, {}, {}
    pad.upSince = nil
    pad.on = fromPad and ns.Gamepad.StartReading(pad.OnButton, combat.on) or false
    pad.FadeCategories()
    BuildSources()
    ApplyLayout()
    if byDirection == nil then
        byDirection = aim.ByDirection()
    end

    if not pad.on and byDirection then
        -- Its middle at the cursor: the cursor starts pointing at nothing
        local scale = UIParent:GetEffectiveScale()
        local cursorX, cursorY = GetCursorPosition()
        wheel:ClearAllPoints()
        wheel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cursorX / scale, cursorY / scale)
        pad.StartMouse()
        catcher:Show()
        wheel:Show()
        ShowSecureCatcher()
        return
    end

    if pad.on then
        -- In the middle of the screen (the cursor means nothing to a gamepad; a little higher
        -- with the button hints under it), on Favorites' items when it opens on Favorites, else
        -- on the categories
        pad.PrepareHint()
        -- The name in the middle keeps inside the circle the direction indicator goes round
        pad.indicatorRadius = pad.IndicatorRadius()
        textSize.FitCenterIn(pad.indicatorRadius - 6)
        if OpensOnFavorites() and layout.hasFavorites then
            pad.ShowPhase("items", 1)
        else
            pad.ShowPhase("categories")
        end
        pad.PlaceHint()
        -- Arranging and the options are for the mouse
        wheel.arrangeIcon:Hide()
        wheel.settingsIcon:Hide()
        wheel.arrangeLabel:Hide()
        wheel.center:Show()
        catcher:Show()
        wheel:Show()
        ShowSecureCatcher()
        ns.Gamepad.BindButtons(secureCatcher, "CharadesSecureWheel")
        return
    end

    -- Open on Favorites (General page): the Favorites node sits right under the cursor and its
    -- items fan out just above, so a short flick up picks one. Otherwise (or without Favorites in
    -- the wheel) the middle of the wheel is under the cursor and nothing is open.
    local onFavorites = OpensOnFavorites() and layout.hasFavorites
    local scale = UIParent:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    local offsetX, offsetY = 0, 0
    if onFavorites then
        offsetX, offsetY = nodes[1].x, nodes[1].y
    end
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cursorX / scale - offsetX, cursorY / scale - offsetY)

    aim.StartIndicator()
    if onFavorites then
        OpenCategory(1)
    else
        ShowNothingOpen()
    end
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
-- A setting changed while the preview is open: it shows the wheel again as it is now
function ns.RefreshWheelPreview()
    if previewing and wheel and wheel:IsShown() then
        ns.PreviewWheel()
    end
end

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
    hoverNode, lastTime, stillSince = nil, nil, nil
    ApplyWheelStyle()
    pad.on, pad.mouse, pad.phase, pad.pointed, pad.item, pad.placeCache = false, false, "categories", nil, nil, {}
    BuildSources()
    ApplyLayout()
    wheel:ClearAllPoints()
    wheel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    -- As the wheel key would open it
    aim.shut, aim.indicator = nil, false
    if aim.ByDirection() then
        pad.StartMouse()
    else
        aim.StartIndicator()
        if OpensOnFavorites() and layout.hasFavorites then
            OpenCategory(1)
        else
            ShowNothingOpen()
        end
    end
    previewing = true
    catcher:Show()
    wheel:Show()
end

-- What the editor shows about the wheel's limits
ns.WHEEL_MAX_ITEMS = MAX_ITEMS
-- The ring's 12 places at most hold the categories and what is shown of Favorites and Recent (Recent
-- counts when turned on, also before it has its first item, so no category vanishes then)
function ns.WheelCategoryLimit()
    if not IsRing() then
        return ns.WHEEL_MAX_CATEGORIES
    end
    local taken = (ShowsFavorites() and 1 or 0) + (ns.db.showRecent and 1 or 0)
    return placeRules.InnerLimit(taken)
end

-- Whether Favorites has a place in the wheel (the editor fades it otherwise)
ns.WheelShowsFavorites = ShowsFavorites

-- BOXES or RING (General page)
function ns.SetWheelStyle(key)
    if key ~= "BOXES" and key ~= "RING" then
        return
    end
    if wheel and wheel:IsShown() then
        wheel:Hide()
    end
    ns.db.wheelStyle = key
    if wheel then
        ApplyWheelStyle()
    end
    -- The editor shows how many categories the wheel has room for
    if ns.RefreshAll then
        ns.RefreshAll()
    end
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
    if options and options:IsShown() and not ns.CanOpenOptions() then
        ns.Print("with the gamepad UI on, close the options first, then type /charades wheel.")
        return
    end
    if options and options:IsShown() then
        restoreOptions = true
        if HideUIPanel then
            HideUIPanel(options)
        else
            options:Hide()
        end
    end
    ApplyWheelStyle()
    BuildSources()
    HideItems()
    -- (items around the whole circle, when it picks by direction: no button hints under it)
    pad.hintReserve = 0
    arranging = true
    UpdateBoxMouse()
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

-- The clocks of count items in around places of the whole circle, as the wheel places them with
-- reserve kept for the button hints. cache: kept by the caller while the categories stay where
-- they are (the search takes a moment, and only these change its result then).
function combat.CircleClocks(count, around, reserve, cache)
    local key = count .. ":" .. around .. ":" .. reserve
    if cache[key] then
        return cache[key]
    end
    local clocks = {}
    for k = 1, count do
        clocks[k] = ns.Gamepad.CircleClock(k, around)
    end
    if count == 0 or IsRing() then
        return clocks
    end
    local saved = pad.hintReserve
    pad.hintReserve, pad.placeCache = reserve, {}
    for k, place in ipairs(pad.CirclePlaces(clocks, nil, around)) do
        clocks[k] = place.clock
    end
    pad.hintReserve, pad.placeCache = saved, {}
    cache[key] = clocks
    return clocks
end

-- The wheel as the secure wheel in combat needs it (CombatWheel.lua): the layout of a wheel
-- opened now, with the mouse. Positions in the wheel's units, from its middle. When the wheel
-- is open with the mouse (combat starts while you choose), data.taken says where it is and what
-- is open, and the wheel stays open for the secure wheel to take over.
function ns.WheelCombatData()
    if not wheel or not ns.data then
        return nil
    end
    local taken
    if wheel:IsShown() and not (arranging or previewing or combat.on) then
        local x, y = wheel:GetCenter()
        taken = { x = x, y = y, open = openIndex, shut = aim.shut, pad = pad.on or nil, mouse = pad.mouse or nil }
        if pad.on then
            taken.phase = pad.phase
            taken.open = pad.phase == "items" and openIndex or nil
        end
    end
    if wheel:IsShown() then
        CloseWheel(false)
    end
    ApplyWheelStyle()
    arranging = false
    pad.on, pad.mouse = false, false
    placeRules.Freeze()
    BuildSources()
    ApplyLayout()
    -- (the number of places itself: Auto would give another when categories come or go)
    placeRules.frozen.innerSlots = IsRing() and Ring.INNER_SLOTS or nil
    local data = {
        ring = IsRing(),
        direction = aim.ByDirection(),
        endSlack = Ring.END_SLACK,
        nodes = {},
        openAt = (OpensOnFavorites() and layout.hasFavorites) and 1 or nil,
        nodeHalfWidth = NODE_WIDTH / 2 + NODE_HOVER_PADDING,
        nodeHalfHeight = NODE_HEIGHT / 2 + NODE_HOVER_PADDING,
        itemWidth = ITEM_WIDTH,
        itemHeight = ITEM_HEIGHT,
        tolerance = FAN_SELECT_TOLERANCE,
        stillReach = RING_STILL_REACH,
        -- Out of combat a category opens unless the cursor moves faster than SWITCH_SPEED; the
        -- secure wheel follows the cursor frame by frame, so that is this far in a frame
        quickStep = SWITCH_SPEED / math.max(GetFramerate and GetFramerate() or 60, 30),
        hysteresis = ns.Gamepad.HYSTERESIS,
    }
    if IsRing() then
        data.hub, data.reach, data.selectFrom = Ring.HUB_RADIUS, Ring.ITEM_REACH, Ring.ITEM_REACH
        data.wayFrom = Ring.INNER_RADIUS1 + RING_ON_THE_WAY * (Ring.INNER_RADIUS2 - Ring.INNER_RADIUS1)
        data.slots, data.innerWidth, data.bands, data.bandItems = Ring.INNER_SLOTS, Ring.INNER_WIDTH, Ring.BANDS, Ring.BAND_ITEMS
        data.bandRadius1, data.bandDepth, data.bandGap = Ring.BAND_RADIUS1, Ring.BAND_DEPTH, Ring.BAND_GAP
        data.itemWidths = {}
        for band = 1, Ring.BANDS do
            data.itemWidths[band] = Ring.ItemWidth(band)
        end
    else
        data.hub, data.reach = DEAD_ZONE, innerRadius + NODE_HEIGHT
        data.selectFrom = math.max(DEAD_ZONE, innerRadius + NODE_HEIGHT)
    end
    data.deadZone = ns.Gamepad.DeadZone()
    data.padReach = IsRing() and Ring.INNER_WIDTH / 2 or 180
    local padClocks = pad.CategoryClocks()
    local circles = {} -- (combat.CircleClocks)
    local hintReserve = pad.HintReserve(ns.db.gamepadHints ~= false)
    for index = 1, #sources do
        local node, source = nodes[index], sources[index]
        if not node:IsShown() then
            break
        end
        local count = source.direct and 0 or math.min(#source.entries, MAX_ITEMS)
        local setting = placeRules.ItemSetting(source)
        -- (around the circle as many as its places; the mouse picking by place shows them all)
        local circleCount = placeRules.CircleCount(count, setting)
        local around = Ring.CirclePlaces(circleCount, setting)
        local entry = { direct = source.direct, slot = node.slot or 0, clock = node.clock or 0, x = node.x, y = node.y,
            angle = node.angle or 0, count = count, items = {}, padClock = padClocks[index] or -1,
            itemReach = placeRules.ItemReach(placeRules.HasFree(circleCount, setting), around) }
        if IsRing() then
            entry.fan = math.min(count, Ring.BAND_ITEMS) * Ring.ItemWidth(1) / 2
        end
        -- Around the whole circle, where the gamepad wheel (with its hints) and the wheel that
        -- picks by direction (without) show them: in Boxes not evenly apart
        -- (-2: not around the circle, past its places)
        local itemPadClocks, itemDirClocks = combat.CircleClocks(circleCount, around, hintReserve, circles), combat.CircleClocks(circleCount, around, 0, circles)
        for k, slot in ipairs(combat.MouseSlots(index, count)) do
            local radians = math.rad(slot.angle)
            entry.items[k] = { action = source.entries[k].action, x = math.cos(radians) * slot.radius,
                y = math.sin(radians) * slot.radius, angle = slot.angle, padClock = itemPadClocks[k] or -2, dirClock = itemDirClocks[k] or -2 }
        end
        table.insert(data.nodes, entry)
    end
    if data.openAt then
        data.offsetX, data.offsetY = nodes[1].x, nodes[1].y
    end
    if taken and taken.mouse then
        -- Picking by direction: open again where it was, the phase as the secure wheel has it
        data.taken = taken
        combat.on = true
        OpenWheel(false, true)
        wheel:ClearAllPoints()
        wheel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", taken.x, taken.y)
    elseif taken and taken.pad then
        -- The gamepad wheel opens again for the secure wheel, in the phase it was in
        data.taken = taken
        combat.on = true
        OpenWheel(true, false)
        if not pad.on then
            CloseWheel(false)
            data.taken = nil
        end
    elseif taken then
        -- Open again where it was, as the secure wheel's (the same layout: nothing changed)
        data.taken = taken
        combat.on = true
        wheel:ClearAllPoints()
        wheel:SetPoint("CENTER", UIParent, "BOTTOMLEFT", taken.x, taken.y)
        ShowNothingOpen()
        if taken.open then
            OpenCategory(taken.open)
        end
        catcher:Show()
        wheel:Show()
    end
    return data
end

-- Shows or closes the wheel as the secure wheel in combat has it (CombatWheel.lua); fromPad:
-- opened with the gamepad; byDirection: the mouse picks by direction
function ns.ShowCombatWheel(shown, fromPad, byDirection)
    if not wheel or shown == (wheel:IsShown() and combat.on) then
        return
    end
    if shown then
        if wheel:IsShown() then
            CloseWheel(false)
        end
        -- (before it opens: the gamepad wheel then leaves its buttons to the secure wheel)
        combat.on = true
        OpenWheel(fromPad, byDirection or false)
        if pad.on then
            combat.PadUpdate()
        else
            combat.Update()
        end
    else
        CloseWheel(false)
    end
end

-- Called from the key binding with keystate "down" or "up". Out of combat the wheel key clicks
-- the secure catcher instead (Secure.lua), so this binding only runs in combat.
-- fromPad: the gamepad's wheel button (in combat it clicks CharadesWheelPad, set up in Secure.lua)
function Charades_Wheel(keystate, fromPad)
    if not wheel then
        return
    end
    if keystate == "down" then
        -- The plain binding in combat after a /reload in combat (Secure.lua had no chance to
        -- point the gamepad button elsewhere): ask the gamepad
        if fromPad == nil and InCombatLockdown() then
            fromPad = ns.Gamepad.IsWheelButtonDown()
        end
        OpenWheel(fromPad)
    elseif pad.on then
        pad.OnButton("release")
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
        ns.Gamepad.StopReading()
        pad.on, pad.mouse = false, false
        combat.on = false
        pad.FadeCategories()
        -- (the preview and Arrange in wheel show the wheel without OpenWheel)
        wheel.hint:Hide()
        aim.indicator = false
        ns.GamepadIndicator.Hide(wheel.indicator)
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
    ring = Ring.Create(wheel)

    local center = wheel:CreateFontString(nil, "OVERLAY")
    center:SetFontObject(ns.fonts.wheelCenter)
    center:SetPoint("CENTER")
    wheel.center = center
    -- The gamepad's button hints, shown by pad.PlaceHint
    wheel.hint = ns.GamepadHints.Create(wheel)
    wheel.hint:Hide()
    -- The gamepad's direction indicator, moved by pad.Update
    wheel.indicator = ns.GamepadIndicator.Create(wheel)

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
    arrangeBar.reset = BarButton("Reset layout", 120, ResetArrangement)
    wheel.arrangeBar = arrangeBar

    for index = 1, MAX_NODES do
        local node = CreateBox(NODE_WIDTH, NODE_HEIGHT)
        node.index = index
        node:SetScript("OnClick", function(self)
            if arranging then
                ToggleArrangeItems(self)
                return
            end
            -- In gamepad mode the stick and its buttons choose (pad.phase would not follow);
            -- picking by direction, a click on a box is a click anywhere
            if pad.on then
                if pad.mouse then
                    OnWheelMouseDown("LeftButton")
                end
                return
            end
            local source = sources[self.index]
            if source and source.direct and not previewing then
                -- A category of one action: the click uses it, like a click on an item
                OpenCategory(self.index)
                SelectItem(self)
                CloseWheel(true)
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
            -- In gamepad mode the stick and its buttons choose (a faint preview is not chosen);
            -- picking by direction, a click on a box is a click anywhere
            if arranging then
                return
            elseif pad.on then
                if pad.mouse then
                    OnWheelMouseDown("LeftButton")
                end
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
                if not IsRing() then
                    box:SetBackdrop(theme.box)
                end
                ApplyStyle(box, list == nodes and NodeActive(box) or box == selectedItem)
            end
        end
        RefreshRing()
    end
    ApplyWheelStyle()
    SkinWheel()
    ns.OnThemeChanged(SkinWheel)

    secureCatcher = ns.CreateSecureButton("CharadesSecureWheel", DecideSecureClick, FinishSecureClick,
        function(_, mouseButton)
            ns.Gamepad.Debug("click down " .. tostring(mouseButton))
            -- Pressing the wheel key opens the wheel; key repeat does not reopen it
            if (mouseButton == "WheelKey" or mouseButton == "WheelPad") and not wheel:IsShown() then
                Charades_Wheel("down", mouseButton == "WheelPad")
            elseif mouseButton == "PadEnter" or mouseButton == "PadBack" then
                -- Only a release after a press while the wheel is open counts (a button held
                -- when the wheel opened sends its release here too)
                pad.pressed[mouseButton] = true
            end
        end)
    -- In combat a gamepad button bound to the wheel clicks this one (Secure.lua): nothing secure
    -- runs in combat, and the wheel knows it was the gamepad
    local padButton = CreateFrame("Button", "CharadesWheelPad", UIParent)
    padButton:RegisterForClicks("AnyDown", "AnyUp")
    padButton:SetScript("OnClick", function(self, _, down)
        -- A repeated press while it is open does not reopen it (it would lose the phase). A
        -- press while the wheel is open from the keyboard is ignored, and so is its release.
        if down and wheel:IsShown() then
            self.ignored = not pad.on or pad.mouse
            return
        elseif not down and self.ignored then
            self.ignored = false
            return
        end
        Charades_Wheel(down and "down" or "up", true)
    end)
    padButton:Hide()
    -- Combat starting while its key is held: the key's release may still come here
    ns.CombatWheel.Forward(secureCatcher)
    -- (hidden: key bindings click it all the same)
    secureCatcher:Hide()
    secureClicks = ns.CreateSecureButton("CharadesSecureWheelClicks", DecideSecureClick, FinishSecureClick, function(_, mouseButton)
        ns.Gamepad.Debug("click down " .. tostring(mouseButton))
    end)
    secureClicks:SetAllPoints(UIParent)
    secureClicks:SetFrameStrata("FULLSCREEN_DIALOG")
    secureClicks:SetFrameLevel(100)
    secureClicks:Hide()
    -- In combat the secure wheel takes over (CombatWheel.lua). A wheel open when combat starts
    -- closes, unless the secure wheel took it over.
    ns.OnCombatStart(function()
        -- (unless the secure wheel took it over, CombatWheel.lua)
        if not combat.on then
            CloseWheel(false)
        end
        ReleaseSecureCatcher()
        -- The places of this combat, when the secure wheel did not take them already (it has no
        -- key and loads nothing)
        if not placeRules.frozen then
            placeRules.Freeze()
        end
    end)
    ns.OnCombatEnd(function()
        placeRules.frozen = nil
    end)

    ns.wheel = wheel
    ns.UpdateSecureKeys()
end
