local addonName, ns = ...

-- The ring wheel (wheel style "Ring"): a round wheel instead of boxes. A dark hub in the
-- middle, the categories in sectors around it (12 places, or as many as the General page sets:
-- 2 to 12, Auto as many as there are categories), and the items of the open category in arcs
-- of up to 8 sectors outside it, centred over the category; 8 more items make another arc
-- further out. The gamepad wheel shows the items around the whole circle instead, in as many
-- places as the category sets (2 to 24). Wheel.lua decides what goes where; this file draws
-- the sectors and finds the one under the cursor.
--
-- Each sector is a texture (Textures/ring-*.tga, drawn by tools/ring_textures.py) showing one
-- sector pointing up; it is put on the sector's axis and turned into place with texture
-- coordinates, which every client supports. The usual sectors are 128 x 128 units; a wider one
-- (fewer places) has a larger texture, its size and place in RingTextures.lua, which the script
-- writes. The geometry here must match the script.

local R = {}
ns.WheelRing = R

-- The sizes at scale 1 (100 %). The wheel size on the General page scales the ring (R.SetScale):
-- every distance and texture grows or shrinks; icons and text keep their size.
local BASE = {
    HUB_RADIUS = 50, INNER_RADIUS1 = 54, INNER_RADIUS2 = 128,
    BAND_RADIUS1 = 132, BAND_DEPTH = 62, BAND_GAP = 4, REACH = 4,
}
-- The category places: R.INNER_SLOTS of them now (R.SetInnerSlots), each R.INNER_WIDTH degrees
R.MIN_PLACES, R.MAX_INNER_SLOTS = 2, 12
R.INNER_SLOTS = R.MAX_INNER_SLOTS
R.INNER_WIDTH = 360 / R.INNER_SLOTS
-- The most places of the gamepad's circle of items (the wheel shows up to 24 items)
R.MAX_CIRCLE = 24
local TEXTURES = ns.RingTextures
-- Item arcs ("bands"): up to BAND_ITEMS sectors each. In the first an item takes FIRST_WIDTH
-- degrees; further out it is as wide along its arc as there, so it takes fewer degrees.
R.BANDS, R.BAND_ITEMS = 3, 8
local FIRST_WIDTH = 16.5
R.MIN_SCALE, R.MAX_SCALE = 0.85, 1.5

local TEXTURE_SIZE = 128
local rings = {} -- every ring made by R.Create, resized when the scale changes

local function ApplyScale(scale)
    R.scale = scale
    R.HUB_RADIUS = BASE.HUB_RADIUS * scale
    R.INNER_RADIUS1, R.INNER_RADIUS2 = BASE.INNER_RADIUS1 * scale, BASE.INNER_RADIUS2 * scale
    R.INNER_MIDDLE = (R.INNER_RADIUS1 + R.INNER_RADIUS2) / 2
    R.BAND_RADIUS1, R.BAND_DEPTH, R.BAND_GAP = BASE.BAND_RADIUS1 * scale, BASE.BAND_DEPTH * scale, BASE.BAND_GAP * scale
    -- Pointing this far past the categories already counts as pointing at the items
    R.ITEM_REACH = R.INNER_RADIUS2 + BASE.REACH * scale
end
ApplyScale(1)
local PATH = "Interface\\AddOns\\" .. addonName .. "\\Textures\\ring-"

function R.BandRadii(band)
    local r1 = R.BAND_RADIUS1 + (band - 1) * (R.BAND_DEPTH + R.BAND_GAP)
    return r1, r1 + R.BAND_DEPTH
end

function R.BandMiddle(band)
    local r1, r2 = R.BandRadii(band)
    return (r1 + r2) / 2
end

-- Degrees of one item sector in an arc
function R.ItemWidth(band)
    band = math.max(1, math.min(R.BANDS, band))
    return FIRST_WIDTH * R.BandMiddle(1) / R.BandMiddle(band)
end

-- The size of the wheel with this many items open: up to the last arc, with a little room.
-- bands: how many arcs, when not the usual number for itemCount (the gamepad's circle)
function R.Size(itemCount, bands)
    bands = bands or math.max(1, math.min(R.BANDS, math.ceil((itemCount or 0) / R.BAND_ITEMS)))
    local _, r2 = R.BandRadii(bands)
    return (r2 + 8) * 2
end

-- Clock degrees (0 at the top, clockwise) in -180..180, relative to center
local function Relative(clock, center)
    return (clock - center + 180) % 360 - 180
end
R.Relative = Relative

-- The cursor offset (x right, y up) as clock degrees and distance from the middle
function R.Polar(dx, dy)
    return math.deg(math.atan2(dx, dy)) % 360, math.sqrt(dx * dx + dy * dy)
end

-- Clock degrees to the maths angle Wheel.lua places frames with (0 to the right, anticlockwise)
function R.ClockToMath(clock)
    return (90 - clock) % 360
end

-- The category place (0 .. R.INNER_SLOTS - 1) a clock angle falls in; place 0 is at the top
function R.InnerSlot(clock)
    return math.floor((clock + R.INNER_WIDTH / 2) / R.INNER_WIDTH) % R.INNER_SLOTS
end

function R.InnerClock(slot)
    return slot * R.INNER_WIDTH
end

-- The place a saved angle (a place's clock, saved while arranging with any number of places)
-- stands for now: the nearest, halfway between two the earlier one. exact: whether the angle is
-- that place's own (a place of the same number of places), not only near it.
function R.SlotFor(angle)
    local at = (angle % 360) / R.INNER_WIDTH
    local slot = math.ceil(at - 0.5)
    return slot % R.INNER_SLOTS, math.abs(at - slot) < 1e-6
end

-- Item k of count, around the category at clock center: its arc (1..3), its place in the arc
-- and its clock angle. Each arc is centred over the category.
function R.ItemPlace(center, count, k)
    local band = math.floor((k - 1) / R.BAND_ITEMS) + 1
    local first = (band - 1) * R.BAND_ITEMS
    local inBand = math.min(R.BAND_ITEMS, count - first)
    local place = k - first
    return band, place, (center + R.ItemWidth(band) * (place - (inBand + 1) / 2)) % 360
end

-- The gamepad shows a category's items around the whole circle, spread evenly over its places
-- (as many as the items, or as the category sets: R.CirclePlaces), each place as wide as that
-- leaves it. The arc is the first one in which as many items of the arcs (R.ItemWidth) fit: a
-- place is never narrower than an item of the arcs, so its label has room. RingTextures.lua
-- has it for each number of places (the script uses the same rule; a test checks they agree).
local function ClampPlaces(places)
    return math.max(R.MIN_PLACES, math.min(R.MAX_CIRCLE, math.floor(tonumber(places) or R.MIN_PLACES)))
end

function R.CircleBand(places)
    return TEXTURES.circle[ClampPlaces(places)].band
end

-- Degrees of one place of the gamepad's circle
function R.CircleWidth(places)
    return 360 / ClampPlaces(places)
end

-- The places of the gamepad's circle for count items: setting (a category's: a number, or nil
-- for Auto) or as many as the items, never fewer than the items nor than 2, at most 24
function R.CirclePlaces(count, setting)
    return ClampPlaces(math.max(count or 0, tonumber(setting) or 0))
end

-- The arc a distance from the middle is in: past the last arc counts as the last one
function R.BandAt(distance, count)
    local bands = math.min(R.BANDS, math.ceil(count / R.BAND_ITEMS))
    for band = 1, bands - 1 do
        local _, r2 = R.BandRadii(band)
        if distance < r2 + R.BAND_GAP / 2 then
            return band
        end
    end
    return bands
end

-- Just past either end of an arc (this share of an item's width), pointing still picks the
-- item at that end: the arc's edge is not a cliff
R.END_SLACK = 0.5

-- The item (1..count) at a clock angle in an arc, or nil; slack: how far past the arc's ends
-- (in items' widths) the item at the end still counts
function R.ItemAt(center, count, band, clock, slack)
    if count <= 0 then
        return nil
    end
    local first = (band - 1) * R.BAND_ITEMS
    local inBand = math.min(R.BAND_ITEMS, count - first)
    if inBand <= 0 then
        return nil
    end
    -- Item k's middle is at k, its sector from k - 0.5 to k + 0.5
    local at = Relative(clock, center) / R.ItemWidth(band) + (inBand + 1) / 2
    slack = slack or 0
    if at < 0.5 - slack or at >= inBand + 0.5 + slack then
        return nil
    end
    return first + math.max(1, math.min(inBand, math.floor(at + 0.5)))
end

-- The item (1..count) pointed at from this distance and direction, or nil: the one in the arc at
-- that distance (past the last arc, the last), else in an arc inside it (a second arc may be
-- shorter). slack: as for R.ItemAt.
function R.ItemNear(center, count, clock, distance, slack)
    for band = R.BandAt(distance, count), 1, -1 do
        local k = R.ItemAt(center, count, band, clock, slack)
        if k then
            return k
        end
    end
    return nil
end

-- Where the icon and the label of a sector go: the icon near the inner edge, the label further
-- out, at the distance where the sector leaves it the most room. The label runs level (turned
-- text reads badly in the game's font). Returns the icon's distance from the middle,
-- the label's distance and width for one line, and the same for two lines (twoLineRadius,
-- twoLineWidth); a label never reaches past the sector's edges or into the icon.
local LABEL_HALF_HEIGHT = 6 -- half a line of the ring font (at text size 100 %)
R.LINE_HEIGHT = LABEL_HALF_HEIGHT * 2
local EDGE = 3 -- room between the label and the sector's edges

local contentCache = {}

-- The text size of the General page (1 = 100 %): a line of the ring font grows with it
function R.SetTextScale(scale)
    if scale == R.textScale then
        return
    end
    R.textScale = scale
    LABEL_HALF_HEIGHT = 6 * scale
    R.LINE_HEIGHT = LABEL_HALF_HEIGHT * 2
    contentCache = {}
end
R.SetTextScale(1)

-- The size of a sector's icon: wanted, or smaller where the sector has no room for it. It sits
-- at the inner edge (see R.MeasureContent), lined up with the sector, so its inner corners must
-- stay inside the sector's sides, and a line of the label must still fit outside it.
function R.IconSizeFor(r1, r2, width, wanted)
    local half = math.rad(width / 2)
    local across = 2 * ((r1 + 4) * math.tan(half) - EDGE / math.cos(half))
    local along = (r2 - r1) - 4 - 2 * EDGE - R.LINE_HEIGHT
    return math.max(0, math.floor(math.min(wanted, across, along)))
end

-- The text in the middle of a circle of radius: as wide as the circle allows for lines of
-- lineHeight, two lines when that leaves them room enough, otherwise one. Returns the width and
-- the number of lines.
function R.CenterText(radius, lineHeight)
    local function Width(lines)
        local half = lines * lineHeight / 2
        if half >= radius then
            return 0
        end
        return math.floor(2 * math.sqrt(radius * radius - half * half) - 8)
    end
    local two = Width(2)
    if two >= 50 then
        return two, 2
    end
    return math.max(0, Width(1)), 1
end

-- The turn of an icon in a sector: its direction folded to -45..45 degrees
-- (clockwise), so it is upright at the top, bottom and sides and lines up with the sector
function R.Turn45(clock)
    return (clock + 45) % 90 - 45
end

function R.Content(clock, r1, r2, width, hasIcon, iconSize)
    local key = table.concat({ clock, r1, r2, width, tostring(hasIcon), iconSize }, ":")
    if not contentCache[key] then
        contentCache[key] = R.MeasureContent(clock, r1, r2, width, hasIcon, iconSize)
    end
    return contentCache[key]
end

function R.MeasureContent(clock, r1, r2, width, hasIcon, iconSize)
    local angle = math.rad(clock)
    local ax, ay = math.sin(angle), math.cos(angle)
    local half = width / 2
    local iconRadius = r1 + 4 + iconSize / 2
    local iconX, iconY = ax * iconRadius, ay * iconRadius
    local iconReach = iconSize / 2 + 3
    local function Inside(x, y)
        local c, d = R.Polar(x, y)
        if d < r1 + EDGE or d > r2 - EDGE then
            return false
        end
        local off = math.abs(Relative(c, clock))
        if off > half or d * math.sin(math.rad(half - off)) < EDGE + 1 then
            return false
        end
        if hasIcon and (x - iconX) ^ 2 + (y - iconY) ^ 2 < iconReach ^ 2 then
            return false
        end
        return true
    end
    -- The widest level text box of halfHeight centred at distance radius
    local function WidthAt(radius, halfHeight)
        local cx, cy = ax * radius, ay * radius
        local function Fits(w)
            for _, dy in ipairs({ -halfHeight, -halfHeight / 2, 0, halfHeight / 2, halfHeight }) do
                local px, py = cx, cy + dy
                if not (Inside(px - w, py) and Inside(px + w, py) and Inside(px, py)) then
                    return false
                end
            end
            return true
        end
        if not Fits(1) then
            return 0
        end
        local low, high = 1, 150
        while high - low > 0.5 do
            local mid = (low + high) / 2
            if Fits(mid) then
                low = mid
            else
                high = mid
            end
        end
        return math.floor(low * 2)
    end
    local first = hasIcon and iconRadius + iconSize / 2 or r1
    -- The best place for a box of halfHeight: from the outer edge inwards, the outermost wins a tie
    local function Best(halfHeight)
        local bestRadius, bestWidth = (r1 + r2) / 2, 0
        for radius = r2 - EDGE - halfHeight, first, -2 do
            local w = WidthAt(radius, halfHeight)
            if w > bestWidth + 1 then
                bestRadius, bestWidth = radius, w
            end
        end
        return bestRadius, bestWidth
    end
    local oneRadius, oneWidth = Best(LABEL_HALF_HEIGHT)
    -- Room for two lines, for text of several words that does not fit on one
    local twoRadius, twoWidth = Best(LABEL_HALF_HEIGHT * 2)
    return {
        iconRadius = hasIcon and iconRadius or (r1 + r2) / 2,
        labelRadius = oneRadius, labelWidth = oneWidth,
        twoLineRadius = twoRadius, twoLineWidth = twoWidth,
    }
end

-- Texture coordinates that show the texture turned by clock degrees (clockwise) in its square.
-- The corners of the square read outside the texture; its edges are transparent, so nothing
-- shows there.
local turned = setmetatable({}, { __mode = "k" }) -- each texture's turn, set again after a load

local function Turn(texture, clock)
    local angle = math.rad(clock)
    local c, s = math.cos(angle), math.sin(angle)
    -- Screen point p (y up) shows the texture at q, which is p turned back by the angle
    local function Corner(px, py)
        local qx = c * px - s * py
        local qy = s * px + c * py
        return 0.5 + qx, 0.5 - qy
    end
    local ulx, uly = Corner(-0.5, 0.5)
    local llx, lly = Corner(-0.5, -0.5)
    local urx, ury = Corner(0.5, 0.5)
    local lrx, lry = Corner(0.5, -0.5)
    texture:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
    turned[texture] = clock
end
R.Turn = Turn

-- Loads a texture's file. Its turn is set again after: the file may come after the turn (lazy
-- loading), and a client may reset the coordinates with a new file.
local function LoadFile(texture)
    texture:SetTexture(texture.ringFile, "CLAMP", "CLAMP")
    texture.ringLoaded = texture.ringFile
    if turned[texture] then
        Turn(texture, turned[texture])
    end
end

local LAYERS = { "shadow", "fill", "grain", "shade", "line", "line2", "inset", "metal", "stripe", "glow" }
local DRAW_LAYER = {
    shadow = { "BACKGROUND", -4 }, fill = { "BACKGROUND", 1 }, grain = { "BACKGROUND", 2 }, shade = { "BACKGROUND", 3 },
    line = { "BORDER", 1 }, line2 = { "BORDER", 1 }, inset = { "BORDER", 2 }, metal = { "BORDER", 3 }, stripe = { "BORDER", 4 },
    glow = { "ARTWORK", 1 },
}

-- A texture's file is loaded when it first shows (Color): a theme shows only some of a sector's
-- layers, and the large textures of few places take memory only when used
local function UseFile(texture, file)
    texture.ringFile = PATH .. file
    if texture:IsShown() then
        LoadFile(texture)
    end
end

local function Layer(parent, file, drawLayer, sublevel, size)
    local texture = parent:CreateTexture(nil, drawLayer, nil, sublevel)
    texture:SetSize((size or TEXTURE_SIZE) * R.scale, (size or TEXTURE_SIZE) * R.scale)
    texture:Hide()
    UseFile(texture, file)
    return texture
end

-- The bar on the outer edge of a category that opens further, over the frame
-- (lip2: a larger one for a theme whose frame hides the small one)
local LIP_LAYERS = { "shadow", "fill", "grain", "shade", "line", "line2", "inset", "metal", "stripe", "glow", "lip", "lip2" }
DRAW_LAYER.lip = { "BORDER", 5 }
DRAW_LAYER.lip2 = { "BORDER", 5 }

-- name: the textures' (Textures/ring-<name>-<layer>); info: { size, middle }, the texture's size
-- and the distance of its middle from the wheel's centre, at scale 1
local function CreateSector(parent, name, info, withLip)
    local sector = { frame = parent, baseMiddle = info.middle, middle = info.middle * R.scale, baseSize = info.size,
        layers = withLip and LIP_LAYERS or LAYERS }
    for _, layer in ipairs(sector.layers) do
        sector[layer] = Layer(parent, name .. "-" .. layer, DRAW_LAYER[layer][1], DRAW_LAYER[layer][2], info.size)
    end
    -- The light of an active sector adds to what is under it
    sector.glow:SetBlendMode("ADD")
    return sector
end

-- Another sector shape for a sector (the category places when their number changes)
local function Reshape(sector, name, info)
    sector.baseMiddle, sector.middle, sector.baseSize = info.middle, info.middle * R.scale, info.size
    for _, layer in ipairs(sector.layers) do
        sector[layer]:SetSize(info.size * R.scale, info.size * R.scale)
        UseFile(sector[layer], name .. "-" .. layer)
    end
end

local function InnerName(places)
    return places == R.MAX_INNER_SLOTS and "inner" or "inner" .. places
end

-- The category places of a ring in the shape of R.INNER_SLOTS places; the ones past them hidden
local function ShapeInner(ring)
    if ring.innerSlots == R.INNER_SLOTS then
        return
    end
    ring.innerSlots = R.INNER_SLOTS
    for index, sector in ipairs(ring.inner) do
        Reshape(sector, InnerName(R.INNER_SLOTS), TEXTURES.inner[R.INNER_SLOTS])
        if index > R.INNER_SLOTS then
            for _, layer in ipairs(sector.layers) do
                sector[layer]:Hide()
            end
        end
    end
end

-- The number of category places (2..12), for every ring
function R.SetInnerSlots(places)
    places = math.max(R.MIN_PLACES, math.min(R.MAX_INNER_SLOTS, math.floor(tonumber(places) or R.MAX_INNER_SLOTS)))
    R.INNER_SLOTS, R.INNER_WIDTH = places, 360 / places
    for _, ring in ipairs(rings) do
        ShapeInner(ring)
    end
end

-- The textures of the ring, on frame (the wheel). ring.bands[band][place]
function R.Create(frame)
    local ring = { inner = {}, bands = {}, frame = frame, innerSlots = R.MAX_INNER_SLOTS }
    for index = 1, R.MAX_INNER_SLOTS do
        ring.inner[index] = CreateSector(frame, "inner", TEXTURES.inner[R.MAX_INNER_SLOTS], true)
    end
    ShapeInner(ring)
    for band = 1, R.BANDS do
        ring.bands[band] = {}
        local info = { size = TEXTURE_SIZE, middle = R.BandMiddle(band) / R.scale }
        for place = 1, R.BAND_ITEMS do
            ring.bands[band][place] = CreateSector(frame, "band" .. band, info)
        end
    end
    ring.circle = {} -- the gamepad's circle: ring.circle[places][k], made when first needed
    ring.hub = {}
    local hubLayers = {
        shadow = { "BACKGROUND", -4 }, fill = { "BACKGROUND", 4 }, shade = { "BACKGROUND", 5 },
        line = { "BORDER", 5 }, line2 = { "BORDER", 5 }, inset = { "BORDER", 6 }, metal = { "BORDER", 7 },
    }
    for layer, draw in pairs(hubLayers) do
        local texture = Layer(frame, "hub-" .. layer, draw[1], draw[2])
        texture:SetPoint("CENTER", frame, "CENTER", 0, 0)
        ring.hub[layer] = texture
    end
    table.insert(rings, ring)
    return ring
end

-- Scales the ring (R.MIN_SCALE..R.MAX_SCALE, 1 = 100 %): its distances and textures; icons and
-- text keep their size. Place the sectors again afterwards.
function R.SetScale(scale)
    scale = math.max(R.MIN_SCALE, math.min(R.MAX_SCALE, tonumber(scale) or 1))
    if scale == R.scale then
        return
    end
    ApplyScale(scale)
    for _, ring in ipairs(rings) do
        local sectors = {}
        for _, sector in ipairs(ring.inner) do
            table.insert(sectors, sector)
        end
        for _, band in ipairs(ring.bands) do
            for _, sector in ipairs(band) do
                table.insert(sectors, sector)
            end
        end
        for _, circle in pairs(ring.circle) do
            for _, sector in ipairs(circle) do
                table.insert(sectors, sector)
            end
        end
        for _, sector in ipairs(sectors) do
            sector.middle = sector.baseMiddle * scale
            for _, layer in ipairs(sector.layers) do
                sector[layer]:SetSize(sector.baseSize * scale, sector.baseSize * scale)
            end
        end
        for _, texture in pairs(ring.hub) do
            texture:SetSize(TEXTURE_SIZE * scale, TEXTURE_SIZE * scale)
        end
    end
end

local function HideSector(sector)
    for _, layer in ipairs(sector.layers) do
        sector[layer]:Hide()
    end
end
R.HideSector = HideSector

-- Puts a sector with its middle at clock degrees
function R.PlaceSector(sector, clock)
    local angle = math.rad(R.ClockToMath(clock))
    local x, y = math.cos(angle) * sector.middle, math.sin(angle) * sector.middle
    sector.clock = clock
    for _, layer in ipairs(sector.layers) do
        local texture = sector[layer]
        texture:ClearAllPoints()
        texture:SetPoint("CENTER", sector.frame, "CENTER", x, y)
        Turn(texture, clock)
    end
end

local function Color(texture, color, alpha)
    if color and (color[4] or 1) * (alpha or 1) > 0 then
        if texture.ringLoaded ~= texture.ringFile then
            -- (clamped: the turned corners read outside the texture and must see its transparent edge)
            LoadFile(texture)
        end
        texture:SetVertexColor(color[1], color[2], color[3], (color[4] or 1) * (alpha or 1))
        texture:Show()
    else
        texture:Hide()
    end
end

local WHITE = { 1, 1, 1, 1 }

local BLACK = { 0, 0, 0, 1 }

-- Colours a placed sector. look: shadow and grain (alphas), fill, shade (an alpha for the
-- sheen), line (with outline "line" or "line2"), inset, metal (the tint of a metal frame),
-- stripe, glow and lip (the mark of a category that opens further); any may be missing.
-- fade (optional, 0..1): the whole sector fainter (the gamepad's preview of a category)
function R.PaintSector(sector, look, fade)
    fade = fade or 1
    Color(sector.shadow, look.shadow and BLACK or nil, (look.shadow or 0) * fade)
    Color(sector.fill, look.fill, fade)
    Color(sector.grain, look.grain and BLACK or nil, (look.grain or 0) * fade)
    Color(sector.shade, look.shade and WHITE or nil, (look.shade or 0) * fade)
    Color(sector.line, look.outline == "line" and look.line or nil, fade)
    Color(sector.line2, look.outline == "line2" and look.line or nil, fade)
    Color(sector.inset, look.inset, fade)
    Color(sector.metal, look.metal, fade)
    Color(sector.stripe, look.stripe, fade)
    Color(sector.glow, look.glow, fade)
    if sector.lip then
        Color(sector.lip, not look.lipLarge and look.lip or nil, fade)
        Color(sector.lip2, look.lipLarge and look.lip or nil, fade)
    end
end

-- The look of a sector holding something of this style ("favorite", "normal", "recent") in the
-- current theme; active: open or under the cursor; opensFurther: a category whose items open
-- outside it gets the bar on its outer edge (not while it is open: its items show then)
function R.Look(style, active, opensFurther)
    local theme = ns.Theme()
    local look = theme.styles[style] or theme.styles.normal
    local ring = theme.ring or {}
    local line = active and theme.activeBorder or look.border
    if line and (line[4] or 0) == 0 then
        line = nil
    end
    local metal = ring.metal and (active and ring.metal.active or ring.metal[style] or ring.metal.normal) or nil
    return {
        shadow = ring.shadow,
        fill = active and look.activeBg or look.bg,
        grain = ring.grain,
        line = ring.outline and line or nil,
        outline = ring.outline,
        inset = ring.inset,
        metal = metal,
        shade = ring.shade and (active and ring.shade * 1.6 or ring.shade) or nil,
        stripe = active and theme.activeStripe or nil,
        glow = active and ring.glow or nil,
        lip = opensFurther and not active and ring.lip and (ring.lip[style] or ring.lip.normal) or nil,
        lipLarge = ring.lipLarge,
    }
end

-- The look of a free place in the category ring
function R.EmptyLook()
    local ring = ns.Theme().ring or {}
    return {
        shadow = ring.shadow and ring.shadow * 0.6,
        fill = ring.empty,
        grain = ring.grain,
        line = not ring.metal and ring.emptyLine or nil,
        outline = not ring.metal and ring.emptyLine and "line" or nil,
        metal = ring.metal and ring.metal.empty or nil,
    }
end

-- Shows or hides the hub in the theme's colours
function R.PaintHub(ring, shown)
    local theme = ns.Theme()
    local look = theme.ring or {}
    if not shown then
        for _, texture in pairs(ring.hub) do
            texture:Hide()
        end
        return
    end
    Color(ring.hub.shadow, look.shadow and BLACK or nil, look.shadow)
    Color(ring.hub.fill, look.hub or theme.hub)
    Color(ring.hub.shade, look.hubShade and WHITE or nil, look.hubShade)
    Color(ring.hub.line, not look.metal and look.outline ~= "line2" and look.hubLine or nil)
    Color(ring.hub.line2, not look.metal and look.outline == "line2" and look.hubLine or nil)
    Color(ring.hub.inset, not look.metal and look.inset or nil)
    Color(ring.hub.metal, look.metal and look.metal.hub or nil)
end

function R.HideAll(ring)
    for _, sector in ipairs(ring.inner) do
        HideSector(sector)
    end
    R.HideItems(ring)
    R.PaintHub(ring, false)
end

function R.HideItems(ring)
    for _, band in ipairs(ring.bands) do
        for _, sector in ipairs(band) do
            HideSector(sector)
        end
    end
    for _, circle in pairs(ring.circle) do
        for _, sector in ipairs(circle) do
            HideSector(sector)
        end
    end
end

-- Place k of the gamepad's circle of this many places (made on first use, at the current scale)
function R.CircleSector(ring, places, k)
    places = ClampPlaces(places)
    ring.circle[places] = ring.circle[places] or {}
    local sectors = ring.circle[places]
    for index = #sectors + 1, k do
        sectors[index] = CreateSector(ring.frame, "circle" .. places, TEXTURES.circle[places])
    end
    return sectors[k]
end
