local _, ns = ...

ns.ICON = "Interface\\AddOns\\Charades\\Icons\\charades"
-- Arial Narrow ships with the client and covers Czech diacritics
ns.FONT_PATH = "Fonts\\ARIALN.TTF"
ns.STAR_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
ns.FAVORITE_BINDINGS = 10
ns.RECENT_MAX = 20
ns.RECENT_ICON = "@history"
ns.DATA_VERSION = 11
-- The longest action in characters: 500 typed in 1.1, with room for the "\\" 1.1 actions get
-- (ns.EscapeOldAction)
ns.MAX_ACTION = 750

-- How many characters (not bytes) text has
function ns.CharacterCount(text)
    return select(2, string.gsub(text, "[^\128-\191]", ""))
end

-- text cut to at most count characters, never in the middle of one. A character is what
-- ns.CharacterCount counts: a byte that is not \128-\191 with the \128-\191 bytes after it.
-- Broken text (long runs of \128-\191) is also cut to 4 bytes a character.
function ns.CutText(text, count)
    local most = count * 4
    local _, stray = string.find(text, "^[\128-\191]*")
    if stray >= most then
        return string.sub(text, 1, most)
    end
    local index, seen = stray + 1, 0
    while index <= #text and seen < count do
        local _, last = string.find(text, "^[^\128-\191][\128-\191]*", index)
        if last > most then
            break -- a character that would go past the byte limit stays out whole
        end
        index = last + 1
        seen = seen + 1
    end
    return string.sub(text, 1, index - 1)
end

local SETTING_DEFAULTS = {
    minimapAngle = 200,
    hideMinimapButton = false,
    hideAfterUse = false,
    showIcons = true,
    theme = "MODERN", -- look of the wheel and the sequence panel: CLASSIC, BLIZZARD or MODERN (Themes.lua)
    wheelStyle = "RING", -- the wheel's shape: RING (a round wheel, WheelRing.lua) or BOXES (boxes around a ring)
    wheelCategorySlots = 12, -- the ring's category places: 2 to 12 (the most it shows, with Favorites and Recent), or "AUTO" (as many as the categories)
    panelView = "mine", -- "mine" or "all"
    wheelRightClickCancels = false, -- the right button in the wheel: false Back (General page "Right button"), true closes the wheel
    wheelConfirmClick = false,
    wheelPick = "PLACE", -- what picks in the wheel: PLACE (where the cursor is; past the categories its direction) or DIRECTION (only its direction, the gamepad's rules)
    wheelModifierIcons = true, -- off: holding the modifier in the wheel does nothing
    wheelModifier = "SHIFT", -- held in the open wheel for Arrange and Options: SHIFT, CTRL or ALT
    wheelShowFavorites = true, -- off: no Favorites in the wheel, its place is free for a category
    wheelOpenFavorites = true, -- off: the wheel opens with the cursor in its middle, nothing open
    guideAnimatedOnly = false, -- the Emotes tab of the Edit action window: only emotes with an animation
    wheelScale = 1, -- the wheel size, 0.85 to 1.5: the ring (or the spacing of the boxes); icons and text keep their size
    wheelTextScale = 1, -- the size of the wheel's text and icons, 0.8 to 1.5 (they never run out of their place)
    animatedOnly = true,
    showRecent = false,
    sequencePanel = "NEEDED", -- NEEDED (when an action has a step that waits for you), ALWAYS or RUNNING
    sequenceSound = true, -- a soft click when a step starts waiting for you
    recentCount = 8,
    showWhatsNew = true, -- the small What's new popup once after an update (WhatsNew.lua)
    gamepadStick = "RIGHT", -- the stick that points in the wheel: LEFT or RIGHT (Gamepad.lua)
    gamepadDeadZone = 0.1, -- of the stick's reach: pushed less, it points nowhere
    gamepadEnter = "AUTO", -- enters a category and uses an item; AUTO: the trigger the wheel is not on
    gamepadHints = true, -- button hints under the gamepad wheel
    gamepadIndicator = "DOT", -- where the stick points in the gamepad wheel: a kind (GamepadIndicator.lua) or "OFF"
    gamepadBack = "PAD2", -- from a category's items back to the categories
    gamepadPairsPace = 0.2, -- WoW Forever: how often the runner looks for pairs in combat, seconds (0 off, CombatPairs.lua)
}

function ns.DeepCopy(value)
    if type(value) ~= "table" then
        return value
    end
    local copy = {}
    for key, inner in pairs(value) do
        copy[key] = ns.DeepCopy(inner)
    end
    return copy
end

function ns.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd200Charades:|r " .. message)
end

-- Data ---------------------------------------------------------------------
-- data = { version, favorites = { action, ... }, recent = { action, ... }, categories = { { title, defaultId, icon, collapsed, items = { { label, action, icon } } } } }
-- icon: nil = none (after v4), false = explicitly removed, number/string = texture

-- withPlace: also its default place in the wheel. Migrations of old data leave it out: the
-- version 9 step gives the places (and turns places saved the old way)
local function CopyDefaultCategory(default, withPlace)
    local copy = ns.DeepCopy(default)
    copy.defaultId = copy.id
    copy.id = nil
    -- Shortcuts to windows this client does not have stay out
    local items = {}
    for _, item in ipairs(copy.items) do
        if ns.Shortcuts.KeepDefaultItem(item) then
            table.insert(items, item)
        end
    end
    copy.items = items
    if not withPlace then
        copy.wheelAngle = nil
    end
    return copy
end

function ns.BuildDefaultData()
    local data = { version = ns.DATA_VERSION, categories = {}, favorites = ns.DeepCopy(ns.DefaultFavorites), recent = {} }
    for _, default in ipairs(ns.DefaultCategories) do
        table.insert(data.categories, CopyDefaultCategory(default, true))
    end
    return data
end

function ns.FindDefaultCategory(defaultId)
    if not defaultId then
        return nil
    end
    for _, default in ipairs(ns.DefaultCategories) do
        if default.id == defaultId then
            return default
        end
    end
    return nil
end

-- Default names used by Charades 1.x-4.x; only used to convert old saved data to the English defaults.
local LEGACY_TITLES = {
    greetings = "Pozdravy",
    moods = "Nálady",
    other = "Ostatní",
}
local LEGACY_LABELS = {
    ["/wave"] = "Zamávat",
    ["/bow"] = "Uklonit se",
    ["/salute"] = "Salutovat",
    ["/kneel"] = "Pokleknout",
    ["/thank"] = "Poděkovat",
    ["/bye"] = "Rozloučit se",
    ["/dance"] = "Tancovat",
    ["/cheer"] = "Jásat",
    ["/laugh"] = "Smát se",
    ["/applaud"] = "Tleskat",
    ["/cry"] = "Plakat",
    ["/shy"] = "Stydět se",
    ["/flex"] = "Svaly",
    ["/roar"] = "Řvát",
    ["/kiss"] = "Pusa",
    ["/flirt"] = "Flirtovat",
    ["/chicken"] = "Slepice",
    ["/rude"] = "Hrubé gesto",
    ["/sit"] = "Sednout",
    ["/sleep"] = "Spát",
    ["/point"] = "Ukázat",
    ["/talk"] = "Mluvit",
    ["/yes"] = "Přikývnout",
    ["/no"] = "Zavrtět hlavou",
    ["/beg"] = "Prosit",
    ["/eat"] = "Jíst",
    ["/train"] = "Vláček",
}

-- Game icons used as defaults by Charades 4.x-5.x; replaced by the bundled icons when unchanged.
local LEGACY_DEFAULT_ICONS = {
    ["/applaud"] = "Spell_Holy_HolyBolt",
    ["/beg"] = "Spell_Holy_PrayerOfHealing02",
    ["/bow"] = "Spell_Holy_PrayerOfHealing02",
    ["/bye"] = "Ability_Rogue_Sprint",
    ["/cheer"] = "Ability_Warrior_BattleShout",
    ["/cry"] = "Spell_Frost_FrostBolt02",
    ["/dance"] = "Spell_Nature_Lightning",
    ["/eat"] = "INV_Misc_Food_15",
    ["/flex"] = "Ability_Racial_BearForm",
    ["/flirt"] = "Spell_Shadow_Charm",
    ["/kiss"] = "INV_Misc_Flower_02",
    ["/kneel"] = "Spell_Holy_Renew",
    ["/laugh"] = "Spell_Nature_Polymorph",
    ["/point"] = "Spell_Holy_MindVision",
    ["/roar"] = "Spell_Shadow_DeathScream",
    ["/rude"] = "Spell_Shadow_Possession",
    ["/salute"] = "INV_Sword_04",
    ["/shy"] = "Ability_Stealth",
    ["/sleep"] = "Spell_Nature_Sleep",
    ["/talk"] = "INV_Misc_Note_01",
    ["/thank"] = "Spell_Holy_Heal",
    ["/train"] = "Ability_Mount_RidingHorse",
    ["/wave"] = "Ability_Hunter_BeastCall",
}
local LEGACY_CATEGORY_ICONS = {
    greetings = "Spell_Holy_PrayerOfHealing02",
    moods = "Spell_Shadow_Charm",
    other = "INV_Misc_Bag_08",
}

-- 2.x stored emote tokens ({ token, label } and "DANCE" favorites); 3.0 stores actions ("/dance")
local function MigrateFromV2(data)
    for _, category in ipairs(data.categories) do
        if category.emotes and not category.items then
            category.items = {}
            for _, emote in ipairs(category.emotes) do
                table.insert(category.items, { label = emote.label, action = "/" .. string.lower(emote.token) })
            end
        end
        category.emotes = nil
        if category.defaultId == nil then
            for _, default in ipairs(ns.DefaultCategories) do
                if default.title == category.title or LEGACY_TITLES[default.id] == category.title then
                    category.defaultId = default.id
                end
            end
        end
    end
    for index, favorite in ipairs(data.favorites) do
        data.favorites[index] = "/" .. string.lower(favorite)
    end
end

-- 4.0 added icons: give existing built-in categories and emotes their default icons once
local function ApplyDefaultIcons(data)
    local iconByAction = {}
    for _, default in ipairs(ns.DefaultCategories) do
        for _, item in ipairs(default.items) do
            if item.icon and not iconByAction[item.action] then
                iconByAction[item.action] = item.icon
            end
        end
    end
    for _, category in ipairs(data.categories) do
        local default = ns.FindDefaultCategory(category.defaultId)
        if category.icon == nil and default then
            category.icon = default.icon
        end
        for _, item in ipairs(category.items or {}) do
            if item.icon == nil then
                item.icon = iconByAction[item.action]
            end
        end
    end
end

-- 5.0 switched the defaults to English: rename built-in names the user never changed
local function TranslateLegacyDefaults(data)
    for _, category in ipairs(data.categories) do
        local default = ns.FindDefaultCategory(category.defaultId)
        if default and category.title == LEGACY_TITLES[default.id] then
            category.title = default.title
        end
        for _, item in ipairs(category.items or {}) do
            if LEGACY_LABELS[item.action] and item.label == LEGACY_LABELS[item.action] then
                for _, defaultCategory in ipairs(ns.DefaultCategories) do
                    for _, defaultItem in ipairs(defaultCategory.items) do
                        if defaultItem.action == item.action then
                            item.label = defaultItem.label
                        end
                    end
                end
            end
        end
    end
end

-- 6.0 ships its own icons: swap the old default game icons the user never changed
local function UpgradeDefaultIcons(data)
    local newIcon = {}
    for _, default in ipairs(ns.DefaultCategories) do
        for _, item in ipairs(default.items) do
            newIcon[item.action] = newIcon[item.action] or item.icon
        end
    end
    for _, category in ipairs(data.categories) do
        local default = ns.FindDefaultCategory(category.defaultId)
        if default and category.icon == LEGACY_CATEGORY_ICONS[default.id] then
            category.icon = default.icon
        end
        for _, item in ipairs(category.items or {}) do
            if item.icon ~= nil and item.icon == LEGACY_DEFAULT_ICONS[item.action] and newIcon[item.action] then
                item.icon = newIcon[item.action]
            end
        end
    end
end

-- 6.1 added every animated emote to the defaults: add the new categories and the new
-- items to existing built-in categories, without touching anything the user already has
local NEW_ITEMS_V7 = {
    greetings = { "/hello", "/welcome", "/hail", "/curtsey" },
    other = { "/lay", "/feast", "/drink", "/violin", "/peon", "/party", "/rasp" },
}
local NEW_CATEGORIES_V7 = { reactions = true, signals = true }

local function AddNewDefaults(data)
    local present = {}
    for _, category in ipairs(data.categories) do
        if category.defaultId then
            present[category.defaultId] = category
        end
    end
    for _, default in ipairs(ns.DefaultCategories) do
        local category = present[default.id]
        if not category and NEW_CATEGORIES_V7[default.id] then
            table.insert(data.categories, CopyDefaultCategory(default))
        elseif category and NEW_ITEMS_V7[default.id] then
            local has = {}
            for _, item in ipairs(category.items) do
                has[item.action] = true
            end
            for _, action in ipairs(NEW_ITEMS_V7[default.id]) do
                if not has[action] then
                    for _, item in ipairs(default.items) do
                        if item.action == action then
                            table.insert(category.items, ns.DeepCopy(item))
                        end
                    end
                end
            end
        end
    end
end

-- Every action of data through escape (ns.EscapeOldAction, ns.EscapeNewConditions)
local function EscapeActions(data, escape)
    for _, category in ipairs(data.categories or {}) do
        for _, item in ipairs(category.items or {}) do
            if type(item.action) == "string" then
                item.action = escape(item.action)
            end
        end
    end
    for _, list in ipairs({ data.favorites or {}, data.recent or {} }) do
        for index, action in ipairs(list) do
            if type(action) == "string" then
                list[index] = escape(action)
            end
        end
    end
end

-- Actions saved before conditions existed: a "[" that would now start conditions stays text
function ns.EscapeOldActions(data)
    EscapeActions(data, ns.EscapeOldAction)
end

local function PrepareData(data)
    data.categories = type(data.categories) == "table" and data.categories or {}
    data.favorites = type(data.favorites) == "table" and data.favorites or {}
    data.recent = type(data.recent) == "table" and data.recent or {}
    if data.version == nil then
        MigrateFromV2(data)
    end
    -- A picked icon colour is six hex digits ("rrggbb")
    for _, category in ipairs(data.categories) do
        if not ns.IsIconColor(category.iconColor) then
            category.iconColor = nil
        end
        for _, item in ipairs(category.items or {}) do
            if not ns.IsIconColor(item.iconColor) then
                item.iconColor = nil
            end
        end
    end
    -- An arranged wheel position is a clock angle (a place of any number of places in the ring);
    -- places around the whole circle are 2 to 24, or missing for Auto
    local function Places(value)
        return type(value) == "number" and value >= 2 and value <= 24 and value % 1 == 0 and value or nil
    end
    local function Angle(value)
        return type(value) == "number" and value >= 0 and value < 360 and value or nil
    end
    for _, category in ipairs(data.categories) do
        category.wheelAngle = Angle(category.wheelAngle)
        category.wheelSlots = Places(category.wheelSlots)
    end
    data.favoritesWheelSlots = Places(data.favoritesWheelSlots)
    data.favoritesWheelAngle = Angle(data.favoritesWheelAngle)
    data.recentWheelAngle = Angle(data.recentWheelAngle)
    if (data.version or 0) < 4 then
        ApplyDefaultIcons(data)
    end
    if (data.version or 0) < 5 then
        TranslateLegacyDefaults(data)
    end
    if (data.version or 0) < 6 then
        UpgradeDefaultIcons(data)
    end
    if (data.version or 0) < 7 then
        AddNewDefaults(data)
    end
    if (data.version or 0) < 8 then
        -- 6.3.1 gave "Ask" its own icon instead of sharing the "Question" one
        for _, category in ipairs(data.categories) do
            for _, item in ipairs(category.items or {}) do
                if item.action == "/talkq" and item.icon == "@question" then
                    item.icon = "@ask"
                end
            end
        end
    end
    if (data.version or 0) < 9 then
        -- Wheel places now read like a clock (0 at the top, clockwise); test builds saved them
        -- the maths way (0 to the right, anticlockwise). The built-in categories also got default
        -- places; ones placed by hand stay where they are.
        for _, category in ipairs(data.categories) do
            if type(category.wheelAngle) == "number" then
                category.wheelAngle = (90 - category.wheelAngle) % 360
            end
            local default = category.wheelAngle == nil and ns.FindDefaultCategory(category.defaultId)
            if default then
                category.wheelAngle = default.wheelAngle
            end
        end
    end
    if (data.version or 0) < 10 then
        -- 1.2 reads "[...]" at the start of a step as conditions: text such as "[Help] anyone?"
        -- keeps saying what it said
        ns.EscapeOldActions(data)
    elseif data.version < 11 then
        -- 1.3 reads "[drawn]" and "[item:...]" as conditions: 1.2 text such as "[Drawn] blade"
        -- keeps saying what it said
        EscapeActions(data, ns.EscapeNewConditions)
    end
    data.version = ns.DATA_VERSION
    for _, category in ipairs(data.categories) do
        category.items = category.items or {}
    end
end

function ns.InitDatabase()
    -- Nothing saved yet: a new install (What's new welcomes it instead of listing news)
    ns.freshInstall = CharadesDB == nil
    CharadesDB = CharadesDB or {}
    local db = CharadesDB
    -- Older builds stored "close after use" and later "keep open"; both became "hide after use"
    db.closeAfterUse = nil
    if db.keepOpen ~= nil then
        db.hideAfterUse = not db.keepOpen
        db.keepOpen = nil
    end

    for key, value in pairs(SETTING_DEFAULTS) do
        if db[key] == nil then
            db[key] = value
        end
    end

    -- 2.x kept categories and favorites directly in CharadesDB
    if db.shared == nil then
        if type(db.categories) == "table" then
            db.shared = { categories = db.categories, favorites = db.favorites or {} }
        else
            db.shared = ns.BuildDefaultData()
        end
    end
    db.categories = nil
    db.favorites = nil
    PrepareData(db.shared)

    CharadesCharDB = CharadesCharDB or {}
    if CharadesCharDB.data then
        PrepareData(CharadesCharDB.data)
    end

    ns.db = db
    ns.charDB = CharadesCharDB
    ns.SelectProfile()
end

-- Profiles -----------------------------------------------------------------

function ns.SelectProfile()
    if ns.charDB.useOwn and ns.charDB.data then
        ns.data = ns.charDB.data
    else
        ns.data = ns.db.shared
    end
end

function ns.IsUsingOwnProfile()
    return ns.charDB.useOwn and true or false
end

function ns.SetUseOwnProfile(enabled)
    ns.charDB.useOwn = enabled and true or false
    -- First switch copies the shared setup, so the character starts from what you already have
    if enabled and not ns.charDB.data then
        ns.charDB.data = ns.DeepCopy(ns.db.shared)
    end
    ns.SelectProfile()
    ns.RefreshAll()
end

function ns.ReplaceActiveData(data)
    PrepareData(data)
    if ns.IsUsingOwnProfile() then
        ns.charDB.data = data
    else
        ns.db.shared = data
    end
    ns.SelectProfile()
    ns.RefreshAll()
end

function ns.ResetToDefaults()
    ns.ReplaceActiveData(ns.BuildDefaultData())
end

-- Restores title and items of one built-in category, keeps its place, its places in the wheel and collapsed state
function ns.ResetCategory(index)
    local category = ns.data.categories[index]
    local default = category and ns.FindDefaultCategory(category.defaultId)
    if not default then
        return false
    end
    local restored = CopyDefaultCategory(default)
    restored.collapsed = category.collapsed
    restored.wheelAngle = category.wheelAngle
    restored.wheelSlots = category.wheelSlots
    ns.data.categories[index] = restored
    return true
end

-- Restores every built-in category and brings back the deleted ones (at the end); the player's
-- own categories and the favorites stay as they are
function ns.RestoreBuiltInCategories()
    for _, default in ipairs(ns.DefaultCategories) do
        local found
        for index, category in ipairs(ns.data.categories) do
            if category.defaultId == default.id then
                found = index
            end
        end
        if found then
            ns.ResetCategory(found)
        else
            table.insert(ns.data.categories, CopyDefaultCategory(default, true))
        end
    end
end

-- Items and favorites ------------------------------------------------------

function ns.DefaultLabel(action)
    -- The first step of the first variant names the item
    action = ns.DisplayStep(ns.SplitSteps(ns.FirstVariant(action))[1] or "")
    if string.find(action, "^/") then
        local command = string.match(action, "^/([^%s;]+)") or action
        return command
    end
    -- Cut by what is shown: colours and links are dropped from a cut label (a cut would break
    -- them), "||" (a shown "|") counts as one character, and a multi-byte character stays whole
    -- a shown "|" ("||") is set aside first, so "||row" does not lose a pipe to the "|r" below
    local plain = string.gsub(action, "||", "\001")
    plain = string.gsub(plain, "|c%x%x%x%x%x%x%x%x", "")
    plain = string.gsub(plain, "|H.-|h", "")
    plain = string.gsub(plain, "|[TA].-|[ta]", "")
    plain = string.gsub(plain, "|K.-|k", "")
    plain = string.gsub(plain, "|[rhn]", "")
    plain = string.gsub(plain, "\001", "||")
    local characters = {}
    local index = 1
    while index <= #plain do
        local _, last = string.find(plain, "^||", index)
        if not last then
            _, last = string.find(plain, "^[%z\1-\127\194-\244][\128-\191]*", index)
        end
        last = last or index
        table.insert(characters, string.sub(plain, index, last))
        index = last + 1
    end
    if #characters > 24 then
        return strtrim(table.concat(characters, "", 1, 21)) .. "..."
    end
    return action
end

function ns.IsFavorite(action)
    for _, favorite in ipairs(ns.data.favorites) do
        if favorite == action then
            return true
        end
    end
    return false
end

function ns.ToggleFavorite(action)
    for index, favorite in ipairs(ns.data.favorites) do
        if favorite == action then
            table.remove(ns.data.favorites, index)
            return false
        end
    end
    table.insert(ns.data.favorites, action)
    return true
end

-- Recently used actions, newest first; kept in the profile, not exported
function ns.RecentActions()
    local count = ns.db.showRecent and (ns.db.recentCount or 0) or 0
    local list = {}
    local recent = ns.data.recent or {}
    for index = 1, math.min(count, #recent) do
        list[index] = recent[index]
    end
    return list
end

function ns.RecordRecent(action)
    local count = ns.db.showRecent and (ns.db.recentCount or 0) or 0
    if count <= 0 or type(action) ~= "string" or action == "" then
        return
    end
    ns.data.recent = ns.data.recent or {}
    local recent = ns.data.recent
    for index = #recent, 1, -1 do
        if recent[index] == action then
            table.remove(recent, index)
        end
    end
    table.insert(recent, 1, action)
    for index = #recent, count + 1, -1 do
        recent[index] = nil
    end
end

function ns.ClearRecent()
    ns.data.recent = {}
end

-- Favorites store only actions; the label comes from the first item with that action
function ns.LabelFor(action)
    for _, category in ipairs(ns.data.categories) do
        for _, item in ipairs(category.items) do
            if item.action == action then
                return item.label
            end
        end
    end
    return ns.DefaultLabel(action)
end

function ns.IconColorFor(action)
    for _, category in ipairs(ns.data.categories) do
        for _, item in ipairs(category.items) do
            if item.action == action then
                return item.iconColor
            end
        end
    end
    return nil
end

function ns.IconFor(action)
    for _, category in ipairs(ns.data.categories) do
        for _, item in ipairs(category.items) do
            if item.action == action then
                return item.icon
            end
        end
    end
    return nil
end

function ns.MoveItem(list, index, delta)
    local target = index + delta
    if target < 1 or target > #list then
        return index
    end
    list[index], list[target] = list[target], list[index]
    return target
end

-- Search helper: lowercase and strip accents, so "cafe" finds "Café"
local FOLD_MAP = {
    ["á"] = "a", ["č"] = "c", ["ď"] = "d", ["é"] = "e", ["ě"] = "e", ["í"] = "i", ["ň"] = "n",
    ["ó"] = "o", ["ř"] = "r", ["š"] = "s", ["ť"] = "t", ["ú"] = "u", ["ů"] = "u", ["ý"] = "y", ["ž"] = "z",
    ["Á"] = "a", ["Č"] = "c", ["Ď"] = "d", ["É"] = "e", ["Ě"] = "e", ["Í"] = "i", ["Ň"] = "n",
    ["Ó"] = "o", ["Ř"] = "r", ["Š"] = "s", ["Ť"] = "t", ["Ú"] = "u", ["Ů"] = "u", ["Ý"] = "y", ["Ž"] = "z",
}

function ns.Fold(text)
    text = string.gsub(text or "", "[\195-\197][\128-\191]", function(char)
        return FOLD_MAP[char] or char
    end)
    return string.lower(text)
end

-- Refresh ------------------------------------------------------------------

function ns.UpdateBindingNames()
    for index = 1, ns.FAVORITE_BINDINGS do
        local action = ns.data and ns.data.favorites[index]
        if action then
            _G["BINDING_NAME_CHARADES_FAV" .. index] = "Favorite " .. index .. ": " .. ns.LabelFor(action)
        else
            _G["BINDING_NAME_CHARADES_FAV" .. index] = "Favorite " .. index .. " (empty)"
        end
    end
end

-- Called after any data change so all windows stay in sync
function ns.RefreshAll()
    if ns.RefreshPanel then
        ns.RefreshPanel()
    end
    if ns.RefreshEditor then
        ns.RefreshEditor()
    end
    ns.UpdateBindingNames()
    if ns.UpdateSecureKeys then
        ns.UpdateSecureKeys()
    end
end

-- UI helpers ---------------------------------------------------------------

function ns.CreateFonts()
    local function Make(name, size, r, g, b)
        local font = CreateFont(name)
        font:SetFont(ns.FONT_PATH, size, "")
        font:SetTextColor(r, g, b)
        return font
    end

    ns.fonts = {
        button = Make("CharadesButtonFont", 13, 1, 0.82, 0),
        buttonHighlight = Make("CharadesButtonHighlightFont", 13, 1, 1, 1),
        favorite = Make("CharadesFavoriteFont", 13, 1, 0.95, 0.7),
        header = Make("CharadesHeaderFont", 14, 0.9, 0.9, 0.9),
        gold = Make("CharadesGoldFont", 14, 1, 0.82, 0),
        small = Make("CharadesSmallFont", 12, 0.75, 0.75, 0.75),
        title = Make("CharadesTitleFont", 16, 1, 0.82, 0),
        wheelCenter = Make("CharadesWheelCenterFont", 15, 1, 1, 1),
        -- The wheel's own fonts, sized by its text size (ns.ApplyWheelTextScale): labels in the
        -- ring's sectors and in the boxes
        ring = Make("CharadesRingFont", 10, 1, 0.82, 0),
        ringFavorite = Make("CharadesRingFavoriteFont", 10, 1, 0.95, 0.7),
        wheelBox = Make("CharadesWheelBoxFont", 13, 1, 0.82, 0),
        wheelBoxFavorite = Make("CharadesWheelBoxFavoriteFont", 13, 1, 0.95, 0.7),
    }
end

-- Which client this is: "mainline" (retail, 12.x) or "forever" (WoW Forever). Asked when needed:
-- cheap, and the tests switch it.
function ns.Flavor()
    local build = GetBuildInfo and select(4, GetBuildInfo())
    return (type(build) == "number" and build >= 120000) and "mainline" or "forever"
end

-- The wheel's text size from the General page (1 = 100 %)
ns.WHEEL_TEXT_MIN, ns.WHEEL_TEXT_MAX = 0.8, 1.5
function ns.WheelTextScale()
    local scale = tonumber(ns.db and ns.db.wheelTextScale) or 1
    return math.max(ns.WHEEL_TEXT_MIN, math.min(ns.WHEEL_TEXT_MAX, scale))
end

local WHEEL_FONT_SIZES = { ring = 10, ringFavorite = 10, wheelBox = 13, wheelBoxFavorite = 13, wheelCenter = 15 }

-- Sizes the wheel's fonts for its text size
function ns.ApplyWheelTextScale(scale)
    for key, size in pairs(WHEEL_FONT_SIZES) do
        ns.fonts[key]:SetFont(ns.FONT_PATH, math.floor(size * scale + 0.5), "")
    end
end

function ns.ApplyDialogBackdrop(frame)
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
end

function ns.MakeMovable(frame)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
end

-- A small gold "?" that explains something in its tooltip; anchor it next to a label
function ns.CreateHelpIcon(parent, title, lines)
    local help = CreateFrame("Button", nil, parent, "BackdropTemplate")
    help:SetSize(16, 16)
    help:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    help:SetBackdropColor(0.15, 0.12, 0.02, 0.9)
    help:SetBackdropBorderColor(1, 0.82, 0, 1)
    local text = help:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(ns.fonts.gold)
    text:SetPoint("CENTER", 0, 0)
    text:SetText("?")
    ns.AddTooltip(help, title, lines)
    return help
end

-- place(tooltip, widget), optional, positions the tooltip instead of the default spot above
function ns.AddTooltip(widget, title, lines, place)
    widget:SetScript("OnEnter", function(self)
        if place then
            GameTooltip:SetOwner(self, "ANCHOR_NONE")
            GameTooltip:ClearAllPoints()
            place(GameTooltip, self)
        else
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
        end
        GameTooltip:SetText(type(title) == "function" and title(self) or title)
        local resolved = type(lines) == "function" and lines(self) or lines
        for _, line in ipairs(resolved or {}) do
            GameTooltip:AddLine(line, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", GameTooltip_Hide)
end

-- Tooltip lines about how an action behaves: conditions or variants, and chat text that needs a click
function ns.AddActionNotes(lines, action)
    local variants = ns.VariantCount(action)
    local conditional = ns.HasConditions(action)
    if conditional then
        table.insert(lines, "|cff66b3ffHas conditions: what it does depends on the moment|r")
    elseif variants > 1 then
        table.insert(lines, "|cff66b3ffPicks one of " .. variants .. " variants at random|r")
    end
    if ns.HasProtectedSteps(action) then
        table.insert(lines, "|cffff9900Sends chat text: only on a click or key press, not in combat|r")
    end
end

-- Gold "favorite" look shared by the menu and the wheel
function ns.CreateFavoriteButton(parent, width, height)
    local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
    button:SetSize(width, height)
    button:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    button:SetBackdropColor(0.32, 0.24, 0.04, 0.95)
    button:SetBackdropBorderColor(1, 0.82, 0, 1)

    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.15)

    local star = button:CreateTexture(nil, "ARTWORK")
    star:SetTexture(ns.STAR_TEXTURE)
    star:SetSize(12, 12)
    star:SetPoint("LEFT", 5, 0)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ns.ICON_SIZE, ns.ICON_SIZE)
    icon:SetPoint("LEFT", 20, 0)
    button.icon = icon

    local text = button:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(ns.fonts.favorite)
    text:SetJustifyH("CENTER")
    text:SetWordWrap(false)
    button.label = text
    ns.SetFavoriteButtonContent(button, "", nil)
    return button
end

function ns.SetFavoriteButtonContent(button, label, icon, iconColor)
    ns.SetIcon(button.icon, icon, iconColor)
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", ns.TextOffset(20), 0)
    button.label:SetPoint("RIGHT", -4, 0)
    button.label:SetText(label)
end
