-- Widgets of the options page (Editor.lua): buttons, an icon button with its colour swatch and
-- palette, text fields and labels. They know nothing of the page's data.
local _, ns = ...

local Widgets = {}
ns.EditorWidgets = Widgets

local function CreateTextButton(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 22)
    button:SetNormalFontObject(ns.fonts.button)
    button:SetHighlightFontObject(ns.fonts.buttonHighlight)
    button:SetDisabledFontObject(ns.fonts.small)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function CreateIconButton(parent, texture, size, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    button:SetNormalTexture(texture)
    button:SetHighlightTexture(texture)
    button:GetHighlightTexture():SetAlpha(0.4)
    button:SetScript("OnClick", onClick)
    return button
end

-- Square button that previews an icon; empty slot shows a faded question mark
local function CreateIconPickerButton(parent)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(24, 24)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    button:SetBackdropColor(0, 0, 0, 0.6)
    button:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.texture = button:CreateTexture(nil, "ARTWORK")
    button.texture:SetPoint("TOPLEFT", 2, -2)
    button.texture:SetPoint("BOTTOMRIGHT", -2, 2)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.2)
    return button
end

local function ShowIconPreview(button, icon, color)
    local path = ns.IconPath(icon)
    if path then
        ns.SetIcon(button.texture, icon, color, true)
        button.texture:SetDesaturated(false)
        button.texture:SetAlpha(1)
    else
        ns.SetIcon(button.texture, nil)
        button.texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        button.texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        button.texture:SetDesaturated(true)
        button.texture:SetAlpha(0.3)
        button.texture:Show()
    end
    if button.swatch then
        local r, g, b = ns.IconTint(icon, color)
        if r then
            button.swatch.fill:SetColorTexture(r, g, b, 1)
        elseif color == "none" then
            -- No tile: an empty, dark swatch
            button.swatch.fill:SetColorTexture(0, 0, 0, 0.3)
        else
            button.swatch.fill:SetColorTexture(0.25, 0.25, 0.25, 1)
        end
        button.swatch.picked:SetShown(color ~= nil)
    end
end

-- Colour palette: a small frame of swatches on top of the screen, with "Default" (the icon's own
-- colour). Values are tile colours ("rrggbb"), like the bundled icons' own ones.
-- The first row: the bundled icons' own colours (one icon of each family stands for it), so a
-- colour can be set back exactly; then two rows more, picked so no two look alike on a tile:
-- orange, pink, olive, rose, brown, sky blue; lime, aqua, indigo, magenta, grey, charcoal
local FAMILY_ICONS = { "wave", "alarm", "eat", "dance", "drama", "fight" }
local MORE_COLORS = {
    "9a3a0a", "6e2048", "8a7a14", "a06a8a", "4a3522", "2b6b8a",
    "5a8a14", "178a7a", "3a2a8a", "8a1a7a", "8a8a8a", "1e1e1e",
}

local function Palette()
    local colors = {}
    for _, name in ipairs(FAMILY_ICONS) do
        local own = ns.ICON_COLORS[name]
        table.insert(colors, string.format("%02x%02x%02x", math.floor(own[1] * 255 + 0.5), math.floor(own[2] * 255 + 0.5), math.floor(own[3] * 255 + 0.5)))
    end
    for _, color in ipairs(MORE_COLORS) do
        table.insert(colors, color)
    end
    return colors
end
local palette, paletteCatcher

local function ClosePalette()
    if palette then
        palette:Hide()
        paletteCatcher:Hide()
    end
end

-- onPick("rrggbb") or onPick(nil) for the icon's own colour
local function OpenPalette(anchor, onPick)
    if not palette then
        paletteCatcher = CreateFrame("Button", nil, UIParent)
        paletteCatcher:SetAllPoints(UIParent)
        paletteCatcher:SetFrameStrata("FULLSCREEN_DIALOG")
        paletteCatcher:SetFrameLevel(1)
        paletteCatcher:RegisterForClicks("AnyUp")
        paletteCatcher:SetScript("OnClick", ClosePalette)
        paletteCatcher:Hide()
        palette = CreateFrame("Frame", "CharadesColorPalette", UIParent, "BackdropTemplate")
        palette:SetFrameStrata("FULLSCREEN_DIALOG")
        palette:SetFrameLevel(100)
        palette:SetClampedToScreen(true)
        palette:SetSize(6 * 24 + 12, 3 * 24 + 40)
        palette:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        palette:SetBackdropColor(0.04, 0.04, 0.04, 0.97)
        palette:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
        palette:EnableMouse(true)
        palette.swatches = {}
        for index, color in ipairs(Palette()) do
            local swatch = CreateFrame("Button", nil, palette)
            swatch:SetSize(20, 20)
            swatch:SetPoint("TOPLEFT", 6 + ((index - 1) % 6) * 24, -6 - math.floor((index - 1) / 6) * 24)
            local fill = swatch:CreateTexture(nil, "ARTWORK")
            fill:SetAllPoints()
            fill:SetColorTexture(ns.ParseColor(color))
            local glow = swatch:CreateTexture(nil, "HIGHLIGHT")
            glow:SetAllPoints()
            glow:SetColorTexture(1, 1, 1, 0.3)
            swatch.color = color
            swatch:SetScript("OnClick", function(self)
                ClosePalette()
                if palette.onPick then
                    palette.onPick(self.color)
                end
            end)
            palette.swatches[index] = swatch
        end
        local default = CreateTextButton(palette, "Default", 70, function()
            ClosePalette()
            if palette.onPick then
                palette.onPick(nil)
            end
        end)
        default:SetPoint("BOTTOMLEFT", 6, 6)
        ns.AddTooltip(default, "Default", { "The icon's own colour." })
        palette.defaultButton = default
        local none = CreateTextButton(palette, "None", 70, function()
            ClosePalette()
            if palette.onPick then
                palette.onPick("none")
            end
        end)
        none:SetPoint("LEFT", default, "RIGHT", 4, 0)
        ns.AddTooltip(none, "None", { "Only the symbol, without any tile behind it." })
        palette.noneButton = none
    end
    palette.onPick = onPick
    palette:ClearAllPoints()
    palette:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    paletteCatcher:Show()
    palette:Show()
end

-- A narrow colour strip right of an icon button: shows the icon's colour, click to change it
local function AddColorSwatch(button, onPick)
    local swatch = CreateFrame("Button", nil, button:GetParent(), "BackdropTemplate")
    swatch:SetSize(9, 24)
    swatch:SetPoint("LEFT", button, "RIGHT", 1, 0)
    swatch:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    swatch:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    swatch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    swatch.fill = swatch:CreateTexture(nil, "ARTWORK")
    swatch.fill:SetPoint("TOPLEFT", 1, -1)
    swatch.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    -- A small white mark when a colour was picked (not the icon's own)
    swatch.picked = swatch:CreateTexture(nil, "OVERLAY")
    swatch.picked:SetSize(3, 3)
    swatch.picked:SetPoint("BOTTOM", 0, 3)
    swatch.picked:SetColorTexture(1, 1, 1, 0.9)
    swatch.picked:Hide()
    local highlight = swatch:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.2)
    swatch:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            onPick(nil)
        else
            OpenPalette(self, onPick)
        end
    end)
    ns.AddTooltip(swatch, "Icon colour", { "Left-click: choose a colour for the icon's tile", "Right-click: the icon's own colour" })
    button.swatch = swatch
    return swatch
end

-- placeholder: grey example text shown while the field is empty and not being typed in
local function CreateInput(parent, width, maxLetters, onEnter, placeholder)
    local input = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    input:SetSize(width, 20)
    input:SetAutoFocus(false)
    input:SetFontObject(ns.fonts.buttonHighlight)
    input:SetMaxLetters(maxLetters)
    input:SetScript("OnEscapePressed", input.ClearFocus)
    input:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if onEnter then
            onEnter()
        end
    end)
    if placeholder then
        local hint = input:CreateFontString(nil, "OVERLAY")
        hint:SetFontObject(ns.fonts.small)
        hint:SetPoint("LEFT", 2, 0)
        hint:SetPoint("RIGHT", -4, 0)
        hint:SetJustifyH("LEFT")
        hint:SetWordWrap(false)
        hint:SetText(placeholder)
        input.placeholder = hint
        local function Update(self)
            hint:SetShown((self:GetText() or "") == "" and not self:HasFocus())
        end
        input:HookScript("OnTextChanged", Update)
        input:HookScript("OnEditFocusGained", function() hint:Hide() end)
        input:HookScript("OnEditFocusLost", Update)
    end
    return input
end

local function CreateLabel(parent, text, font)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(font or ns.fonts.small)
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function ClampOffset(offset, total, visible)
    return math.max(0, math.min(offset, math.max(0, total - visible)))
end

Widgets.CreateTextButton = CreateTextButton
Widgets.CreateIconButton = CreateIconButton
Widgets.CreateIconPickerButton = CreateIconPickerButton
Widgets.ShowIconPreview = ShowIconPreview
Widgets.ClosePalette = ClosePalette
Widgets.AddColorSwatch = AddColorSwatch
Widgets.CreateInput = CreateInput
Widgets.CreateLabel = CreateLabel
Widgets.ClampOffset = ClampOffset
