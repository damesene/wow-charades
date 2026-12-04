-- Shortcuts: "/charades open <window>" opens a game window, the default Shortcuts category, the
-- combat check, the Edit action window's description. The mock has retail's windows without the
-- stopwatch (tests/mock.lua).

local S = ns.Shortcuts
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
SlashCmdList.CHARADES("open character")
check("shortcuts: an unprotected loaded frame opens in combat", opened() == "character:PaperDollFrame")
inCombat = false
SlashCmdList.CHARADES("open spellbook")
check("shortcuts: out of combat a protected window opens", opened() == "spellbook")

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
check("shortcuts: a new profile has the Shortcuts category at the bottom of the wheel", category ~= nil
    and category.title == "Shortcuts" and category.wheelAngle == 180)
check("shortcuts: its windows, without the ones the client lacks", #actions == 9 and actions[1] == "/charades open character"
    and table.concat(actions, ","):find("stopwatch", 1, true) == nil)
-- a profile from before (any older version, and the current one) does not get it
for _, version in ipairs({ 6, 10, ns.DATA_VERSION }) do
  ns.ReplaceActiveData({ version = version, categories = { { title = "Mine", items = { { label = "Roar", action = "/roar" } } } }, favorites = {} })
  check("shortcuts: a profile of version " .. version .. " does not get it", shortcutsCategory() == nil and #ns.data.categories == (version < 7 and 3 or 1))
end
ns.RestoreBuiltInCategories()
category = shortcutsCategory()
check("shortcuts: Restore built-in brings it", category ~= nil and #category.items == 9 and category.wheelAngle == 180)
CharadesDB, CharadesCharDB = savedDB, savedCharDB; ns.InitDatabase()
