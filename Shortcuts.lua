local addonName, ns = ...

-- Shortcuts: "/charades open <window>" opens one of the game's windows (map, bags, talents, ...).
-- Opening a window is not a protected action, so it works in combat too, except for the windows
-- the game protects (spellbook, talents, ...): those say so in chat and do nothing. They do not
-- wait for the end of combat: a window opening long after the press would be a surprise.
--
-- The two clients open their windows with different functions, so every window lists ways to
-- open it, tried in order; the first one this client has is used. A window none of them works
-- for is not in this client.

local S = {}
ns.Shortcuts = S

-- icon: one of the game's own icons (Interface\Icons), so it looks like the rest of the game. call:
-- the function, a global or "Table.Function". args: what it gets. needs: a frame the call opens,
-- which must exist (some functions are shared, the panels are not). addon: the game's load on
-- demand addon that brings the function. frames: what the window is, for the combat check.
-- protected: the game protects it in combat, for when none of its frames is loaded yet (loading it
-- in combat would not work either); protectedIn: the clients (ns.Flavor) where the game protects it
-- so (WoW Forever's Character window: its frame does not say so). allowed: the game's own check
-- whether the window may show (a client may have its functions and data, but not the window on its
-- servers: there the call does nothing). notIn: clients (ns.Flavor) where the window is not, though
-- nothing in the game says so (WoW Forever has everything for achievements, but its call opens
-- nothing). clicks: the game's own buttons that open the window (the micro menu), tried in order;
-- see S.ClickLine. combatClickIn: the clients (ns.Flavor) where a protected window opens in
-- combat through that button with the combat runner's press; see S.CombatClickLine.
S.WINDOWS = {
    { id = "character", name = "Character", icon = "inv_misc_head_human_01", frames = { "CharacterFrame" },
        protectedIn = { forever = true }, combatClickIn = { forever = true },
        clicks = { "CharacterMicroButton" },
        ways = { { call = "ToggleCharacter", args = { "PaperDollFrame" }, needs = "PaperDollFrame" } } },
    { id = "reputation", name = "Reputation", icon = "inv_scroll_08", frames = { "CharacterFrame" },
        protectedIn = { forever = true },
        ways = { { call = "ToggleCharacter", args = { "ReputationFrame" }, needs = "ReputationFrame" } } },
    { id = "currency", name = "Currency", icon = "inv_misc_coin_01", frames = { "CharacterFrame" },
        protectedIn = { forever = true },
        ways = { { call = "ToggleCharacter", args = { "TokenFrame" }, needs = "TokenFrame" } } },
    { id = "skills", name = "Skills", icon = "inv_misc_book_11", frames = { "CharacterFrame" },
        protectedIn = { forever = true },
        ways = { { call = "ToggleCharacter", args = { "SkillFrame" }, needs = "SkillFrame" } } },
    { id = "honor", name = "Honor", icon = "inv_bannerpvp_02", frames = { "CharacterFrame" },
        protectedIn = { forever = true },
        ways = { { call = "ToggleCharacter", args = { "HonorFrame" }, needs = "HonorFrame" } } },
    { id = "spellbook", name = "Spellbook", icon = "inv_misc_book_09", protected = true,
        frames = { "PlayerSpellsFrame", "SpellBookFrame" }, combatClickIn = { forever = true },
        clicks = { "SpellbookMicroButton" },
        ways = {
            { call = "PlayerSpellsUtil.ToggleSpellBookFrame" },
            { call = "ToggleSpellBook", args = { "spell" }, needs = "SpellBookFrame" },
        } },
    { id = "talents", name = "Talents", icon = "ability_marksmanship", protected = true,
        frames = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" },
        combatClickIn = { forever = true },
        clicks = { "PlayerSpellsMicroButton", "TalentMicroButton" },
        ways = {
            { call = "PlayerSpellsUtil.ToggleClassTalentOrSpecFrame" },
            { call = "ToggleTalentFrame" },
        } },
    -- (its pages hold the game's secure spell buttons: showing it is protected in combat; WoW
    -- Forever shows the book as a page of ProfessionsFrame)
    { id = "professions", name = "Professions", icon = "trade_blacksmithing", protected = true,
        frames = { "ProfessionsBookFrame", "ProfessionsFrame" }, combatClickIn = { forever = true },
        clicks = { "ProfessionMicroButton" },
        ways = { { call = "ToggleProfessionsBook" } } },
    { id = "map", name = "Map", icon = "inv_misc_map_01", frames = { "WorldMapFrame" },
        clicks = { "MiniMapWorldMapButton" },
        ways = { { call = "ToggleWorldMap" } } },
    { id = "quests", name = "Quest log", icon = "inv_misc_note_01", frames = { "QuestLogFrame", "WorldMapFrame" },
        clicks = { "QuestLogMicroButton" },
        ways = { { call = "ToggleQuestLog" } } },
    { id = "bags", name = "Bags", icon = "inv_misc_bag_08", frames = { "ContainerFrameCombinedBags", "ContainerFrame1" },
        ways = { { call = "ToggleAllBags" } } },
    { id = "groupfinder", name = "Group finder", icon = "inv_misc_groupneedmore",
        frames = { "PVEFrame", "LFGParentFrame", "LFDParentFrame" },
        clicks = { "LFDMicroButton", "LFGMicroButton" },
        ways = {
            { call = "PVEFrame_ToggleFrame" },
            { call = "ToggleLFGParentFrame" },
            { call = "ToggleLFDParentFrame" },
        } },
    { id = "pvp", name = "PvP", icon = "inv_bannerpvp_01", frames = { "PVPUIFrame", "PVPFrame", "PVPParentFrame" },
        clicks = { "PVPMicroButton" },
        ways = { { call = "TogglePVPUI" }, { call = "TogglePVPFrame" } } },
    { id = "achievements", name = "Achievements", icon = "inv_misc_head_dragon_01", frames = { "AchievementFrame" },
        allowed = "CanShowAchievementUI", notIn = { forever = true },
        clicks = { "AchievementMicroButton" },
        ways = { { call = "ToggleAchievementFrame" } } },
    { id = "collections", name = "Collections", icon = "ability_mount_ridinghorse", protected = true, frames = { "CollectionsJournal" },
        clicks = { "CollectionsMicroButton" },
        ways = { { call = "ToggleCollectionsJournal" } } },
    { id = "mounts", name = "Mounts", icon = "ability_mount_whitetiger", protected = true, frames = { "CollectionsJournal" },
        ways = { { call = "ToggleCollectionsJournal", args = { 1 } } } },
    { id = "pets", name = "Pets", icon = "inv_box_petcarrier_01", protected = true, frames = { "CollectionsJournal" },
        ways = { { call = "ToggleCollectionsJournal", args = { 2 } } } },
    { id = "toys", name = "Toys", icon = "inv_misc_toy_01", protected = true, frames = { "CollectionsJournal" },
        ways = { { call = "ToggleCollectionsJournal", args = { 3 } } } },
    { id = "heirlooms", name = "Heirlooms", icon = "inv_jewelry_talisman_08", protected = true, frames = { "CollectionsJournal" },
        ways = { { call = "ToggleCollectionsJournal", args = { 4 } } } },
    { id = "appearances", name = "Appearances", icon = "inv_chest_cloth_17", protected = true, frames = { "CollectionsJournal" },
        ways = { { call = "ToggleCollectionsJournal", args = { 5 } } } },
    { id = "journal", name = "Adventure guide", icon = "inv_misc_book_07", frames = { "EncounterJournal" },
        clicks = { "EJMicroButton" },
        ways = { { call = "ToggleEncounterJournal" } } },
    { id = "friends", name = "Friends", icon = "inv_letter_15", frames = { "FriendsFrame" },
        clicks = { "SocialsMicroButton" },
        ways = { { call = "ToggleFriendsFrame" } } },
    { id = "guild", name = "Guild", icon = "inv_shirt_guildtabard_01", frames = { "CommunitiesFrame", "GuildFrame" },
        clicks = { "GuildMicroButton" },
        ways = { { call = "ToggleGuildFrame" } } },
    { id = "communities", name = "Communities", icon = "spell_holy_prayerofspirit", frames = { "CommunitiesFrame" },
        ways = { { call = "ToggleCommunitiesFrame" } } },
    { id = "raid", name = "Raid", icon = "ability_warrior_rallyingcry", frames = { "RaidFrame", "FriendsFrame" },
        ways = { { call = "ToggleRaidFrame" } } },
    { id = "calendar", name = "Calendar", icon = "inv_misc_note_04", frames = { "CalendarFrame" },
        clicks = { "GameTimeFrame" },
        ways = { { call = "ToggleCalendar" } } },
    { id = "macros", name = "Macros", icon = "trade_engineering", frames = { "MacroFrame" },
        ways = { { call = "ShowMacroFrame" } } },
    { id = "stopwatch", name = "Stopwatch", icon = "inv_misc_pocketwatch_01", frames = { "StopwatchFrame" },
        ways = { { call = "Stopwatch_Toggle", addon = "Blizzard_TimeManager" } } },
    { id = "help", name = "Help", icon = "inv_misc_questionmark", frames = { "HelpFrame" },
        clicks = { "HelpMicroButton" },
        ways = { { call = "ToggleHelpFrame" } } },
}

local byId = {}
for _, window in ipairs(S.WINDOWS) do
    byId[window.id] = window
end

function S.Find(id)
    return id and byId[string.lower(id)] or nil
end

-- The names are data and may be missing in this client: rawget looks without asking for a
-- global the game does not have
local function Lookup(path)
    local value = _G
    for part in string.gmatch(path, "[^%.]+") do
        if type(value) ~= "table" then
            return nil
        end
        value = rawget(value, part)
    end
    return value
end

-- Asked at login too (the defaults): an answer the client gives in another form, or an error,
-- counts as "no" rather than stopping the start-up
local function AddonExists(name)
    if C_AddOns and C_AddOns.DoesAddOnExist then
        local ok, exists = pcall(C_AddOns.DoesAddOnExist, name)
        return ok and exists == true
    end
    local info = C_AddOns and C_AddOns.GetAddOnInfo or rawget(_G, "GetAddOnInfo")
    if not info then
        return false
    end
    local ok, _, _, _, _, reason = pcall(info, name)
    return ok and reason ~= "MISSING"
end

local function LoadAddon(name)
    local load = C_AddOns and C_AddOns.LoadAddOn or rawget(_G, "LoadAddOn")
    if load then
        load(name)
    end
end

-- The game says the window may show (see allowed above); an error in asking counts as yes
local function Allowed(window)
    local check = window.allowed and Lookup(window.allowed)
    if type(check) ~= "function" then
        return true
    end
    local ok, yes = pcall(check)
    return not ok or yes ~= false and yes ~= nil
end

-- The first way to open the window that this client has, or nil
-- (anyTime: without the check of the moment, window.allowed)
local function WayFor(window, anyTime)
    if (not anyTime and not Allowed(window)) or (window.notIn and window.notIn[ns.Flavor()]) then
        return nil
    end
    for _, way in ipairs(window.ways) do
        if type(Lookup(way.call)) == "function" then
            if not way.needs or Lookup(way.needs) ~= nil then
                return way
            end
        elseif way.addon and AddonExists(way.addon) then
            return way
        end
    end
    return nil
end

function S.IsAvailable(id)
    local window = S.Find(id)
    return window ~= nil and WayFor(window) ~= nil
end

-- The window a step opens: "/charades open Map" gives "map" (in lower case, also a word that is
-- no window, so the messages can name it), anything else nil
function S.FromStep(step)
    if type(step) ~= "string" then
        return nil
    end
    local word = string.match(string.lower(step), "^/charades%s+open%s+(%S+)%s*$")
    return word
end

-- The macro line that opens the step's window through the game's own button, or nil. Our code
-- calling the game's toggle taints it, and the game's panels then fail on values only its own
-- code may read (the Character window does on retail). A /click in the secure macro of a click
-- or key press runs the game's button as the game itself would.
function S.ClickLine(step)
    local window = S.Find(S.FromStep(step))
    if not (window and window.clicks and WayFor(window)) then
        return nil
    end
    for _, name in ipairs(window.clicks) do
        local button = Lookup(name)
        if type(button) == "table" and button.Click then
            return "/click " .. name
        end
    end
    return nil
end

-- Whether this combat's windows may open through the runner's press, decided when combat
-- starts (S.BeginCombat), so the runner's plans and the sequence agree for the whole combat
local combatClicks = false

-- WoW Forever's "Enable Gamepad UI"
local function GamepadUIOn()
    return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() or false
end

-- Decides it for the combat that starts. With WoW Forever's gamepad UI on, the window opened by
-- the runner's /click runs tainted: the game blocks its gamepad bindings (SetOverrideBindingClick)
-- and later fails on values only its own code may read. Without it the window works (tried in
-- game on Character, Spellbook, Talents and Professions).
function S.BeginCombat()
    combatClicks = not GamepadUIOn()
end

-- In combat: the macro line that opens the step's window through the game's button with the
-- runner's press, for a window the game protects in combat and lets open so (combatClickIn);
-- nil for the rest, which open from our code or say they cannot.
function S.CombatClickLine(step)
    local window = S.Find(S.FromStep(step))
    if not (combatClicks and window and window.combatClickIn and window.combatClickIn[ns.Flavor()]) then
        return nil
    end
    return S.ClickLine(step)
end

-- The step that opens a window, for the Edit action window and the defaults
function S.StepFor(id)
    return "/charades open " .. id
end

-- Whether the table marks the window protected in combat in this client
local function MarkedProtected(window)
    return window.protected or (window.protectedIn ~= nil and window.protectedIn[ns.Flavor()] == true)
end

-- What a window says when it cannot open in combat. One the runner's press opens
-- (combatClickIn) says what keeps it shut: the gamepad UI, or a way in without a key press
-- (the menu); the others are the game's rule for all addons.
local function BlockedMessage(window)
    if window.combatClickIn and window.combatClickIn[ns.Flavor()] then
        if GamepadUIOn() then
            return "with the gamepad UI on, Charades cannot open " .. window.name
                .. " in combat (with it off, a favorite's key or the wheel opens it)."
        end
        return "in combat Charades opens " .. window.name .. " only from a favorite's key or the wheel."
    end
    return "the game does not let addons open " .. window.name .. " in combat."
end

-- Whether opening the window now would be blocked: in combat, a window the game protects. The
-- table's mark wins (a frame may be protected only through its secure children, which its own
-- IsProtected does not tell); for the others a loaded frame that is protected tells for itself.
function S.BlockedInCombat(window)
    if not InCombatLockdown() then
        return false
    end
    if MarkedProtected(window) then
        return true
    end
    for _, name in ipairs(window.frames or {}) do
        local frame = Lookup(name)
        if type(frame) == "table" and frame.IsProtected and frame:IsProtected() then
            return true
        end
    end
    return false
end

-- For the Edit action window's list: what the window does in combat in this client, or nil
-- when it opens there as anywhere
function S.CombatMark(window)
    if not MarkedProtected(window) then
        return nil
    elseif window.combatClickIn and window.combatClickIn[ns.Flavor()] then
        return "in combat: key or wheel, gamepad UI off"
    end
    return "not in combat"
end

-- For the Edit action window: what the step does, and whether it is a problem ("unknown")
function S.Describe(step)
    local id = S.FromStep(step)
    local window = S.Find(id)
    if not window then
        return "unknown", "No window called \"" .. tostring(id) .. "\" (see the Shortcuts list)"
    end
    if not WayFor(window) then
        return "unknown", "The " .. window.name .. " window is not in this client"
    end
    if MarkedProtected(window) and window.combatClickIn and window.combatClickIn[ns.Flavor()] then
        return "command", "Opens " .. window.name .. " (in combat only from a key or the wheel, without the gamepad UI)"
    elseif MarkedProtected(window) then
        return "command", "Opens " .. window.name .. " (not in combat)"
    end
    return "command", "Opens " .. window.name
end

local lastOpened -- { name, time }: for the message when the game blocks it after all

-- Opens (or closes, like the game's key does) the window. Returns true when it was opened.
function S.Open(id)
    local window = S.Find(id)
    if not window then
        ns.Print("no window called \"" .. tostring(id) .. "\". /charades open lists them.")
        return false
    end
    local way = WayFor(window)
    if not way then
        ns.Print("the " .. window.name .. " window is not in this client.")
        return false
    end
    if S.BlockedInCombat(window) then
        ns.Print(BlockedMessage(window))
        return false
    end
    local call = Lookup(way.call)
    if type(call) ~= "function" and way.addon then
        LoadAddon(way.addon)
        call = Lookup(way.call)
    end
    if type(call) ~= "function" then
        ns.Print("the " .. window.name .. " window could not be loaded.")
        return false
    end
    lastOpened = { name = window.name, time = GetTime() }
    call(unpack(way.args or {}))
    return true
end

-- "/charades open" without a window: the ones this client has
function S.ListText()
    local ids = {}
    for _, window in ipairs(S.WINDOWS) do
        if WayFor(window) then
            table.insert(ids, window.id)
        end
    end
    return "/charades open <window>: " .. table.concat(ids, ", ")
end

-- The windows this client has, for the Edit action window's list
function S.AvailableWindows()
    local list = {}
    for _, window in ipairs(S.WINDOWS) do
        if WayFor(window) then
            table.insert(list, window)
        end
    end
    return list
end

-- A built-in item that opens a window this client does not have stays out of the defaults
-- The default data is built when the addon loads, which may be before the game can say
-- whether a window is allowed (CanShowAchievementUI may wait for the achievement list): only
-- what never changes counts here, and opening it says the rest
function S.KeepDefaultItem(item)
    local id = S.FromStep(item.action)
    local window = id and S.Find(id)
    return id == nil or (window ~= nil and WayFor(window, true) ~= nil)
end

-- If the game blocks a window after all (the check above missed it), say what happened in plain
-- words. The game names the addon whose code was running.
local blocked = CreateFrame("Frame")
blocked:RegisterEvent("ADDON_ACTION_BLOCKED")
-- (the game's "Interface action failed because of an AddOn")
blocked:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blocked:SetScript("OnEvent", function(_, _, addon)
    if addon == addonName and lastOpened and GetTime() - lastOpened.time < 1 then
        ns.Print("the game does not let addons open " .. lastOpened.name
            .. (InCombatLockdown() and " in combat." or " now."))
        lastOpened = nil
    end
end)
