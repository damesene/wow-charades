local addonName, ns = ...

BINDING_HEADER_CHARADES = "Charades"
BINDING_NAME_CHARADES_TOGGLE = "Open/close menu"
BINDING_NAME_CHARADES_WHEEL = "Wheel (hold, point, release)"
BINDING_NAME_CHARADES_CONTINUE = "Continue the sequence (send the waiting step)"
BINDING_NAME_CHARADES_CANCEL = "Cancel the sequence"
for index = 1, ns.FAVORITE_BINDINGS do
    _G["BINDING_NAME_CHARADES_FAV" .. index] = "Favorite " .. index
end

local minimapButton

function Charades_Toggle()
    if ns.panel then
        ns.panel:SetShown(not ns.panel:IsShown())
    end
end

local function UpdateMinimapButtonPosition()
    local angle = math.rad(ns.db.minimapAngle)
    local radius = (Minimap:GetWidth() / 2) + 10
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function OnMinimapDragUpdate()
    local centerX, centerY = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    cursorX, cursorY = cursorX / scale, cursorY / scale
    ns.db.minimapAngle = math.deg(math.atan2(cursorY - centerY, cursorX - centerX))
    UpdateMinimapButtonPosition()
end

-- The minimap button and a broker display do the same on a click, and say so in their tooltip
local function OnLauncherClick(anchor, mouseButton)
    if mouseButton == "RightButton" then
        ns.CloseMinimapMenu()
        Charades_Toggle()
    else
        ns.ToggleMinimapMenu(anchor)
    end
end

local function AddClickHelp(tooltip)
    tooltip:AddLine("|cff66b3ffLeft-click|r open the quick menu", 1, 1, 1)
    tooltip:AddLine("|cff66b3ffRight-click|r open the Charades window", 1, 1, 1)
end

local function CreateMinimapButton()
    local button = CreateFrame("Button", "CharadesMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.ICON)
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", OnLauncherClick)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", OnMinimapDragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    -- Same style as other minimap buttons: gold title, blue mouse button, plain description
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Charades", 1, 0.82, 0)
        AddClickHelp(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)

    return button
end

-- Broker displays (Titan Panel, ChocolateBar, Bazooka, ...) bring LibDataBroker with them: Charades
-- shows in them through theirs, as a launcher like the minimap button. Without a display there is
-- nothing to show it in, so Charades brings no library of its own.
local brokerObject
local function RegisterWithBroker()
    local broker = not brokerObject and LibStub and LibStub("LibDataBroker-1.1", true)
    if not broker then
        return
    end
    brokerObject = broker:NewDataObject("Charades", {
        type = "launcher",
        label = "Charades",
        icon = ns.ICON,
        iconCoords = { 0.05, 0.95, 0.05, 0.95 },
        OnClick = OnLauncherClick,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Charades", 1, 0.82, 0)
            AddClickHelp(tooltip)
        end,
    })
end

function ns.ApplyMinimapVisibility()
    if minimapButton then
        minimapButton:SetShown(not ns.db.hideMinimapButton)
    end
end

local function HandleSlashCommand(input)
    local command = string.lower(strtrim(input or ""))

    if command == "options" or command == "config" then
        ns.OpenEditor()
    elseif command == "minimap" then
        ns.db.hideMinimapButton = not ns.db.hideMinimapButton
        ns.ApplyMinimapVisibility()
        ns.RefreshAll()
        ns.Print(ns.db.hideMinimapButton and "minimap button hidden." or "minimap button shown.")
    elseif command == "autohide" then
        ns.db.hideAfterUse = not ns.db.hideAfterUse
        ns.RefreshAll()
        ns.Print(ns.db.hideAfterUse and "menu hides after use." or "menu stays open after use.")
    elseif command == "wheel" then
        ns.ArrangeWheel()
    elseif command == "anim" or string.find(command, "^anim%s") then
        -- For checking the emote animations on the Edit action window's model
        local id = tonumber(string.match(command, "^anim%s+(%d+)$"))
        if id then
            ns.PlayModelAnimation(id)
        else
            ns.Print("/charades anim <animation number>, for example /charades anim 69 (dance)")
        end
    elseif command == "actions" or command == "action" then
        -- The Edit action window on its own: the guide and a place to try an action
        ns.ShowActionEditor("", nil, { keepOpen = true })
    elseif command == "whatsnew" or command == "news" then
        ns.ShowWhatsNewWindow()
    elseif command == "reset-whatsnew" then
        -- For trying it out: the popup shows again at the next login or /reload
        ns.db.lastSeenVersion = nil
        ns.Print("the What's new popup shows again after /reload (unless it is turned off on the General page).")
    elseif command == "open" or string.find(command, "^open%s") then
        -- A game window, as the Shortcuts category opens them (in combat too, where allowed)
        local window = string.match(command, "^open%s+(%S+)$")
        if window then
            ns.Shortcuts.Open(window)
        else
            ns.Print(ns.Shortcuts.ListText())
        end
    elseif command == "gamepad debug" then
        ns.Gamepad.SetDebug(not ns.Gamepad.debug)
        ns.Print(ns.Gamepad.debug and "gamepad debug on: the wheel's buttons and clicks show in chat (/charades gamepad debug again to stop)."
            or "gamepad debug off.")
    elseif command == "gamepad twins" then
        -- The combat way of keeping the wheel's stick from the camera and the character, tried
        -- out of combat (Gamepad.lua, Twins)
        ns.Gamepad.twinsForced = not ns.Gamepad.twinsForced
        ns.Print(ns.Gamepad.twinsForced and "gamepad: the wheel keeps its stick the combat way now, out of combat too (/charades gamepad twins again to stop)."
            or "gamepad: out of combat the wheel keeps its stick the usual way again.")
    elseif command == "gamepad" then
        -- What the game reports about the gamepad, for finding out why the wheel does not follow it
        for _, line in ipairs(ns.Gamepad.Describe()) do
            ns.Print(line)
        end
    elseif command == "chattest" or string.find(command, "^chattest%s") then
        -- Which chat types this client sends without a key press (Channels.lua)
        ns.Channels.Test(string.match(strtrim(input or ""), "^%S+%s*(.-)$"))
    elseif command == "export" then
        ns.ShowExport()
    elseif command == "import" then
        ns.ShowImport()
    elseif command == "help" then
        ns.Print("/charades (menu), /charades options, /charades export, /charades import, /charades wheel (arrange the wheel), /charades actions (how to write actions), /charades anim <number> (an animation on the model there), /charades open <window> (map, bags, ...), /charades whatsnew, /charades gamepad (what the game reports about the gamepad), /charades chattest (which chat goes out without a key press), /charades minimap, /charades autohide")
    else
        Charades_Toggle()
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, loadedAddon)
    -- (it stays registered: a broker display may load after Charades)
    if loadedAddon ~= addonName then
        if ns.db then
            RegisterWithBroker()
        end
        return
    end

    ns.InitDatabase()
    ns.CreateFonts()
    ns.CreatePanel()
    ns.CreateSecureButtons()
    ns.CreateWheel()
    ns.CreateSequencePanel()
    ns.CreateEditor()
    ns.UpdateBindingNames()
    ns.InitWhatsNew()

    minimapButton = CreateMinimapButton()
    UpdateMinimapButtonPosition()
    ns.ApplyMinimapVisibility()
    RegisterWithBroker()

    SLASH_CHARADES1 = "/charades"
    SlashCmdList.CHARADES = HandleSlashCommand
end)
