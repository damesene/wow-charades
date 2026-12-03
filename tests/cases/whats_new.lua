-- What's new
local entries = ns.WhatsNewEntries()
-- one entry per whatsnew folder, newest first, the newest being the TOC's version
local folders = 0
for line in io.open("Charades.toc"):lines() do if line:find("^whatsnew") then folders = folders + 1 end end
check("whats new: every version, newest first", #entries == folders and entries[1].version == TOC_VERSION and entries[#entries].version == "1.0.0")
check("whats new: the version from the TOC", ns.AddonVersion() == TOC_VERSION)
check("whats new: this version has notes", entries[1].version == TOC_VERSION and #entries[1].summary >= 1 and entries[1].html:find("<h2>", 1, true) ~= nil)
local anyPicture, wrongPicture = false, false
for _, entry in ipairs(entries) do
  for src in entry.html:gmatch('src="([^"]+)"') do
    anyPicture = true
    if not src:find("^Interface\\AddOns\\Charades\\whatsnew\\" .. entry.version:gsub("%.", "%%-") .. "\\built\\") then wrongPicture = true end
  end
  if entry.html:find("%ADDON%", 1, true) then wrongPicture = true end
end
check("whats new: pictures point into their version's built folder", anyPicture and not wrongPicture)
local listed = true
for _, toc in ipairs({ "Charades.toc", "Charades_Camelot.toc" }) do
  local tocText = io.open(toc):read("*a")
  for _, entry in ipairs(entries) do
    if not tocText:find("whatsnew\\" .. entry.version:gsub("%.", "-") .. "\\built\\notes.lua", 1, true) then listed = false end
  end
end
check("whats new: every notes.lua is in both TOCs", listed)
check("whats new: version order", ns.VersionNewer("1.10.0", "1.9.9") and not ns.VersionNewer("1.4.0", "1.4.0") and ns.VersionNewer("1.4.1", "1.4"))
check("whats new: a test build comes before its release", ns.VersionNewer("1.5.0", "1.5.0-beta1") and not ns.VersionNewer("1.5.0-beta1", "1.5.0") and ns.VersionNewer("1.5.0-beta1", "1.4.0"))
check("whats new: test builds by number, later builds after the release", ns.VersionNewer("1.5.0-beta10", "1.5.0-beta2") and ns.VersionNewer("1.4.0-3-gabc", "1.4.0") and ns.VersionNewer("1.5.0-rc1", "1.5.0-beta3"))

-- a new install: nothing saved yet
local savedDB, savedCharDB = CharadesDB, CharadesCharDB
CharadesDB, CharadesCharDB = nil, nil
ns.InitDatabase()
check("whats new: a new install is recognised", ns.freshInstall == true)
CharadesDB, CharadesCharDB = savedDB, savedCharDB
ns.InitDatabase()
check("whats new: an existing install is not new", ns.freshInstall == false)

local function login()
  ns.InitWhatsNew()
  if CharadesWhatsNewEvents then CharadesWhatsNewEvents.scripts.OnEvent(CharadesWhatsNewEvents, "PLAYER_ENTERING_WORLD") end
end
-- an update shows the popup once, a few seconds after entering the world
if CharadesWhatsNewPopup then CharadesWhatsNewPopup:Hide() end
ns.freshInstall = false
ns.db.lastSeenVersion = "1.2.0"
login()
check("whats new: not before the delay", not (CharadesWhatsNewPopup and CharadesWhatsNewPopup.shown) and ns.db.lastSeenVersion == "1.2.0")
runNextFrame()
check("whats new: shown after an update", CharadesWhatsNewPopup ~= nil and CharadesWhatsNewPopup.shown and CharadesWhatsNewPopup.title.text:find(TOC_VERSION, 1, true) ~= nil
    and CharadesWhatsNewPopup.title.text:find("what's new", 1, true) ~= nil)
check("whats new: seen once shown", ns.db.lastSeenVersion == TOC_VERSION)
check("whats new: the summary in the popup", CharadesWhatsNewPopup.text.text:find(entries[1].summary[1], 1, true) ~= nil)
check("whats new: the Charades icon before the title", CharadesWhatsNewPopup.logo.tex == ns.ICON and CharadesWhatsNewPopup.logo.shown)
CharadesWhatsNewPopup.more.scripts.OnClick(CharadesWhatsNewPopup.more)
check("whats new: Show more opens the window on this version", CharadesWhatsNew.shown and not CharadesWhatsNewPopup.shown and CharadesWhatsNew.title.text == "Charades " .. TOC_VERSION
    and CharadesWhatsNew.html.text == entries[1].html)
local older = CharadesWhatsNew.versionButtons[3]
older.scripts.OnClick(older)
check("whats new: a version on the left shows its notes", CharadesWhatsNew.html.text == entries[3].html and CharadesWhatsNew.title.text == "Charades " .. entries[3].version)
CharadesWhatsNew:Hide()
CharadesWhatsNewPopup:Hide()
login()
runNextFrame()
check("whats new: not again for the same version", not CharadesWhatsNewPopup.shown)
-- a quick /reload before it showed keeps it for the next login
ns.db.lastSeenVersion = "1.2.0"
login()
check("whats new: not seen until shown", ns.db.lastSeenVersion == "1.2.0")
runNextFrame()
CharadesWhatsNewPopup:Hide()
-- coming back from a newer version does not mark the older one, so the newer shows only once
ns.db.lastSeenVersion = "9.0.0"
login()
runNextFrame()
check("whats new: nothing after going back to an older version", not CharadesWhatsNewPopup.shown and ns.db.lastSeenVersion == "9.0.0")
-- turned off on the General page: no popup after an update
check("whats new: on by default", ns.db.showWhatsNew == true)
CharadesGeneral.scripts.OnShow(CharadesGeneral)
check("whats new: a checkbox on the General page", CharadesGeneral.whatsNewCheck.checked == true)
CharadesGeneral.whatsNewCheck.checked = false
CharadesGeneral.whatsNewCheck.scripts.OnClick(CharadesGeneral.whatsNewCheck)
check("whats new: the checkbox turns it off", ns.db.showWhatsNew == false)
ns.db.lastSeenVersion = "1.2.0"
login()
runNextFrame()
check("whats new: off means no popup", not CharadesWhatsNewPopup.shown and ns.db.lastSeenVersion == "1.2.0")
ns.db.showWhatsNew = true
-- a version without notes shows nothing
local realVersion = GetAddOnMetadata
GetAddOnMetadata = function(_, key) if key == "Version" then return "9.9.9" end end
ns.db.lastSeenVersion = TOC_VERSION
login()
runNextFrame()
check("whats new: a version without notes shows nothing", not CharadesWhatsNewPopup.shown)
GetAddOnMetadata = realVersion
-- an install from before What's new (1.2: nothing remembered) gets the popup
ns.freshInstall = false
ns.db.lastSeenVersion = nil
ns.db.welcomePending = nil
login()
runNextFrame()
check("whats new: an update from 1.2 shows the popup", CharadesWhatsNewPopup.shown and CharadesWhatsNewPopup.title.text:find("what's new", 1, true) ~= nil and ns.db.lastSeenVersion == TOC_VERSION)
CharadesWhatsNewPopup:Hide()
-- a new install gets the welcome
ns.freshInstall = true
ns.db.lastSeenVersion = nil
login()
runNextFrame()
check("whats new: a new install is welcomed", CharadesWhatsNewPopup.shown and CharadesWhatsNewPopup.title.text:find("Welcome", 1, true) ~= nil and ns.db.lastSeenVersion == TOC_VERSION)
CharadesWhatsNewPopup:Hide()
-- a /reload before the welcome showed keeps the welcome
ns.freshInstall = true
ns.db.lastSeenVersion = nil
ns.InitWhatsNew()
ns.freshInstall = false
login()
runNextFrame()
check("whats new: the welcome survives a quick reload", CharadesWhatsNewPopup.shown and CharadesWhatsNewPopup.title.text:find("Welcome", 1, true) ~= nil and ns.db.welcomePending == nil)
CharadesWhatsNewPopup:Hide()
ns.freshInstall = false
-- not in combat: it waits for the end of it
ns.db.lastSeenVersion = "1.0.0"
inCombat = true
login()
runNextFrame()
check("whats new: waits in combat", not CharadesWhatsNewPopup.shown)
inCombat = false
CharadesWhatsNewEvents.scripts.OnEvent(CharadesWhatsNewEvents, "PLAYER_REGEN_ENABLED")
check("whats new: shown when combat ends", CharadesWhatsNewPopup.shown)
CharadesWhatsNewPopup:Hide()
-- the options: the version by the title and the button
check("whats new: version by the title in the options", CharadesEditor.title.text == "Charades " .. TOC_VERSION)
-- What's new at the bottom of every Charades options page, gone on other pages
for _, page in ipairs({ CharadesEditor, CharadesGeneral, CharadesKeyBindings }) do
  page:Hide()
end
check("whats new: no options button while no Charades page shows", not (CharadesWhatsNewOptionsButton and CharadesWhatsNewOptionsButton.shown))
local onEvery = true
for _, page in ipairs({ CharadesEditor, CharadesGeneral, CharadesKeyBindings }) do
  page:Show()
  if not CharadesWhatsNewOptionsButton.shown then onEvery = false end
  page:Hide()
  if CharadesWhatsNewOptionsButton.shown then onEvery = false end
end
check("whats new: the button on every Charades options page", onEvery)
CharadesGeneral:Show()
CharadesWhatsNewOptionsButton.scripts.OnClick(CharadesWhatsNewOptionsButton)
check("whats new: the options button opens the window", CharadesWhatsNew.shown and CharadesWhatsNew.selected == entries[1].version)
CharadesGeneral:Hide()
CharadesWhatsNew:Hide()
SlashCmdList.CHARADES("whatsnew")
check("whats new: /charades whatsnew", CharadesWhatsNew.shown)
CharadesWhatsNew:Hide()
ns.db.lastSeenVersion = TOC_VERSION
SlashCmdList.CHARADES("reset-whatsnew")
check("whats new: /charades reset-whatsnew forgets the seen version", ns.db.lastSeenVersion == nil)
ns.freshInstall = false
login()
runNextFrame()
check("whats new: so the popup shows again", CharadesWhatsNewPopup.shown)
CharadesWhatsNewPopup:Hide()
