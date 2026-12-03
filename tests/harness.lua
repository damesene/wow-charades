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
for _, f in ipairs(files) do
  assert(loadfile(f))("Charades", ns)
end
loader = nil
for i = #all, 1, -1 do if all[i].scripts.OnEvent then loader = all[i]; break end end
loader.scripts.OnEvent(loader, "ADDON_LOADED", "Charades")

for _, case in ipairs({ "core", "wheel", "options", "layout", "sequences", "ring", "general_favorites", "one_action", "wheel_size", "ring_switching", "wheel_middle", "whats_new", "editor_autosave", "editor_favorites", "action_editor" }) do
  dofile("tests/cases/" .. case .. ".lua")
end
