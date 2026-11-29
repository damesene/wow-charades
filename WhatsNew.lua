local addonName, ns = ...

-- What's new: after an update a small popup says in a few lines what is new, with OK and
-- "Show more". "Show more" (and What's new in the options) opens a window with every version
-- on the left, newest at the top, and its notes on the right. A new install gets a short
-- welcome instead. The notes come from whatsnew/<version>/notes.lua (generated from notes.md
-- by tools/whatsnew.py), each calling ns.AddWhatsNew.

local entries = {} -- newest first
local popup, window

-- "1.5.0-beta1" -> { 1, 5, 0 }, "beta1"
local function VersionParts(version)
    local base, suffix = string.match(version or "", "^([^-]*)%-?(.*)$")
    local parts = {}
    for number in string.gmatch(base or "", "%d+") do
        table.insert(parts, tonumber(number))
    end
    return parts, suffix or ""
end

-- Where a suffix stands against its release: a test build ("beta2") before it, a build after it
-- ("3-gabc", as git describes one) after it; then by its letters and its number
local function SuffixKey(suffix)
    if suffix == "" then
        return 1, "", 0
    end
    local letters, number = string.match(suffix, "^(%a*)(%d*)")
    if letters == "" then
        return 2, "", tonumber(number) or 0
    end
    return 0, string.lower(letters), tonumber(number) or 0
end

-- a is newer than b; a test build ("1.5.0-beta1") comes before its release ("1.5.0")
local function Newer(a, b)
    local pa, sa = VersionParts(a)
    local pb, sb = VersionParts(b)
    for index = 1, math.max(#pa, #pb) do
        local x, y = pa[index] or 0, pb[index] or 0
        if x ~= y then
            return x > y
        end
    end
    local ka, la, na = SuffixKey(sa)
    local kb, lb, nb = SuffixKey(sb)
    if ka ~= kb then
        return ka > kb
    end
    if la ~= lb then
        return la > lb
    end
    return na > nb
end
ns.VersionNewer = Newer

function ns.AddWhatsNew(entry)
    entry.html = string.gsub(entry.html or "", "%%ADDON%%", addonName)
    table.insert(entries, entry)
    table.sort(entries, function(a, b) return Newer(a.version, b.version) end)
end

function ns.WhatsNewEntries()
    return entries
end

-- The version the TOC says
function ns.AddonVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(addonName, "Version") or "?"
end

local function EntryFor(version)
    for _, entry in ipairs(entries) do
        if entry.version == version then
            return entry
        end
    end
    return nil
end

-- The window with all versions --------------------------------------------------------------

local WINDOW_WIDTH, WINDOW_HEIGHT = 700, 480
local NOTES_FALLBACK_HEIGHT = 2000 -- where SimpleHTML cannot say how tall its content is
local LIST_WIDTH = 96
local TEXT_WIDTH = WINDOW_WIDTH - LIST_WIDTH - 76

local function ShowVersion(version)
    local entry = EntryFor(version) or entries[1]
    if not entry then
        return
    end
    window.selected = entry.version
    for _, button in ipairs(window.versionButtons) do
        local selected = button.version == entry.version
        button:SetText(selected and ("|cffffffff" .. button.version .. "|r") or button.version)
        button.marker:SetShown(selected)
    end
    window.title:SetText("Charades " .. entry.version)
    window.html:SetText(entry.html)
    -- As tall as the notes, so short ones do not scroll into empty space
    local height = window.html.GetContentHeight and window.html:GetContentHeight()
    window.html:SetHeight(type(height) == "number" and height > 0 and height + 8 or NOTES_FALLBACK_HEIGHT)
    window.scroll:SetVerticalScroll(0)
end

local function CreateWindow()
    window = CreateFrame("Frame", "CharadesWhatsNew", UIParent, "BackdropTemplate")
    window:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving)
    window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:Hide()
    table.insert(UISpecialFrames, "CharadesWhatsNew")

    local logo = window:CreateTexture(nil, "ARTWORK")
    logo:SetSize(22, 22)
    logo:SetPoint("TOPLEFT", 14, -11)
    logo:SetTexture(ns.ICON)
    local heading = window:CreateFontString(nil, "OVERLAY")
    heading:SetFontObject(ns.fonts.title)
    heading:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    heading:SetText("What's new")

    window.title = window:CreateFontString(nil, "OVERLAY")
    window.title:SetFontObject(ns.fonts.header)
    window.title:SetPoint("TOPLEFT", LIST_WIDTH + 44, -18)

    local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    -- Versions on the left, newest first, scrolling once there are many
    local list = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    list.scrollBarHideable = true -- no scroll bar while every version fits
    list:SetPoint("TOPLEFT", 16, -46)
    list:SetPoint("BOTTOMLEFT", 16, 16)
    list:SetWidth(LIST_WIDTH + 4)
    local listChild = CreateFrame("Frame", nil, list)
    listChild:SetSize(LIST_WIDTH + 4, math.max(1, #entries * 26))
    list:SetScrollChild(listChild)
    window.list = list
    window.versionButtons = {}
    for index, entry in ipairs(entries) do
        local button = ns.CreateThemedButton(listChild, entry.version, LIST_WIDTH, function(self)
            ShowVersion(self.version)
        end)
        button.version = entry.version
        button:SetPoint("TOPLEFT", 4, -(index - 1) * 26)
        button.marker = button:CreateTexture(nil, "OVERLAY")
        button.marker:SetColorTexture(0.35, 0.65, 1, 1)
        button.marker:SetPoint("TOPLEFT", 0, 0)
        button.marker:SetPoint("BOTTOMLEFT", 0, 0)
        button.marker:SetWidth(3)
        button.marker:Hide()
        window.versionButtons[index] = button
    end

    -- The notes on the right, scrolling
    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", LIST_WIDTH + 44, -46)
    scroll:SetPoint("BOTTOMRIGHT", -32, 16)
    window.scroll = scroll
    local html = CreateFrame("SimpleHTML", nil, scroll)
    html:SetWidth(TEXT_WIDTH)
    html:SetHeight(600)
    html:SetFontObject("p", ns.fonts.small)
    html:SetFontObject("h1", ns.fonts.title)
    html:SetFontObject("h2", ns.fonts.gold)
    html:SetFontObject("h3", ns.fonts.header)
    html:SetSpacing("p", 3)
    html:SetSpacing("h2", 6)
    scroll:SetScrollChild(html)
    window.html = html

    local function Skin()
        ns.SkinPanel(window)
    end
    Skin()
    ns.OnThemeChanged(Skin)
end

function ns.ShowWhatsNewWindow(version)
    if not window then
        CreateWindow()
    end
    if popup then
        popup:Hide()
    end
    window:Show()
    ShowVersion(version or (entries[1] and entries[1].version))
end

-- The options: a What's new button next to Close ---------------------------------------------
-- One button, shown while a Charades page is shown. It sits in the settings panel's bottom bar
-- next to its Close button; a client without that bar gets it in the page's lower right corner.

local optionsButton
local optionsPages = {}

local function OptionsButton()
    if optionsButton then
        return optionsButton
    end
    local panel = SettingsPanel
    local close = panel and panel.CloseButton
    optionsButton = CreateFrame("Button", "CharadesWhatsNewOptionsButton", close and panel or UIParent, "UIPanelButtonTemplate")
    optionsButton:SetSize(110, 22)
    optionsButton:SetText("What's new")
    optionsButton:SetScript("OnClick", function() ns.ShowWhatsNewWindow() end)
    if close then
        optionsButton:SetPoint("RIGHT", close, "LEFT", -6, 0)
        optionsButton:SetFrameLevel(close:GetFrameLevel())
        -- Closing the options hides it for good; the next Charades page shows it again
        panel:HookScript("OnHide", function() optionsButton:Hide() end)
    end
    optionsButton:Hide()
    return optionsButton
end

function ns.AddWhatsNewToOptions(page)
    page:HookScript("OnShow", function(self)
        local button = OptionsButton()
        if not (SettingsPanel and SettingsPanel.CloseButton) then
            button:SetParent(self)
            button:ClearAllPoints()
            button:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -12, 10)
            button:SetFrameLevel(self:GetFrameLevel() + 10)
        end
        button:Show()
    end)
    -- Gone once no Charades page shows (switching between them keeps it)
    page:HookScript("OnHide", function()
        for _, other in ipairs(optionsPages) do
            if other.IsVisible and other:IsVisible() then
                return
            end
        end
        if optionsButton then
            optionsButton:Hide()
        end
    end)
    table.insert(optionsPages, page)
end

-- The small popup ---------------------------------------------------------------------------

local POPUP_WIDTH = 340

local function CreatePopup()
    popup = CreateFrame("Frame", "CharadesWhatsNewPopup", UIParent, "BackdropTemplate")
    popup:SetWidth(POPUP_WIDTH)
    -- At the left edge, halfway down: out of the way of the chat below and the unit frames
    -- above, on any screen size and UI scale; never off the screen
    popup:SetPoint("LEFT", UIParent, "LEFT", 24, 0)
    popup:SetClampedToScreen(true)
    popup:SetFrameStrata("DIALOG")
    popup:EnableMouse(true)
    popup:Hide()
    table.insert(UISpecialFrames, "CharadesWhatsNewPopup")

    popup.logo = popup:CreateTexture(nil, "ARTWORK")
    popup.logo:SetSize(20, 20)
    popup.logo:SetPoint("TOPLEFT", 14, -11)
    popup.logo:SetTexture(ns.ICON)
    popup.title = popup:CreateFontString(nil, "OVERLAY")
    popup.title:SetFontObject(ns.fonts.gold)
    popup.title:SetPoint("LEFT", popup.logo, "RIGHT", 6, 0)
    popup.title:SetPoint("RIGHT", popup, "RIGHT", -16, 0)
    popup.title:SetJustifyH("LEFT")

    popup.text = popup:CreateFontString(nil, "OVERLAY")
    -- Light grey, so **bold** (white) stands out
    popup.text:SetFontObject(ns.fonts.header)
    popup.text:SetPoint("TOPLEFT", popup.logo, "BOTTOMLEFT", 2, -8)
    popup.text:SetWidth(POPUP_WIDTH - 32)
    popup.text:SetJustifyH("LEFT")
    popup.text:SetSpacing(4)

    popup.ok = ns.CreateThemedButton(popup, "OK", 80, function() popup:Hide() end)
    popup.ok:SetPoint("BOTTOMRIGHT", -14, 12)
    popup.more = ns.CreateThemedButton(popup, "Show more", 110, function()
        if popup.onMore then
            popup.onMore()
        end
    end)
    popup.more:SetPoint("RIGHT", popup.ok, "LEFT", -8, 0)

    local function Skin()
        ns.SkinPanel(popup)
    end
    Skin()
    ns.OnThemeChanged(Skin)
end

local function ShowPopup(title, lines, moreText, onMore)
    if not popup then
        CreatePopup()
    end
    popup.title:SetText(title)
    local text = {}
    for _, line in ipairs(lines) do
        table.insert(text, "\226\128\162 " .. line) -- a bullet (UTF-8)
    end
    popup.text:SetText(table.concat(text, "\n"))
    popup.more:SetText(moreText)
    popup.onMore = onMore
    local height = popup.text.GetStringHeight and popup.text:GetStringHeight()
    popup:SetHeight(14 + 16 + 10 + (type(height) == "number" and height or #lines * 18) + 16 + 34)
    popup:Show()
end

-- What is new in this version, in a few lines (nothing for a version without notes)
function ns.ShowWhatsNewPopup()
    local entry = EntryFor(ns.AddonVersion())
    if not entry then
        return
    end
    ShowPopup("Charades " .. entry.version .. ": what's new", entry.summary, "Show more", function()
        ns.ShowWhatsNewWindow(entry.version)
    end)
end

local WELCOME = {
    "Left-click the minimap button for a quick menu, right-click (or /charades) for the window.",
    "Bind a key for the wheel: Options > AddOns > Charades > Key Bindings.",
    "Add your own actions in Options > AddOns > Charades.",
}

function ns.ShowWelcomePopup()
    ns.db.welcomePending = nil
    ShowPopup("Welcome to Charades " .. ns.AddonVersion(), WELCOME, "Options", function()
        popup:Hide()
        ns.OpenEditor()
    end)
end

-- On login: the welcome after a new install, the popup once after an update ------------------
-- A few seconds after entering the world, never in combat; the version counts as seen once the
-- popup was shown, so a quick /reload or logout does not lose it.

local pending

local function ShowPending()
    if not pending or InCombatLockdown() then
        return -- out of combat (PLAYER_REGEN_ENABLED) it is tried again
    end
    local show = pending
    pending = nil
    show()
    local version = ns.AddonVersion()
    local seen = ns.db.lastSeenVersion
    -- Never back to an older version: going back and forth does not show it twice
    if not seen or Newer(version, seen) then
        ns.db.lastSeenVersion = version
    end
end

function ns.InitWhatsNew()
    local version = ns.AddonVersion()
    local seen = ns.db.lastSeenVersion
    pending = nil
    -- A new install keeps its welcome until it was shown (a quick /reload does not turn it into news)
    if ns.freshInstall then
        ns.db.welcomePending = true
    end
    if ns.db.welcomePending then
        pending = ns.ShowWelcomePopup
    elseif ns.db.showWhatsNew ~= false and (seen == nil or Newer(version, seen)) and EntryFor(version) then
        pending = ns.ShowWhatsNewPopup
    end
    if not pending then
        return
    end
    if not ns.whatsNewEvents then
        ns.whatsNewEvents = CreateFrame("Frame", "CharadesWhatsNewEvents")
        ns.whatsNewEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
        ns.whatsNewEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
        ns.whatsNewEvents:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_ENTERING_WORLD" then
                C_Timer.After(4, ShowPending)
            else
                ShowPending()
            end
        end)
    end
end
