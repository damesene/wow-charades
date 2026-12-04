local _, ns = ...

-- Button hints under the gamepad wheel: three places in a fixed order (enter, back, letting go
-- of the wheel button), each with the button as the player bound it and what it does right
-- now. A button that does nothing now is dimmed, not hidden, so nothing moves. What each says
-- comes from Gamepad.Plan, the same rules the buttons follow, so the hint cannot tell
-- something else than the button does.
--
-- Pure parts (Slots, Placement, Overlaps) decide; Create and Show only draw.

local G = ns.Gamepad
local H = {}
ns.GamepadHints = H

H.HEIGHT = 30 -- the bar
H.GAP = 14 -- between the wheel and the bar
H.MARGIN = 16 -- between the bar and the screen's edge
H.INACTIVE_ALPHA = 0.35
local MAX_TEXT_WIDTH = 190 -- longer names end in "..."
local MAX_BADGE_WIDTH = 90 -- the widest badge ("Start", "RT+RB" and the like)

local SHORT_NAMES = {
    PADLTRIGGER = "LT", PADRTRIGGER = "RT", PADLSHOULDER = "LB", PADRSHOULDER = "RB",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSTICK = "LS", PADRSTICK = "RS",
    PADDUP = "Up", PADDDOWN = "Down", PADDLEFT = "Left", PADDRIGHT = "Right",
    PADBACK = "Back", PADFORWARD = "Start",
}

local function Short(button)
    return SHORT_NAMES[button] or (string.gsub(button, "^PAD", ""))
end

-- The short name on a button's badge; an unknown button keeps its own name without "PAD". A
-- combination names the gamepad button that gives its modifier: "CTRL-PADRSHOULDER" is "RT+RB"
-- when RT is the game's Ctrl ("Ctrl+RB" when no gamepad button is).
function H.ShortName(button)
    if not button then
        return "?"
    end
    local parts = {}
    for _, modifier in ipairs(G.Modifiers(button)) do
        local pad = G.ModifierButton(modifier)
        table.insert(parts, pad and Short(pad) or (string.sub(modifier, 1, 1) .. string.lower(string.sub(modifier, 2))))
    end
    table.insert(parts, Short(string.match(button, "([^%-]+)$")))
    return table.concat(parts, "+")
end

-- The buttons as the player has them: enter and back from the Gamepad page, the wheel's from the
-- Key Bindings page (the first gamepad one there, a combination as it is bound)
function H.Buttons()
    local wheel
    for _, key in ipairs({ GetBindingKey("CHARADES_WHEEL") }) do
        wheel = wheel or (G.PadButton(key) and key)
    end
    local wheelButtons = G.WheelButtons()
    local enter, back = G.EnterButton(), G.BackButton()
    -- As Gamepad.BindButtons binds them: a button of the wheel is not enter or back, and back the
    -- same as enter works as enter only
    return { enter = enter, back = back, wheel = wheel,
        enterUnbound = wheelButtons[enter] == true, backUnbound = wheelButtons[back] == true or back == enter }
end

local function Describe(plan, label, idle)
    if not plan then
        return idle, false
    end
    if plan.enter then
        return "Open " .. (label or ""), true
    end
    if plan.back then
        return "Back", true
    end
    if plan.run then
        return "Use " .. (label or ""), true
    end
    return "Close", true
end

-- The three places for a state of the wheel: the state Gamepad.Plan takes, with pointedTitle
-- (the category pointed at) and actionLabel (the name of what enter or letting go would use)
function H.Slots(state, buttons)
    local enterText, enterActive = Describe(G.Plan("enter", state),
        state.pointedAction and state.actionLabel or (state.phase == "items" and state.actionLabel) or state.pointedTitle, "Open")
    local backText, backActive = Describe(G.Plan("back", state), nil, "Back")
    local releaseText = Describe(G.Plan("release", state), state.actionLabel, "Close")
    -- A button that is not bound as enter or back (the Gamepad page warns) does nothing as such
    return {
        { kind = "enter", button = buttons.enter, text = enterText, active = enterActive and not buttons.enterUnbound },
        { kind = "back", button = buttons.back, text = backText, active = backActive and not buttons.backUnbound },
        { kind = "release", button = buttons.wheel, text = "Let go: " .. releaseText, active = true },
    }
end

-- Where the wheel and the bar go, in units from the middle of the screen (y up). top and
-- bottom: how far the wheel's content reaches above and below its middle. baseShift: how far
-- up the wheel is moved anyway. avoid: a rectangle { left, right, bottom, top } the bar must not
-- cover (the sequence panel). Returns the wheel's shift up and the bar's top, or shown = false
-- when there is no room for the bar without covering anything.
function H.Placement(screenHeight, top, bottom, baseShift, avoid, width)
    local half = screenHeight / 2
    -- Under the wheel: the wheel moves up as far as it must, and may
    local shift = math.max(baseShift or 0, -half + H.MARGIN + H.HEIGHT + H.GAP - bottom)
    if shift + top <= half - 4 then
        local barTop = shift + bottom - H.GAP
        if not (avoid and H.Overlaps(avoid, { left = -width / 2, right = width / 2, bottom = barTop - H.HEIGHT, top = barTop })) then
            return { shown = true, shift = shift, barTop = barTop }
        end
    end
    -- Over the wheel, where it is now: only when the sequence panel is under it
    shift = baseShift or 0
    local barTop = shift + top + H.GAP + H.HEIGHT
    if barTop <= half - H.MARGIN and shift + bottom >= -half
        and not (avoid and H.Overlaps(avoid, { left = -width / 2, right = width / 2, bottom = barTop - H.HEIGHT, top = barTop })) then
        return { shown = true, shift = shift, barTop = barTop }
    end
    return { shown = false, shift = baseShift or 0 }
end

function H.Overlaps(a, b)
    return a.left < b.right and b.left < a.right and a.bottom < b.top and b.bottom < a.top
end

-- Drawing ----------------------------------------------------------------------------------

local bars = {}

local function Skin(bar)
    ns.SkinPanel(bar)
    -- Themes whose buttons are the game's textures (Blizzard) give the badge their box colours
    local theme = ns.Theme()
    local look = theme.button.bg and theme.button or theme.styles.normal
    for _, slot in ipairs(bar.slots) do
        slot.badge:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        slot.badge:SetBackdropColor(look.bg[1], look.bg[2], look.bg[3], look.bg[4])
        slot.badge:SetBackdropBorderColor(look.border[1], look.border[2], look.border[3], look.border[4])
    end
end

ns.OnThemeChanged(function()
    for _, bar in ipairs(bars) do
        Skin(bar)
    end
end)

function H.Create(parent)
    local bar = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    bar:SetHeight(H.HEIGHT)
    bar.slots = {}
    for index = 1, 3 do
        local slot = {}
        slot.badge = CreateFrame("Frame", nil, bar, "BackdropTemplate")
        slot.badge:SetHeight(20)
        slot.key = slot.badge:CreateFontString(nil, "OVERLAY")
        slot.key:SetFontObject(ns.fonts.button)
        slot.key:SetPoint("CENTER")
        slot.text = bar:CreateFontString(nil, "OVERLAY")
        slot.text:SetFontObject(ns.fonts.buttonHighlight)
        slot.text:SetWordWrap(false)
        slot.text:SetJustifyH("LEFT")
        bar.slots[index] = slot
    end
    table.insert(bars, bar)
    Skin(bar)
    return bar
end

local function Width(fontString)
    return tonumber(fontString:GetStringWidth()) or 0
end

-- Shows the places; only when something changed (it is called every frame while the wheel is open)
function H.Show(bar, slots)
    local parts = {}
    for _, slot in ipairs(slots) do
        table.insert(parts, tostring(slot.button) .. "\1" .. slot.text .. "\1" .. tostring(slot.active))
    end
    local key = table.concat(parts, "\2")
    if bar.shownKey == key then
        return
    end
    bar.shownKey = key
    local x = 10
    for index, slot in ipairs(slots) do
        local view = bar.slots[index]
        view.key:SetText(H.ShortName(slot.button))
        view.badge:SetWidth(math.min(MAX_BADGE_WIDTH, math.max(24, Width(view.key) + 12)))
        view.badge:ClearAllPoints()
        view.badge:SetPoint("LEFT", bar, "LEFT", x, 0)
        x = x + view.badge:GetWidth() + 6
        view.text:SetWidth(0)
        view.text:SetText(slot.text)
        -- (a little room: at exactly its measured width the game may cut the last letter)
        local textWidth = math.min(Width(view.text) + 2, MAX_TEXT_WIDTH)
        view.text:SetWidth(textWidth)
        view.text:ClearAllPoints()
        view.text:SetPoint("LEFT", bar, "LEFT", x, 0)
        x = x + textWidth + 18
        local alpha = slot.active and 1 or H.INACTIVE_ALPHA
        view.badge:SetAlpha(alpha)
        view.text:SetAlpha(alpha)
    end
    bar:SetWidth(x - 18 + 10)
end

-- The widest the bar can be, for placing it before its text is known
function H.MaxWidth()
    return 3 * (MAX_BADGE_WIDTH + 6 + MAX_TEXT_WIDTH + 18) + 20
end
