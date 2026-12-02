local _, ns = ...

-- Themes: the look of the wheel and the sequence panel. Each theme describes the boxes, the
-- panel and the buttons; frames take their look from the current theme and get it again when
-- the theme changes (ns.OnThemeChanged). Square corners only: the game has no rounded shapes.

local WHITE = "Interface\\Buttons\\WHITE8X8"

local GAME_BUTTON = {
    up = "Interface\\Buttons\\UI-Panel-Button-Up",
    down = "Interface\\Buttons\\UI-Panel-Button-Down",
    highlight = "Interface\\Buttons\\UI-Panel-Button-Highlight",
}

ns.THEMES = {
    CLASSIC = {
        name = "Classic",
        -- Dark slate boxes with a thin border; the active box gets a blue border
        box = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 },
        styles = {
            favorite = { bg = { 0.13, 0.12, 0.09, 0.94 }, border = { 0.86, 0.70, 0.30, 1 }, activeBg = { 0.26, 0.22, 0.12, 1 } },
            normal = { bg = { 0.09, 0.10, 0.12, 0.94 }, border = { 0.20, 0.22, 0.26, 1 }, activeBg = { 0.16, 0.24, 0.34, 1 } },
            recent = { bg = { 0.07, 0.12, 0.13, 0.94 }, border = { 0.30, 0.72, 0.78, 1 }, activeBg = { 0.12, 0.26, 0.30, 1 } },
        },
        activeBorder = { 0.35, 0.65, 1, 1 },
        hub = { 0.06, 0.07, 0.09, 0.8 },
        -- The ring wheel: sectors take the colours above; outline is "line" (1 px), "line2" (2 px)
        -- or none; metal gives sectors a metal frame in these tints instead; shadow, grain, shade
        -- and hubShade are strengths, glow the light of the active sector; free places and the
        -- hub have their own colours
        ring = {
            outline = "line", shadow = 0.45, glow = { 0.35, 0.65, 1, 0.45 }, hubShade = 0.06,
            empty = { 0.09, 0.10, 0.12, 0.40 }, emptyLine = { 0.20, 0.22, 0.26, 0.6 },
            hub = { 0.06, 0.07, 0.09, 0.88 }, hubLine = { 0.20, 0.22, 0.26, 1 },
            -- The bar on the outer edge of a category that opens further, a little lighter than the frame
            lip = { normal = { 0.36, 0.40, 0.47, 1 }, favorite = { 0.70, 0.57, 0.26, 1 }, recent = { 0.26, 0.55, 0.60, 1 } },
        },
        panel = {
            backdrop = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 },
            bg = { 0.07, 0.08, 0.10, 0.94 },
            border = { 0.20, 0.22, 0.26, 1 },
        },
        button = {
            bg = { 0.14, 0.16, 0.20, 1 },
            down = { 0.10, 0.12, 0.15, 1 },
            border = { 0.30, 0.34, 0.40, 1 },
            highlight = { 0.35, 0.65, 1, 0.18 },
        },
    },
    BLIZZARD = {
        name = "Blizzard",
        box = {
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        },
        styles = {
            favorite = { bg = { 0.22, 0.16, 0.02, 0.95 }, border = { 1, 0.82, 0, 1 }, activeBg = { 0.42, 0.31, 0.05, 1 } },
            normal = { bg = { 0.04, 0.04, 0.06, 0.92 }, border = { 0.75, 0.75, 0.75, 1 }, activeBg = { 0.18, 0.18, 0.22, 1 } },
            recent = { bg = { 0.02, 0.12, 0.14, 0.95 }, border = { 0.45, 0.85, 0.90, 1 }, activeBg = { 0.05, 0.26, 0.30, 1 } },
        },
        activeBorder = { 1, 0.82, 0, 1 },
        hub = { 0, 0, 0, 0.7 },
        -- Gilded metal frames with diamond caps in the corners, a grained fill, a soft sheen and a
        -- golden light on the active sector, like the game's own frames
        ring = {
            shadow = 0.6, grain = 0.22, shade = 0.08, hubShade = 0.10, glow = { 1, 0.72, 0.25, 0.55 },
            metal = {
                normal = { 0.78, 0.62, 0.34, 1 }, favorite = { 1, 0.80, 0.34, 1 }, recent = { 0.62, 0.78, 0.74, 1 },
                active = { 1, 0.92, 0.62, 1 }, empty = { 0.42, 0.36, 0.26, 0.75 }, hub = { 0.95, 0.76, 0.36, 1 },
            },
            empty = { 0.04, 0.04, 0.05, 0.62 }, hub = { 0.02, 0.02, 0.03, 0.9 },
            -- On the metal frame the small bar hardly shows: the larger one, in light gold
            lip = { normal = { 1, 0.95, 0.72, 1 }, favorite = { 1, 0.98, 0.84, 1 }, recent = { 0.85, 0.97, 0.95, 1 } }, lipLarge = true,
        },
        panel = {
            backdrop = {
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 16,
                insets = { left = 4, right = 4, top = 4, bottom = 4 },
            },
            bg = { 0.05, 0.05, 0.08, 0.95 },
            border = { 0.8, 0.8, 0.8, 1 },
        },
        button = { textures = GAME_BUTTON },
    },
    MODERN = {
        name = "Modern",
        -- Flat boxes without a border, light text; the active box gets a blue stripe on its left
        flatIcons = true, -- icon tiles are plain squares, without the shading
        box = { bgFile = WHITE },
        styles = {
            favorite = { bg = { 0.20, 0.17, 0.10, 0.80 }, border = { 0, 0, 0, 0 }, activeBg = { 0.31, 0.26, 0.14, 0.92 } },
            normal = { bg = { 0.12, 0.13, 0.16, 0.78 }, border = { 0, 0, 0, 0 }, activeBg = { 0.20, 0.24, 0.31, 0.92 }, text = { 0.92, 0.93, 0.95, 1 } },
            recent = { bg = { 0.09, 0.15, 0.17, 0.80 }, border = { 0, 0, 0, 0 }, activeBg = { 0.13, 0.25, 0.29, 0.92 }, text = { 0.86, 0.95, 0.97, 1 } },
        },
        activeBorder = { 0, 0, 0, 0 },
        activeStripe = { 0.35, 0.65, 1, 1 },
        hub = { 0.10, 0.11, 0.13, 0.7 },
        -- No outlines: the active sector gets the blue stripe along its outer edge
        ring = {
            shadow = 0.25, hubShade = 0.05, empty = { 0.12, 0.13, 0.16, 0.32 }, hub = { 0.10, 0.11, 0.13, 0.85 },
            lip = { normal = { 0.62, 0.66, 0.74, 0.55 }, favorite = { 0.95, 0.78, 0.35, 0.6 }, recent = { 0.55, 0.80, 0.85, 0.55 } },
        },
        panel = {
            backdrop = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 },
            bg = { 0.09, 0.10, 0.12, 0.86 },
            border = { 0.16, 0.17, 0.20, 1 },
        },
        button = {
            bg = { 0.14, 0.16, 0.20, 1 },
            down = { 0.10, 0.12, 0.15, 1 },
            border = { 0.30, 0.34, 0.40, 1 },
            highlight = { 0.35, 0.65, 1, 0.18 },
        },
    },
}

ns.THEME_ORDER = { "CLASSIC", "BLIZZARD", "MODERN" }

function ns.Theme()
    return ns.THEMES[ns.db and ns.db.theme] or ns.THEMES.MODERN
end

local listeners = {}

-- fn() runs whenever the theme changes, to give frames their new look
function ns.OnThemeChanged(fn)
    table.insert(listeners, fn)
end

function ns.SetTheme(key)
    if not ns.THEMES[key] then
        return
    end
    ns.db.theme = key
    for _, fn in ipairs(listeners) do
        fn()
    end
    -- Icons are drawn per theme (flat or shaded tiles)
    if ns.RefreshAll then
        ns.RefreshAll()
    end
end

-- Buttons ------------------------------------------------------------------------------------
-- One button that every theme can dress: the game's red button texture, or a flat face with a
-- thin border.

local buttons = {}

local function SkinButton(button)
    local look = ns.Theme().button
    if look.textures then
        button:SetBackdrop(nil)
        button.face:SetTexture(button.pressed and look.textures.down or look.textures.up)
        button.face:SetTexCoord(0, 0.625, 0, 0.6875)
        button.glow:SetTexture(look.textures.highlight)
        button.glow:SetTexCoord(0, 0.625, 0, 0.6875)
        button.glow:SetBlendMode("ADD")
    else
        button:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
        button:SetBackdropBorderColor(look.border[1], look.border[2], look.border[3], look.border[4])
        local color = button.pressed and look.down or look.bg
        button.face:SetColorTexture(color[1], color[2], color[3], color[4])
        button.face:SetTexCoord(0, 1, 0, 1)
        button.glow:SetColorTexture(look.highlight[1], look.highlight[2], look.highlight[3], look.highlight[4])
        button.glow:SetTexCoord(0, 1, 0, 1)
        button.glow:SetBlendMode("BLEND")
    end
    button.face:SetAlpha(button:IsEnabled() and 1 or 0.45)
end

function ns.CreateThemedButton(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, 22)
    button.face = button:CreateTexture(nil, "BACKGROUND")
    button.face:SetAllPoints()
    -- The highlight layer shows by itself while the mouse is over the button
    button.glow = button:CreateTexture(nil, "HIGHLIGHT")
    button.glow:SetAllPoints()
    button:SetNormalFontObject(ns.fonts.button)
    button:SetHighlightFontObject(ns.fonts.buttonHighlight)
    button:SetDisabledFontObject(ns.fonts.small)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() then
            self.pressed = true
            SkinButton(self)
        end
    end)
    button:SetScript("OnMouseUp", function(self)
        self.pressed = false
        SkinButton(self)
    end)
    button:SetScript("OnEnable", SkinButton)
    button:SetScript("OnDisable", SkinButton)
    table.insert(buttons, button)
    SkinButton(button)
    return button
end

ns.OnThemeChanged(function()
    for _, button in ipairs(buttons) do
        SkinButton(button)
    end
end)

-- A frame with a backdrop dressed as the theme's panel
function ns.SkinPanel(frame)
    local look = ns.Theme().panel
    frame:SetBackdrop(look.backdrop)
    frame:SetBackdropColor(look.bg[1], look.bg[2], look.bg[3], look.bg[4])
    frame:SetBackdropBorderColor(look.border[1], look.border[2], look.border[3], look.border[4])
end
