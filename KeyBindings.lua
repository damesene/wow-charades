local _, ns = ...

-- "Key Bindings" page under Options > AddOns > Charades: set the addon's bindings
-- without going to the game's Keybindings screen. Uses the same bindings, so both stay in sync.

local ROW_HEIGHT = 28
local LABEL_WIDTH = 240
local BUTTON_WIDTH = 150
local BUTTON_GAP = 8
local FIRST_ROW_Y = -96 -- below the hint and the column headers
-- Two keys per action, like the game's Keybindings screen: Key 1 and Key 2
local SLOTS = 2

local IGNORED_KEYS = {
    LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true,
    LALT = true, RALT = true, LMETA = true, RMETA = true, UNKNOWN = true,
}

local MOUSE_BUTTONS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local page
local rows = {}
local capturing -- the key button (one slot of a row) waiting for a key
local catcher -- full-screen frame that receives the key press

local function Actions()
    local list = {
        { command = "CHARADES_TOGGLE" },
        { command = "CHARADES_WHEEL" },
        { command = "CHARADES_CONTINUE" },
        { command = "CHARADES_CANCEL" },
    }
    for index = 1, ns.FAVORITE_BINDINGS do
        table.insert(list, { command = "CHARADES_FAV" .. index })
    end
    return list
end

local function BindingName(command)
    return _G["BINDING_NAME_" .. command] or command
end

local function KeyText(key)
    if GetBindingText then
        return GetBindingText(key)
    end
    return key
end

local function SetStatus(message, isError)
    if not page then
        return
    end
    page.status:SetText(message or "")
    if isError then
        page.status:SetTextColor(1, 0.35, 0.35)
    else
        page.status:SetTextColor(0.5, 1, 0.5)
    end
end

-- The modifiers held now: the keyboard's, and the gamepad buttons the game uses as them (which
-- the game does not report while a capture frame takes the gamepad, see Gamepad.lua)
local function ModifierPrefix()
    local G = ns.Gamepad
    local prefix = ""
    if IsAltKeyDown() or G.ModifierHeld("ALT") then
        prefix = prefix .. "ALT-"
    end
    if IsControlKeyDown() or G.ModifierHeld("CTRL") then
        prefix = prefix .. "CTRL-"
    end
    if IsShiftKeyDown() or G.ModifierHeld("SHIFT") then
        prefix = prefix .. "SHIFT-"
    end
    if IsMetaKeyDown and IsMetaKeyDown() then
        prefix = prefix .. "META-"
    end
    return prefix
end

-- The keys of command by slot (Key 1, Key 2). The game does not always list an action's keys in
-- the order they were bound, so the page remembers which key it put in which slot (Key 2 may be
-- set with Key 1 empty); a key bound elsewhere (the game's Keybindings screen) fills the first
-- free slot.
local function SlotKeys(command)
    local bound = { GetBindingKey(command) }
    local remembered = ns.db and ns.db.keySlots and ns.db.keySlots[command] or {}
    local slots = {}
    for slot = 1, SLOTS do
        for index, key in ipairs(bound) do
            if key == remembered[slot] then
                slots[slot] = key
                table.remove(bound, index)
                break
            end
        end
    end
    for slot = 1, SLOTS do
        if not slots[slot] then
            slots[slot] = table.remove(bound, 1)
        end
    end
    return slots
end

local function RememberSlots(command, slots)
    ns.db.keySlots = ns.db.keySlots or {}
    ns.db.keySlots[command] = { slots[1], slots[2] }
end

local function RefreshRows()
    if not page then
        return
    end
    ns.UpdateBindingNames()
    for _, row in ipairs(rows) do
        row.label:SetText(BindingName(row.command))
        local keys = SlotKeys(row.command)
        for slot, button in ipairs(row.buttons) do
            if capturing == button then
                button:SetText("Waiting for a key...")
            elseif keys[slot] then
                button:SetText(KeyText(keys[slot]))
            else
                button:SetText("|cff888888Not bound|r")
            end
        end
    end
end

local function StopCapture()
    capturing = nil
    if catcher then
        catcher:Hide()
    end
    RefreshRows()
end

-- Binds keys to command in this order (Key 1 first), after clearing its old ones: the game
-- lists an action's keys in the order they were bound
local function BindInOrder(command, keys)
    for _, key in ipairs({ GetBindingKey(command) }) do
        SetBinding(key)
    end
    for _, key in ipairs(keys) do
        SetBinding(key, command)
    end
end

local function Save()
    SaveBindings(GetCurrentBindingSet())
end

-- The key in one slot changes; the other slot keeps its key
local function ApplyKey(command, slot, key)
    if InCombatLockdown() then
        SetStatus("Key bindings cannot be changed in combat.", true)
        StopCapture()
        return
    end
    local previous = GetBindingAction(key)
    local keys = SlotKeys(command)
    if keys[slot] == key then
        StopCapture()
        return
    end
    -- Already in the other slot: it moves here (so the action keeps it once)
    for other = 1, SLOTS do
        if other ~= slot and keys[other] == key then
            keys[other] = nil
        end
    end
    keys[slot] = key
    local ordered = {}
    for index = 1, SLOTS do
        if keys[index] then
            table.insert(ordered, keys[index])
        end
    end
    -- The key leaves the action it had before (SetBinding takes it over)
    BindInOrder(command, ordered)
    RememberSlots(command, keys)
    Save()
    if previous and previous ~= "" and previous ~= command then
        SetStatus(KeyText(key) .. " was bound to \"" .. BindingName(previous) .. "\"; it now belongs to \"" .. BindingName(command) .. "\".")
    else
        SetStatus(KeyText(key) .. " bound to \"" .. BindingName(command) .. "\".")
    end
    StopCapture()
end

-- Only this slot's key; the other stays in its slot
local function RemoveSlot(command, slot)
    local keys = SlotKeys(command)
    local key = keys[slot]
    if key then
        SetBinding(key)
        keys[slot] = nil
        RememberSlots(command, keys)
        Save()
        SetStatus(KeyText(key) .. " removed from \"" .. BindingName(command) .. "\".")
    end
    RefreshRows()
    return key
end

-- For the Gamepad page, which sets the wheel's gamepad button (or pair) too: the slot of the
-- action's gamepad key, else a free one, else Key 2. Returns what the Key Bindings page says.
local function GamepadSlot(command)
    local keys = SlotKeys(command)
    for slot = 1, SLOTS do
        if keys[slot] and ns.Gamepad.PadButton(keys[slot]) then
            return slot, keys[slot]
        end
    end
    for slot = 1, SLOTS do
        if not keys[slot] then
            return slot
        end
    end
    return SLOTS
end

-- (The page's last message is cleared first: when nothing changes, it says nothing new.)
function ns.BindGamepadKey(command, key)
    if page then
        page.status:SetText("")
    end
    ApplyKey(command, (GamepadSlot(command)), key)
    return page and page.status:GetText() or ""
end

-- The action's gamepad key (the one the Gamepad page shows), or nil
function ns.GamepadKeyOf(command)
    local _, key = GamepadSlot(command)
    return key
end

-- Takes the action's gamepad key away; returns what the Key Bindings page says
function ns.UnbindGamepadKey(command)
    local slot, key = GamepadSlot(command)
    if page then
        page.status:SetText("")
    end
    if key and not InCombatLockdown() then
        RemoveSlot(command, slot)
    end
    return page and page.status:GetText() or ""
end

ns.ModifierPrefix = ModifierPrefix

-- The capture happens on a separate top-level frame: inside the Options panel the key
-- presses are taken by the panel itself (or a focused edit box) and never reach a row button.
local function CreateCatcher()
    catcher = CreateFrame("Button", "CharadesKeyCatcher", UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:EnableMouse(true)
    catcher:EnableMouseWheel(true)
    catcher:EnableKeyboard(true)
    catcher:RegisterForClicks("AnyUp")
    catcher:Hide()

    local shade = catcher:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.45)

    local box = CreateFrame("Frame", nil, catcher, "BackdropTemplate")
    box:SetSize(420, 110)
    box:SetPoint("CENTER")
    ns.ApplyDialogBackdrop(box)

    catcher.title = box:CreateFontString(nil, "OVERLAY")
    catcher.title:SetFontObject(ns.fonts.title)
    catcher.title:SetPoint("TOP", 0, -20)

    catcher.hint = box:CreateFontString(nil, "OVERLAY")
    catcher.hint:SetFontObject(ns.fonts.buttonHighlight)
    catcher.hint:SetPoint("TOP", 0, -50)
    catcher.hint:SetWidth(380)

    -- A gamepad button the game's gamepad options use as Shift, Ctrl or Alt never reaches a
    -- binding alone: the page says so and waits for the button pressed with it
    local function ModifierHeld(button)
        for _, modifier in ipairs({ "SHIFT", "CTRL", "ALT" }) do
            if ns.Gamepad.ModifierButton(modifier) == button then
                catcher.hint:SetText(ns.Gamepad.ButtonName(button) .. " is " .. string.sub(modifier, 1, 1) .. string.lower(string.sub(modifier, 2))
                    .. " for the gamepad (Gamepad page): it is not bound alone.\nKeep holding it and press another button.")
                return true
            end
        end
        return false
    end

    catcher:SetScript("OnKeyDown", function(self, key)
        if not capturing then
            return
        end
        if key == "ESCAPE" then
            StopCapture()
            return
        end
        -- Some clients send gamepad buttons as keys: noted like the gamepad's own events
        if ns.Gamepad.PadButton(key) == key then
            ns.Gamepad.NoteButton(key, true)
        end
        if IGNORED_KEYS[key] or ModifierHeld(key) then
            return
        end
        ApplyKey(capturing.command, capturing.slot, ModifierPrefix() .. key)
    end)
    -- A gamepad button binds like a key (the game names them PAD1, PADRTRIGGER, ...)
    if catcher.EnableGamePadButton then
        catcher:EnableGamePadButton(true)
        catcher:SetScript("OnGamePadButtonDown", function(self, button)
            ns.Gamepad.NoteButton(button, true)
            -- A gamepad button set as Shift, Ctrl or Alt waits for the button it modifies
            if capturing and not ModifierHeld(button) then
                ApplyKey(capturing.command, capturing.slot, ModifierPrefix() .. button)
            end
        end)
        catcher:SetScript("OnGamePadButtonUp", function(self, button)
            ns.Gamepad.NoteButton(button, false)
        end)
        -- Presses before the frame showed never reached it: start from nothing held
        catcher:SetScript("OnShow", ns.Gamepad.ForgetButtons)
    end
    catcher:SetScript("OnMouseDown", function(self, mouseButton)
        if not capturing then
            return
        end
        if MOUSE_BUTTONS[mouseButton] then
            ApplyKey(capturing.command, capturing.slot, ModifierPrefix() .. MOUSE_BUTTONS[mouseButton])
        else
            StopCapture()
        end
    end)
    catcher:SetScript("OnMouseWheel", function(self, delta)
        if capturing then
            ApplyKey(capturing.command, capturing.slot, ModifierPrefix() .. (delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"))
        end
    end)
end

local function StartCapture(button)
    if InCombatLockdown() then
        SetStatus("Key bindings cannot be changed in combat.", true)
        return
    end
    if not catcher then
        CreateCatcher()
    end
    -- A focused edit box would swallow the key press
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus then
        focus:ClearFocus()
    end
    capturing = button
    catcher.title:SetText(BindingName(button.command) .. " (Key " .. button.slot .. ")")
    catcher.hint:SetText("Press a key, key combination or gamepad button.\nEsc or a left/right click cancels.")
    catcher:Show()
    catcher:SetPropagateKeyboardInput(false)
    SetStatus("")
    RefreshRows()
end

local function CreateKeyButton(row, slot, y)
    local command = row.command
    local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    button:SetSize(BUTTON_WIDTH, 22)
    button:SetPoint("TOPLEFT", 16 + LABEL_WIDTH + 10 + (slot - 1) * (BUTTON_WIDTH + BUTTON_GAP), y)
    button:SetNormalFontObject(ns.fonts.button)
    button:SetHighlightFontObject(ns.fonts.buttonHighlight)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(self, mouseButton)
        if capturing == self then
            -- A left or right click while waiting cancels
            StopCapture()
            return
        end
        if mouseButton == "RightButton" then
            if InCombatLockdown() then
                SetStatus("Key bindings cannot be changed in combat.", true)
                return
            end
            RemoveSlot(command, slot)
            return
        end
        StartCapture(self)
    end)
    button.command = command
    button.slot = slot
    ns.AddTooltip(button, BindingName(command) .. " (Key " .. slot .. ")", {
        "Left-click, then press a key or key combination",
        "Right-click: remove this key",
        "Also works with the middle and side mouse buttons.",
    })
    return button
end

local function CreateRow(index, command)
    local row = { command = command, buttons = {} }
    local y = FIRST_ROW_Y - (index - 1) * ROW_HEIGHT

    row.label = page:CreateFontString(nil, "OVERLAY")
    row.label:SetFontObject(ns.fonts.buttonHighlight)
    row.label:SetPoint("TOPLEFT", 16, y - 4)
    row.label:SetWidth(LABEL_WIDTH)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)

    for slot = 1, SLOTS do
        row.buttons[slot] = CreateKeyButton(row, slot, y)
    end
    -- The first slot, for code that wants one button per row
    row.button = row.buttons[1]
    return row
end

function ns.CreateKeyBindingsPage(parentCategory)
    page = CreateFrame("Frame", "CharadesKeyBindings")
    page:Hide()

    local title = page:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(ns.fonts.title)
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetText("Charades: Key Bindings")

    local hint = page:CreateFontString(nil, "OVERLAY")
    hint:SetFontObject(ns.fonts.small)
    hint:SetPoint("TOPLEFT", 16, -40)
    hint:SetWidth(LABEL_WIDTH + 10 + SLOTS * BUTTON_WIDTH + (SLOTS - 1) * BUTTON_GAP)
    hint:SetJustifyH("LEFT")
    hint:SetText("These are the same bindings as in Options > Keybindings > AddOns > Charades. Favorite numbers follow the order of your favorites.")

    -- Column headers over the two key buttons, as in the game's Keybindings screen
    for slot = 1, SLOTS do
        local header = page:CreateFontString(nil, "OVERLAY")
        header:SetFontObject(ns.fonts.gold)
        header:SetPoint("TOPLEFT", 16 + LABEL_WIDTH + 10 + (slot - 1) * (BUTTON_WIDTH + BUTTON_GAP), FIRST_ROW_Y + 18)
        header:SetWidth(BUTTON_WIDTH)
        header:SetJustifyH("CENTER")
        header:SetText("Key " .. slot)
    end
    local actionHeader = page:CreateFontString(nil, "OVERLAY")
    actionHeader:SetFontObject(ns.fonts.gold)
    actionHeader:SetPoint("TOPLEFT", 16, FIRST_ROW_Y + 18)
    actionHeader:SetText("Action")

    for index, action in ipairs(Actions()) do
        rows[index] = CreateRow(index, action.command)
    end

    page.status = page:CreateFontString(nil, "OVERLAY")
    page.status:SetFontObject(ns.fonts.small)
    page.status:SetPoint("TOPLEFT", 16, FIRST_ROW_Y - #rows * ROW_HEIGHT - 8)


    page:SetScript("OnShow", function(self)
        SetStatus("")
        self:RegisterEvent("UPDATE_BINDINGS")
        RefreshRows()
    end)
    page:SetScript("OnHide", function(self)
        self:UnregisterEvent("UPDATE_BINDINGS")
        StopCapture()
    end)
    page:SetScript("OnEvent", RefreshRows)

    ns.AddWhatsNewToOptions(page)
    if Settings.RegisterCanvasLayoutSubcategory then
        Settings.RegisterCanvasLayoutSubcategory(parentCategory, page, "Key Bindings")
    else
        local category = Settings.RegisterCanvasLayoutCategory(page, "Charades Key Bindings")
        Settings.RegisterAddOnCategory(category)
    end
end
