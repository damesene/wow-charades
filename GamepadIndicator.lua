local addonName, ns = ...

-- The direction indicator of the gamepad wheel: where the stick points, at a fixed distance
-- from the middle (only the direction counts, so only the direction shows). Hidden while the
-- stick rests in the dead zone.
--
-- Kinds are listed in KINDS: each makes its look (Create) and puts it at a place (Place). The
-- Gamepad page offers every kind and Off, so a new kind is one more entry here.

local I = {}
ns.GamepadIndicator = I

local PATH = "Interface\\AddOns\\" .. addonName .. "\\Textures\\indicator-"
I.OFF = "OFF"
I.DEFAULT = "DOT"

-- The colour of the theme's selection: its glow, else its accent; a soft blue if it has neither
local function ThemeColor()
    local theme = ns.Theme()
    local color = (theme.ring and theme.ring.glow) or theme.activeStripe or theme.activeBorder
    if not color or (color[4] or 1) == 0 then
        color = { 0.35, 0.65, 1 }
    end
    return color[1], color[2], color[3]
end

I.KINDS = {
    {
        key = "DOT",
        name = "Dot",
        -- A small light dot in the theme's colour with a soft glow around it
        Create = function(frame)
            local view = {}
            view.glow = frame:CreateTexture(nil, "OVERLAY", nil, 6)
            view.glow:SetTexture(PATH .. "glow")
            view.glow:SetSize(22, 22)
            view.glow:SetBlendMode("ADD")
            view.dot = frame:CreateTexture(nil, "OVERLAY", nil, 7)
            view.dot:SetTexture(PATH .. "dot")
            view.dot:SetSize(8, 8)
            function view.Paint()
                local r, g, b = ThemeColor()
                view.glow:SetVertexColor(r, g, b, 0.8)
                -- The dot itself mostly white, so it reads on any sector
                view.dot:SetVertexColor(r + (1 - r) * 0.75, g + (1 - g) * 0.75, b + (1 - b) * 0.75, 1)
            end
            function view.SetShown(shown)
                view.glow:SetShown(shown)
                view.dot:SetShown(shown)
            end
            view.Paint()
            return view
        end,
        Place = function(view, x, y)
            for _, texture in ipairs({ view.glow, view.dot }) do
                texture:ClearAllPoints()
                texture:SetPoint("CENTER", view.frame, "CENTER", x, y)
            end
        end,
    },
}

local byKey = {}
for _, kind in ipairs(I.KINDS) do
    byKey[kind.key] = kind
end

-- The kind chosen on the Gamepad page, or nil when it is off
function I.Kind()
    local key = ns.db and ns.db.gamepadIndicator or I.DEFAULT
    if key == I.OFF then
        return nil
    end
    return byKey[key] or byKey[I.DEFAULT]
end

-- For the Gamepad page's dropdown: every kind, then Off
function I.Options()
    local options = {}
    for _, kind in ipairs(I.KINDS) do
        table.insert(options, { key = kind.key, text = kind.name })
    end
    table.insert(options, { key = I.OFF, text = "Off" })
    return options
end

-- Where the indicator goes from the middle for a stick direction (clock degrees, 0 at the
-- top, clockwise) at a distance
function I.Offset(clock, radius)
    local angle = math.rad(clock)
    return radius * math.sin(angle), radius * math.cos(angle)
end

-- The distance to use: at most radius, kept gap away from every box ({ x, y, halfWidth,
-- halfHeight } from the middle), and never under minimum
function I.ClearRadius(radius, boxes, gap, minimum)
    for _, box in ipairs(boxes) do
        local dx = math.max(math.abs(box.x) - box.halfWidth, 0)
        local dy = math.max(math.abs(box.y) - box.halfHeight, 0)
        radius = math.min(radius, math.sqrt(dx * dx + dy * dy) - gap)
    end
    return math.max(radius, minimum)
end

local frames = {}

-- A holder in the wheel's middle; each kind's look is made the first time it shows
function I.Create(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(1, 1)
    frame:SetPoint("CENTER")
    frame.views = {}
    table.insert(frames, frame)
    return frame
end

local function HideAll(frame)
    for _, view in pairs(frame.views) do
        view.SetShown(false)
    end
    frame.shownClock = nil
end

-- Shows the chosen kind toward clock at radius; clock nil (the stick at rest) or Off hides it
function I.Update(frame, clock, radius)
    local kind = I.Kind()
    if not kind or not clock then
        HideAll(frame)
        return
    end
    local view = frame.views[kind.key]
    if not view then
        view = kind.Create(frame)
        view.frame = frame
        frame.views[kind.key] = view
    end
    for key, other in pairs(frame.views) do
        if key ~= kind.key then
            other.SetShown(false)
        end
    end
    view.SetShown(true)
    if frame.shownClock ~= clock or frame.shownRadius ~= radius then
        frame.shownClock, frame.shownRadius = clock, radius
        kind.Place(view, I.Offset(clock, radius))
    end
end

function I.Hide(frame)
    HideAll(frame)
end

ns.OnThemeChanged(function()
    for _, frame in ipairs(frames) do
        for _, view in pairs(frame.views) do
            view.Paint()
        end
    end
end)
