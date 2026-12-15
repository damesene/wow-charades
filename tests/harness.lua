-- Runs the automated checks against a mocked WoW API: lua5.1 tests/harness.lua (from the
-- repository root). Every check prints OK or FAIL; no FAIL lines expected.
-- The cases run in this order and build on each other (the earlier ones leave data the later
-- ones use); a new case goes into the file of its area, or a new file added to the list.
dofile("tests/mock.lua")

-- 2.x saved data to test migration
CharadesDB = { minimapAngle = 10, closeAfterUse = true, categories = { { title = "Pozdravy", emotes = { { token = "WAVE", label = "Zamávat" } } }, { title = "Moje", emotes = { { token = "ROAR", label = "Řev" } } } }, favorites = { "ROAR" } }
ns = {}
-- The version and the files as the TOC says them (both TOCs load the same files)
local function TocFiles(path)
  local files = {}
  for line in io.lines(path) do
    if line ~= "" and not line:find("^#") then files[#files + 1] = (line:gsub("\\", "/")) end
  end
  return files
end
TOC_VERSION = io.open("Charades.toc"):read("*a"):match("## Version: (%S+)")
GetAddOnMetadata = function(_, key) if key == "Version" then return TOC_VERSION end end
local files = TocFiles("Charades.toc")
check("both TOCs load the same files", table.concat(files, ",") == table.concat(TocFiles("Charades_Camelot.toc"), ","))
-- The addon's files see the globals through this table: what they write and what they look up
-- in vain is noted (a local used before its declaration becomes a global without a word)
addonWrites, addonMisses = {}, {}
local addonEnv = setmetatable({}, {
  __index = function(_, key) local value = _G[key]; if value == nil then addonMisses[key] = true end; return value end,
  __newindex = function(_, key, value) addonWrites[key] = true; _G[key] = value end,
})
for _, f in ipairs(files) do
  local chunk = assert(loadfile(f))
  setfenv(chunk, addonEnv)
  chunk("Charades", ns)
end
loader = nil
for i = #all, 1, -1 do if all[i].scripts.OnEvent then loader = all[i]; break end end
loader.scripts.OnEvent(loader, "ADDON_LOADED", "Charades")

for _, case in ipairs({ "core", "wheel", "options", "layout", "sequences", "ring", "general_favorites", "one_action", "wheel_size", "ring_switching", "wheel_middle", "wheel_direction", "wheel_places", "whats_new", "editor_autosave", "editor_favorites", "action_editor", "broker", "gamepad", "shortcuts", "combat" }) do
  dofile("tests/cases/" .. case .. ".lua")
end


-- The addon's own globals only (a forgotten "local" shows here), and no lookups of globals the game
-- does not have (a misspelt name, a local used before its declaration). Game globals the mock
-- leaves out are listed: a new one goes here, or into tests/mock.lua.
local GAME_GLOBALS_NOT_MOCKED = {
  "CANCEL", "C_AddOns", "C_Item", "ChatEdit_GetLastTellTarget", "ChatTypeInfo", "GetBuildInfo", "GetFileIDFromPath", "GetLooseMacroIcons",
  "GetLooseMacroItemIcons", "GetMacroItemIcons", "GetSheathState", "HideUIPanel", "InterfaceOptionsFrame",
  "IsEquippedItem", "IsLeftAltKeyDown", "IsLeftControlKeyDown", "IsLeftShiftKeyDown", "IsMetaKeyDown",
  "IsModifiedClick", "IsRightAltKeyDown", "IsRightControlKeyDown", "IsRightShiftKeyDown", "PlaySound", "SOUNDKIT",
  "SettingsPanel", "UnitRace",
  -- (the gamepad UI switch: WoW Forever)
  "InputUtil",
  -- (the game's secure commands: IsSecureCmd in newer clients, which keep their list private)
  "IsSecureCmd", "SecureCmdList",
  -- (gamepad support: nil in clients without it, the addon checks)
  "C_GamePad",
  -- (another addon's: a broker display brings it)
  "LibStub",
  -- (saved variables: nil until the game loads them)
  "CharadesDB", "CharadesCharDB",
}
local function Unexpected(names, allowed)
  local list = {}
  for name in pairs(names) do
    if not allowed(name) then list[#list + 1] = name end
  end
  table.sort(list)
  return table.concat(list, ", ")
end
local wrote = Unexpected(addonWrites, function(name)
  return name:find("^Charades") or name:find("^BINDING_") or name:find("^SLASH_CHARADES")
end)
check("globals: the addon writes only its own" .. (wrote ~= "" and " (not: " .. wrote .. ")" or ""), wrote == "")
local missed = Unexpected(addonMisses, function(name) return IndexOfList(GAME_GLOBALS_NOT_MOCKED, name) end)
check("globals: the addon looks up only the game's" .. (missed ~= "" and " (not: " .. missed .. ")" or ""), missed == "")
