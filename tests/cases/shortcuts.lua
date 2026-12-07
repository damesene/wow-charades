-- Shortcuts: "/charades open <window>" opens a game window, the default Shortcuts category, the
-- combat check, the Edit action window's description. The mock has retail's windows without the
-- stopwatch (tests/mock.lua).

local S = ns.Shortcuts
-- The mock's windows are retail's: this case runs as retail (without GetBuildInfo the addon
-- takes WoW Forever, as the Edit action cases do)
local RETAIL = function() return "12.0.7", "1", "Dec 1 2026", 120107 end
local FOREVER = function() return "1.16.1", "1", "Dec 1 2026", 16001 end
GetBuildInfo = RETAIL
local function opened() local entry = last() return entry and entry:match("^OPEN:(.*)$") end

-- opening, by command and from an action
SlashCmdList.CHARADES("open map")
check("shortcuts: /charades open map opens the map", opened() == "map")
SlashCmdList.CHARADES("open Character")
check("shortcuts: the window's word in any case", opened() == "character:PaperDollFrame")
ns.RunAction("/charades open bags")
check("shortcuts: an action opens its window directly", opened() == "bags")
ns.CancelSequence()
SlashCmdList.CHARADES("open")
check("shortcuts: /charades open lists this client's windows", last():find("map, quests", 1, true) ~= nil
    and last():find("stopwatch", 1, true) == nil)
SlashCmdList.CHARADES("open nowhere")
check("shortcuts: an unknown window is said", last():find("no window called \"nowhere\"", 1, true) ~= nil)
SlashCmdList.CHARADES("open stopwatch")
check("shortcuts: a window the client lacks is said", last():find("not in this client", 1, true) ~= nil)
check("shortcuts: only a whole /charades open step is one", S.FromStep("/charades open map") == "map"
    and S.FromStep("/charades open map now") == nil and S.FromStep("/charades options") == nil and S.FromStep(nil) == nil)

-- in combat: open windows work, protected ones only say so (and are not opened later)
inCombat = true
SlashCmdList.CHARADES("open map")
check("shortcuts: the map opens in combat", opened() == "map")
SlashCmdList.CHARADES("open spellbook")
check("shortcuts: in combat a protected window not loaded yet only says so",
    opened() == nil and last():find("does not let addons open Spellbook in combat", 1, true) ~= nil)
rawset(CharacterFrame, "IsProtected", function() return true end)
SlashCmdList.CHARADES("open character")
check("shortcuts: in combat a loaded protected frame only says so", opened() == nil and last():find("Character", 1, true) ~= nil)
rawset(CharacterFrame, "IsProtected", nil)
PlayerSpellsFrame = CreateFrame("Frame", "PlayerSpellsFrame") -- loaded, not protected itself (its secure children are)
SlashCmdList.CHARADES("open talents")
check("shortcuts: in combat a window marked protected stays closed even when its frame says no", opened() == nil)
PlayerSpellsFrame = nil
SlashCmdList.CHARADES("open professions")
check("shortcuts: in combat Professions only says so (its book page holds secure spell buttons)",
    opened() == nil and last():find("does not let addons open Professions in combat", 1, true) ~= nil)
SlashCmdList.CHARADES("open character")
check("shortcuts: an unprotected loaded frame opens in combat", opened() == "character:PaperDollFrame")
-- WoW Forever protects its Character window in combat, though its frame does not say so
GetBuildInfo = FOREVER
SlashCmdList.CHARADES("open character")
check("shortcuts: in combat in WoW Forever Character from the menu says only a key or the wheel opens it",
    opened() == nil and last():find("opens Character only from a favorite's key or the wheel", 1, true) ~= nil)
InputUtil = { IsGamepadUIEnabled = function() return true end }
SlashCmdList.CHARADES("open character")
InputUtil = nil
check("shortcuts: with the gamepad UI on it says the gamepad UI keeps it shut",
    opened() == nil and last():find("with the gamepad UI on, Charades cannot open Character in combat", 1, true) ~= nil)
GetBuildInfo = RETAIL
inCombat = false
SlashCmdList.CHARADES("open spellbook")
check("shortcuts: out of combat a protected window opens", opened() == "spellbook")

-- a click or key press opens a window through the game's own button (a /click in the secure
-- macro), so our code does not taint the game's panel; without the button, the direct call
check("shortcuts: no click line without the game's button", S.ClickLine("/charades open character") == nil)
CreateFrame("Button", "CharacterMicroButton")
check("shortcuts: the click line names the game's button", S.ClickLine("/charades open character") == "/click CharacterMicroButton"
    and S.ClickLine("/queue /charades open character") == nil and S.ClickLine("/charades open bags") == nil)
check("shortcuts: an action that opens a window wants the secure click, but sends no chat",
    ns.WantsSecureClick("/charades open character") and not ns.HasProtectedSteps("/charades open character")
    and not ns.WantsSecureClick("/charades open bags"))
local owner = CreateFrame("Button")
owner.action = "/charades open character"
ns.CoverWithSecureButton(owner, function(item, _, secureVariant) ns.RunAction(item.action, secureVariant, true) end)
check("shortcuts: a menu item that opens a window gets the secure button", CharadesSecureOverlay.owner == owner)
local before = #log
secureClick(CharadesSecureOverlay, "LeftButton")
local clicked, direct = false, false
for index = before + 1, #log do
  clicked = clicked or log[index] == "MACRO:/click CharacterMicroButton"
  direct = direct or log[index]:find("^OPEN:character") ~= nil
end
check("shortcuts: the click opens it through the game's button, not our call", clicked and not direct)
ns.CancelSequence()
local run = ns.NewRun("/charades open character")
ns.StartMacro(run)
ns.RunAction("/charades open character", { run = run, sent = false }, true)
check("shortcuts: when the game did not run the macro, the window waits for a click (our call would taint it)",
    opened() == nil and ns.GetSequence().steps[1].status == "ready")
before = #log
secureClick(CharadesSecureKeys, "Continue")
check("shortcuts: the Continue click opens it through the game's button", log[before + 1] == "MACRO:/click CharacterMicroButton"
    and ns.GetSequence().done ~= false and (ns.GetSequence().steps[1].status == "done"))
ns.CancelSequence()
ns.RunAction("/wave; /charades open character", nil, true)
local sim = ns.SimulateAction("/wave; /charades open character", {}, {})
check("shortcuts: after a pause the window waits for a click, and the simulation says so",
    sim.steps[2] and sim.steps[2].waits == "a window after a pause")
ns.CancelSequence()
inCombat = true
ns.RunAction("/charades open character", nil, true)
check("shortcuts: in combat (no secure click) our call opens it", opened() == "character:PaperDollFrame")
inCombat = false
ns.CancelSequence()
CharadesSecureOverlay.scripts.OnLeave(CharadesSecureOverlay)
CharacterMicroButton = nil

-- a window the game does not allow (achievements where its servers have none): its call does
-- nothing there, so it is not in this client's list
CanShowAchievementUI = function() return false end
check("shortcuts: a window the game does not allow is not offered", not S.IsAvailable("achievements")
    and S.ListText():find("achievements", 1, true) == nil)
check("shortcuts: the defaults keep it (the game may not know yet when they are built)",
    S.KeepDefaultItem({ action = "/charades open achievements" }))
CanShowAchievementUI = function() return true end
check("shortcuts: when it allows it, it is", S.IsAvailable("achievements"))
CanShowAchievementUI = nil
-- WoW Forever has all the game needs for achievements, but they do not open there
GetBuildInfo = FOREVER
check("shortcuts: no Achievements in WoW Forever", not S.IsAvailable("achievements") and S.IsAvailable("character"))
GetBuildInfo = RETAIL

-- a load on demand window (the stopwatch): the client's answer about the addon decides, an
-- error in it is a no
C_AddOns = { DoesAddOnExist = function() error("no such addon list") end }
check("shortcuts: an error asking about an addon is a no", not S.IsAvailable("stopwatch"))
local loaded
C_AddOns = { DoesAddOnExist = function(name) return name == "Blizzard_TimeManager" end,
  LoadAddOn = function(name) loaded = name; Stopwatch_Toggle = function() table.insert(log, "OPEN:stopwatch") end end }
SlashCmdList.CHARADES("open stopwatch")
check("shortcuts: a load on demand window loads its addon, then opens", loaded == "Blizzard_TimeManager" and opened() == "stopwatch")
C_AddOns = { GetAddOnInfo = function() return "x", "x", "", false, "MISSING" end }
Stopwatch_Toggle = nil
check("shortcuts: an addon the client reports missing is no way", not S.IsAvailable("stopwatch"))
C_AddOns = nil

-- the Edit action window tells what it does
local r = ns.SimulateAction("/charades open map", {}, {})
check("shortcuts: described as opening its window", r.steps[1].kind == "command" and r.steps[1].description == "Opens Map" and #r.warnings == 0)
r = ns.SimulateAction("/charades open talents", {}, {})
check("shortcuts: a protected one says not in combat", r.steps[1].description:find("not in combat", 1, true) ~= nil)
GetBuildInfo = FOREVER
r = ns.SimulateAction("/charades open character", {}, {})
check("shortcuts: WoW Forever's Character opens in combat only from a key or the wheel, without the gamepad UI",
    r.steps[1].description == "Opens Character (in combat only from a key or the wheel, without the gamepad UI)")
check("shortcuts: the list's mark in WoW Forever", S.CombatMark(S.Find("spellbook")) == "in combat: key or wheel, gamepad UI off"
    and S.CombatMark(S.Find("reputation")) == "not in combat" and S.CombatMark(S.Find("map")) == nil)
GetBuildInfo = RETAIL
check("shortcuts: the list's mark on retail", S.CombatMark(S.Find("spellbook")) == "not in combat" and S.CombatMark(S.Find("character")) == nil)
r = ns.SimulateAction("/charades open character", {}, {})
check("shortcuts: retail's Character is not protected", r.steps[1].description == "Opens Character")
r = ns.SimulateAction("/charades open nowhere", {}, {})
check("shortcuts: an unknown window is a warning about the window", r.steps[1].kind == "unknown" and #r.warnings == 1
    and r.warnings[1]:find("nowhere", 1, true) ~= nil and r.warnings[1]:find("not a command", 1, true) == nil)
r = ns.SimulateAction("/charades open stopwatch", {}, {})
check("shortcuts: a window the client lacks is a warning", r.warnings[1] ~= nil and r.warnings[1]:find("not in this client", 1, true) ~= nil)

-- the default category: only for new profiles and Restore, at the bottom of the wheel, this
-- client's windows only
local function shortcutsCategory()
  for _, category in ipairs(ns.data.categories) do
    if category.defaultId == "shortcuts" then return category end
  end
end
local savedDB, savedCharDB = CharadesDB, CharadesCharDB
CharadesDB = nil; CharadesCharDB = nil; ns.InitDatabase()
local category = shortcutsCategory()
local actions = {}
for _, item in ipairs(category and category.items or {}) do actions[#actions + 1] = item.action end
check("shortcuts: a new profile has the Shortcuts category at the bottom of the wheel, with the key icon", category ~= nil
    and category.title == "Shortcuts" and category.wheelAngle == 180 and category.icon == "@key")
check("shortcuts: its windows, without the ones the client lacks, and Reload last", #actions == 10 and actions[1] == "/charades open character"
    and table.concat(actions, ","):find("stopwatch", 1, true) == nil and actions[10] == "/reload"
    and category.items[10].label == "Reload" and category.items[10].icon == "spell_nature_wispsplode")
check("shortcuts: Professions in, no Map (the quest log brings it)", actions[4] == "/charades open professions"
    and table.concat(actions, ","):find("open map", 1, true) == nil)
-- a profile from before (any older version, and the current one) does not get it
for _, version in ipairs({ 6, 10, ns.DATA_VERSION }) do
  ns.ReplaceActiveData({ version = version, categories = { { title = "Mine", items = { { label = "Roar", action = "/roar" } } } }, favorites = {} })
  check("shortcuts: a profile of version " .. version .. " does not get it", shortcutsCategory() == nil and #ns.data.categories == (version < 7 and 3 or 1))
end
ns.RestoreBuiltInCategories()
category = shortcutsCategory()
check("shortcuts: Restore built-in brings it", category ~= nil and #category.items == 10 and category.wheelAngle == 180)
local gameIcons = {}
for _, name in ipairs(ns.GameIconNames) do gameIcons[name] = true end
local iconsOk = true
for _, window in ipairs(S.WINDOWS) do iconsOk = iconsOk and gameIcons[window.icon] == true end
for _, item in ipairs(category.items) do
  local window = S.Find(S.FromStep(item.action))
  -- (an item that opens no window, Reload: one of the game's icons)
  iconsOk = iconsOk and (window and item.icon == window.icon or (not window and gameIcons[item.icon] == true))
end
check("shortcuts: every window has one of the game's icons, and the defaults use it", iconsOk)
CharadesDB, CharadesCharDB = savedDB, savedCharDB; ns.InitDatabase()
GetBuildInfo = nil
