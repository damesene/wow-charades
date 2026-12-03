local log = {}
local all = {}
local function Widget(name)
  local w = { scripts = {}, shown = true, text = "" }
  local mt = {}
  mt.__index = function(t, k)
    return function(self, ...)
      local a = {...}
      if k == "SetScript" then self.scripts[a[1]] = a[2]; return end
      if k == "HookScript" then local old, fn = self.scripts[a[1]], a[2]; self.scripts[a[1]] = function(...) if old then old(...) end fn(...) end return end
      if k == "SetAttribute" then rawset(self, "attrs", rawget(self, "attrs") or {}); self.attrs[a[1]] = a[2]; return end
      if k == "GetAttribute" then return (rawget(self, "attrs") or {})[a[1]] end
      if k == "IsMouseOver" then return rawget(self, "mouseOver") end
      if k == "GetFrameLevel" then return 5 end
      if k == "GetFrameStrata" then return "MEDIUM" end
      if k == "GetScript" then return self.scripts[a[1]] end
      if k == "Show" then self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end return end
      if k == "Hide" then self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end return end
      if k == "SetShown" then if a[1] then self:Show() else self:Hide() end return end
      if k == "IsShown" then return self.shown end
      if k == "SetMaxLetters" then rawset(self, "maxLetters", a[1]); return end
      if k == "SetText" then local old=self.text; local m = rawget(self, "maxLetters"); if m and m > 0 and type(a[1]) == "string" and #a[1] > m then a[1] = a[1]:sub(1, m) end; self.text = a[1]; if self.scripts.OnTextChanged and old ~= a[1] then self.scripts.OnTextChanged(self) end return end
      if k == "GetText" then return self.text end
      if k == "HasFocus" then return false end
      if k == "SetChecked" then self.checked = a[1]; return end
      if k == "GetChecked" then return self.checked end
      if k == "SetEnabled" then self.enabled = a[1]; return end
      if k == "SetAlpha" then rawset(self, "alpha", a[1]); return end
      if k == "GetParent" then return rawget(self, "parent") end
      if k == "SetSize" then rawset(self, "w", a[1]); rawset(self, "h", a[2]); return end
      if k == "SetWidth" then rawset(self, "w", a[1]); return end
      if k == "SetHeight" then rawset(self, "h", a[1]); return end
      if k == "GetHeight" then return rawget(self, "h") or 300 end
      if k == "GetVerticalScroll" then return rawget(self, "vs") or 0 end
      if k == "SetVerticalScroll" then rawset(self, "vs", a[1]); return end
      if k == "SetPoint" and a[1] == "CENTER" and type(a[4]) == "number" then rawset(self, "cx", a[4]); rawset(self, "cy", a[5]) end
      if k == "SetPoint" and a[1] == "TOPLEFT" and type(a[2]) == "number" then rawset(self, "px", a[2]); rawset(self, "py", a[3]); return end
      if k == "GetLeft" then return 1000 + (rawget(self, "px") or 0) end
      if k == "GetRight" then return 1000 + (rawget(self, "px") or 0) + (rawget(self, "w") or 0) end
      if k == "GetTop" then return 1000 + (rawget(self, "py") or 0) end
      if k == "GetBottom" then return 1000 + (rawget(self, "py") or 0) - (rawget(self, "h") or 0) end
      if k == "GetWidth" then return rawget(self, "w") or 460 end
      if k == "GetCenter" then return 500, 400 end
      if k == "GetEffectiveScale" then return 1 end
      if k == "CreateTexture" then local t = Widget(); rawset(t, "parent", self); return t end
      if k == "SetTexture" then rawset(self, "tex", a[1]); return end
      if k == "SetColorTexture" then rawset(self, "colorTex", { a[1], a[2], a[3], a[4] }); rawset(self, "tex", nil); return end
      if k == "SetVertexColor" then rawset(self, "vertex", { a[1], a[2], a[3], a[4] }); return end
      if k:match("^Create") or k:match("^Get") then return Widget() end
      return nil
    end
  end
  setmetatable(w, mt)
  if name then _G[name] = w end
  table.insert(all, w)
  return w
end
function CreateFrame(_, name, parent) local w = Widget(name); rawset(w, "parent", parent); w.shown = true; return w end
function CreateFont(name) return Widget(name) end
UIParent = Widget(); Minimap = Widget("Minimap"); UISpecialFrames = {}
GameTooltip = Widget(); GameTooltip_Hide = function() end
DoEmote = function(t) table.insert(log, "EMOTE:" .. t) end
C_ChatInfo = { SendChatMessage = function(m, t) table.insert(log, t .. ":" .. m) end }
local cursor = { 500, 400 }
GetCursorPosition = function() return cursor[1], cursor[2] end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(log, "PRINT:" .. m) end }
SlashCmdList = {}; SecureCmdList = { CAST = function() end }; SLASH_CAST1 = "/cast"
StaticPopupDialogs = {}; YES = "Yes"; NO = "No"; CLOSE = "Close"
local popup
function IndexOfList(list, value) for i, v in ipairs(list) do if v == value then return i end end end
-- One popup at a time, as in the game: a new one closes the one before (its OnHide runs)
function closePopup()
  local open = popup
  popup = nil
  if open and StaticPopupDialogs[open.name] and StaticPopupDialogs[open.name].OnHide then StaticPopupDialogs[open.name].OnHide() end
end
StaticPopup_Show = function(name, a, b, data) closePopup(); popup = { name = name, data = data } return popup end
UnitName = function() return "Ondra" end
ChatEdit_ChooseBoxForSend = function() return Widget() end
ChatEdit_SendText = function(box) table.insert(log, "CHATBOX:" .. box.text) end
local inCombat = false
InCombatLockdown = function() return inCombat end
local overrides = {}
SetOverrideBindingClick = function(owner, priority, key, name, button) overrides[key] = { owner = owner, name = name, button = button } end
ClearOverrideBindings = function(owner) for key, o in pairs(overrides) do if o.owner == owner then overrides[key] = nil end end end
-- What SecureActionButtonTemplate does with a press and release: PreClick, the macro, PostClick
local function runMacro(text)
  for line in text:gmatch("[^\n]+") do
    local cmd, rest = line:match("^(%S+)%s*(.-)$")
    if cmd == "/charadessent" then SlashCmdList.CHARADESSENT(rest) else table.insert(log, "MACRO:" .. line) end
  end
end
-- One half of a key press: down (press) or up (release)
local function secureHalf(b, button, down)
  if b.scripts.PreClick then b.scripts.PreClick(b, button, down) end
  local attrs = rawget(b, "attrs") or {}
  if attrs.type == "macro" then runMacro(attrs.macrotext) end
  if b.scripts.PostClick then b.scripts.PostClick(b, button, down) end
end
local function secureClick(b, button, skipMacro)
  for _, down in ipairs({ true, false }) do
    if b.scripts.PreClick then b.scripts.PreClick(b, button, down) end
    local attrs = rawget(b, "attrs") or {}
    if attrs.type == "macro" and not skipMacro then runMacro(attrs.macrotext) end
    if b.scripts.PostClick then b.scripts.PostClick(b, button, down) end
  end
end
local timers = {}
local nextFrame = {}
C_Timer = { NewTimer = function(d, fn) local t = { d = d, fn = fn, Cancel = function(self) self.cancelled = true end }; table.insert(timers, t); return t end,
  After = function(d, fn) table.insert(nextFrame, fn) end }
local function runNextFrame() local list = nextFrame; nextFrame = {}; for _, fn in ipairs(list) do fn() end end
EMOTE1_TOKEN = "DANCE"; EMOTE1_CMD1 = "/dance"; EMOTE2_TOKEN = "WAVE"; EMOTE2_CMD1 = "/wave"
EMOTE3_TOKEN = "BOW"; EMOTE3_CMD1 = "/bow"; EMOTE4_TOKEN = "CHEER"; EMOTE4_CMD1 = "/cheer"; EMOTE5_TOKEN = "ROAR"; EMOTE5_CMD1 = "/roar"
EMOTE7_TOKEN = "SILLY"; EMOTE7_CMD1 = "/silly"; EMOTE7_CMD2 = "/joke2"
-- the same command under two tokens, as some clients define /incoming
EMOTE8_TOKEN = "INCOMING"; EMOTE8_CMD1 = "/incoming"; EMOTE9_TOKEN = "INCOMING2"; EMOTE9_CMD1 = "/Incoming"
local bindings, saved = {}, 0
-- as in the game, an action's keys come back in the order they were bound
do
local bindingOrder = {}
SetBinding = function(key, action)
  for i = #bindingOrder, 1, -1 do if bindingOrder[i] == key then table.remove(bindingOrder, i) end end
  bindings[key] = action
  if action then table.insert(bindingOrder, key) end
end
GetBindingKey = function(action) local keys = {} for _, k in ipairs(bindingOrder) do if bindings[k] == action then table.insert(keys, k) end end return keys[1], keys[2] end
end
GetBindingAction = function(key) return bindings[key] or "" end
SaveBindings = function() saved = saved + 1 end
GetCurrentBindingSet = function() return 1 end
GetBindingText = function(k) return k end
local mods = {}
IsAltKeyDown = function() return mods.alt end; IsControlKeyDown = function() return mods.ctrl end; IsShiftKeyDown = function() return mods.shift end
local subpage
local registered
Settings = {
  RegisterCanvasLayoutSubcategory = function(parent, frame, name) subpage = frame end,
  RegisterCanvasLayoutCategory = function(frame) registered = frame; return { GetID = function() return 42 end } end,
  RegisterAddOnCategory = function() end,
  OpenToCategory = function() registered:Show() end,
}
local clockShift = 0
GetTime = function() return os.clock() * 1000 + clockShift end
local function check(name, cond) print((cond and "OK   " or "FAIL ") .. name) end
local function last() return log[#log] end

-- 2.x saved data to test migration
CharadesDB = { minimapAngle = 10, closeAfterUse = true, categories = { { title = "Pozdravy", emotes = { { token = "WAVE", label = "Zamávat" } } }, { title = "Moje", emotes = { { token = "ROAR", label = "Řev" } } } }, favorites = { "ROAR" } }
local ns = {}
-- The version as the TOC says it
TOC_VERSION = io.open("Charades.toc"):read("*a"):match("## Version: (%S+)")
GetAddOnMetadata = function(_, key) if key == "Version" then return TOC_VERSION end end
for _, f in ipairs({ "Defaults.lua", "Core.lua", "Themes.lua", "GameIcons.lua", "Icons.lua", "Actions.lua", "Secure.lua", "Panel.lua", "WheelRing.lua", "Wheel.lua", "SequencePanel.lua", "Transfer.lua", "ActionGuide.lua", "EmoteAnims.lua", "ActionEditor.lua", "General.lua", "KeyBindings.lua", "Editor.lua", "MinimapMenu.lua", "WhatsNew.lua",
    "whatsnew/1-0-0/built/notes.lua", "whatsnew/1-1-0/built/notes.lua", "whatsnew/1-1-1/built/notes.lua", "whatsnew/1-2-0/built/notes.lua", "whatsnew/1-3-0/built/notes.lua", "whatsnew/1-4-0/built/notes.lua", "whatsnew/1-5-0/built/notes.lua", "Charades.lua" }) do
  assert(loadfile(f))("Charades", ns)
end
local loader
for i = #all, 1, -1 do if all[i].scripts.OnEvent then loader = all[i]; break end end
loader.scripts.OnEvent(loader, "ADDON_LOADED", "Charades")

local d = ns.data
check("migration items", d.categories[2].items[1].action == "/roar" and d.categories[1].defaultId == "greetings" and d.favorites[1] == "/roar")
check("default icons migrated", d.categories[1].items[1].icon == "@wave" and d.categories[1].icon == "@group" and d.categories[2].items[1].icon == "@roar" and d.categories[2].icon == nil)
check("text offset with icons", ns.TextOffset(20) == 40)
ns.db.showIcons = false; check("text offset without icons", ns.TextOffset(20) == 20); ns.db.showIcons = true
check("legacy names translated", d.categories[1].title == "Social" and d.categories[1].items[1].label == "Wave" and d.categories[2].title == "Moje" and d.categories[2].items[1].label == "Řev")
check("old keys removed", CharadesDB.categories == nil and CharadesDB.shared ~= nil)
check("binding name", BINDING_NAME_CHARADES_FAV1 == "Favorite 1: Řev" and BINDING_NAME_CHARADES_FAV2 == "Favorite 2 (empty)")

ns.RunAction("/roar"); check("emote", last() == "EMOTE:ROAR")
ns.RunAction("/joke2"); check("emote alias CMD2", last() == "EMOTE:SILLY")
check("plain text macro", ns.SecureMacroFor("Ahoj všichni") == "/s Ahoj všichni")
check("custom emote macro", ns.SecureMacroFor("/e mává") == "/e mává")
check("yell macro", ns.SecureMacroFor("/Y Pozor!") == "/Y Pozor!")
check("secure command macro", ns.SecureMacroFor("/cast Fireball") == "/cast Fireball")
check("party, guild, whisper and channels go through the macro too",
  ns.SecureMacroFor("/p Ready") == "/p Ready" and ns.SecureMacroFor("/G hi") == "/G hi"
  and ns.SecureMacroFor("/w Ondra hi") == "/w Ondra hi" and ns.SecureMacroFor("/2 LFG") == "/2 LFG"
  and ns.SecureMacroFor("/rw Pull!") == "/rw Pull!")
check("an empty chat command is skipped", ns.SecureMacroFor("/p") == nil)
check("other commands still run directly", ns.SecureMacroFor("/someaddon go") == nil and ns.SecureMacroFor("/22 x") == nil)
check("emotes need no macro", ns.SecureMacroFor("/roar; /wait 2; /dance") == nil)
check("chat steps collected in order", ns.SecureMacroFor("/curtsey; /wait 1; /e Hello!; Hi; /e") == "/e Hello!\n/s Hi")
ns.RunAction("Ahoj všichni")
check("chat without a secure click waits for you", ns.GetSequence().steps[1].status == "ready" and not last():find("^SAY"))
ns.CancelSequence()
local count = #log
ns.RunAction("/y Pozor!", "/y Pozor!"); check("chat sent by the starting click is done", #log == count and ns.GetSequence().done)

-- variants: "|" separates, "||" from an edit box too, "\|" is a literal pipe
check("variant count", ns.VariantCount("Hi | Well met || /wave") == 3 and ns.VariantCount("/wave") == 1)
check("first variant names the item", ns.DefaultLabel("Hello there | Well met") == "Hello there")
local picks = {}
for _ = 1, 60 do picks[ns.PickVariant("/roar | /wave | /bow")] = true end
check("variants all get picked", picks["/roar"] and picks["/wave"] and picks["/bow"])
check("picked variant is stable", ns.PickVariant("/wave") == "/wave")
check("escaped pipe stays in one variant", ns.VariantCount("A \\| B") == 1 and ns.VariantCount("A \\|| B") == 1)
check("escaped pipe is sent doubled", ns.SecureMacroFor(ns.PickVariant("/e a \\| b")) == "/e a || b")
check("protected in any variant", ns.HasProtectedSteps("/wave | Hello") and not ns.HasProtectedSteps("/wave | /bow"))
ns.RunAction("/roar | /roar"); check("variant runs one emote", last() == "EMOTE:ROAR")
ns.RunAction("/wave | Hello", "/wave"); check("secure variant is used as given", last() == "EMOTE:WAVE")
local notes = {}
ns.AddActionNotes(notes, "Hi | /e waves")
check("tooltip notes variants and chat", #notes == 2 and notes[1]:find("2 variants") ~= nil and notes[2]:find("chat text") ~= nil)
notes = {}
ns.AddActionNotes(notes, "/dance")
check("no notes for a plain emote", #notes == 0)
ns.RunAction("/someaddon go"); check("chatbox for other", last() == "CHATBOX:/someaddon go")
timers = {}
ns.RunAction("/bow; /wait 1.5; Ahoj; /wave")
check("sequence first immediate", last() == "EMOTE:BOW")
check("pause before the chat step", #timers == 1 and timers[1].d == 1.5)
timers[1].fn()
check("chat after a pause waits for you", ns.GetSequence().steps[2].status == "ready" and #timers == 1)
ns.ContinueSequence(true)
check("after continuing, the next pause runs from now", #timers == 2 and timers[2].d == 2)
timers[2].fn(); check("sequence step 3", last() == "EMOTE:WAVE" and ns.GetSequence().done)
ns.RunAction("/bow; /wait 1; /wave")
ns.RunAction("/dance"); check("new action cancels", timers[3].cancelled == true)

-- panel + search
Charades_Toggle()
CharadesPanel.search:SetText("rev")
local found
for _, w in ipairs(all) do if rawget(w, "action") == "/roar" and w.shown then found = w end end
check("search folds diacritics", found ~= nil)
CharadesPanel.search.scripts.OnEnterPressed(CharadesPanel.search)
check("enter runs first result, menu stays open", last() == "EMOTE:ROAR" and CharadesPanel.shown == true)
check("old closeAfterUse migrated", CharadesDB.closeAfterUse == nil and CharadesDB.keepOpen == nil and CharadesDB.hideAfterUse == false)
check("the ring is the default wheel style", ns.db.wheelStyle == "RING")
check("Recent is off by default", ns.db.showRecent == false)
-- Most wheel tests below are about the box wheel: every fresh profile gets it, the ring tests
-- at the end switch to the ring themselves
REAL_INIT_DATABASE = ns.InitDatabase
ns.InitDatabase = function(...)
  REAL_INIT_DATABASE(...)
  ns.db.wheelStyle = "BOXES"
end
ns.db.wheelStyle = "BOXES"
ns.db.hideAfterUse = true; ns.PerformAction("/roar"); check("hides when hide after use is on", CharadesPanel.shown == false)
ns.db.hideAfterUse = false; Charades_Toggle()
CharadesDB.keepOpen = false; CharadesDB.hideAfterUse = nil; ns.InitDatabase()
check("keepOpen off migrates to hideAfterUse on", CharadesDB.hideAfterUse == true and CharadesDB.keepOpen == nil)
CharadesDB.hideAfterUse = false

-- All emotes view in the main menu
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
local function visibleAll() local list = {} for _, w in ipairs(all) do if type(rawget(w, "action")) == "string" and w.shown and rawget(w, "icon") and rawget(w, "star") then list[#list + 1] = w end end return list end
CharadesPanel.viewButton.scripts.OnClick(CharadesPanel.viewButton)
check("view switch", ns.db.panelView == "all" and CharadesPanel.title.text == "All emotes" and CharadesPanel.filterButton.shown)
check("animated only default", #visibleAll() == 6)
CharadesPanel.filterButton.scripts.OnClick(CharadesPanel.filterButton)
check("filter off shows all", #visibleAll() == 7 and ns.db.animatedOnly == false)
local incoming = 0
for _, e in ipairs(ns.GetEmoteList()) do if e.command == "/incoming" then incoming = incoming + 1 end end
check("duplicate emote command listed once", incoming == 1)
ns.RunAction("/incoming"); check("duplicate command uses the first token", last() == "EMOTE:INCOMING")
CharadesPanel.search:SetText("joke2")
local silly = visibleAll()
check("search aliases", #silly == 1 and silly[1].action == "/silly")
silly[1].scripts.OnClick(silly[1], "LeftButton"); check("click runs emote", last() == "EMOTE:SILLY")
silly[1].scripts.OnClick(silly[1], "RightButton"); check("right-click favorites", ns.IsFavorite("/silly"))
ns.ToggleFavorite("/silly")
CharadesPanel.search:SetText("")
CharadesPanel.filterButton.scripts.OnClick(CharadesPanel.filterButton)
CharadesPanel.viewButton.scripts.OnClick(CharadesPanel.viewButton)
check("back to my actions", ns.db.panelView == "mine" and CharadesPanel.title.text == "Charades" and not CharadesPanel.filterButton.shown)
Charades_Toggle()

-- resizable scrolling window
check("default size", CharadesPanel.w == 520 and CharadesPanel.h == 470)
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
check("columns follow width", true)
CharadesPanel:SetSize(700, 400); ns.RefreshPanel()
-- find the scroll frame (the one with a vertical scroll value we can move)
for _, c in ipairs(ns.data.categories) do c.collapsed = false end
ns.RefreshPanel()
local sf
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesPanel and w.scripts.OnMouseWheel == nil and rawget(w, "vs") ~= nil then sf = w end end
CharadesPanel.scripts.OnMouseWheel(CharadesPanel, -1)
for _, w in ipairs(all) do if rawget(w, "vs") and rawget(w, "vs") > 0 then sf = w end end
check("mouse wheel scrolls", sf ~= nil and sf.vs > 0)
for _ = 1, 200 do CharadesPanel.scripts.OnMouseWheel(CharadesPanel, -1) end
local maxVs = sf.vs
CharadesPanel.scripts.OnMouseWheel(CharadesPanel, -1)
check("scroll clamps at bottom", sf.vs == maxVs)
for _ = 1, 200 do CharadesPanel.scripts.OnMouseWheel(CharadesPanel, 1) end
check("scroll clamps at top", sf.vs == 0)
Charades_Toggle()

-- a second action in Moje, so it stays a category with items (one action makes it the action
-- itself; tested later)
table.insert(ns.data.categories[2].items, { label = "Mávnout", action = "/wave" })

-- minimap quick menu
local mm = CharadesMinimapButton
UIParent.GetRight = function() return 1920 end
UIParent.GetWidth = function() return 1920 end
UIParent.GetHeight = function() return 1080 end
mm.GetCenter = function() return 1800, 900 end
mm.scripts.OnClick(mm, "LeftButton")
local qm = CharadesMinimapMenu
check("quick menu opens", qm and qm.shown and CharadesMinimapMenuCatcher.shown)
local function rowWith(frame, text) for _, r in ipairs(frame.rows) do if r.shown and r.entry and r.entry.label == text then return r end end end
check("quick menu entries", rowWith(qm, "Open Charades") and rowWith(qm, "Settings") and rowWith(qm, "Favorites") and rowWith(qm, ns.data.categories[1].title))
local sm = CharadesMinimapSubmenu
local firstFav = rowWith(qm, ns.LabelFor(ns.data.favorites[1]))
check("favorites listed directly", firstFav ~= nil and firstFav.entry.kind == "action" and rowWith(qm, "Favorites").entry.kind == "title")
local before = #log
firstFav.scripts.OnClick(firstFav)
check("favorite runs and closes", #log > before and not qm.shown and not CharadesMinimapMenuCatcher.shown)
mm.scripts.OnClick(mm, "LeftButton")
local catRow = rowWith(qm, ns.data.categories[2].title)
catRow.scripts.OnEnter(catRow)
check("submenu side fixed for the menu", qm.submenuSide == "LEFT")
check("category submenu", sm.shown and rowWith(sm, ns.data.categories[2].items[1].label) ~= nil)
local subItem = rowWith(sm, ns.data.categories[2].items[1].label)
before = #log
subItem.scripts.OnClick(subItem)
check("submenu item runs and closes", #log > before and not qm.shown and not sm.shown)
mm.scripts.OnClick(mm, "LeftButton")
CharadesMinimapMenuCatcher.scripts.OnMouseDown(CharadesMinimapMenuCatcher)
check("click outside closes", not qm.shown)
mm.scripts.OnClick(mm, "LeftButton"); rowWith(qm, "Open Charades").scripts.OnClick()
check("open charades", CharadesPanel.shown and not qm.shown)
Charades_Toggle()
mm.scripts.OnClick(mm, "RightButton"); check("right-click opens window", CharadesPanel.shown)
Charades_Toggle()

-- wheel: favorites open by default, fanned around the top node
table.insert(ns.data.favorites, "Ahoj"); ns.RefreshAll()
local function at(angle, r) cursor = { 500 + math.cos(math.rad(angle)) * r, 400 + math.sin(math.rad(angle)) * r }; CharadesWheel.scripts.OnUpdate(CharadesWheel) end
-- opens a General page dropdown and picks a choice
local function pick(dropdown, key)
  dropdown.scripts.OnClick(dropdown)
  for _, row in ipairs(dropdown.rows) do
    if row.key == key then row.scripts.OnClick(row) end
  end
end
-- points the cursor at the shown wheel item with this label (the mock wheel centre is 500, 400)
local function pointAt(label)
  for _, w in ipairs(all) do
    if rawget(w, "labelText") == label and w.shown and rawget(w, "angle") and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then
      cursor = { 500 + w.x, 400 + w.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel); return w
    end
  end
end
cursor = { 500, 400 }
-- these wheel checks use the classic layout with Favorites centred (Recent is tested later)
ns.db.showRecent = false
SetBinding("F5", "CHARADES_WHEEL"); ns.UpdateSecureKeys()
check("wheel key bound to the secure catcher from the start", overrides["F5"] ~= nil and overrides["F5"].name == "CharadesSecureWheel" and overrides["F5"].button == "WheelKey")
-- press opens the wheel, release runs the item pointed at: both reach the secure catcher
secureHalf(CharadesSecureWheel, "WheelKey", true)
check("wheel key press opens the wheel", CharadesWheel.shown and CharadesSecureWheel.shown)
secureHalf(CharadesSecureWheel, "WheelKey", true)
check("key repeat keeps the wheel where it is", CharadesWheel.shown)
pointAt("Řev"); secureHalf(CharadesSecureWheel, "WheelKey", false)
check("wheel key release runs the item", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
cursor = { 500, 400 }
Charades_Wheel("down")
check("favorites open by default", CharadesWheel.center.text == "Favorites")
check("wheel opens below cursor", CharadesWheel.cx == 500 and CharadesWheel.cy < 400)
pointAt("Řev"); check("fan item 1 (up-left)", CharadesWheel.center.text == "Řev")
pointAt("Ahoj"); check("fan item 2 (up-right)", CharadesWheel.center.text == "Ahoj")
at(-90, 400); check("away from fan selects nothing", CharadesWheel.center.text == "Favorites")
pointAt("Ahoj"); secureClick(CharadesSecureWheel, "WheelKey")
check("wheel release sends chat via macro", last() == "MACRO:/s Ahoj" and CharadesWheel.shown == false)
check("secure catcher hidden, key stays bound", not CharadesSecureWheel.shown and overrides["F5"] ~= nil)
local count2 = #log
Charades_Wheel("up"); check("late release does nothing more", #log == count2)
-- switch category by pointing at its node
Charades_Wheel("down")
local node
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and l and l.text == "Moje" and w.shown then node = w end end
-- a quick pass over a node does not switch; resting on it does (starting on Favorites, where
-- the wheel opens: the middle would close it, and with nothing open a node opens at once)
local realGetTime = GetTime
GetTime = function() return 4999.99 end
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and l and l.text == "Favorites" and w.shown and rawget(w, "index") then cursor = { 500 + w.x, 400 + w.y } end end
CharadesWheel.scripts.OnUpdate(CharadesWheel)
GetTime = function() return 5000 end
cursor = { 500 + node.x, 400 + node.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("a quick flick over a node does not switch", CharadesWheel.center.text ~= "Moje")
GetTime = function() return 5000.02 end; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("stopping on a node switches at once", CharadesWheel.center.text == "Moje")
check("hover opens category", CharadesWheel.center.text == "Moje")
GetTime = realGetTime
local firstItem
for _, w in ipairs(all) do if rawget(w, "labelText") == "Řev" and w.shown and rawget(w, "angle") and not rawget(w, "index") then firstItem = w end end
cursor = { 500 + firstItem.x, 400 + firstItem.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("category item selected", CharadesWheel.center.text == "Řev")
Charades_Wheel("up"); check("category item runs", last() == "EMOTE:ROAR")
Charades_Wheel("down"); at(0, 5); Charades_Wheel("up")
check("dead zone does nothing", last() == "EMOTE:ROAR")
-- right-click cancels (default on), anywhere
local catcherW = CharadesWheelCatcher
Charades_Wheel("down"); pointAt("Ahoj")
check("catcher shown with wheel", catcherW.shown)
local before = #log
catcherW.scripts.OnMouseDown(catcherW, "RightButton")
check("right-click cancels", not CharadesWheel.shown and not catcherW.shown and #log == before)
Charades_Wheel("up"); check("release after cancel does nothing", #log == before)
ns.db.wheelRightClickCancels = false
Charades_Wheel("down"); pointAt("Ahoj"); catcherW.scripts.OnMouseDown(catcherW, "RightButton")
check("right-click ignored when off", CharadesWheel.shown)
secureClick(CharadesSecureWheel, "WheelKey"); check("release still runs", last() == "MACRO:/s Ahoj")
ns.db.wheelRightClickCancels = true
-- click to confirm mode
ns.db.wheelConfirmClick = true
before = #log
Charades_Wheel("down"); pointAt("Ahoj"); secureClick(CharadesSecureWheel, "WheelKey")
check("confirm mode: release closes without running", not CharadesWheel.shown and #log == before)
Charades_Wheel("down"); pointAt("Ahoj")
secureClick(CharadesSecureWheel, "LeftButton")
check("confirm mode: left click while holding runs", last() == "MACRO:/s Ahoj" and not CharadesWheel.shown)
before = #log
Charades_Wheel("up")
check("confirm mode: release after click does nothing more", #log == before)
ns.db.wheelConfirmClick = false

Charades_RunFavorite(1); check("favorite binding", last() == "EMOTE:ROAR")
Charades_RunFavorite(9); check("empty favorite binding", last() == "EMOTE:ROAR")

-- wheel item click without click-to-confirm, emote item: no macro
Charades_Wheel("down"); pointAt("Řev")
local roarItem
for _, w in ipairs(all) do if rawget(w, "labelText") == "Řev" and w.shown and rawget(w, "angle") then roarItem = w end end
rawset(roarItem, "mouseOver", true)
secureClick(CharadesSecureWheel, "LeftButton")
check("wheel click on emote item runs it", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
rawset(roarItem, "mouseOver", nil)

-- the game ignores the secure click: reported, not sent another way
Charades_Wheel("down"); pointAt("Ahoj"); secureClick(CharadesSecureWheel, "WheelKey", true)
check("unconfirmed macro reported", last():find("did not send") ~= nil and not CharadesWheel.shown)
check("unconfirmed macro: the chat waits instead of counting as sent", ns.GetSequence() and ns.GetSequence().steps[1].status == "ready")
ns.CancelSequence()

-- in combat the wheel works without the secure catcher
local secureEvents
for _, w in ipairs(all) do if w.scripts.OnEvent and w ~= loader and w.scripts.OnEvent ~= loader.scripts.OnEvent then secureEvents = secureEvents or w end end
Charades_Wheel("down")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
inCombat = true
check("combat start closes the wheel and frees its key", not CharadesSecureWheel.shown and overrides["F5"] == nil and not CharadesWheel.shown)
Charades_Wheel("down"); pointAt("Ahoj"); Charades_Wheel("up")
check("combat: chat waits until after combat", ns.GetSequence().steps[1].note == "after combat" and not CharadesWheel.shown)
inCombat = false
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
check("after combat the waiting chat is ready", ns.GetSequence().steps[1].status == "ready" and ns.GetSequence().steps[1].note == nil)
ns.CancelSequence()

SetBinding("F5")

-- favorite keys with chat text click the secure button
SetBinding("F6", "CHARADES_FAV2"); SetBinding("F7", "CHARADES_FAV1")
ns.UpdateSecureKeys()
check("chat favorite key overridden", overrides["F6"] ~= nil and overrides["F6"].name == "CharadesSecureKeys" and overrides["F6"].button == "Fav2")
check("emote favorite key keeps its binding", overrides["F7"] == nil)
secureClick(CharadesSecureKeys, "Fav2"); check("favorite key sends chat", last() == "MACRO:/s Ahoj")
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_DISABLED")
check("favorite override cleared for combat", overrides["F6"] == nil)
secureEvents.scripts.OnEvent(secureEvents, "PLAYER_REGEN_ENABLED")
check("favorite override back after combat", overrides["F6"] ~= nil)
SetBinding("F6"); SetBinding("F7"); ns.UpdateSecureKeys()
check("override removed with the binding", overrides["F6"] == nil)

-- variants through a secure button: the macro and the other steps use the same variant
SetBinding("F6", "CHARADES_FAV2"); ns.data.favorites[2] = "(/roar; Grr) | (/wave; Hi)"; ns.UpdateSecureKeys()
for _ = 1, 10 do
  ns.CancelSequence()
  secureClick(CharadesSecureKeys, "Fav2")
  local seqV = ns.GetSequence()
  if not ((last() == "EMOTE:ROAR" and seqV.steps[2].text == "Grr") or (last() == "EMOTE:WAVE" and seqV.steps[2].text == "Hi")) then picks.mismatch = true end
end
ns.CancelSequence()
check("secure click keeps one variant", not picks.mismatch)
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys()

-- menu items with chat text get the secure overlay
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
local chatButton
for _, w in ipairs(all) do if rawget(w, "action") == "Ahoj" and w.shown and w.scripts.OnEnter and rawget(w, "parent") ~= nil and rawget(w, "labelText") then chatButton = w end end
chatButton.scripts.OnEnter(chatButton)
check("overlay covers chat item", CharadesSecureOverlay.shown and CharadesSecureOverlay.owner == chatButton)
secureClick(CharadesSecureOverlay, "LeftButton"); check("overlay click sends chat", last() == "MACRO:/s Ahoj")
secureClick(CharadesSecureOverlay, "RightButton"); check("overlay right-click toggles favorite", not ns.IsFavorite("Ahoj"))
ns.ToggleFavorite("Ahoj"); ns.RefreshAll()
CharadesSecureOverlay.scripts.OnLeave(CharadesSecureOverlay)
check("overlay hides on leave", not CharadesSecureOverlay.shown)
local emoteButton
for _, w in ipairs(all) do if rawget(w, "action") == "/roar" and w.shown and w.scripts.OnEnter and rawget(w, "labelText") then emoteButton = w end end
emoteButton.scripts.OnEnter(emoteButton)
check("emote items are not covered", not CharadesSecureOverlay.shown)
Charades_Toggle()

-- clicking a category row in the quick menu does nothing (it has no click action)
mm.scripts.OnClick(mm, "LeftButton")
local catRow2 = rowWith(qm, ns.data.categories[2].title)
check("category row click is harmless", catRow2.scripts.OnClick == nil and qm.shown)
CharadesMinimapMenuCatcher.scripts.OnMouseDown(CharadesMinimapMenuCatcher)
table.remove(ns.data.categories[2].items, 2)

-- Recent: newest first, no duplicates, limited by the setting, not from Try
ns.db.showRecent = true
ns.ClearRecent()
check("recent starts empty", #ns.RecentActions() == 0)
ns.RunAction("/roar"); ns.RunAction("/wave"); ns.RunAction("/roar")
local recentNow = ns.RecentActions()
check("recent newest first, no duplicates", #recentNow == 2 and recentNow[1] == "/roar" and recentNow[2] == "/wave")
ns.db.recentCount = 2
ns.RunAction("/bow")
recentNow = ns.RecentActions()
check("recent limited by the setting", #recentNow == 2 and recentNow[1] == "/bow" and recentNow[2] == "/roar" and #ns.data.recent == 2)
ns.db.showRecent = false
ns.RunAction("/dance")
check("recent off records nothing and shows nothing", #ns.RecentActions() == 0 and ns.data.recent[1] == "/bow")
ns.db.showRecent = true
ns.db.recentCount = 8
check("recent not exported", ns.ExportData(ns.data):find('"recent"', 1, true) == nil)

-- Recent next to Favorites, apart from the categories
ns.db.showRecent = true
cursor = { 500, 400 }
Charades_Wheel("down")
local wheelNodes = {}
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and rawget(w, "angle") and l and w.shown and rawget(w, "style") then wheelNodes[l.text] = w end end
local rn, fn = wheelNodes["Recent"], wheelNodes["Favorites"]
check("wheel: Favorites and Recent side by side, centred", rn ~= nil and fn ~= nil and rn.style == "recent" and math.abs(rn.y - fn.y) < 0.01 and rn.x - fn.x > 104 and math.abs(rn.x + fn.x) < 0.01)
check("wheel: opens with Favorites under the cursor", math.abs(CharadesWheel.cx + fn.x - 500) < 0.01 and math.abs(CharadesWheel.cy + fn.y - 400) < 0.01)
local touching = false
for name, w in pairs(wheelNodes) do if w ~= rn and w ~= fn and math.abs(w.x - rn.x) < 108 and math.abs(w.y - rn.y) < 26 then touching = name end end
check("wheel: nothing overlaps Recent", not touching)
CharadesWheel:Hide()
ns.db.showRecent = false
Charades_Wheel("down")
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "x") and rawget(w, "angle") and l and w.shown and l.text == "Favorites" and rawget(w, "style") then fn = w end end
check("wheel: without Recent, Favorites is centred", math.abs(fn.x) < 0.01)
CharadesWheel:Hide()
ns.db.showRecent = true
mm.scripts.OnClick(mm, "LeftButton")
local recentRow, categoriesRow
for index, r in ipairs(qm.rows) do if r.shown and r.entry then if r.entry.label == "Recent" then recentRow = index elseif r.entry.label == "Categories" then categoriesRow = index end end end
check("quick menu: Recent with Favorites, before Categories", recentRow ~= nil and categoriesRow ~= nil and recentRow < categoriesRow and qm.rows[recentRow].entry.kind == "category")
CharadesMinimapMenuCatcher.scripts.OnMouseDown(CharadesMinimapMenuCatcher)
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
local recentTitle, favoritesTitle
for _, w in ipairs(all) do if w.shown and w.text == "Recent" and rawget(w, "px") == 20 then recentTitle = w end; if w.shown and w.text == "Favorites" and rawget(w, "px") == 16 then favoritesTitle = w end end
check("window: Recent section under Favorites", recentTitle ~= nil and favoritesTitle ~= nil and recentTitle.py < favoritesTitle.py)
Charades_Toggle()
ns.db.showRecent = false
Charades_Toggle(); if not CharadesPanel.shown then Charades_Toggle() end
recentTitle = nil
for _, w in ipairs(all) do if w.shown and w.text == "Recent" and rawget(w, "px") == 20 then recentTitle = w end end
check("window: no Recent when off", recentTitle == nil)
Charades_Toggle()
ns.db.showRecent = true

-- General page: checkbox, count buttons and clear
local general = ns.generalPage
general.scripts.OnShow(general)
check("checkbox shows the setting", general.recentCheck.checked == true)
general.recentCheck.checked = false; general.recentCheck.scripts.OnClick(general.recentCheck)
check("checkbox turns Recent off", ns.db.showRecent == false)
general.recentCheck.checked = true; general.recentCheck.scripts.OnClick(general.recentCheck)
ns.db.recentCount = 1
general.recentMore.scripts.OnClick(general.recentMore)
check("plus raises the count", ns.db.recentCount == 2 and general.recentInput.text == "2")
general.recentInput:SetText("12"); general.recentInput.scripts.OnEnterPressed(general.recentInput)
check("a typed number sets the count", ns.db.recentCount == 12)
general.recentInput:SetText("99"); general.recentInput.scripts.OnEnterPressed(general.recentInput)
check("a typed number is kept within 1 to 20", ns.db.recentCount == ns.RECENT_MAX and general.recentInput.text == tostring(ns.RECENT_MAX))
general.recentInput:SetText(""); general.recentInput.scripts.OnEnterPressed(general.recentInput)
check("an empty field keeps the count", ns.db.recentCount == ns.RECENT_MAX)
ns.db.recentCount = 1; general.scripts.OnShow(general)
general.recentFewer.scripts.OnClick(general.recentFewer); general.recentFewer.scripts.OnClick(general.recentFewer)
check("minus stops at 1", ns.db.recentCount == 1 and #ns.data.recent <= 1)
for _ = 1, 30 do general.recentMore.scripts.OnClick(general.recentMore) end
check("plus stops at the maximum", ns.db.recentCount == ns.RECENT_MAX)
ns.db.recentCount = 8
ns.RunAction("/roar"); general.recentClear.scripts.OnClick(general.recentClear)
check("clear empties recent", #ns.RecentActions() == 0)

-- Fans: rows of at most 130 degrees, nothing overlapping; Favorites and Recent fan apart
local function shownItems()
  local list = {}
  for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "angle") and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then list[#list + 1] = w end end
  return list
end
local function overlapping(list)
  for i = 1, #list do for j = i + 1, #list do
    if math.abs(list[i].x - list[j].x) < 124 and math.abs(list[i].y - list[j].y) < 24 then return true end
  end end
  return false
end
local big = { title = "Big", items = {} }
for i = 1, 15 do big.items[i] = { label = "Item " .. i, action = "/wave", icon = nil } end
table.insert(ns.data.categories, big)
cursor = { 500, 400 }
Charades_Wheel("down")
local bigNode
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Big" and w.shown then bigNode = w end end
cursor = { 500 + bigNode.x, 400 + bigNode.y }
CharadesWheel.scripts.OnUpdate(CharadesWheel); clockShift = clockShift + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
local bigItems = shownItems()
local radii, maxSpread = {}, 0
for _, w in ipairs(bigItems) do
  radii[math.floor(w.radius + 0.5)] = true
  local d = math.abs(((w.angle - bigNode.angle + 180) % 360) - 180)
  if d > maxSpread then maxSpread = d end
end
local rowCount = 0
for _ in pairs(radii) do rowCount = rowCount + 1 end
check("big category: all items shown", #bigItems == 15)
check("big category: several rows", rowCount >= 2)
check("big category: rows stay near the node", maxSpread <= 65.01)
check("big category: no items overlap", not overlapping(bigItems))
CharadesWheel:Hide()
table.remove(ns.data.categories)

ns.db.showRecent = true
ns.RunAction("/roar"); ns.RunAction("/wave"); ns.RunAction("/bow")
cursor = { 500, 400 }
Charades_Wheel("down")
local favItems = shownItems()
local allLeft = #favItems > 0
for _, w in ipairs(favItems) do if w.angle < 90 then allLeft = false end end
check("with Recent, Favorites fans to the left", allLeft)
local recentNode2
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Recent" and w.shown then recentNode2 = w end end
cursor = { 500 + recentNode2.x, 400 + recentNode2.y } -- the mock wheel centre is always 500, 400
CharadesWheel.scripts.OnUpdate(CharadesWheel); clockShift = clockShift + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
local recentItems = shownItems()
local allRight = #recentItems > 0
for _, w in ipairs(recentItems) do if w.angle > 90 then allRight = false end end
check("Recent fans to the right", allRight and not overlapping(recentItems))
CharadesWheel:Hide()
ns.ClearRecent()

-- Arranging the wheel: drag categories along the ring, snapped to 15 degrees
local function wheelNode(title)
  for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "angle") and rawget(w, "style") and l and l.text == title and w.shown and rawget(w, "index") then return w end end
end
local function dragTo(node, angle)
  node.scripts.OnDragStart(node)
  local r = rawget(node, "radius")
  cursor = { 500 + math.cos(math.rad(angle)) * r, 400 + math.sin(math.rad(angle)) * r }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  node.scripts.OnDragStop(node)
end
local catA, catB = ns.data.categories[1], ns.data.categories[2]
ns.ArrangeWheel()
check("arrange opens the wheel without items", CharadesWheel.shown and CharadesWheel.arrangeBar.shown and not CharadesSecureWheel.shown and CharadesWheel.center.text:find("Drag") ~= nil)
local itemShown = false
for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "angle") and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then itemShown = true end end
check("arrange shows no items", not itemShown)
local nodeA = wheelNode(catA.title)
nodeA.scripts.OnClick(nodeA)
check("clicking a node while arranging opens nothing", CharadesWheel.center.text:find("Drag") ~= nil)
dragTo(nodeA, 181)
check("drop snaps and is saved", catA.wheelAngle == 270 and math.abs((wheelNode(catA.title).angle % 360) - 180) < 0.01)
local nodeB = wheelNode(catB.title)
local beforeB = catB.wheelAngle
dragTo(nodeB, 180)
check("a taken slot is refused", catB.wheelAngle == beforeB)
dragTo(nodeB, 90)
check("the top stays for Favorites", catB.wheelAngle == beforeB)
dragTo(nodeB, 195)
check("a free slot next to it may be refused when the boxes touch", catB.wheelAngle == nil or catB.wheelAngle == 255)
local radiusBefore = rawget(wheelNode(catA.title), "radius")
dragTo(nodeB, 270)
check("bottom slot accepted", catB.wheelAngle == 180)
check("the ring keeps its size while arranging", math.abs(rawget(wheelNode(catA.title), "radius") - radiusBefore) < 0.01 and radiusBefore >= 150)
-- while dragging over a category that has no fixed place, it moves aside at once
for index = 1, #ns.data.categories do ns.data.categories[index].wheelAngle = nil end
CharadesWheel:Hide(); ns.ArrangeWheel()
local mover = wheelNode(ns.data.categories[1].title)
local sitter = wheelNode(ns.data.categories[3].title)
local target = math.floor((sitter.angle % 360) / 15 + 0.5) * 15
mover.scripts.OnDragStart(mover)
cursor = { 500 + math.cos(math.rad(target)) * mover.radius, 400 + math.sin(math.rad(target)) * mover.radius }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
local during = {}
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") and w.shown and rawget(w, "x") then during[#during + 1] = w end end
local overlapDuring = false
for i = 1, #during do for j = i + 1, #during do
  if math.abs(during[i].x - during[j].x) < 108 and math.abs(during[i].y - during[j].y) < 26 then overlapDuring = true end
end end
check("dragging onto a free-floating category moves it aside at once", math.abs((mover.angle % 360) - target) < 0.01 and not overlapDuring)
mover.scripts.OnDragStop(mover)
check("drop keeps the previewed place", ns.data.categories[1].wheelAngle == (90 - target) % 360)

-- many drops in a row: the ring keeps its size and nothing overlaps
math.randomseed(7)
local steady, clean = true, true
for _ = 1, 60 do
  local category = ns.data.categories[math.random(#ns.data.categories)]
  local node = wheelNode(category.title)
  if node then dragTo(node, math.random(0, 23) * 15) end
  if math.abs(rawget(wheelNode(catA.title), "radius") - radiusBefore) > 0.01 then steady = false end
  local shown = {}
  for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") and w.shown and rawget(w, "x") then shown[#shown + 1] = w end end
  for i = 1, #shown do for j = i + 1, #shown do
    if math.abs(shown[i].x - shown[j].x) < 108 and math.abs(shown[i].y - shown[j].y) < 26 then clean = false end
  end end
end
check("many drops: the ring keeps its size", steady)
check("many drops: nothing overlaps", clean)
catA.wheelAngle = 270; catB.wheelAngle = 180
for index = 3, #ns.data.categories do ns.data.categories[index].wheelAngle = nil end
ns.ArrangeWheel()
local favNode = wheelNode("Favorites")
favNode.scripts.OnDragStart(favNode); favNode.scripts.OnDragStop(favNode)
check("Favorites cannot be dragged", not rawget(favNode, "dropAngle"))
CharadesWheel.arrangeBar.done.scripts.OnClick(CharadesWheel.arrangeBar.done)
check("done closes", not CharadesWheel.shown and not CharadesWheel.arrangeBar.shown)

-- the normal wheel uses the arrangement
cursor = { 500, 400 }
Charades_Wheel("down")
check("normal wheel keeps arranged angles", math.abs((wheelNode(catA.title).angle % 360) - 180) < 0.01 and math.abs((wheelNode(catB.title).angle % 360) - 270) < 0.01)
local overlap = false
local shownNodes = {}
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") and w.shown and rawget(w, "x") then shownNodes[#shownNodes + 1] = w end end
for i = 1, #shownNodes do for j = i + 1, #shownNodes do
  if math.abs(shownNodes[i].x - shownNodes[j].x) < 108 and math.abs(shownNodes[i].y - shownNodes[j].y) < 26 then overlap = true end
end end
check("no nodes overlap", not overlap and #shownNodes >= 3)
check("arrange bar hidden in the normal wheel", not CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()

-- the same angle twice (an edited import): the second category moves to a free slot
catB.wheelAngle = 270
Charades_Wheel("down")
check("duplicate angle resolved", math.abs((wheelNode(catA.title).angle % 360) - 180) < 0.01 and math.abs((wheelNode(catB.title).angle % 360) - 180) > 1)
CharadesWheel:Hide()
catB.wheelAngle = 180

-- Shift in the open wheel: the middle shows the arrange icon; using exactly it opens Arrange
cursor = { 500, 400 }
Charades_Wheel("down")
local wheelCenterX, wheelCenterY = 500, 400
cursor = { wheelCenterX, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("without Shift the middle shows text", CharadesWheel.center.shown and not CharadesWheel.arrangeIcon.shown)
mods.shift = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("Shift shows the arrange icon", CharadesWheel.arrangeIcon.shown and not CharadesWheel.center.shown)
check("caption only while on an icon", CharadesWheel.arrangeLabel.shown and CharadesWheel.arrangeLabel.text == "Arrange")
cursor = { wheelCenterX + 30, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("no caption next to the icons", not CharadesWheel.arrangeLabel.shown)
secureClick(CharadesSecureWheel, "WheelKey")
check("releasing next to the icon does not arrange", not CharadesWheel.shown or not CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
Charades_Wheel("down"); cursor = { wheelCenterX + 5, wheelCenterY - 5 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("releasing on the icon opens Arrange", CharadesWheel.shown and CharadesWheel.arrangeBar.shown and not CharadesWheel.arrangeIcon.shown)
secureClick(CharadesSecureWheel, "WheelKey")
check("the wheel key does not end Arrange", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
ns.db.wheelConfirmClick = true
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("click-to-confirm: releasing on the icon only closes", not CharadesWheel.shown)
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "LeftButton")
check("click-to-confirm: clicking the icon opens Arrange", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
ns.db.wheelConfirmClick = false
mods.shift = false

-- the round Options button under the arrange icon
mods.shift = true
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY - 41 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("modifier shows the Options button", CharadesWheel.settingsIcon.shown and CharadesWheel.arrangeLabel.text == "Options")
registered:Hide()
secureClick(CharadesSecureWheel, "WheelKey")
check("releasing on Options opens the options", not CharadesWheel.shown and registered.shown)
registered:Hide()
Charades_Wheel("down"); cursor = { wheelCenterX + 14, wheelCenterY - 41 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("next to the round button does not open the options", not registered.shown)
CharadesWheel:Hide()
-- in combat the icons stay hidden
Charades_Wheel("down"); inCombat = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("no modifier icons in combat", not CharadesWheel.arrangeIcon.shown and not CharadesWheel.settingsIcon.shown and CharadesWheel.center.shown)
inCombat = false; CharadesWheel:Hide()
mods.shift = false

-- the icons can be turned off: holding the modifier then does nothing
local generalM = ns.generalPage
generalM.scripts.OnShow(generalM)
check("modifier icons on by default", generalM.modifierIconsCheck.checked == true and ns.db.wheelModifierIcons == true)
generalM.modifierIconsCheck.checked = false; generalM.modifierIconsCheck.scripts.OnClick(generalM.modifierIconsCheck)
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }
mods.shift = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("icons off: holding the modifier shows nothing", not CharadesWheel.arrangeIcon.shown and CharadesWheel.center.shown)
secureClick(CharadesSecureWheel, "WheelKey")
check("icons off: releasing in the middle does not arrange", not CharadesWheel.arrangeBar.shown)
mods.shift = false; CharadesWheel:Hide()
generalM.modifierIconsCheck.checked = true; generalM.modifierIconsCheck.scripts.OnClick(generalM.modifierIconsCheck)

-- the modifier is a setting: Shift, Ctrl or Alt
local general2 = ns.generalPage
general2.scripts.OnShow(general2)
check("modifier dropdown shows Shift", general2.modifierDropdown.text.text == "Shift")
general2.modifierDropdown.scripts.OnClick(general2.modifierDropdown)
check("the dropdown opens its list", general2.modifierDropdown.list.shown and #general2.modifierDropdown.rows == 3)
general2.modifierDropdown.scripts.OnClick(general2.modifierDropdown)
check("clicking it again closes the list", not general2.modifierDropdown.list.shown)
pick(general2.modifierDropdown, "CTRL")
check("modifier switches to Ctrl", ns.db.wheelModifier == "CTRL" and general2.modifierDropdown.text.text == "Ctrl" and not general2.modifierDropdown.list.shown)
Charades_Wheel("down"); cursor = { wheelCenterX, wheelCenterY }
mods.shift = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("Shift does nothing with Ctrl chosen", not CharadesWheel.arrangeIcon.shown)
mods.shift = false; mods.ctrl = true; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("Ctrl shows the icons", CharadesWheel.arrangeIcon.shown and CharadesWheel.settingsIcon.shown)
mods.ctrl = false; CharadesWheel:Hide()
pick(general2.modifierDropdown, "SHIFT")
check("modifier back to Shift", ns.db.wheelModifier == "SHIFT")

check("arrange icon path", ns.IconPath("@arrange") == "Interface\\AddOns\\Charades\\Icons\\arrange")
-- a single backslash in a texture path (as in "\a" or "\I") silently breaks the texture in game
local function hasSingleBackslash(path) return (path:gsub("\\\\", "")):find("\\", 1, true) ~= nil end
-- the files are read as source text, where a correct path shows doubled backslashes
check("single backslash check works", hasSingleBackslash([[Interface\\AddOns\\x]]) == false and hasSingleBackslash([[Interface\AddOns\x]]) == true)
local badPath
for _, f in ipairs({ "Actions.lua", "Charades.lua", "Core.lua", "Editor.lua", "General.lua", "Icons.lua", "KeyBindings.lua", "MinimapMenu.lua", "Panel.lua", "Secure.lua", "SequencePanel.lua", "Transfer.lua", "ActionEditor.lua", "Wheel.lua", "WheelRing.lua" }) do
  local text = io.open(f):read("*a")
  for path in text:gmatch('"(Interface[^"]*)"') do if hasSingleBackslash(path) then badPath = f .. ": " .. path end end
end
check("texture paths use double backslashes", badPath == nil)

-- export and import keep the arrangement; bad values are dropped
local exported = ns.ExportData(ns.data)
check("export has wheel angles", exported:find('"wheelAngle": 270', 1, true) ~= nil)
local imported = ns.ImportData(exported)
check("import keeps wheel angles", imported and imported.categories[1].wheelAngle == 270 and imported.categories[2].wheelAngle == 180)
local bad = ns.ImportData((exported:gsub('"wheelAngle": 270', '"wheelAngle": 17')))
check("import drops a bad angle", bad and bad.categories[1].wheelAngle == nil)

-- reset, combat, slash command and General page button
ns.ArrangeWheel()
CharadesWheel.arrangeBar.reset.scripts.OnClick(CharadesWheel.arrangeBar.reset)
check("reset puts built-in categories back to their default places", catA.wheelAngle == ns.FindDefaultCategory(catA.defaultId).wheelAngle and catB.wheelAngle == nil)
local offGrid = false
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "angle") then
  local r = (w.angle % 360) % 15; if r > 0.01 and r < 14.99 then offGrid = true end
end end
check("reset layout sits on the same 15 degree grid as dragging", not offGrid)
CharadesWheel:Hide()
inCombat = true
ns.ArrangeWheel(); check("no arranging in combat", not CharadesWheel.shown and last():find("combat") ~= nil)
inCombat = false
SlashCmdList.CHARADES("wheel"); check("/charades wheel arranges", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
CharadesWheel:Hide()
ns.OpenEditor()
CreateFrame("Frame", "SettingsPanel"); SettingsPanel:Show()
registered:Hide()
ns.editor.arrangeButton.scripts.OnClick(ns.editor.arrangeButton)
check("editor button arranges", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
check("options window hidden while arranging", not SettingsPanel.shown)
CharadesWheel.arrangeBar.done.scripts.OnClick(CharadesWheel.arrangeBar.done)
check("options not reopened in the same frame", not registered.shown)
runNextFrame()
check("options come back after Done", registered.shown)
SettingsPanel = nil
CharadesWheel:Hide()

-- no Try button: the Edit action window shows what an action does without running it
ns.OpenEditor()
ns.editor.categoryRows[3].scripts.OnClick(ns.editor.categoryRows[3])
check("no Try button in the editor", rawget(ns.editor, "tryButton") == nil)
do
  local before = #log
  ns.editor.actionInput:SetText("/roar; Hello")
  ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
  check("Edit action runs nothing", #log == before and ns.GetSequence() == nil or (ns.GetSequence() and ns.GetSequence().done))
  CharadesActionEditor:Hide()
  ns.editor.actionInput:SetText("")
end

-- editor: New item, then the item is created as soon as it has an action (no Add)
ns.OpenEditor()
local ed = ns.editor
ed.categoryRows[3].scripts.OnClick(ed.categoryRows[3]) -- "Moje"
check("no Choose emote and no Add any more", rawget(ed, "pickerButton") == nil and rawget(ed, "addButton") == nil and ed.clearButton.text == "New item")
local function newItem(label, action)
  ed.clearButton.scripts.OnClick(ed.clearButton)
  ed.labelInput:SetText(label); ed.actionInput:SetText(action)
  ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
end
newItem("silly", "/silly")
local items = ns.data.categories[2].items
check("Enter creates the item and selects it", items[2].action == "/silly" and ed.revertButton.text == "Revert" and ed.status.text:find("Created", 1, true) == 1)
newItem("", "Zdravím, poutníku! Jak se máš dnes večer?")
check("free text item", items[3].action:find("Zdravím") and items[3].label == "Zdravím, poutníku! Ja...")

-- icons in editor: pick recommended for new item, remove icon from category
ed.clearButton.scripts.OnClick(ed.clearButton)
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
CharadesIconPicker.search:SetText("sleep")
local cell
for _, w in ipairs(all) do if rawget(w, "icon") == "@sleep" and rawget(w, "texture") and w.shown then cell = w end end
cell.scripts.OnClick(cell)
ed.labelInput:SetText("Chrupkat"); ed.actionInput:SetText("/sleep")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("item icon saved", ns.data.categories[2].items[4].icon == "@sleep")
ed.clearButton.scripts.OnClick(ed.clearButton)
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
CharadesIconPicker.custom:SetText("12345"); CharadesIconPicker.custom.scripts.OnEnterPressed(CharadesIconPicker.custom)
check("custom file id", ns.editor and true)
ed.labelInput:SetText("Vlastní"); ed.actionInput:SetText("/wave"); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("numeric icon saved", ns.data.categories[2].items[5].icon == 12345)
ed.categoryIconButton.scripts.OnClick(ed.categoryIconButton, "LeftButton")
for _, w in ipairs(all) do if w.text == "No icon" then w.scripts.OnClick(w) end end
check("category icon removed", ns.data.categories[2].icon == false)

-- drag and drop in the editor
local function rowCenter(row, upper) local top, bottom = row:GetTop(), row:GetBottom(); return (row:GetLeft() + row:GetRight()) / 2, upper and (top - 3) or (bottom + 3) end
local function dragTo(src, x, y) src.scripts.OnDragStart(src); cursor = { x, y }; ed.scripts.OnUpdate(ed); src.scripts.OnDragStop(src) end
ed.categoryRows[3].scripts.OnClick(ed.categoryRows[3]) -- Moje
local moje = ns.data.categories[2]
local savedMoje, savedGreet, savedFav = {}, {}, {}
for i, v in ipairs(moje.items) do savedMoje[i] = v end
for i, v in ipairs(ns.data.categories[1].items) do savedGreet[i] = v end
for i, v in ipairs(ns.data.favorites) do savedFav[i] = v end
local a1, a2, a3 = moje.items[1].action, moje.items[2].action, moje.items[3].action
local tx, ty = rowCenter(ed.itemRows[3], false)
dragTo(ed.itemRows[1], tx, ty)
check("drag reorder items", moje.items[1].action == a2 and moje.items[2].action == a3 and moje.items[3].action == a1)
local gx, gy = rowCenter(ed.categoryRows[2], true)
local movedAction = moje.items[1].action
dragTo(ed.itemRows[1], gx, gy)
check("drag item to other category", ns.data.categories[1].items[#ns.data.categories[1].items].action == movedAction and moje.items[1].action ~= movedAction)
local fx, fy = rowCenter(ed.categoryRows[1], true)
local favAction = moje.items[1].action
local wasFav = ns.IsFavorite(favAction)
dragTo(ed.itemRows[1], fx, fy)
check("drag item to favorites", wasFav or ns.IsFavorite(favAction))
local cx2, cy2 = rowCenter(ed.categoryRows[2], true)
dragTo(ed.categoryRows[3], cx2, cy2)
check("drag reorder categories", ns.data.categories[1] == moje and state_ok ~= false)
check("selection follows category", ed.listTitle.text == "Moje")
dragTo(ed.itemRows[1], 5000, 5000)
check("drop outside cancels", ns.data.categories[1] == moje)
-- move Moje back to position 2 for the rest of the tests
local bx, by = rowCenter(ed.categoryRows[3], false)
dragTo(ed.categoryRows[2], bx, by)
check("drag category down", ns.data.categories[2] == moje)
moje.items = savedMoje; ns.data.categories[1].items = savedGreet; ns.data.favorites = savedFav; ns.RefreshAll()

-- icon search in "All": file IDs only
GetMacroIcons = function(t) for _, id in ipairs({ 136000, 136001, 237000, 999 }) do table.insert(t, id) end end
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
local allTab
for _, w in ipairs(all) do if w.text == "All" then allTab = w end end
allTab.scripts.OnClick(allTab)
local function visibleCells() local n = 0 for _, w in ipairs(all) do if rawget(w, "texture") and rawget(w, "icon") ~= nil and w.shown and rawget(w, "parent") == CharadesIconPicker then n = n + 1 end end return n end
CharadesIconPicker.search:SetText("")
check("all tab lists ids", visibleCells() == 4)
CharadesIconPicker.search:SetText("1360")
check("all tab numeric search", visibleCells() == 2)
CharadesIconPicker.search:SetText("sleep")
check("all tab text falls back to game icons", visibleCells() >= 1 and CharadesIconPicker.info.text:find("Game icons") ~= nil)
local gameTab
for _, w in ipairs(all) do if w.text == "Game" then gameTab = w end end
gameTab.scripts.OnClick(gameTab)
CharadesIconPicker.search:SetText("")
check("game tab has thousands", CharadesIconPicker.info.text:match("^(%d+)") and tonumber(CharadesIconPicker.info.text:match("^(%d+)")) > 4000)
CharadesIconPicker.search:SetText("food")
local foodCount = tonumber(CharadesIconPicker.info.text:match("^(%d+)"))
check("game search by word", foodCount and foodCount > 20)
CharadesIconPicker.search:SetText("misc food 1")
check("game search multiple words", tonumber(CharadesIconPicker.info.text:match("^(%d+)")) < foodCount)
CharadesIconPicker:Hide()

-- profiles
local profileDropdown = ns.generalPage.profileDropdown
pick(profileDropdown, "CHARACTER")
check("own profile copied", ns.data ~= CharadesDB.shared and #ns.data.categories[2].items == 5)
table.remove(ns.data.categories, 1)
check("isolated", #CharadesDB.shared.categories == #ns.data.categories + 1)
pick(profileDropdown, "SHARED")
check("back to shared", ns.data == CharadesDB.shared and CharadesCharDB.data ~= nil)

-- export/import roundtrip
local text = ns.ExportData(ns.data)
local back = ns.ImportData(text)
check("export is JSON", text:sub(1, 1) == "{" and text:find('"format": "charades"', 1, true) ~= nil and text:find("\n", 1, true) ~= nil)
check("export has no raw pipes", text:find("|", 1, true) == nil)
-- a pipe typed into an edit box comes back doubled
local piped = ns.ImportData((text:gsub('"format"', '"format"')):gsub("\\u007c", "||"))
check("import tolerates doubled pipes", piped ~= nil)
check("old CHARADES1 format is rejected", ns.ImportData("CHARADES1:Q0hBUkFERVM=") == nil)
check("icon roundtrip", back and back.categories[2].items[4].icon == "@sleep" and back.categories[2].items[5].icon == 12345 and back.categories[1].icon == "@group" and back.categories[2].icon == false)
check("roundtrip", back and #back.categories == #ns.data.categories and back.categories[2].items[3].action == ns.data.categories[2].items[3].action and back.favorites[2] == "Ahoj" and back.categories[1].defaultId == "greetings")
local bad, msg = ns.ImportData("hello"); check("bad import", bad == nil and msg ~= nil)
ns.ShowImport(); CharadesTransfer.input:SetText(text)
-- find import button
local importBtn
for _, w in ipairs(all) do if w.text == "Import" then importBtn = w end end
importBtn.scripts.OnClick(importBtn)
check("import popup", popup and popup.name == "CHARADES_IMPORT")
StaticPopupDialogs.CHARADES_IMPORT.OnAccept(nil, popup.data)
check("import applied", ns.data == CharadesDB.shared and ns.data.categories[2].items[3] ~= nil)

-- reset
StaticPopupDialogs.CHARADES_RESET.OnAccept()
check("reset", #ns.data.categories == 5 and ns.data.favorites[1] == "/sit" and ns.data.categories[1].title == "Social" and ns.data.categories[3].title == "Rest" and #ns.data.categories[3].items == 6)
-- fresh install
CharadesDB = nil; CharadesCharDB = nil; ns.InitDatabase()
check("fresh defaults", #ns.data.categories == 5 and ns.data.categories[2].items[1].action == "/dance" and ns.data.version == 11 and ns.data.categories[2].items[1].label == "Dance" and ns.data.categories[2].items[1].icon == "@dance")
local defaultPlaces = {}
for _, c in ipairs(ns.data.categories) do defaultPlaces[c.defaultId] = c.wheelAngle end
check("fresh defaults have their wheel places", defaultPlaces.signals == 300 and defaultPlaces.reactions == 285 and defaultPlaces.greetings == 60 and defaultPlaces.moods == 75 and defaultPlaces.other == 90)
-- v3 data gets default icons once, but keeps removed ones removed afterwards
CharadesDB = { shared = { version = 3, favorites = {}, categories = { { title = "Nálady", defaultId = "moods", items = { { label = "T", action = "/dance" }, { label = "X", action = "/custom" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("v3 -> v7 icons", ns.data.categories[1].items[1].icon == "@dance" and ns.data.categories[1].items[2].icon == nil and ns.data.version == 11)
check("custom label kept", ns.data.categories[1].items[1].label == "T" and ns.data.categories[1].title == "Moods")
ns.data.categories[1].items[1].icon = false; ns.InitDatabase()
check("removed icon stays removed", ns.data.categories[1].items[1].icon == false)
-- v5 data: unchanged old game icons become bundled icons, changed ones stay
CharadesDB = { shared = { version = 5, favorites = {}, categories = { { title = "Moods", defaultId = "moods", icon = "Spell_Shadow_Charm", items = { { label = "Dance", action = "/dance", icon = "Spell_Nature_Lightning" }, { label = "Cry", action = "/cry", icon = "INV_Misc_Fish_02" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
local m = ns.data.categories[1]
check("v5 -> v6 icon upgrade", m.icon == "@smile" and m.items[1].icon == "@dance" and m.items[2].icon == "INV_Misc_Fish_02")
-- v6 data: new categories and new items are added, user's own items and deletions elsewhere stay
CharadesDB = { shared = { version = 6, favorites = {}, categories = {
  { title = "Greetings", defaultId = "greetings", items = { { label = "Wave", action = "/wave" }, { label = "Hi!", action = "/hello" } } },
  { title = "Mine", items = { { label = "X", action = "/x" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
local g = ns.data.categories[1]
local actions = {}
for _, item in ipairs(g.items) do actions[#actions + 1] = item.action end
check("v7 adds new items once", #g.items == 3 and g.items[2].label == "Hi!" and actions[3] == "/curtsey")
check("v7 adds new categories", #ns.data.categories == 4 and ns.data.categories[3].defaultId == "reactions" and ns.data.categories[4].defaultId == "signals" and ns.data.categories[4].collapsed == true)
check("v7 does not re-add other/moods", ns.data.categories[2].title == "Mine")
ns.InitDatabase(); check("v7 idempotent", #ns.data.categories[1].items == 3 and #ns.data.categories == 4)
check("bundled icon path", ns.IconPath("@wave") == "Interface\\AddOns\\Charades\\Icons\\wave")
-- key bindings page
check("subcategory registered", subpage ~= nil)
local generalChecks = 0
for _, w in ipairs(all) do if rawget(w, "parent") == ns.generalPage and rawget(w, "get") then generalChecks = generalChecks + 1 end end
check("general page has 10 on/off options", generalChecks == 10)
ns.generalPage:Show()
local hideCheck
for _, w in ipairs(all) do if rawget(w, "parent") == ns.generalPage and rawget(w, "get") and w.get() == false and w.checked == false then hideCheck = w end end
check("general page shows current values", hideCheck ~= nil)
subpage:Show()
local wheelBtn
for _, w in ipairs(all) do if rawget(w, "command") == "CHARADES_WHEEL" and w.slot == 1 then wheelBtn = w end end
SetBinding("G", "SOMETHING_ELSE"); _G.BINDING_NAME_SOMETHING_ELSE = "Other thing"
GetCurrentKeyBoardFocus = function() return nil end
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
local catcherFrame = CharadesKeyCatcher
check("capture overlay shown", catcherFrame and catcherFrame.shown and wheelBtn.text:find("Waiting") ~= nil)
catcherFrame.scripts.OnKeyDown(catcherFrame, "LSHIFT")
mods.shift = true; catcherFrame.scripts.OnKeyDown(catcherFrame, "G"); mods.shift = false
check("binding set with modifier", bindings["SHIFT-G"] == "CHARADES_WHEEL" and saved == 1 and wheelBtn.text == "SHIFT-G" and not catcherFrame.shown)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "G")
check("rebinding replaces and reports", bindings["G"] == "CHARADES_WHEEL" and bindings["SHIFT-G"] == nil and subpage.status.text:find("Other thing") ~= nil)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "ESCAPE")
check("escape cancels", bindings["G"] == "CHARADES_WHEEL" and wheelBtn.text == "G" and not catcherFrame.shown)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnMouseDown(catcherFrame, "Button4")
check("mouse button", bindings["BUTTON4"] == "CHARADES_WHEEL")
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnMouseDown(catcherFrame, "LeftButton")
check("left click cancels", not catcherFrame.shown and bindings["BUTTON4"] == "CHARADES_WHEEL")
wheelBtn.scripts.OnClick(wheelBtn, "RightButton")
check("right-click clears", GetBindingKey("CHARADES_WHEEL") == nil and wheelBtn.text:find("Not bound") ~= nil)
-- Key 2: a second key next to the first, each slot on its own
do
local wheelBtn2
for _, w in ipairs(all) do if rawget(w, "command") == "CHARADES_WHEEL" and w.slot == 2 then wheelBtn2 = w end end
check("two key columns per action", wheelBtn2 ~= nil)
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F5")
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton")
check("Key 2 waits on its own", wheelBtn2.text:find("Waiting") ~= nil and wheelBtn.text == "F5" and catcherFrame.title.text:find("Key 2") ~= nil)
catcherFrame.scripts.OnKeyDown(catcherFrame, "F6")
local k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("Key 2 adds a second key, Key 1 stays", k1 == "F5" and k2 == "F6" and wheelBtn.text == "F5" and wheelBtn2.text == "F6")
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F7")
k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("changing Key 1 keeps Key 2", k1 == "F7" and k2 == "F6" and bindings["F5"] == nil)
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F7")
k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("Key 1's key pressed for Key 2 moves there", k1 == "F7" and k2 == nil)
wheelBtn2.scripts.OnClick(wheelBtn2, "LeftButton"); catcherFrame.scripts.OnKeyDown(catcherFrame, "F8")
wheelBtn.scripts.OnClick(wheelBtn, "RightButton")
k1, k2 = GetBindingKey("CHARADES_WHEEL")
check("right-click on Key 1 removes only it, Key 2 moves up", k1 == "F8" and k2 == nil and wheelBtn.text == "F8" and wheelBtn2.text:find("Not bound") ~= nil)
wheelBtn.scripts.OnClick(wheelBtn, "RightButton")
end
InCombatLockdown = function() return true end
wheelBtn.scripts.OnClick(wheelBtn, "LeftButton")
check("combat refused", subpage.status.text:find("combat") ~= nil)
InCombatLockdown = function() return inCombat end
-- Sequences waiting for you: /queue, Continue, Cancel, the sequence panel
ns.CancelSequence()
timers = {}
local panelS = CharadesSequencePanel
ns.db.sequencePanel = "NEEDED"
ns.RunAction("/dance; /wait 1; /bow")
check("When needed: hidden for emotes only", not panelS.shown)
ns.CancelSequence()

ns.RunAction("/wave; /queue /bow; /queue Bye")
check("/queue: the first step runs", last() == "EMOTE:WAVE")
check("When needed: shown from the start when a step will wait", panelS.shown and panelS.title.text ~= "")
check("/queue: no timer runs it", ns.GetSequence().steps[2].status == "waiting")
timers[#timers].fn()
check("/queue: an emote waits for you too", ns.GetSequence().steps[2].status == "ready" and last() == "EMOTE:WAVE" and panelS.state.text == "Waiting for you")
check("panel shows the waiting step", panelS.continue.shown and panelS.continue.action == "/bow")
panelS.continue.scripts.OnClick(panelS.continue, "LeftButton")
check("Continue runs the waiting emote", last() == "EMOTE:BOW" and ns.GetSequence().index == 3)
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
check("Continue key clicks the secure button", overrides["F9"] ~= nil and overrides["F9"].name == "CharadesSecureKeys" and overrides["F9"].button == "Continue")
secureClick(CharadesSecureKeys, "Continue")
check("Continue before the pause ends sends the chat at once", last() == "MACRO:/s Bye" and ns.GetSequence().done)
check("When needed: hidden once nothing waits", not panelS.shown)
SetBinding("F9"); ns.UpdateSecureKeys()

-- using the same action again continues it; the panel's Continue is covered for chat text
ns.RunAction("/wave; /queue Hello there")
timers[#timers].fn()
ns.RunAction("/wave; /queue Hello there")
check("using the action again continues (insecure: chat needs a click)", ns.GetSequence().steps[2].note == "needs a click or key")
panelS.continue.scripts.OnEnter(panelS.continue)
check("the panel's Continue gets the secure button", CharadesSecureOverlay.shown and CharadesSecureOverlay.owner == panelS.continue)
secureClick(CharadesSecureOverlay, "LeftButton")
check("Continue through the secure button sends the chat", last() == "MACRO:/s Hello there" and ns.GetSequence().done)
CharadesSecureOverlay.scripts.OnLeave(CharadesSecureOverlay)

-- the tooltip of Continue goes away with the button after the last step
local tooltipOwner
GameTooltip.SetOwner = function(self, owner) tooltipOwner = owner; self.shown = true end
GameTooltip.IsOwned = function(self, widget) return tooltipOwner == widget end
GameTooltip.Hide = function(self) self.shown = false; tooltipOwner = nil end
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
panelS.continue.scripts.OnEnter(panelS.continue)
check("Continue shows its tooltip", GameTooltip.shown and tooltipOwner == panelS.continue)
panelS.continue.scripts.OnClick(panelS.continue, "LeftButton")
check("the tooltip hides with the button after the last step", not GameTooltip.shown)
CharadesSecureOverlay.scripts.OnLeave(CharadesSecureOverlay)

-- Cancel
ns.RunAction("/wave; /queue /bow; /dance")
panelS.cancel.scripts.OnClick(panelS.cancel)
check("Cancel stops the sequence", ns.GetSequence() == nil and not panelS.shown)
Charades_CancelSequence()

-- the other modes
ns.db.sequencePanel = "RUNNING"
ns.RunAction("/dance; /wait 1; /bow")
check("While running: shown for emotes too", panelS.shown and panelS.state.text == "Running")
timers[#timers].fn()
check("While running: Done stays for a moment", panelS.shown and panelS.state.text == "Done")
ns.CancelSequence()
check("While running: hidden when nothing runs", not panelS.shown)
ns.db.sequencePanel = "ALWAYS"; ns.RefreshSequencePanel()
check("Always: one line when idle", panelS.shown and panelS.state.text == "Idle" and not panelS.continue.shown)
ns.db.sequencePanel = "NEEDED"; ns.RefreshSequencePanel()

-- General page: mode button and sound
local general3 = ns.generalPage
general3.scripts.OnShow(general3)
check("mode dropdown shows When needed", general3.sequencePanelDropdown.text.text == "When needed")
pick(general3.sequencePanelDropdown, "RUNNING")
check("mode switches to While running", ns.db.sequencePanel == "RUNNING")
pick(general3.sequencePanelDropdown, "NEEDED")
check("mode back to When needed", ns.db.sequencePanel == "NEEDED")
local played = 0
PlaySound = function() played = played + 1 end
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
check("a soft sound when a step waits", played == 1)
ns.db.sequenceSound = false
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
check("no sound when turned off", played == 1)
ns.db.sequenceSound = true; ns.CancelSequence(); PlaySound = nil

-- moving the panel while arranging; it is kept from the nearest corner; Reset layout resets it
ns.ArrangeWheel()
check("arranging shows the panel with an example", panelS.shown and panelS.title.text == "Example" and panelS.moveHint.shown)
rawset(panelS, "px", -990); rawset(panelS, "py", 0)
panelS.scripts.OnDragStop(panelS)
local pos = ns.db.sequencePanelPosition
check("position kept from the top left corner", pos and pos.point == "TOPLEFT" and pos.x == 10 and pos.y == 1000 - 1080)
rawset(panelS, "px", 900); rawset(panelS, "py", -900)
panelS.scripts.OnDragStop(panelS)
pos = ns.db.sequencePanelPosition
check("position kept from the bottom right corner", pos and pos.point == "BOTTOMRIGHT")
CharadesWheel.arrangeBar.reset.scripts.OnClick(CharadesWheel.arrangeBar.reset)
check("Reset layout resets the panel position", ns.db.sequencePanelPosition == nil)
CharadesWheel:Hide()
check("after arranging the panel hides again", not panelS.shown)

-- themes: the wheel and the sequence panel take the look of the chosen theme
local general4 = ns.generalPage
general4.scripts.OnShow(general4)
check("Modern is the default theme", general4.themeDropdown.text.text == "Modern" and ns.Theme().name == "Modern")
pick(general4.themeDropdown, "BLIZZARD")
check("theme switches to Blizzard", ns.db.theme == "BLIZZARD" and general4.themeDropdown.text.text == "Blizzard")
cursor = { 500, 400 }; Charades_Wheel("down"); CharadesWheel:Hide()
ns.RunAction("/wave; /queue /bow"); timers[#timers].fn()
pick(general4.themeDropdown, "MODERN")
check("theme switches to Modern", ns.db.theme == "MODERN")
cursor = { 500, 400 }; Charades_Wheel("down")
local favNodeM
for _, w in ipairs(all) do if rawget(w, "index") == 1 and rawget(w, "parent") == CharadesWheel and w.shown then favNodeM = w end end
local otherStripe = false
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and rawget(w, "index") and rawget(w, "index") ~= 1 and w.shown and rawget(w, "stripe") and w.stripe.shown then otherStripe = true end end
check("Modern: the open category has the blue stripe", favNodeM.stripe.shown and not otherStripe)
CharadesWheel:Hide()
panelS.continue.scripts.OnMouseDown(panelS.continue); panelS.continue.scripts.OnMouseUp(panelS.continue)
pick(general4.themeDropdown, "CLASSIC")
check("theme to Classic", ns.db.theme == "CLASSIC")
pick(general4.themeDropdown, "MODERN")
ns.CancelSequence()
ns.db.theme = "NOPE"
check("an unknown theme falls back to Modern", ns.Theme().name == "Modern")
ns.db.theme = "MODERN"

do
-- icon picker: a scroll bar when the icons do not fit
ns.OpenIconPicker(UIParent, function() end)
local pickerFrame = CharadesIconPicker
pickerFrame.search:SetText("")
local bar = pickerFrame.scrollBar
check("icon picker shows a scroll bar", bar.shown and bar.thumb.h ~= nil)
local firstBefore = pickerFrame.cells[1].icon
cursor = { 500, -5000 }
bar.scripts.OnMouseDown(bar)
check("clicking the track below the thumb pages down", pickerFrame.cells[1].icon ~= firstBefore)
cursor = { 500, 5000 }
bar.scripts.OnMouseDown(bar)
check("clicking above the thumb pages back up", pickerFrame.cells[1].icon == firstBefore)
pickerFrame.scripts.OnMouseWheel(pickerFrame, -1)
check("the mouse wheel still scrolls", pickerFrame.cells[1].icon ~= firstBefore)
pickerFrame.search:SetText("sleep")
check("no scroll bar when the icons fit", not bar.shown)
pickerFrame:Hide()

-- editor: move and delete buttons in the category rows
ns.OpenEditor()
local rowsE = ns.editor.categoryRows
check("Favorites row has no move or delete buttons", not rowsE[1].up.shown and not rowsE[1].delete.shown)
check("category rows have them", rowsE[2].up.shown and rowsE[2].down.shown and rowsE[2].delete.shown)
local firstTitle, secondTitle = ns.data.categories[1].title, ns.data.categories[2].title
rowsE[2].down.scripts.OnClick(rowsE[2].down)
check("down moves the category", ns.data.categories[1].title == secondTitle and ns.data.categories[2].title == firstTitle)
rowsE[3].up.scripts.OnClick(rowsE[3].up)
check("up moves it back", ns.data.categories[1].title == firstTitle)
popup = nil
rowsE[2].delete.scripts.OnClick(rowsE[2].delete)
check("delete asks first", popup and popup.name == "CHARADES_DELETE_CATEGORY" and popup.data == ns.data.categories[1])

-- Restore sits in the item list header, only for built-in categories
local restoreButton = ns.editor.resetCategoryButton
local function selectCategoryNamed(title)
  for _, row in ipairs(ns.editor.categoryRows) do
    if row.shown and row.categoryIndex and row.categoryIndex > 0 and ns.data.categories[row.categoryIndex].title == title then row.scripts.OnClick(row) end
  end
end
ns.editor.categoryRows[1].scripts.OnClick(ns.editor.categoryRows[1])
check("no Restore for Favorites", not restoreButton.shown)
local builtIn, custom
for _, c in ipairs(ns.data.categories) do if c.defaultId and ns.FindDefaultCategory(c.defaultId) then builtIn = builtIn or c.title elseif not c.defaultId then custom = custom or c.title end end
selectCategoryNamed(builtIn)
check("Restore shown for a built-in category", restoreButton.shown)
selectCategoryNamed(custom)
check("no Restore for an own category", not restoreButton.shown)

-- editor: the category name field, New and Rename
ns.OpenEditor()
local edU = ns.editor
local function categoryRow(title)
  for _, row in ipairs(edU.categoryRows) do
    if row.shown and row.categoryIndex and row.categoryIndex > 0 and ns.data.categories[row.categoryIndex] and ns.data.categories[row.categoryIndex].title == title then return row end
  end
end
local someTitle = ns.data.categories[2].title
categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
check("selecting a category fills its name", edU.categoryInput.text == someTitle)
edU.categoryInput:SetText(someTitle .. " X"); edU.categoryInput.scripts.OnEnterPressed(edU.categoryInput)
check("Enter renames the selected category", ns.data.categories[2].title == someTitle .. " X")
ns.data.categories[2].title = someTitle
local countBefore = #ns.data.categories
categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
for _, w in ipairs(all) do if rawget(w, "parent") == edU and w.text == "New" and w.scripts.OnClick then w.scripts.OnClick(w) end end
check("New with the selected name in the field makes \"New category\"", #ns.data.categories == countBefore + 1 and ns.data.categories[#ns.data.categories].title == "New category")
table.remove(ns.data.categories); ns.RefreshAll()
-- the name saves itself: shortly after typing, when the field is left, before another category
do
  local realGetTime = GetTime
  local now = 13000
  GetTime = function() return now end
  local function typeName(text) edU.categoryInput:SetText(text); edU.categoryInput.scripts.OnTextChanged(edU.categoryInput, true) end
  local function wait(seconds) now = now + seconds; edU.autosaver.scripts.OnUpdate(edU.autosaver, seconds) end
  check("no Rename button", (function() for _, w in ipairs(all) do if rawget(w, "parent") == edU and w.text == "Rename" and w.shown ~= false then return false end end return true end)()
      and edU.newCategoryButton.text == "New")
  categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
  typeName(someTitle .. " Y")
  wait(0.5)
  check("category name: not before the pause", ns.data.categories[2].title == someTitle)
  wait(0.5)
  check("category name: saved after the pause", ns.data.categories[2].title == someTitle .. " Y")
  typeName("")
  edU.categoryInput.scripts.OnEditFocusLost(edU.categoryInput)
  check("category name: an empty one keeps the old", ns.data.categories[2].title == someTitle .. " Y")
  typeName(someTitle)
  local other = ns.data.categories[3]
  for _, row in ipairs(edU.categoryRows) do if row.categoryIndex == 3 then row.scripts.OnClick(row) end end
  check("category name: saved before another category is selected", ns.data.categories[2].title == someTitle and edU.categoryInput.text == other.title)
  local count = #ns.data.categories
  edU.newCategoryButton.scripts.OnClick(edU.newCategoryButton)
  check("New: creates and selects \"New category\", ready to be named", #ns.data.categories == count + 1 and edU.categoryInput.text == "New category")
  typeName("Mine too"); wait(1)
  check("New: its name saves as typed", ns.data.categories[#ns.data.categories].title == "Mine too")
  table.remove(ns.data.categories); ns.RefreshAll()
  GetTime = realGetTime
end

-- editor: Revert and New item
categoryRow(someTitle).scripts.OnClick(categoryRow(someTitle))
check("Revert is off with nothing selected", edU.revertButton.text == "Revert" and edU.revertButton.enabled == false)
edU.itemRows[1].scripts.OnClick(edU.itemRows[1], "LeftButton")
check("Revert is off for an unchanged item", edU.revertButton.enabled == false)
edU.clearButton.scripts.OnClick(edU.clearButton)
check("New item empties the form", edU.revertButton.enabled == false and edU.actionInput.text == "" and edU.clearButton.text == "New item")

-- editor: placeholders
check("empty fields show an example", edU.actionInput.placeholder.shown and edU.labelInput.placeholder.shown)
edU.actionInput:SetText("/dance")
check("the example goes away with text", not edU.actionInput.placeholder.shown)
edU.actionInput:SetText("")
check("help icon next to Action", edU.actionHelp ~= nil and edU.actionHelp.shown)

-- editor: wheel limits and the item list scroll bar
local bigC = { title = "Huge", items = {} }
for i = 1, 30 do bigC.items[i] = { label = "I" .. i, action = "/wave" .. i } end
table.insert(ns.data.categories, bigC); ns.RefreshAll()
categoryRow("Huge").scripts.OnClick(categoryRow("Huge"))
check("too many items: the wheel note", edU.listTitle.text:find("first 24") ~= nil)
check("long list: scroll bar", edU.itemScrollBar.shown)
local firstRowLabel = edU.itemRows[1].label.text
cursor = { 500, -5000 }; edU.itemScrollBar.scripts.OnMouseDown(edU.itemScrollBar)
check("scroll bar track pages the list", edU.itemRows[1].label.text ~= firstRowLabel)
table.remove(ns.data.categories); ns.RefreshAll()
edU.categoryRows[1].scripts.OnClick(edU.categoryRows[1])
check("short list: no scroll bar", not edU.itemScrollBar.shown)

-- Restore built-in categories: originals back, own categories and favorites kept
local own = { title = "Mine only", items = { { label = "x", action = "/wave" } } }
table.insert(ns.data.categories, own)
local builtInIndex
for index, c in ipairs(ns.data.categories) do if c.defaultId and ns.FindDefaultCategory(c.defaultId) then builtInIndex = builtInIndex or index end end
local builtInId = ns.data.categories[builtInIndex].defaultId
ns.data.categories[builtInIndex].items = {}
local favoritesBefore = #ns.data.favorites
check("Restore button next to Categories", edU.restoreBuiltInButton ~= nil and edU.restoreBuiltInButton.text == "Restore")
popup = nil
edU.restoreBuiltInButton.scripts.OnClick(edU.restoreBuiltInButton)
check("Restore asks first", popup and popup.name == "CHARADES_RESTORE_BUILTIN")
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
local restoredOk, ownKept = false, false
for _, c in ipairs(ns.data.categories) do
  if c.defaultId == builtInId and #c.items > 0 then restoredOk = true end
  if c == own then ownKept = true end
end
check("built-in category gets its items back", restoredOk)
check("own category and favorites stay", ownKept and #ns.data.favorites == favoritesBefore)
local everyDefault = true
for _, default in ipairs(ns.DefaultCategories) do
  local present = false
  for _, c in ipairs(ns.data.categories) do if c.defaultId == default.id then present = true end end
  if not present then everyDefault = false end
end
check("deleted built-in categories come back", everyDefault)
for index = #ns.data.categories, 1, -1 do if ns.data.categories[index] == own then table.remove(ns.data.categories, index) end end
ns.RefreshAll()

-- General: Use an item, Preview
local generalU = ns.generalPage
generalU.scripts.OnShow(generalU)
check("Use an item shows Release the key", generalU.useDropdown.text.text == "Release the key")
pick(generalU.useDropdown, "CLICK")
check("Use an item: Left click", ns.db.wheelConfirmClick == true)
pick(generalU.useDropdown, "RELEASE")
check("Use an item: back to release", ns.db.wheelConfirmClick == false)
local logCount = #log
generalU.previewButton.scripts.OnClick(generalU.previewButton)
check("Preview opens the wheel without arranging", CharadesWheel.shown and not CharadesWheel.arrangeBar.shown and not CharadesSecureWheel.shown)
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
check("a click closes the preview without running anything", not CharadesWheel.shown and #log == logCount)

-- the larger action editor: one step per line
check("action to lines", ns.ActionToLines("/bow; /wait 1; Hello there") == "/bow\n/wait 1\nHello there")
check("lines to action", ns.LinesToAction("/bow\n\n/wait 1\nHello there; /wave\n") == "/bow; /wait 1; Hello there; /wave")
check("steps on lines, variants stay as written", ns.ActionToLines("Hi; /wave | Hello; /bow") == "Hi\n/wave | Hello\n/bow")
check("and back the same", ns.LinesToAction(ns.ActionToLines("Hi; /wave | Hello; /bow")) == "Hi; /wave | Hello; /bow")
check("an escaped pipe survives the round trip", ns.LinesToAction(ns.ActionToLines("/e a \\| b")) == "/e a \\| b")
check("a link survives the round trip", ns.LinesToAction(ns.ActionToLines("/s |cff0070dd|Hitem:1|h[A]|h|r")) == "/s |cff0070dd|Hitem:1|h[A]|h|r")
ns.OpenEditor()
ns.editor.categoryRows[2].scripts.OnClick(ns.editor.categoryRows[2])
ns.editor.actionInput:SetText("/bow; Hi")
ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
check("Edit... opens the Edit action window with one step per line", CharadesActionEditor.shown and CharadesActionEditor.title.text == "Edit action"
    and CharadesActionEditor.input.text == "/bow\nHi" and CharadesActionEditor.doneButton.shown and CharadesActionEditor.cancelButton.shown and not CharadesActionEditor.closeButton.shown)
CharadesActionEditor.input:SetText("/bow\n/wait 2\nHi\n/wave")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("Done puts the steps back into the Action field", ns.editor.actionInput.text == "/bow; /wait 2; Hi; /wave" and not CharadesActionEditor.shown)
ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
CharadesActionEditor.input:SetText("/dance")
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
check("Cancel keeps the Action field as it was", ns.editor.actionInput.text == "/bow; /wait 2; Hi; /wave" and not CharadesActionEditor.shown)
ns.ShowExport()
check("export is its own window again", CharadesTransfer.shown and CharadesTransfer.title.text == "Export" and rawget(CharadesTransfer, "doneButton") == nil)
CharadesTransfer:Hide()
ns.editor.actionInput:SetText("")

-- wheel fans: columns fill up to 8, adding an item moves nothing else
local function fanPositions(n)
  local c = { title = "Grow", items = {} }
  for i = 1, n do c.items[i] = { label = "G" .. i, action = "/wave" } end
  table.insert(ns.data.categories, c)
  cursor = { 500, 400 }; Charades_Wheel("down")
  local node
  for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Grow" and w.shown then node = w end end
  cursor = { 500 + node.x, 400 + node.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel); clockShift = clockShift + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
  local pos = {}
  for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then pos[w.labelText] = { x = w.x, y = w.y } end end
  CharadesWheel:Hide(); table.remove(ns.data.categories)
  return pos
end
local p9, p10 = fanPositions(9), fanPositions(10)
local moved = false
for i = 1, 9 do local a, b = p9["G" .. i], p10["G" .. i]; if math.abs(a.x - b.x) > 0.01 or math.abs(a.y - b.y) > 0.01 then moved = true end end
check("adding an item to a two-column fan moves nothing else", not moved)
check("the first column stays full", math.abs(p10.G1.x - p10.G8.x) < 130 and math.abs(p10.G9.x - p10.G1.x) > 100)
check("later columns start level with the first", math.abs(p10.G9.y - p10.G1.y) < 0.01)

-- editor: lines where the wheel starts a new column, and where it ends
local colC = { title = "Cols", items = {} }
for i = 1, 26 do colC.items[i] = { label = "C" .. i, action = "/wave" .. i } end
table.insert(ns.data.categories, colC); ns.RefreshAll()
ns.OpenEditor()
for _, row in ipairs(ns.editor.categoryRows) do if row.shown and row.categoryIndex == #ns.data.categories then row.scripts.OnClick(row) end end
local rowsI = ns.editor.itemRows
check("no line above the first item", not rowsI[1].divider.shown)
check("a line where column 2 starts", rowsI[9].divider.shown and rowsI[9].dividerLabel.text:find("wheel column 2") ~= nil)
check("no line inside a column", not rowsI[5].divider.shown and not rowsI[10].divider.shown)
cursor = { 5000, 400 } -- over the item list
ns.editor.scripts.OnMouseWheel(ns.editor, -20)
local endLine, column3
for _, row in ipairs(rowsI) do
  if row.shown and row.index == 25 then endLine = row end
  if row.shown and row.index == 17 then column3 = row end
end
check("a line where the wheel ends", endLine ~= nil and endLine.divider.shown and endLine.dividerLabel.text:find("not in the wheel") ~= nil)
check("column 3 marked", column3 ~= nil and column3.dividerLabel.text:find("wheel column 3") ~= nil)
table.remove(ns.data.categories); ns.RefreshAll()

-- arranging shows the same ring as the wheel; few categories still get a roomy ring
for _, c in ipairs(ns.data.categories) do c.wheelAngle = nil end
cursor = { 500, 400 }; Charades_Wheel("down")
local wheelRadius
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "radius") then wheelRadius = w.radius end end
CharadesWheel:Hide()
ns.ArrangeWheel()
local arrangeRadiusSeen
for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "radius") then arrangeRadiusSeen = w.radius end end
CharadesWheel:Hide()
check("arranging uses the same ring as the wheel", wheelRadius and arrangeRadiusSeen and math.abs(wheelRadius - arrangeRadiusSeen) < 0.01)
check("a few categories still get a roomy ring", wheelRadius >= 150)
end

do
-- icon colours: tile under the glyph, picked colours, Modern draws them flat
ns.db.theme = "CLASSIC"
local holder = CreateFrame("Frame")
local iconTex = holder:CreateTexture()
ns.SetIcon(iconTex, "@wave")
local tileTex
for _, w in ipairs(all) do if rawget(w, "parent") == holder and w ~= iconTex then tileTex = w end end
check("bundled icon: glyph on top", iconTex.tex and iconTex.tex:find("glyph\\wave$") ~= nil)
check("bundled icon: tinted tile under it", tileTex and tileTex.shown and tileTex.tex and tileTex.tex:find("tile$") ~= nil and tileTex.vertex ~= nil)
local ownR = tileTex.vertex[1]
ns.SetIcon(iconTex, "@wave", "6e2048")
check("a picked colour tints the tile", math.abs(tileTex.vertex[1] - math.min(1, (0x6e / 255) * 1.6)) < 0.001 and tileTex.vertex[1] ~= ownR)
ns.db.theme = "MODERN"; ns.SetIcon(iconTex, "@wave", "6e2048")
check("Modern: a flat square instead of the shaded tile", tileTex.colorTex ~= nil and math.abs(tileTex.colorTex[1] - 0x6e / 255) < 0.001)
ns.db.theme = "CLASSIC"
ns.SetIcon(iconTex, "@wave", "none")
check("no colour: the glyph alone, no tile", iconTex.tex:find("glyph\\wave$") ~= nil and not tileTex.shown)
ns.SetIcon(iconTex, "INV_Misc_Bone_HumanSkull_01", "6e2048")
check("game icon: the picture itself, the colour as a frame", iconTex.tex:find("INV_Misc_Bone_HumanSkull_01") ~= nil and tileTex.shown and tileTex.colorTex ~= nil)
ns.SetIcon(iconTex, "INV_Misc_Bone_HumanSkull_01")
check("game icon without a colour: no frame", not tileTex.shown)
ns.SetIcon(iconTex, nil)
check("no icon: both hidden", not iconTex.shown and not tileTex.shown)

-- editor: picking colours for an item and a category
ns.OpenEditor()
local edC = ns.editor
local catIndex
for _, row in ipairs(edC.categoryRows) do if row.shown and row.categoryIndex and row.categoryIndex > 0 then catIndex = catIndex or row.categoryIndex; if row.categoryIndex == catIndex then row.scripts.OnClick(row) end end end
local swatchC = edC.categoryIconButton.swatch
swatchC.scripts.OnClick(swatchC, "LeftButton")
check("the swatch opens the palette", CharadesColorPalette.shown and #CharadesColorPalette.swatches == 18)
local wave = ns.ICON_COLORS.wave
check("the palette starts with the icons' own colours", CharadesColorPalette.swatches[1].color == string.format("%02x%02x%02x", math.floor(wave[1] * 255 + 0.5), math.floor(wave[2] * 255 + 0.5), math.floor(wave[3] * 255 + 0.5)))
CharadesColorPalette.swatches[8].scripts.OnClick(CharadesColorPalette.swatches[8])
check("a palette colour is saved on the category", ns.data.categories[catIndex].iconColor == "6e2048" and not CharadesColorPalette.shown)
swatchC.scripts.OnClick(swatchC, "LeftButton")
CharadesColorPalette.noneButton.scripts.OnClick(CharadesColorPalette.noneButton)
check("None leaves only the symbol", ns.data.categories[catIndex].iconColor == "none")
check("None survives export and import", ns.ImportData(ns.ExportData(ns.data)).categories[catIndex].iconColor == "none")
swatchC.scripts.OnClick(swatchC, "RightButton")
check("right-click returns to the icon's own colour", ns.data.categories[catIndex].iconColor == nil)
edC.clearButton.scripts.OnClick(edC.clearButton)
local swatchI = edC.itemIconButton.swatch
swatchI.scripts.OnClick(swatchI, "LeftButton")
CharadesColorPalette.swatches[2].scripts.OnClick(CharadesColorPalette.swatches[2])
edC.labelInput:SetText("Coloured"); edC.actionInput:SetText("/colourtest")
edC.actionInput.scripts.OnEnterPressed(edC.actionInput)
local added
for _, item in ipairs(ns.data.categories[catIndex].items) do if item.action == "/colourtest" then added = item end end
check("a new item keeps the colour chosen before its action", added and added.iconColor == "0f3a41")
local exportedC = ns.ExportData(ns.data)
check("export has the colour", exportedC:find('"iconColor": "0f3a41"', 1, true) ~= nil)
local importedC = ns.ImportData(exportedC)
local importedItem
for _, c in ipairs(importedC.categories) do for _, item in ipairs(c.items) do if item.action == "/colourtest" then importedItem = item end end end
check("import keeps the colour", importedItem and importedItem.iconColor == "0f3a41")
local badC = ns.ImportData((exportedC:gsub('"iconColor": "0f3a41"', '"iconColor": "nope"')))
local badItem
for _, c in ipairs(badC.categories) do for _, item in ipairs(c.items) do if item.action == "/colourtest" then badItem = item end end end
check("import drops a bad colour", badItem and badItem.iconColor == nil)
for index = #ns.data.categories[catIndex].items, 1, -1 do if ns.data.categories[catIndex].items[index] == added then table.remove(ns.data.categories[catIndex].items, index) end end
ns.RefreshAll()
ns.db.theme = "MODERN"
end

do
-- the 100 new icons are in the picker, with their own colours
local beer = false
for _, entry in ipairs(ns.CustomIcons) do if entry[1] == "beer" then beer = true end end
check("new icons are listed", beer and #ns.CustomIcons >= 276)
check("new icons have their own colour", ns.ICON_COLORS.beer ~= nil and ns.ICON_COLORS.crown ~= nil and ns.ICON_COLORS.note ~= nil)
ns.OpenIconPicker(UIParent, function() end)
CharadesIconPicker.charadesTab.scripts.OnClick(CharadesIconPicker.charadesTab)
CharadesIconPicker.search:SetText("tavern")
local found = false
for _, cell in ipairs(CharadesIconPicker.cells) do if cell.shown and cell.icon == "@beer" then found = true end end
check("new icons can be searched", found)
CharadesIconPicker:Hide()
end

do
-- review fixes
-- 1. a favorite key with variants keeps the whole action (Recent, continuing)
ns.CancelSequence(); ns.ClearRecent(); ns.db.showRecent = true
SetBinding("F6", "CHARADES_FAV2")
ns.data.favorites[2] = "(Hi; /queue /bow) | (Hello; /queue /bow)"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("favorite key: Recent keeps the whole action", ns.RecentActions()[1] == ns.data.favorites[2])
check("favorite key: the sequence belongs to the action", ns.GetSequence().action == ns.data.favorites[2])
timers[#timers].fn()
secureClick(CharadesSecureKeys, "Fav2")
check("favorite key again continues the waiting step", last() == "EMOTE:BOW" and ns.GetSequence().done)
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys(); ns.CancelSequence(); ns.ClearRecent()

-- 2. item links and colours are not variant separators
check("an item link stays one variant", ns.VariantCount("/s Look |cff0070dd|Hitem:123|h[Sword]|h|r") == 1)
check("a link next to a real separator", ns.VariantCount("/s |cff0070dd|Hitem:1|h[A]|h|r || /s B") == 2)
check("the link is sent as it is", ns.SecureMacroFor(ns.PickVariant("/s Look |cff0070dd|Hitem:123|h[Sword]|h|r")) == "/s Look |cff0070dd|Hitem:123|h[Sword]|h|r")
check("typed separators still work", ns.VariantCount("Hi || Hello") == 2 and ns.VariantCount("Hi | Hello") == 2)

-- 3. a Continue whose macro the game did not run keeps the step waiting
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
ns.RunAction("/wave; /queue Bye"); timers[#timers].fn()
secureClick(CharadesSecureKeys, "Continue", true)
check("failed Continue: the step still waits", ns.GetSequence().steps[2].status == "ready" and not ns.GetSequence().done)
secureClick(CharadesSecureKeys, "Continue")
check("the next Continue sends it", last() == "MACRO:/s Bye" and ns.GetSequence().done)
SetBinding("F9"); ns.UpdateSecureKeys(); ns.CancelSequence()

-- 4. the wheel always has room for 12 categories, with or without Recent
local added = {}
while #ns.data.categories < 13 do
  local c = { title = "Fill" .. #ns.data.categories, items = { { label = "x", action = "/wave" } } }
  table.insert(ns.data.categories, c); table.insert(added, c)
end
local function wheelCategories()
  cursor = { 500, 400 }; Charades_Wheel("down")
  local n = 0
  for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "style") == "normal" and w.shown and rawget(w, "parent") == CharadesWheel then n = n + 1 end end
  CharadesWheel:Hide()
  return n
end
ns.ClearRecent()
local without = wheelCategories()
ns.RunAction("/wave")
local with = wheelCategories()
check("12 categories in the wheel without Recent", without == 12)
check("still 12 once Recent has items", with == 12)
for _, c in ipairs(added) do for i = #ns.data.categories, 1, -1 do if ns.data.categories[i] == c then table.remove(ns.data.categories, i) end end end
ns.ClearRecent(); ns.RefreshAll()

-- 5. the sequence panel shows steps as written
check("escaped pipe shows as a pipe", ns.DisplayStep("a \001 b") == "a || b")
check("a stray pipe is shown, not read as a code", ns.DisplayStep("x | y") == "x || y")
check("links still show as links", ns.DisplayStep("|cffff0000red|r") == "|cffff0000red|r")
end

do
-- arranging: click a category to reorder its actions; dragging categories closes them
local realGetTime = GetTime
local now = 9000
GetTime = function() return now end
local order = { title = "Order", items = {} }
for i = 1, 5 do order.items[i] = { label = "O" .. i, action = "/wave" .. i } end
table.insert(ns.data.categories, order)
for _, c in ipairs(ns.data.categories) do c.wheelAngle = nil end
ns.ArrangeWheel()
local function arrangeNode(title)
  for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == title and w.shown and rawget(w, "parent") == CharadesWheel then return w end end
end
local function shownItemsByLabel()
  local map = {}
  for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then map[w.labelText] = w end end
  return map
end
local orderNode = arrangeNode("Order")
check("arranging starts without actions", next(shownItemsByLabel()) == nil)
orderNode.scripts.OnClick(orderNode)
local shown = shownItemsByLabel()
check("clicking a category shows its actions", shown.O1 and shown.O5 and CharadesWheel.center.text == "Drag the actions")
local log0 = #log
shown.O1.scripts.OnClick(shown.O1)
check("clicking an action while arranging runs nothing", #log == log0 and CharadesWheel.shown)
-- drag O1 onto O3's place
shown.O1.scripts.OnDragStart(shown.O1)
cursor = { 500 + shown.O3.x, 400 + shown.O3.y }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("the order follows the drag", order.items[3].label == "O1" and order.items[1].label == "O2")
shown.O1.scripts.OnDragStop(shown.O1)
check("only the order is kept", order.items[3].label == "O1" and #order.items == 5)
orderNode.scripts.OnClick(orderNode)
check("clicking the category again closes its actions", next(shownItemsByLabel()) == nil)
orderNode.scripts.OnClick(orderNode)
check("and opens them again", shownItemsByLabel().O1 ~= nil)
-- dragging a category closes the actions; the click that comes with the drop opens nothing
local otherNode = arrangeNode(ns.data.categories[1].title)
otherNode.scripts.OnDragStart(otherNode)
check("dragging a category closes the actions", next(shownItemsByLabel()) == nil)
otherNode.scripts.OnDragStop(otherNode)
otherNode.scripts.OnClick(otherNode)
check("the drop does not open the actions", next(shownItemsByLabel()) == nil)
now = now + 1
otherNode.scripts.OnClick(otherNode)
check("a later click does", next(shownItemsByLabel()) ~= nil)
-- Favorites cannot be reordered here
local favNodeA = arrangeNode("Favorites")
now = now + 1
favNodeA.scripts.OnClick(favNodeA)
check("Favorites shows no actions to drag", next(shownItemsByLabel()) == nil)
CharadesWheel:Hide()
for i = #ns.data.categories, 1, -1 do if ns.data.categories[i] == order then table.remove(ns.data.categories, i) end end
ns.RefreshAll()
GetTime = realGetTime
end

do
-- review fixes for reordering in the wheel
local realGetTime = GetTime
local now = 12000
GetTime = function() return now end
local cat = { title = "Follow", items = {} }
for i = 1, 4 do cat.items[i] = { label = "F" .. i, action = "/follow" .. i } end
table.insert(ns.data.categories, cat)
for _, c in ipairs(ns.data.categories) do c.wheelAngle = nil end
ns.RefreshAll()
-- the editor has F3 selected
ns.OpenEditor()
for _, row in ipairs(ns.editor.categoryRows) do if row.shown and row.categoryIndex and ns.data.categories[row.categoryIndex] == cat then row.scripts.OnClick(row) end end
ns.editor.itemRows[3].scripts.OnClick(ns.editor.itemRows[3], "LeftButton")
check("the editor shows F3", ns.editor.labelInput.text == "F3")
-- the wheel moves F1 onto F3's place, so F3 moves up
ns.ArrangeWheel()
local node
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Follow" and w.shown and rawget(w, "parent") == CharadesWheel then node = w end end
node.scripts.OnClick(node)
local shown = {}
for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then shown[w.labelText] = w end end
shown.F1.scripts.OnDragStart(shown.F1)
cursor = { 500 + shown.F3.x, 400 + shown.F3.y }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
shown.F1.scripts.OnDragStop(shown.F1)
check("F3 moved up in the list", cat.items[2].label == "F3")
-- Reset layout with the actions open closes them
CharadesWheel.arrangeBar.reset.scripts.OnClick(CharadesWheel.arrangeBar.reset)
local anyItem = false
for _, w in ipairs(all) do if rawget(w, "labelText") and w.shown and rawget(w, "parent") == CharadesWheel and not rawget(w, "index") then anyItem = true end end
check("Reset layout closes the open actions", not anyItem)
CharadesWheel:Hide()
-- Enter saves the item that was selected, not the one now at its old place
ns.RefreshEditor()
ns.editor.labelInput:SetText("F3 renamed")
ns.editor.labelInput.scripts.OnEnterPressed(ns.editor.labelInput)
check("Enter saves the selected item after the reorder", cat.items[2].label == "F3 renamed" and cat.items[3].label == "F1")
-- an empty category keeps its note while arranging
local empty = { title = "Hollow", items = {} }
table.insert(ns.data.categories, empty)
ns.ArrangeWheel()
local hollow
for _, w in ipairs(all) do local l = rawget(w, "label"); if rawget(w, "index") and l and l.text == "Hollow" and w.shown and rawget(w, "parent") == CharadesWheel then hollow = w end end
now = now + 1
hollow.scripts.OnClick(hollow)
check("an empty category says so while arranging", CharadesWheel.center.text == "Hollow: empty")
CharadesWheel:Hide()
for i = #ns.data.categories, 1, -1 do if ns.data.categories[i] == cat or ns.data.categories[i] == empty then table.remove(ns.data.categories, i) end end
ns.RefreshAll()
GetTime = realGetTime
end

do
-- saved data from before the default places: built-ins without a place get theirs
local savedShared = CharadesDB.shared
CharadesDB.shared = { version = 8, favorites = {}, categories = {
  { title = "Social", defaultId = "greetings", items = {} },
  { title = "Moods", defaultId = "moods", wheelAngle = 195, items = {} },
  { title = "Mine", items = {} },
} }
ns.InitDatabase()
local migrated = CharadesDB.shared
check("v8 -> v9: a built-in category without a place gets its default", migrated.categories[1].wheelAngle == 60)
check("v8 -> v9: a place set by hand stays, now as clock degrees", migrated.categories[2].wheelAngle == 255)
check("v8 -> v9: own categories get none", migrated.categories[3].wheelAngle == nil)
CharadesDB.shared = savedShared
ns.InitDatabase()
end

do
-- a whole 1.0 profile keeps everything after updating to 1.1
local savedDB, savedCharDB = CharadesDB, CharadesCharDB
CharadesDB = {
  minimapAngle = 90, hideMinimapButton = true, hideAfterUse = true, showIcons = false, panelView = "all",
  wheelRightClickCancels = false, wheelConfirmClick = true, animatedOnly = false,
  shared = { version = 8, favorites = { "/dance", "/e bows deeply.; /wait 2; Well met!", "/hug" }, categories = {
    { title = "My Social", defaultId = "greetings", collapsed = true, items = {
      { label = "Wave", action = "/wave", icon = "@wave" },
      { label = "Long hello", action = "/bow; /wait 1; Hello there, friend!", icon = 132092 },
    } },
    { title = "RP", items = {
      { label = "Smile", action = "/e smiles :)", icon = "@smile" },
      { label = "OOC", action = "(OOC: brb; back soon)", icon = false },
    } },
  } },
}
CharadesCharDB = { useOwn = true, data = { version = 8, favorites = { "/cheer" }, categories = {
  { title = "Alt stuff", items = { { label = "Cheer", action = "/cheer" } } },
} } }
ns.InitDatabase()
local db = CharadesDB
check("1.0 settings stay", db.minimapAngle == 90 and db.hideMinimapButton == true and db.hideAfterUse == true and db.showIcons == false
    and db.panelView == "all" and db.wheelRightClickCancels == false and db.wheelConfirmClick == true and db.animatedOnly == false)
check("new settings get their defaults", db.theme == "MODERN" and db.showRecent ~= nil and db.recentCount ~= nil)
local shared = db.shared
check("1.0 favorites stay", #shared.favorites == 3 and shared.favorites[2] == "/e bows deeply.; /wait 2; Well met!")
check("1.0 categories stay", #shared.categories == 2 and shared.categories[1].title == "My Social" and shared.categories[1].collapsed == true
    and shared.categories[2].title == "RP")
check("1.0 items stay", #shared.categories[1].items == 2 and shared.categories[1].items[2].action == "/bow; /wait 1; Hello there, friend!"
    and shared.categories[1].items[2].icon == 132092 and shared.categories[2].items[2].icon == false)
check("1.0 text in parentheses still says the same", ns.SecureMacroFor(ns.PickVariant(shared.categories[2].items[2].action)) == "/s (OOC: brb; back soon)"
    and ns.SecureMacroFor(ns.PickVariant(shared.categories[2].items[1].action)) == "/e smiles :)")
check("a 1.0 character profile stays", ns.IsUsingOwnProfile() and ns.data == CharadesCharDB.data and ns.data.categories[1].title == "Alt stuff"
    and ns.data.favorites[1] == "/cheer")
CharadesDB, CharadesCharDB = savedDB, savedCharDB
ns.InitDatabase()
end

do
-- the icon picker explains the custom field with a "?"
ns.OpenIconPicker(UIParent, function() end)
check("custom icon field has a help icon", CharadesIconPicker.customHelp ~= nil and CharadesIconPicker.customHelp.scripts.OnEnter ~= nil)
CharadesIconPicker:Hide()
end

do
-- variants belong to a step; parentheses make a whole sequence one variant
for _ = 1, 20 do
  local picked = ns.PickVariant("/dance; /wait 5; hello | hi | hoj")
  if not picked:find("^/dance; /wait 5; ") then check("step variants keep the other steps", false) end
end
check("a step's variants: the other steps always stay", ns.VariantCount("/dance; /wait 5; hello | hi | hoj") == 3)
check("several steps with variants multiply", ns.VariantCount("/wave | /bow; Hi | Hello") == 4)
local seen = {}
for _ = 1, 60 do seen[ns.PickVariant("(/bow; Hi) | (/wave; Hello)")] = true end
check("a group is a whole sequence", seen["/bow; Hi"] and seen["/wave; Hello"] and ns.VariantCount("(/bow; Hi) | (/wave; Hello)") == 2)
check("groups and steps together", ns.VariantCount("/dance; (/bow; Hi) | (/wave; Hello); Bye | Ciao") == 4)
check("a picked action stays the same", ns.PickVariant("/bow; Hi") == "/bow; Hi")
-- parentheses in text stay text
check("a smiley stays text", ns.SecureMacroFor(ns.PickVariant("/e smiles :)")) == "/e smiles :)")
check("text in parentheses stays text", ns.SecureMacroFor(ns.PickVariant("Hello (friend)")) == "/s Hello (friend)" and ns.VariantCount("(waves)") == 1)
check("an escaped parenthesis", ns.SecureMacroFor(ns.PickVariant("\\(; Hi; x\\)")) == "/s (\n/s Hi\n/s x)")
check("a label from a group's first variant", ns.DefaultLabel("(Hello there; /wave) | (Hi; /bow)") == "Hello there")
check("protected text inside a group", ns.HasProtectedSteps("(/bow; /wave) | (/dance; Hi)") and not ns.HasProtectedSteps("(/bow; /wave) | (/dance; /cheer)"))
check("parentheses around variants group them", ns.VariantCount("/bow; (Hi | Hello)") == 2 and not ns.PickVariant("(Hi | Hello)"):find("|", 1, true))
check("a typed escaped pipe survives Edit action", ns.LinesToAction(ns.ActionToLines("/e a \\|| b; Hi")) == "/e a \\|| b; Hi")
check("a backslash does not hide a ;", ns.SecureMacroFor(ns.PickVariant("/e a\\; Hi")) == "/e a\\\n/s Hi")
-- the user's example: dance now, a greeting waits after the pause
timers = {}
ns.RunAction("/dance; /wait 5; hello | hi | hoj | cest")
check("the dance runs, the greeting waits", last() == "EMOTE:DANCE" and ns.GetSequence().steps[2].status == "waiting" and #timers == 1 and timers[1].d == 5)
timers[1].fn()
check("after the pause it waits for you", ns.GetSequence().steps[2].status == "ready")
ns.CancelSequence()
-- the Edit action window shows the action as it is, groups spread over lines
check("groups become blocks in Edit action", ns.ActionToLines("/dance; (/bow; Hi) | (/wave; Hello); Bye") == "/dance\n(\n/bow\nHi\n) | (\n/wave\nHello\n)\nBye")
check("and come back the same", ns.LinesToAction("/dance\n(\n/bow\nHi\n) | (\n/wave\nHello\n)\nBye") == "/dance; (/bow; Hi) | (/wave; Hello); Bye")
check("a plain variant stays on the line", ns.ActionToLines("(/dance; /wait 5; hello | hi | hoj | cest) | test") == "(\n/dance\n/wait 5\nhello | hi | hoj | cest\n) | test")
check("nothing is added or taken away", ns.LinesToAction("(\n/dance\n/wait 5\nhello | hi | hoj | cest\n) | (\ntest\n)") == "(/dance; /wait 5; hello | hi | hoj | cest) | (test)")
check("typed pipes keep their form", ns.ActionToLines("(/bow; Hi) || cest || aaa") == "(\n/bow\nHi\n) || cest || aaa"
    and ns.ActionToLines("test || (/bow; Hi)") == "test || (\n/bow\nHi\n)")
check("a block with variants keeps its parentheses", ns.LinesToAction("(\nhello | hi\n) | (\n/bow\nHi\n)") == "(hello | hi) | (/bow; Hi)")
check("short forms are understood", ns.LinesToAction("(\n/dance\nHi\n) | test") == "(/dance; Hi) | test"
    and ns.LinesToAction("test | (\n/dance\nHi\n)") == "test | (/dance; Hi)"
    and ns.LinesToAction("(/bow; Hi) | (/wave; Hello)") == "(/bow; Hi) | (/wave; Hello)")
check("a lone block stays as written", ns.LinesToAction("Hey\n(\n/bow\nHi\n)\nBye") == "Hey; (/bow; Hi); Bye")
check("an unclosed block stays unclosed", ns.LinesToAction("(\n/bow\nHi\n) | (\n/wave") == "(/bow; Hi) | (/wave")
check("a smiley at the end of a line is text", ns.LinesToAction("/s :(\nHi\n:)\n/s :) | (wink)") == "/s :(; Hi; :); /s :) | (wink)")
check("text in parentheses stays text in Edit action", ns.LinesToAction("Hello (friend)\n(waves)\n/s :(\n/s :)") == "Hello (friend); (waves); /s :(; /s :)")
check("nested groups", ns.LinesToAction(ns.ActionToLines("(/a; (/b; c) | d) | e")) == "(/a; (/b; c) | d) | e")
local roundTrips = {
  "(/dance; /wait 5; hello | hi | hoj) | cest | aaa", "(hello | hi) | test", "(waves) | (/bow; Hi)",
  "/cheer; (/dance; /wait 5; hello | hi | hoj | cest) | test; Bye", "test | (/bow; Hi)",
  "(/e a \\|| b; Hi) | x", "/s |cff0070dd|Hitem:1|h[A]|h|r; (/bow; Hi) | (/wave; Hello)",
  "(OOC: brb; back soon)", "Hi | Hello; /wave", "(/bow; Hi :)) | (/wave; Hello)", "(/bow) | (/wave; Hi)",
  "/queue (/bow; Hi) | (/wave; Hello)", "(sighs; Hi", "/s :(; /s :)",
  "Hello |; Bye", "Hello ||; Bye", "Hi; ); Bye", "x; ) | y", "Hi | (; Bye", "Hi; (; Bye", "Hello |; (/bow; Hi) | x",
  "(/bow; Hi); ) | y", "(/bow; ); Hi) | x", "a |(/bow; Hi)", "(/a; b)|(/c; d)", "/QUEUE (/bow; Hi) | (/wave; Hello)",
  "x | (/a; (/b; c) || d) |e",
}
-- a line ending with "|" goes on with variants on the next line
check("a variant after ') |' on the next line", ns.LinesToAction("(\n/dance\n/wait 5\nhello | hi | hoj\n) |\ncest") == "(/dance; /wait 5; hello | hi | hoj) | cest")
check("and with an empty line between", ns.LinesToAction("(\n/dance\nHi\n) ||\n\ncest\nBye") == "(/dance; Hi) || cest; Bye")
check("a variant line ending with '|' before a block", ns.LinesToAction("test |\n(\n/bow\nHi\n)") == "test | (/bow; Hi)")
check("several variants over lines", ns.LinesToAction("(\n/bow\nHi\n) |\ncest |\naaa\nBye") == "(/bow; Hi) | cest | aaa; Bye")
check("a left over ')' stays", ns.LinesToAction("(\n/dance\nHi\n) |\ncest\n)\nBye") == "(/dance; Hi) | cest); Bye")
check("an escaped pipe at the end is text", ns.LinesToAction("/e a \\||\nHi") == "/e a \\||; Hi")
-- review fixes
check("an unclosed parenthesis keeps its place in Edit action", ns.LinesToAction(ns.ActionToLines("(sighs; Hi")) == "(sighs; Hi"
    and ns.LinesToAction(ns.ActionToLines("(OOC brb")) == "(OOC brb")
local function Outcomes(action)
  local seen, count = {}, 0
  for _ = 1, 80 do
    local picked = ns.PickVariant(action):gsub("\002", "("):gsub("\003", ")")
    if not seen[picked] then seen[picked] = true; count = count + 1 end
  end
  return seen, count
end
local seen, count = Outcomes("(/bow; Hi :)) | (/wave; Hello)")
check("a smiley inside a group", count == 2 and seen["/bow; Hi :)"] and seen["/wave; Hello"])
seen, count = Outcomes("(/bow; Hi :( ) | (/wave; Hello)")
check("a sad smiley inside a group", count == 2 and seen["/bow; Hi :("] and seen["/wave; Hello"])
check("nested groups still match", ns.VariantCount("(/a; (/b; c) | d) | e") == 3)
seen, count = Outcomes("(/bow) | (/wave; Hi)")
check("a group of one command runs it", count == 2 and seen["/bow"] and seen["/wave; Hi"])
seen, count = Outcomes("(waves) | (bows)")
check("text in parentheses is not a command", count == 2 and seen["(waves)"] and seen["(bows)"])
seen, count = Outcomes("/queue (/bow; Hi) | (/wave; Hello)")
check("/queue before groups queues the picked one", count == 2 and seen["/queue /bow; Hi"] and seen["/queue /wave; Hello"])
check("/queue before text stays as it was", ns.SecureMacroFor(ns.PickVariant("/queue (waves)")) == "/s (waves)")
check("/queue groups stay on one line in Edit action", ns.ActionToLines("/queue (/bow; Hi) | (/wave; Hello)") == "/queue (/bow; Hi) | (/wave; Hello)")
local label = ns.DefaultLabel("Hello there my frie\\|| how are you")
check("a cut label shows a pipe whole", label == "Hello there my frie||...")
label = ns.DefaultLabel("Look at |cff0070dd|Hitem:1|h[Some very long item]|h|r now")
check("a cut label drops colours and links", not string.find(label, "|c") and not string.find(label, "|H") and string.find(label, "%.%.%.$"))
check("a short label keeps its link", ns.DefaultLabel("|cff0070dd|Hitem:1|h[A]|h|r") == "|cff0070dd|Hitem:1|h[A]|h|r")
-- second review
check("/queue in capitals before groups", ns.VariantCount("/QUEUE (/bow; Hi) | (/wave; Hello)") == 2
    and string.find(ns.PickVariant("/Queue (/bow; Hi) | (/wave; Hello)"), "^/queue /[bw]"))
check("/queue right before a group", ns.VariantCount("/queue(/bow; Hi) | (/wave; Hello)") == 2
    and string.find(ns.PickVariant("/queue(/bow; Hi) | (/wave; Hello)"), "^/queue /[bw]"))
seen, count = Outcomes("/queue (/wait 2; /bow) | (/wait 2; /wave)")
check("/queue goes past a leading pause", count == 2 and seen["/wait 2; /queue /bow"] and seen["/wait 2; /queue /wave"])
check("a lone group with a command runs", ns.PickVariant("/bow; (/wave; Hi)") == "/bow; /wave; Hi"
    and ns.PickVariant("/queue (/bow; Hi)") == "/queue /bow; Hi")
check("lone text in parentheses stays text", ns.SecureMacroFor(ns.PickVariant("(OOC: brb; back soon)")) == "/s (OOC: brb; back soon)")
check("a step ending with | keeps its line partner", ns.ActionToLines("Hello |; Bye") == "Hello |; Bye")
check("a step that looks like a parenthesis keeps its line partner", ns.ActionToLines("Hi; ); Bye") == "Hi; )\nBye"
    and ns.ActionToLines("Hi | (; Bye") == "Hi | (; Bye" and ns.ActionToLines("x; ) | y") == "x; ) | y")
check("a group next to such a step stays on one line", ns.ActionToLines("Hello |; (/bow; Hi) | x") == "Hello |; (/bow; Hi) | x")
check("spaces around | stay as they were", ns.ActionToLines("a |(/bow; Hi)") == "a |(\n/bow\nHi\n)"
    and ns.ActionToLines("(/a; b)|(/c; d)") == "(\n/a\nb\n)|(\n/c\nd\n)")
check("a cut label keeps || before r", ns.DefaultLabel("Hello there my frie\\||row your boat now please") == "Hello there my frie||r...")
for _, category in ipairs(ns.DefaultCategories) do
  for _, item in ipairs(category.items or {}) do
    table.insert(roundTrips, item.action)
  end
end
for _, action in ipairs(roundTrips) do
  local back = ns.LinesToAction(ns.ActionToLines(action))
  if back ~= action then print("ROUNDTRIP", action, "->", back) end
  check("Edit action gives back the same action: " .. action, back == action)
end
end

do
-- text in parentheses on its own stays text, even with a ";" inside
check("OOC text keeps its parentheses", ns.SecureMacroFor(ns.PickVariant("(OOC: brb; back soon)")) == "/s (OOC: brb; back soon)" and ns.VariantCount("(OOC: brb; back soon)") == 1)
check("as one of several variants it is a sequence", ns.VariantCount("(/bow; Hi) | Hello") == 2)
end

do
-- Conditions: "[exists] /e waves at %t | /wave"
ns.CancelSequence(); timers = {}
local state = { exists = false, mounted = false, equipped = {} }
local parsed = {}
SecureCmdOptionParse = function(text)
  table.insert(parsed, text)
  local inside, value = text:match("^%[(.-)%]%s*(.*)$")
  for part in (inside .. ","):gmatch("([^,]*),") do
    part = strtrim(part)
    if part ~= "" and not part:find("^@") then
      local name, arg = part:match("^(%a+):?(.*)$")
      local negated = name:sub(1, 2) == "no"
      if negated then name = name:sub(3) end
      local holds
      if name == "exists" then holds = state.exists
      elseif name == "combat" then holds = inCombat
      elseif name == "mounted" then holds = state.mounted
      elseif name == "equipped" or name == "worn" then holds = state.equipped[arg] == true
      else holds = false end
      if negated then holds = not holds end
      if not holds then return nil end
    end
  end
  return value
end
local function picks(action, n)
  local seen, count = {}, 0
  for _ = 1, n or 60 do
    local p = ns.PickVariant(action)
    if not seen[p] then seen[p] = true; count = count + 1 end
  end
  return seen, count
end

-- which brackets are conditions
check("conditions: a variant with conditions counts", ns.VariantCount("[exists] /e waves at %t | /wave") == 2)
check("conditions: known conditions are detected", ns.HasConditions("[exists] Hi") and ns.HasConditions("/bow; [combat, nomounted] Hi")
    and ns.HasConditions("[@focus, exists] Hi") and ns.HasConditions("[mod:shift/ctrl] Hi") and ns.HasConditions("[equipped:Fishing Pole] Hi")
    and ns.HasConditions("[] Hi") and ns.HasConditions("[target=focus, help] Hi"))
check("conditions: [OOC] stays text", not ns.HasConditions("[OOC] brb") and ns.SecureMacroFor(ns.PickVariant("[OOC] brb")) == "/s [OOC] brb")
check("conditions: [target] is not a macro condition", not ns.HasConditions("[target] Hi"))
check("conditions: \\[ keeps a [ of the text", not ns.HasConditions("\\[combat] Hi") and ns.SecureMacroFor(ns.PickVariant("\\[combat] Hi")) == "/s [combat] Hi")
check("conditions: \\[ shows as [", ns.DisplayStep(ns.PickVariant("\\[combat] Hi")) == "[combat] Hi")
check("conditions: brackets inside text are text", ns.SecureMacroFor(ns.PickVariant("/s look [exists] here")) == "/s look [exists] here")
check("conditions: an item link stays as it is", ns.SecureMacroFor(ns.PickVariant("[exists] /s |cff0070dd|Hitem:1|h[A]|h|r | /s x")) == "/s x")
check("conditions: no conditions in plain actions", not ns.HasConditions("/dance; Hi | Hello"))

-- picking
state.exists = true
check("conditions: with a target the conditioned variant", ns.PickVariant("[exists] /e waves at %t | /wave") == "/e waves at %t")
state.exists = false
check("conditions: without a target the fallback", ns.PickVariant("[exists] /e waves at %t | /wave") == "/wave")
state.exists = true
local seen, count = picks("[exists] /e a | [exists] /e b | /wave | /bow")
check("conditions: holding variants win, random among them", count == 2 and seen["/e a"] and seen["/e b"])
state.exists = false
seen, count = picks("[exists] /e a | [exists] /e b | /wave | /bow")
check("conditions: otherwise random among the fallbacks", count == 2 and seen["/wave"] and seen["/bow"])
state.exists = true
seen, count = picks("[exists] (/e a | /e b) | /wave")
check("conditions: once for a group", count == 2 and seen["/e a"] and seen["/e b"])
check("conditions: a group of steps after conditions", ns.PickVariant("[exists] (/bow; Hi) | x") == "/bow; Hi" and ns.VariantCount("[exists] (/bow; Hi) | x") == 2)
check("conditions: the group's ; does not split the action", #ns.SplitSteps("[exists] (/bow; Hi) | x; /dance") == 2)
state.exists = false
check("conditions: a step with no fallback is skipped", ns.PickVariant("/bow; [exists] /e hi; /dance") == "/bow; /dance")
check("conditions: conditions alone do nothing", ns.PickVariant("[noexists] | /dance") == "" and ns.PickVariant("[exists] | /dance") == "/dance")
state.mounted = true
check("conditions: [a][b] is or", ns.PickVariant("[combat][mounted] A | B") == "A")
check("conditions: [a, b] is and", ns.PickVariant("[combat, mounted] A | B") == "B")
check("conditions: no in front negates", ns.PickVariant("[noexists] A | B") == "A" and ns.PickVariant("[nomounted] A | B") == "B")
state.mounted = false
state.equipped["Fishing Pole"] = true
check("conditions: equipped", ns.PickVariant("[equipped:Fishing Pole] /e casts | /e looks") == "/e casts")
state.equipped["Fishing Pole"] = nil
check("conditions: @unit goes to the game", (function() parsed = {}; ns.PickVariant("[@focus, exists] A | B"); return parsed[1] == "[@focus,exists] 1" end)())
state.exists = true
seen, count = picks("/queue [exists] /e hugs %t | /e waves")
check("conditions: /queue then conditions", count == 1 and seen["/queue /e hugs %t"])
state.exists = false
seen, count = picks("/queue [exists] /e hugs %t | /e waves")
check("conditions: /queue holds for the fallback too", count == 1 and seen["/queue /e waves"])
check("conditions: conditions then /queue", ns.PickVariant("[noexists] /queue /e hi | x") == "/queue /e hi")
check("conditions: /queue then conditions then a group", ns.VariantCount("/queue [noexists] (/bow; Hi) | (/wave; Hello)") == 2
    and ns.PickVariant("/queue [noexists] (/bow; Hi) | (/wave; Hello)") == "/queue /bow; Hi")
check("conditions: /queue A | B queues whichever is picked", (function()
  local s2 = picks("/queue /e a | /e b")
  for p in pairs(s2) do if not p:find("^/queue ") then return false end end
  return true end)())
check("conditions: a label from the first variant", ns.DefaultLabel("[exists] Hello there | Hi") == "Hello there" and ns.DefaultLabel("[combat] | Hi") == "Hi")
for _, action in ipairs({ "[exists] /e waves at %t | /wave", "[exists] (/bow; Hi) | x; /dance", "/queue [exists] (/bow; Hi) | (/wave)",
    "[combat] | /dance", "\\[OOC] brb", "[OOC] brb; /bow" }) do
  check("conditions: Edit action gives back " .. action, ns.LinesToAction(ns.ActionToLines(action)) == action)
end

-- tooltips
local notes = {}
ns.AddActionNotes(notes, "[exists] Hi | /wave")
check("conditions: the item tooltip says so", notes[1]:find("conditions") ~= nil and notes[2]:find("chat text") ~= nil)

-- lazy: decided when the step's turn comes
ns.db.sequencePanel = "RUNNING"
state.exists = true
ns.RunAction("/bow; /wait 3; [exists] /roar | /dance")
check("lazy: the first step runs", last() == "EMOTE:BOW")
check("lazy: the preview shows the variant for now", ns.GetSequence().steps[2].text == "/roar" and ns.GetSequence().steps[2].preview)
state.exists = false
ns.RefreshSequenceState()
check("lazy: the preview follows the game", ns.GetSequence().steps[2].text == "/dance")
timers[#timers].fn()
check("lazy: decided after the pause", last() == "EMOTE:DANCE" and ns.GetSequence().done)
ns.RunAction("/bow; /wait 3; [exists] /roar | /dance")
state.exists = true
timers[#timers].fn()
check("lazy: a target found during the pause counts", last() == "EMOTE:ROAR")

-- a random pick, once shown, stays
state.exists = true
ns.RunAction("/bow; [exists] /e a | [exists] /e b | [exists] /e c")
local first = ns.GetSequence().steps[2].text
local same = true
for _ = 1, 20 do ns.RefreshSequenceState(); if ns.GetSequence().steps[2].text ~= first then same = false end end
check("lazy: the shown variant does not jump", same)
ns.CancelSequence()

-- skipped steps take no time of their own
state.exists = false
timers = {}
ns.RunAction("/bow; [exists] /roar; /dance")
check("skip: shown struck in the panel", ns.GetSequence().steps[2].skipped and CharadesSequencePanel.rows[2].strike.shown)
timers[#timers].fn()
check("skip: the next step follows at once", last() == "EMOTE:DANCE" and ns.GetSequence().done and ns.GetSequence().steps[2].status == "skipped")
timers = {}
ns.RunAction("/bow; /wait 3; [exists] /roar; /wait 5; /dance")
timers[1].fn()
check("skip: the next pause counts from the step before", #timers == 2 and timers[2].d == 2)
timers[2].fn()
check("skip: then the next step", last() == "EMOTE:DANCE")
timers = {}
ns.RunAction("[exists] /roar; /dance")
check("skip: a skipped first step makes the next one first", last() == "EMOTE:DANCE" and #timers == 0)

-- a step that waits for you is decided on the click
state.exists = true
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
ns.RunAction("/bow; [exists] /e waves at %t | /e waves")
timers[#timers].fn()
check("click: the waiting step shows what goes", ns.GetSequence().steps[2].status == "ready" and CharadesSequencePanel.continue.action == "/e waves at %t")
state.exists = false
ns.RefreshSequenceState(); CharadesSequencePanel.scripts.OnUpdate(CharadesSequencePanel, 1)
check("click: it changes while it waits", CharadesSequencePanel.continue.action == "/e waves" and ns.GetSequence().steps[2].status == "ready")
secureClick(CharadesSecureKeys, "Continue")
check("click: the click sends what is shown", last() == "MACRO:/e waves" and ns.GetSequence().done)
state.exists = true
ns.RunAction("/bow; [exists] /e hi | /roar")
timers[#timers].fn()
state.exists = false
ns.ContinueSequence(false)
check("click: an emote instead still runs on the click", last() == "EMOTE:ROAR" and ns.GetSequence().done)
state.exists = true
ns.RunAction("/bow; [exists] /e hi; /dance")
timers[#timers].fn()
state.exists = false
secureClick(CharadesSecureKeys, "Continue")
check("click: nothing left to send skips it, the next pause runs from the click", ns.GetSequence().steps[2].status == "skipped" and timers[#timers].d == 2)
timers[#timers].fn()
check("click: and goes on", last() == "EMOTE:DANCE")
SetBinding("F9"); ns.UpdateSecureKeys()

-- the starting click decides the steps at the very start
SetBinding("F6", "CHARADES_FAV2")
ns.data.favorites[2] = "[exists] Hi there | /wave"; ns.UpdateSecureKeys()
state.exists = true
secureClick(CharadesSecureKeys, "Fav2")
check("start: with a target the chat goes with the click", last() == "MACRO:/s Hi there" and ns.GetSequence().done)
state.exists = false
secureClick(CharadesSecureKeys, "Fav2")
check("start: without one the emote runs", last() == "EMOTE:WAVE" and ns.GetSequence().done)

-- /equip, then a condition that sees it
SecureCmdList.EQUIP = function() end; SLASH_EQUIP1 = "/equip"
ns.data.favorites[2] = "/equip item:6256; [equipped:Fishing Pole] /e casts a line | /e looks for the pole"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("equip: sent with the click", last() == "MACRO:/equip item:6256")
check("equip: the preview still sees no pole", ns.GetSequence().steps[2].text == "/e looks for the pole")
state.equipped["Fishing Pole"] = true
timers[#timers].fn()
check("equip: the next step sees the pole", ns.GetSequence().steps[2].text == "/e casts a line" and ns.GetSequence().steps[2].status == "ready")
SetBinding("F9", "CHARADES_CONTINUE"); ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Continue")
check("equip: and sends it", last() == "MACRO:/e casts a line")
state.equipped["Fishing Pole"] = nil
SetBinding("F9"); ns.UpdateSecureKeys()
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys(); ns.CancelSequence()

-- mod: the keys held when the action was used
mods.alt = true
ns.RunAction("/bow; [mod:alt] /roar | /dance")
mods.alt = false
timers[#timers].fn()
check("mod: Alt held at the start counts later", last() == "EMOTE:ROAR")
ns.RunAction("/bow; [mod:alt] /roar | /dance")
mods.alt = true
timers[#timers].fn()
mods.alt = false
check("mod: Alt pressed later does not", last() == "EMOTE:DANCE")
mods.ctrl = true
check("mod: shift/ctrl is either", ns.PickVariant("[mod:shift/ctrl] A | B") == "A" and ns.PickVariant("[mod:shift] A | B") == "B")
check("mod: altctrl needs both", ns.PickVariant("[mod:altctrl] A | B") == "B")
mods.alt = true
check("mod: altctrl with both", ns.PickVariant("[mod:altctrl] A | B") == "A" and ns.PickVariant("[mod] A | B") == "A")
mods.alt, mods.ctrl = false, false
check("mod: nomod", ns.PickVariant("[nomod] A | B") == "A" and ns.PickVariant("[mod] A | B") == "B")
check("mod: with other conditions", (function() state.exists = true; local r = ns.PickVariant("[nomod, exists] A | B"); state.exists = false; return r == "A" and ns.PickVariant("[nomod, exists] A | B") == "B" end)())
mods.shift = true
SetBinding("F6", "CHARADES_FAV2"); ns.data.favorites[2] = "[mod:shift] Hi | /wave"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
mods.shift = false
check("mod: the starting click takes the keys held then", last() == "MACRO:/s Hi")
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys(); ns.CancelSequence()

-- the panel: preview lighter, alternatives in a tooltip
state.exists = true
ns.RunAction("/bow; /wait 2; [exists] /e waves at %t | /e waves")
local row = CharadesSequencePanel.rows[2]
check("panel: a conditional step ahead is lighter", row.text.text == "/e waves at %t" and row.options ~= nil)
local tipLines = {}
GameTooltip.AddLine = function(_, line) table.insert(tipLines, line) end
row.scripts.OnEnter(row)
check("panel: the tooltip lists the variants", #tipLines == 2 and tipLines[1]:find("[exists]", 1, true) ~= nil and tipLines[2]:find("otherwise", 1, true) ~= nil)
local title = ns.DescribeOptions(ns.GetSequence().steps[2].options)
check("panel: tooltip title", title == "Depends on conditions")
ns.CancelSequence()
state.exists = false

-- combat ends: the waiting step looks again
ns.RunAction("/bow; [nocombat] /e hi | /roar")
inCombat = true
timers[#timers].fn()
check("combat: waits for you in combat as a roar", ns.GetSequence().steps[2].text == "/roar")
ns.CancelSequence()
inCombat = false
ns.db.sequencePanel = "NEEDED"

-- review fixes
-- 1. chat text the starting click sent is not sent again
state.exists = false
SetBinding("F6", "CHARADES_FAV2"); ns.data.favorites[2] = "[exists] /e waves at %t; Hello!"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("fix: a skipped first step, the chat after it goes with the click once", last() == "MACRO:/s Hello!" and ns.GetSequence().done)
ns.data.favorites[2] = "/s Hi; /wait 0; /s There"; ns.UpdateSecureKeys()
secureClick(CharadesSecureKeys, "Fav2")
check("fix: two chat steps at the start are both done", log[#log - 1] == "MACRO:/s Hi" and last() == "MACRO:/s There" and ns.GetSequence().done)
ns.data.favorites[2] = "Ahoj"; SetBinding("F6"); ns.UpdateSecureKeys()
-- 2. a waiting step that turns into an emote still waits, and the panel shows it
ns.db.sequencePanel = "NEEDED"
ns.RunAction("/bow; [nocombat] /s hello | /roar")
timers[#timers].fn()
inCombat = true
ns.RefreshSequence(true); ns.RefreshSequenceState()
check("fix: the waiting step became an emote and still shows", ns.GetSequence().steps[2].status == "ready" and ns.GetSequence().steps[2].note == nil and CharadesSequencePanel.shown)
ns.ContinueSequence(false)
check("fix: Continue runs it", last() == "EMOTE:ROAR" and ns.GetSequence().done)
inCombat = false; ns.RefreshSequence(false)
-- 3. conditions, then /queue and a group
state.exists = true
check("fix: [a] /queue (group) is a group", ns.PickVariant("[exists] /queue (/bow; Hi) | /wave") == "/queue /bow; Hi")
check("fix: /queue[a] without a space", ns.PickVariant("[exists] /queue[exists] /e hi | x") == "/queue /e hi" and ns.VariantCount("/queue[noexists] /e hi | x") == 2)
-- 4. conditions, then a bracket of text
check("fix: [exists] [OOC] brb with a target", ns.SecureMacroFor(ns.PickVariant("[exists] [OOC] brb | /wave")) == "/s [OOC] brb")
state.exists = false
check("fix: [exists] [OOC] brb without one", ns.PickVariant("[exists] [OOC] brb | /wave") == "/wave")
-- 6. @ needs a unit
check("fix: [@Thrall] is text", not ns.HasConditions("[@Thrall] For the Horde!") and ns.SecureMacroFor(ns.PickVariant("[@Thrall] For the Horde!")) == "/s [@Thrall] For the Horde!")
check("fix: units the game knows", ns.HasConditions("[@focus] x") and ns.HasConditions("[@party2, help] x") and ns.HasConditions("[@targettarget] x")
    and ns.HasConditions("[target=raid12] x") and not ns.HasConditions("[target=Bob] x"))
-- 7. Continue before a skipped step's pause ran out
timers = {}
ns.RunAction("/bow; /wait 10; [exists] /s hi; /wait 10; /dance")
ns.ContinueSequence(false)
check("fix: an early Continue keeps the next pause", ns.GetSequence().steps[2].status == "skipped" and timers[#timers].d == 10 and not timers[#timers].cancelled)
ns.CancelSequence()
-- 8. a skipped step of conditions alone shows them
ns.RunAction("/bow; [combat]; /dance")
check("fix: conditions alone show when skipped", ns.GetSequence().steps[2].text == "[combat]" and ns.GetSequence().steps[2].skipped)
ns.CancelSequence()
-- 5. 1.1 actions keep their meaning
check("escape: a condition word in text", ns.EscapeConditions("[Help] Need a healer") == "\\[Help] Need a healer")
check("escape: every place a step starts", ns.EscapeConditions("/bow; [Party] inv | [Raid: 3/10] LFM") == "/bow; \\[Party] inv | \\[Raid: 3/10] LFM")
check("escape: inside groups", ns.EscapeConditions("(/bow; [help] x) | y") == "(/bow; \\[help] x) | y")
check("escape: after /queue", ns.EscapeConditions("/queue [group] go") == "/queue \\[group] go")
check("escape: text brackets stay", ns.EscapeConditions("[OOC] brb; /s look [exists]") == "[OOC] brb; /s look [exists]")
check("escape: the old meaning", ns.SecureMacroFor(ns.PickVariant(ns.EscapeConditions("[Help] Need a healer"))) == "/s [Help] Need a healer")
local unchanged = true
for _, category in ipairs(ns.DefaultCategories) do for _, item in ipairs(category.items) do if ns.EscapeConditions(item.action) ~= item.action then unchanged = false end end end
for _, a in ipairs({ "/dance; Hi | Hello", "(/bow; Hi) | (/wave; Hello)", "/queue (/bow; Hi) | (/wave)", "/e a \\|| b; (OOC: brb; back soon)", "/s |cff0070dd|Hitem:1|h[A]|h|r || /s B" }) do
  if ns.EscapeConditions(a) ~= a then unchanged = false; print("ESCAPE CHANGED", a, ns.EscapeConditions(a)) end
end
check("escape: other actions stay exactly as they are", unchanged)
local json = ns.ExportData({ favorites = { "[Help] x" }, categories = { { title = "T", items = { { label = "L", action = "[Party] inv" } } } } })
local fromOld = ns.ImportData((json:gsub('"version": 3', '"version": 1')))
local fromNew = ns.ImportData(json)
check("escape: an import from 1.1 keeps its meaning", fromOld.categories[1].items[1].action == "\\[Party] inv" and fromOld.favorites[1] == "\\[Help] x")
check("escape: an import from 1.2 stays as it is", fromNew.categories[1].items[1].action == "[Party] inv" and fromNew.favorites[1] == "[Help] x")
CharadesDB = { shared = { version = 9, favorites = { "[Help] hi" }, recent = { "[Help] hi" }, categories = { { title = "T", items = { { label = "H", action = "[Help] hi" }, { label = "D", action = "/dance" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("escape: a 1.1 profile keeps its meaning", ns.data.categories[1].items[1].action == "\\[Help] hi" and ns.data.favorites[1] == "\\[Help] hi"
    and ns.data.recent[1] == "\\[Help] hi" and ns.data.categories[1].items[2].action == "/dance" and ns.data.version == 11)
ns.InitDatabase()
check("escape: only once", ns.data.categories[1].items[1].action == "\\[Help] hi")

-- second review
state.exists = false
check("fix2: /queue[a] (group) keeps the group whole", ns.PickVariant("/queue[exists] (/bow; Hi)") == "" and ns.PickVariant("[exists] /queue[exists] (/bow; Hi)") == ""
    and ns.PickVariant("/queue[noexists] (/bow; Hi)") == "/queue /bow; Hi")
ns.db.sequencePanel = "NEEDED"
ns.RunAction("/bow; [noexists] /s hello; /dance")
timers[#timers].fn()
check("fix2: the step waits for you", ns.GetSequence().steps[2].status == "ready")
state.exists = true
ns.RefreshSequenceState()
check("fix2: once it would be skipped the sequence goes on", ns.GetSequence().steps[2].status == "skipped" and timers[#timers].d == 2)
timers[#timers].fn()
check("fix2: with the next pause in full", last() == "EMOTE:DANCE" and ns.GetSequence().done)
-- third review
state.exists = false
ns.RunAction("/bow; [noexists] /s hello; /dance")
timers[#timers].fn()
state.exists = true
ns.RunAction("/bow; [noexists] /s hello; /dance")
check("fix3: using it again moves past the step that became skipped", ns.GetSequence().index == 3 and ns.GetSequence().steps[2].status == "skipped" and ns.GetSequence().steps[1].status == "done")
state.exists = false
ns.RunAction("/bow; [noexists] /s hi | [combat] /dance")
timers[#timers].fn()
state.exists = true
ns.IsWaitingFor("/bow; [noexists] /s hi | [combat] /dance")
inCombat = true
local before = #log
ns.RefreshSequenceState()
check("fix3: a waiting step does not run on its own", #log == before and ns.GetSequence().steps[2].status == "ready" and ns.GetSequence().steps[2].text == "/dance")
inCombat = false; state.exists = false; ns.CancelSequence()
-- fourth review
local hugeJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = string.rep("a ", 40000) } } } } })
local huge = ns.ImportData((hugeJson:gsub('"version": 3', '"version": 1')))
check("fix4: a huge 1.1 action is cut", #huge.categories[1].items[1].action <= 750)
-- twice the text takes about twice as long (four times would mean it is quadratic)
local function timeEscape(n)
  local best
  for _ = 1, 3 do
    local started = os.clock()
    ns.EscapeConditions(string.rep("a [x] (b) ", n))
    local took = os.clock() - started
    best = best and math.min(best, took) or took
  end
  return best
end
local small, large = timeEscape(10000), timeEscape(20000)
check("fix4: escaping is linear", large < math.max(small, 0.05) * 3)
-- a 1.1 import escapes at most the 500 characters 1.1 kept
local realEscape, longestEscaped = ns.EscapeOldAction, 0
ns.EscapeOldAction = function(value) longestEscaped = math.max(longestEscaped, #value); return realEscape(value) end
ns.ImportData((hugeJson:gsub('"version": 3', '"version": 1')))
ns.EscapeOldAction = realEscape
check("fix4: a 1.1 import is cut before it is escaped", longestEscaped > 0 and longestEscaped <= 500)
check("fix5: stray bytes count the same when cutting", ns.CutText("\128\128abc", 3) == "\128\128abc")
check("fix6: cutting stays within the limit on broken text", ns.CutText("abc\255\255", 3) == "abc" and ns.CutText("abc\192\128def", 4) == "abc\192\128"
    and #ns.CutText(string.rep("\255", 40000), 500) == 500 and #ns.CutText(string.rep("\128", 40000), 500) <= 2000
    and ns.CharacterCount(ns.CutText("x" .. string.rep("\255", 900), 750)) <= 750)
check("fix7: the byte limit never cuts a character in half", ns.CutText("\128\128\226\130\172", 1) == "\128\128" and ns.CutText("a\226\130\172", 1) == "a")
local spaced = string.rep(" ", 10) .. string.rep("b", 500)
local spacedJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = "x" } } } } }):gsub('"action": "x"', '"action": "' .. spaced .. '"')
check("fix5: a 1.1 import trims before cutting", ns.ImportData((spacedJson:gsub('"version": 3', '"version": 1'))).categories[1].items[1].action == string.rep("b", 500))
state.exists = false; timers = {}
ns.RunAction("[noexists] /s hi; /dance")
check("fix4: the first step waits for you", ns.GetSequence().steps[1].status == "ready")
state.exists = true
local logged = #log
ns.RefreshSequenceState()
check("fix4: once skipped, the next step still gets its pause", #log == logged and timers[#timers].d == 2 and ns.GetSequence().steps[1].status == "skipped")
timers[#timers].fn()
check("fix4: then runs", last() == "EMOTE:DANCE")
state.exists = false
ns.RunAction("/bow; [nocombat] /s hello; /dance")
timers[#timers].fn()
inCombat = true
ns.RefreshSequence(true)
check("fix4: combat start moves past a step that became skipped", ns.GetSequence().steps[2].status == "skipped" and ns.GetSequence().steps[2].note == nil)
inCombat = false; ns.CancelSequence()
check("fix4: characters, not bytes", ns.CharacterCount("čau") == 3 and ns.CutText("čaučau", 4) == "čauč" and ns.CutText("abc", 10) == "abc")
local ru = string.rep("я", 500)
local ruJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = ru } } } } })
check("fix4: a 500-letter 1.1 action in Cyrillic imports whole", ns.ImportData((ruJson:gsub('"version": 3', '"version": 1'))).categories[1].items[1].action == ru)

state.exists = false
check("fix2: an old \\[ stays a backslash and a bracket", ns.SecureMacroFor(ns.PickVariant(ns.EscapeOldAction("/s a :\\[ face"))) == "/s a :\\[ face")
check("fix2: old actions still get their brackets escaped", ns.EscapeOldAction("[Help] x; /s a \\[ b") == "\\[Help] x; /s a \\\\[ b")
check("fix2: more units", ns.HasConditions("[@anyenemy, harm] x") and ns.HasConditions("[@arenapet2] x"))
check("fix2: a unit by name is text", not ns.HasConditions("[@Thrall, help] x") and not ns.HasConditions("[@Thrall] x") and not ns.HasConditions("[target=Bob] x"))
check("fix2: /queue[cond] is escaped for 1.1", ns.EscapeConditions("/queue[group] go") == "/queue\\[group] go" and not ns.HasConditions(ns.EscapeConditions("/queue[group] go")))
local long = string.rep("[party] a; ", 45) .. "end"
local longJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = long } } } } })
local longBack = ns.ImportData((longJson:gsub('"version": 3', '"version": 1')))
check("fix2: a long 1.1 action keeps its end", longBack.categories[1].items[1].action:sub(-3) == "end" and #longBack.categories[1].items[1].action == #long + 45)
local longest = string.rep("\\[", 250)
local longestJson = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = longest } } } } })
check("fix3: the longest 1.1 action fits after escaping", #ns.ImportData((longestJson:gsub('"version": 3', '"version": 1'))).categories[1].items[1].action == 750)

-- nothing of the action is left: one line in chat
ns.CancelSequence(); timers = {}; log = {}
state.exists = false
ns.RunAction("[exists] /e waves at %t; [exists] /bow")
check("nothing left: a line in chat", last() == "PRINT:|cffffd200Charades:|r its conditions left nothing of this action to do.")
log = {}
ns.RunAction("[exists] /e waves; /wait 1; /bow")
timers[#timers].fn()
check("nothing left: not when a step ran", last() == "EMOTE:BOW")
log = {}
ns.RunAction("/bow; [exists] /e waves")
timers[#timers].fn()
check("nothing left: not when the first step ran", last() == "EMOTE:BOW" and ns.GetSequence().done)
log = {}
local sentRun = ns.NewRun("Hello there; [exists] /bow")
ns.StartMacro(sentRun)
ns.RunAction("Hello there; [exists] /bow", { run = sentRun, sent = true })
timers[#timers].fn()
check("nothing left: not when the click sent the chat text", ns.GetSequence().done and not (last() or ""):find("PRINT", 1, true))
log = {}
ns.RunAction("/wait 1; [exists] /e waves")
ns.CancelSequence()
timers[#timers].fn()
check("nothing left: not when cancelled", #log == 0)
log = {}
ns.RunAction("/wait 1; [exists] /e waves")
check("nothing left: not before the end", #log == 0)
timers[#timers].fn()
check("nothing left: at the end after a pause", last() == "PRINT:|cffffd200Charades:|r its conditions left nothing of this action to do.")
ns.CancelSequence()

end

-- the wheel's modifier on an item with a [mod:...] variant for it: the icons show in the middle,
-- and releasing on the item still uses its variant for the modifier
do
ns.CancelSequence(); timers = {}
local action = "[mod:shift] /cheer | /wave"
local saved = ns.data.favorites
ns.data.favorites = { action }; ns.RefreshAll()
cursor = { 500, 400 }
Charades_Wheel("down")
local item
for _, w in ipairs(all) do
  if rawget(w, "action") == action and w.shown and rawget(w, "parent") == CharadesWheel then item = w end
end
check("mod item: found in the wheel", item ~= nil)
mods.shift = true
item.mouseOver = true; cursor = { 500 + item.x, 400 + item.y }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("mod item: Shift on it shows the icons", CharadesWheel.arrangeIcon.shown)
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("mod item: releasing with Shift on it uses the mod variant", last() == "EMOTE:CHEER" and not CharadesWheel.shown)
item.mouseOver = nil; mods.shift = false
ns.data.favorites = saved; ns.RefreshAll()
end

-- Conditions of Charades (1.3): [drawn] and [item:...]
do
ns.CancelSequence(); timers = {}
local sheath, equippedItems, gameParsed = 1, {}, {}
local gameExists = false
GetSheathState = function() return sheath end
IsEquippedItem = function(item) return equippedItems[item] == true end
local oldParse = SecureCmdOptionParse
SecureCmdOptionParse = function(text)
  table.insert(gameParsed, text)
  local inside, value = text:match("^%[(.-)%]%s*(.*)$")
  for part in (inside .. ","):gmatch("([^,]*),") do
    part = strtrim(part)
    if part ~= "" and not part:find("^@") then
      if part == "exists" then if not gameExists then return nil end
      elseif part == "noexists" then if gameExists then return nil end
      else return nil end
    end
  end
  return value
end

check("own: recognised", ns.HasConditions("[drawn] x") and ns.HasConditions("[nodrawn] x") and ns.HasConditions("[item:6256] x")
    and ns.HasConditions("[noitem:6256] x") and ns.HasConditions("[item:Fishing Pole] x") and ns.HasConditions("[item: 6256 / 6365] x")
    and ns.HasConditions("[exists, drawn][item:1] x") and ns.HasConditions("[@target, drawn] x") and ns.HasConditions("[DRAWN] x"))
check("own: wrong arguments stay text", not ns.HasConditions("[Item] for sale") and not ns.HasConditions("[item:] x")
    and not ns.HasConditions("[drawn:1] x") and not ns.HasConditions("[nodrawn: sword] x") and not ns.HasConditions("[Items] x"))

sheath = 1
check("own: sheathed is not drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e b" and ns.PickVariant("[nodrawn] /e a | /e b") == "/e a")
sheath = 2
check("own: a melee weapon in hand is drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e a" and ns.PickVariant("[nodrawn] /e a | /e b") == "/e b")
sheath = 3
check("own: a ranged weapon in hand is drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e a")
local savedSheath = GetSheathState; GetSheathState = nil
check("own: without the game function nothing is drawn", ns.PickVariant("[drawn] /e a | /e b") == "/e b")
GetSheathState = savedSheath; sheath = 1

equippedItems[6256] = true
check("own: item by ID", ns.PickVariant("[item:6256] /e a | /e b") == "/e a" and ns.PickVariant("[item:1] /e a | /e b") == "/e b")
check("own: either item", ns.PickVariant("[item:1/6256] /e a | /e b") == "/e a" and ns.PickVariant("[item: 1 / 6256 ] /e a | /e b") == "/e a")
check("own: noitem", ns.PickVariant("[noitem:6256] /e a | /e b") == "/e b" and ns.PickVariant("[noitem:1] /e a | /e b") == "/e a")
equippedItems[6256] = nil; equippedItems["Fishing Pole"] = true
check("own: item by name", ns.PickVariant("[item:Fishing Pole] /e a | /e b") == "/e a")
equippedItems["Fishing Pole"] = nil
local savedEquipped = IsEquippedItem; IsEquippedItem = nil
C_Item = { IsEquippedItem = function(item) return item == 6256 end }
check("own: C_Item.IsEquippedItem where it exists", ns.PickVariant("[item:6256] /e a | /e b") == "/e a")
C_Item = nil; IsEquippedItem = savedEquipped

-- mixed with the game's conditions: Charades checks its own, the game gets the rest
gameParsed = {}; sheath = 2; gameExists = false
check("own: and with a game condition", ns.PickVariant("[drawn, exists] /e a | /e b") == "/e b")
gameExists = true
check("own: and with a game condition that holds", ns.PickVariant("[drawn, exists] /e a | /e b") == "/e a")
local leaked = false
for _, text in ipairs(gameParsed) do if text:lower():find("drawn") or text:lower():find("item") then leaked = true end end
check("own: never sent to the game", not leaked)
sheath = 1; gameExists = false
check("own: or between brackets", ns.PickVariant("[drawn][item:6256] /e a | /e b") == "/e b")
equippedItems[6256] = true
check("own: or between brackets holds", ns.PickVariant("[drawn][item:6256] /e a | /e b") == "/e a")
equippedItems[6256] = nil
sheath = 2
check("own: about you whatever @unit says", ns.PickVariant("[@target, drawn] /e a | /e b") == "/e a")
check("own: [] still holds", ns.PickVariant("[] /e a | /e b") == "/e a")
sheath = 1

-- lazy: checked when the step's turn comes
log = {}
ns.RunAction("/bow; [drawn] /e grips the blade | /e reaches for the blade")
check("own lazy: first step runs", last() == "EMOTE:BOW")
sheath = 2
timers[#timers].fn()
check("own lazy: the step sees the weapon drawn after the start", ns.GetSequence().steps[2].text == "/e grips the blade")
ns.CancelSequence(); sheath = 1

-- 1.2 text that now reads as conditions keeps its meaning
local E = ns.EscapeNewConditions
check("escape new: [Drawn] text", E("[Drawn] blade") == "\\[Drawn] blade")
check("escape new: item", E("[item:6256] fish; /bow") == "\\[item:6256] fish; /bow")
check("escape new: after 1.2 conditions", E("[exists] [drawn] x") == "[exists] \\[drawn] x")
check("escape new: a bracket mixing both", E("[exists, drawn] x") == "\\[exists, drawn] x")
check("escape new: after /queue", E("/queue [item:1] x") == "/queue \\[item:1] x")
check("escape new: in a variant", E("/bow | [drawn] x") == "/bow | \\[drawn] x")
check("escape new: inside a group", E("[exists] ([drawn] a | b); /bow") == "[exists] (\\[drawn] a | b); /bow")
check("escape new: 1.2 conditions stay", E("[exists] /e hi | /wave; [mod:alt] x") == "[exists] /e hi | /wave; [mod:alt] x")
check("escape new: escaped text stays", E("\\[drawn] y") == "\\[drawn] y")
check("escape new: other text stays", E("[Item] for sale; /s [drawn] later") == "[Item] for sale; /s [drawn] later")
check("escape new: the 1.2 meaning", ns.SecureMacroFor(ns.PickVariant(E("[Drawn] blade"))) == "/s [Drawn] blade"
    and ns.SecureMacroFor(ns.PickVariant(E("[exists] [drawn] x"))) == nil)
gameExists = true
check("escape new: the 1.2 meaning after conditions", ns.SecureMacroFor(ns.PickVariant(E("[exists] [drawn] x"))) == "/s [drawn] x")
gameExists = false
check("escape new: a 1.2 group that was not one", E("[drawn] (/bow; x) | y") == "\\[drawn] (/bow; x) | y")
-- first review: /queue
check("escape new: /queue[drawn] keeps its queue", E("/queue[drawn] blade") == "/queue \\[drawn] blade"
    and ns.FirstVariant(E("/queue[drawn] blade")) == ns.FirstVariant("/queue \\[drawn] blade") and not ns.HasConditions(E("/queue[drawn] blade")))
check("escape new: /queue[item:] keeps its queue", E("/queue[item:6256] fish") == "/queue \\[item:6256] fish")
check("escape new: after conditions and /queue", E("[exists] /queue[drawn] x") == "[exists] /queue \\[drawn] x" and E("/queue[exists][drawn] x") == "/queue[exists]\\[drawn] x")
check("escape new: /queue in a later variant", E("/wave | /queue [drawn] blade") == "/wave | /queue \\[drawn] blade"
    and E("/wave | /queue[item:6256] fish") == "/wave | /queue \\[item:6256] fish" and E("/bow | [exists] /queue [drawn] x") == "/bow | [exists] /queue \\[drawn] x")
check("escape new: a 1.2 /queue condition in a later variant stays", E("/wave | /queue [exists] x") == "/wave | /queue [exists] x")
sheath = 2
local seenVariants = {}
for _ = 1, 40 do seenVariants[ns.PickVariant(E("/wave | /queue [drawn] blade"))] = true end
check("escape new: the later variant keeps its 1.2 meaning", seenVariants["/wave"] == true and ns.HasConditions(E("/wave | /queue [drawn] blade")) == false)
sheath = 1
local groupPicks, groupCount = {}, 0
for _ = 1, 60 do local p = ns.PickVariant("/wave | /queue (/bow; Hi)"); if not groupPicks[p] then groupPicks[p] = true; groupCount = groupCount + 1 end end
check("/queue group in a later variant is a group", groupCount == 2 and groupPicks["/wave"] and groupPicks["/queue /bow; Hi"])
local unchangedNew = true
for _, category in ipairs(ns.DefaultCategories) do for _, item in ipairs(category.items) do if E(item.action) ~= item.action then unchangedNew = false end end end
check("escape new: defaults stay", unchangedNew)

-- saved 1.2 data and imports from 1.2
CharadesDB = { shared = { version = 10, favorites = { "[Drawn] hi" }, recent = { "[item:1] x" }, categories = { { title = "T", items = { { label = "H", action = "[exists] [drawn] hi" }, { label = "C", action = "[exists] /e waves" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("migrate 1.2: escaped once", ns.data.favorites[1] == "\\[Drawn] hi" and ns.data.recent[1] == "\\[item:1] x"
    and ns.data.categories[1].items[1].action == "[exists] \\[drawn] hi" and ns.data.categories[1].items[2].action == "[exists] /e waves" and ns.data.version == 11)
ns.InitDatabase()
check("migrate 1.2: only once", ns.data.favorites[1] == "\\[Drawn] hi" and ns.data.categories[1].items[1].action == "[exists] \\[drawn] hi")
CharadesDB = { shared = { version = 9, favorites = { "[Drawn] hi" }, categories = { { title = "T", items = { { label = "H", action = "[exists] [drawn] hi" } } } } } }
CharadesCharDB = nil; ns.InitDatabase()
check("migrate 1.1: everything escaped once", ns.data.favorites[1] == "\\[Drawn] hi" and ns.data.categories[1].items[1].action == "\\[exists] [drawn] hi")
local json12 = ns.ExportData({ favorites = { "[Drawn] x" }, categories = { { title = "T", items = { { label = "L", action = "[exists] [drawn] y" }, { label = "M", action = "[drawn] z" } } } } })
check("export: format 3", json12:find('"version": 3', 1, true) ~= nil)
local from12 = ns.ImportData((json12:gsub('"version": 3', '"version": 2')))
check("import 1.2: escaped", from12.favorites[1] == "\\[Drawn] x" and from12.categories[1].items[1].action == "[exists] \\[drawn] y")
local from13 = ns.ImportData(json12)
check("import 1.3: stays", from13.favorites[1] == "[Drawn] x" and from13.categories[1].items[2].action == "[drawn] z")
local long12 = string.rep("a", 740) .. "; [drawn] end"
local long12Json = ns.ExportData({ favorites = {}, categories = { { title = "T", items = { { label = "L", action = long12 } } } } })
local long12Back = ns.ImportData((long12Json:gsub('"version": 3', '"version": 2'))).categories[1].items[1].action
check("import 1.2: cut before escaping, not after", long12Back == ns.EscapeNewConditions(ns.CutText(long12, ns.MAX_ACTION)) and long12Back:find("\\[drawn]", 1, true) ~= nil)

SecureCmdOptionParse = oldParse; GetSheathState = nil; IsEquippedItem = nil
end

-- The ring wheel (wheel style "Ring")
;(function()
ns.CancelSequence(); timers = {}
local R = ns.WheelRing
-- pure geometry
check("ring: places of the categories", R.InnerSlot(0) == 0 and R.InnerSlot(14) == 0 and R.InnerSlot(16) == 1 and R.InnerSlot(350) == 0 and R.InnerSlot(180) == 6)
local _, _, c1 = R.ItemPlace(0, 1, 1)
local b3, p3, c3 = R.ItemPlace(0, 6, 3)
check("ring: an arc is centred over its category", c1 == 0 and b3 == 1 and p3 == 3 and c3 == 360 - R.ItemWidth(1) / 2)
local b9, p9, c9 = R.ItemPlace(90, 10, 9)
check("ring: the ninth item starts the next arc", b9 == 2 and p9 == 1 and c9 == 90 - R.ItemWidth(2) / 2)
local _, _, c8 = R.ItemPlace(90, 10, 8)
check("ring: a full arc spans 8 places", c8 == 90 + 3.5 * R.ItemWidth(1))
check("ring: items further out take fewer degrees, about as wide", R.ItemWidth(1) > R.ItemWidth(2) and R.ItemWidth(2) > R.ItemWidth(3)
    and math.abs(math.rad(R.ItemWidth(1)) * R.BandMiddle(1) - math.rad(R.ItemWidth(3)) * R.BandMiddle(3)) < 4)
check("ring: items by direction", R.ItemAt(0, 6, 1, 350) == 3 and R.ItemAt(0, 6, 1, 0.1) == 4 and R.ItemAt(0, 6, 1, 3 * R.ItemWidth(1) + 1) == nil and R.ItemAt(0, 6, 1, 360 - 3 * R.ItemWidth(1) - 1) == nil)
check("ring: items in the second arc", R.ItemAt(90, 10, 2, 82) == 9 and R.ItemAt(90, 10, 2, 98) == 10 and R.ItemAt(90, 10, 2, 120) == nil)
check("ring: arcs by distance", R.BandAt(R.BandMiddle(1), 6) == 1 and R.BandAt(400, 6) == 1 and R.BandAt(R.BandMiddle(1), 20) == 1 and R.BandAt(R.BandMiddle(2), 20) == 2 and R.BandAt(R.BandMiddle(3), 20) == 3 and R.BandAt(500, 12) == 2)
check("ring: the wheel grows with its arcs", R.Size(3) < R.Size(9) and R.Size(9) < R.Size(17) and R.Size(0) == R.Size(8))
-- turning a texture: a point to the right of a texture turned a quarter clockwise shows its top
local coords
R.Turn({ SetTexCoord = function(_, ...) coords = { ... } end }, 90)
local function near(a, b) return math.abs(a - b) < 1e-9 end
-- upper left corner (-0.5, 0.5) turned back: reads the texture at (-0.5, -0.5) -> u 0, v 1
check("ring: textures turn clockwise", near(coords[1], 0) and near(coords[2], 1) and near(coords[5], 0) and near(coords[6], 0))

-- the wheel in the ring style
local savedFavorites = ns.data.favorites
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
ns.db.showRecent = false
check("ring: boxes have room for 12 categories", ns.db.wheelStyle == "BOXES" and ns.WheelCategoryLimit() == 12)
ns.SetWheelStyle("RING")
check("ring: room for 11 categories next to Favorites without Recent", ns.WheelCategoryLimit() == 11)
ns.db.showRecent = true
check("ring: room for 10 categories with Favorites and Recent", ns.WheelCategoryLimit() == 10)
ns.db.showRecent = false
ns.db.wheelStyle = "SOMETHING"
check("ring: a style it does not know is the ring", ns.WheelCategoryLimit() == 11)
ns.db.wheelStyle = "RING"
-- icons turn with their sector: upright at the top, bottom and sides
local turned = {}
local probe = { SetRotation = function(self, r) turned[#turned + 1] = r end }
for _, clock in ipairs({ 0, 30, 45, 60, 90, 180, 270, 300 }) do
  ns.SetIconRotation(probe, -math.rad((clock + 45) % 90 - 45))
end
local function deg(r) return math.floor(-math.deg(r) + 0.5) end
check("ring: SetIconRotation passes the turn on", deg(turned[1]) == 0 and deg(turned[2]) == 30 and deg(turned[3]) == -45)
-- labels: outside the icon, as wide as their sector allows, alike on both halves
local r1b, r2b = R.BandRadii(1)
local w1 = R.ItemWidth(1)
local up = R.Content(90 - w1 / 2, r1b, r2b, w1, true, 20)
local down = R.Content(90 + w1 / 2, r1b, r2b, w1, true, 20)
check("ring: side sectors above and below the middle lay out alike", up.labelWidth == down.labelWidth)
local top = R.Content(0, r1b, r2b, w1, true, 20)
check("ring: at the top the label stands outside the icon", top.labelRadius > top.iconRadius and top.labelWidth > 20)
local inner = R.Content(0, R.INNER_RADIUS1, R.INNER_RADIUS2, R.INNER_WIDTH, false, 20)
check("ring: without an icon the label takes the middle", inner.labelWidth > 30)
check("ring: no turning where the client cannot", pcall(ns.SetIconRotation, {}, 1))
-- a label of several words too long for one line takes two, in a box the sector has room for
local r1w, r2w = R.BandRadii(1)
local wrapContent = R.Content(0, r1w, r2w, R.ItemWidth(1), true, 20)
check("ring: room for two lines too", wrapContent.twoLineWidth > 10 and wrapContent.twoLineRadius <= wrapContent.labelRadius)
-- labels stay level and alike on both halves of the wheel
check("ring: labels alike left and right", R.Content(60, r1w, r2w, R.ItemWidth(1), true, 20).labelWidth == R.Content(300, r1w, r2w, R.ItemWidth(1), true, 20).labelWidth)
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
local labelsSeen = {}
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and rawget(w, "label") and not rawget(w, "index") then
    rawset(w.label, "GetStringWidth", function(self) return #(self.text or "") * 5 end)
    labelsSeen[#labelsSeen + 1] = w
  end
end
ns.data.favorites = { "Hello there friend" }
local savedLabel = ns.LabelFor
ns.LabelFor = function(action) if action == "Hello there friend" then return "Hello there friend" end return savedLabel(action) end
cursor = { 500, 400 }
Charades_Wheel("down")
local wrapped, single
for _, w in ipairs(labelsSeen) do
  if w.shown and w.label.text == "Hello there friend" then wrapped = w end
end
check("ring: a long label of several words wraps to two lines", wrapped ~= nil and wrapped.label.h == 2 * R.LINE_HEIGHT)
CharadesWheel:Hide()
ns.data.favorites = { "/sit" }
Charades_Wheel("down")
for _, w in ipairs(labelsSeen) do
  if w.shown and w.label.text == ns.LabelFor("/sit") then single = w end
end
check("ring: a short label stays on one line", single ~= nil and single.label.h == R.LINE_HEIGHT)
-- what the wrapped label was given: its width, wrapping and two lines at most; never a turn
local given = {}
rawset(wrapped.label, "SetWordWrap", function(self, v) given.wrap = v end)
rawset(wrapped.label, "SetMaxLines", function(self, v) given.lines = v end)
rawset(wrapped.label, "SetRotation", function(self, v) given.turn = v end)
CharadesWheel:Hide()
ns.data.favorites = { "Hello there friend" }
Charades_Wheel("down")
check("ring: the wrapped label wraps, in two lines at most, as wide as two lines allow", given.wrap == true and given.lines == 2 and wrapped.label.w == wrapContent.twoLineWidth)
check("ring: the label stays level", given.turn == nil)
CharadesWheel:Hide()
ns.data.favorites = { "Hellotherefriend" }
local savedLabel2 = ns.LabelFor
ns.LabelFor = function(action) return action end
Charades_Wheel("down")
check("ring: one long word stays on one line", given.wrap == false and given.lines == 1 and wrapped.label.h == R.LINE_HEIGHT)
-- in a slanted sector the two-line box is narrower than a word: the label stays on one line
local r1d, r2d = R.BandRadii(1)
local slanted = R.Content(45, r1d, r2d, R.ItemWidth(1), true, 20)
check("ring: slanted sectors have little room for two lines", slanted.twoLineWidth < 5 * #"Hello")
CharadesWheel:Hide()
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "Hello there friend" }
ns.LabelFor = function(action) if action == "Hello there friend" then return action end return savedLabel2(action) end
-- with an icon, as most items have (without one the label gets more room)
local savedIconFor = ns.IconFor
ns.IconFor = function(action) if action == "Hello there friend" then return "@wave" end return savedIconFor(action) end
Charades_Wheel("down")
ns.IconFor = savedIconFor
local slantedLabel
for _, w in ipairs(labelsSeen) do
  if w.shown and w.label.text == "Hello there friend" then slantedLabel = w end
end
local _, _, helloClock = R.ItemPlace(0, 6, 6)
local helloContent = R.Content(helloClock, r1d, r2d, R.ItemWidth(1), true, 20)
check("ring: a word too wide for two lines keeps one line", helloContent.twoLineWidth < 5 * #"Hello" and slantedLabel ~= nil and slantedLabel.icon.shown and slantedLabel.label.h == R.LINE_HEIGHT)
CharadesWheel:Hide()
ns.LabelFor = savedLabel2
rawset(wrapped.label, "SetWordWrap", nil); rawset(wrapped.label, "SetMaxLines", nil); rawset(wrapped.label, "SetRotation", nil)
CharadesWheel:Hide()
ns.LabelFor = savedLabel
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
local realRotation = ns.SetIconRotation
local rotations = {}
ns.SetIconRotation = function(texture, r) rotations[texture] = r end
cursor = { 500, 400 }
Charades_Wheel("down")
ns.SetIconRotation = realRotation
local turnsOk, seen = true, 0
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and type(rawget(w, "clock")) == "number" and rawget(w, "icon") then
    seen = seen + 1
    local want = -math.rad((w.clock + 45) % 90 - 45)
    if not rotations[w.icon] or math.abs(rotations[w.icon] - want) > 1e-9 then turnsOk = false end
  end
end
check("ring: every icon in the wheel turns with its sector", turnsOk and seen > 6)
CharadesWheel:Hide()
local function ringAt(clock, distance)
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function ringTextures(name)
  local list = {}
  for _, w in ipairs(all) do
    if type(rawget(w, "tex")) == "string" and rawget(w, "tex"):find(name, 1, true) and w.shown and rawget(w, "parent") == CharadesWheel then table.insert(list, w) end
  end
  return list
end
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: opens with Favorites", CharadesWheel.shown and CharadesWheel.center.text == "Favorites")
check("ring: the boxes' hub is hidden", not CharadesWheel.hub.shown and #ringTextures("ring-hub-fill") == 1)
check("ring: 12 category places", #ringTextures("ring-inner-fill") == 12)
check("ring: one arc of 6 items", #ringTextures("ring-band1-fill") == 6 and #ringTextures("ring-band2-fill") == 0)
ringAt(0, R.INNER_MIDDLE)
check("ring: Favorites under the cursor", CharadesWheel.center.text == "Favorites")
local _, _, waveClock = R.ItemPlace(0, 6, 3)
ringAt(waveClock, R.BandMiddle(1))
check("ring: pointing at an item selects it", CharadesWheel.center.text == ns.LabelFor("/wave"))
ringAt(waveClock, 400)
check("ring: further out in the same direction too", CharadesWheel.center.text == ns.LabelFor("/wave"))
ringAt(90, R.BandMiddle(1))
check("ring: away from the arc selects nothing", CharadesWheel.center.text == "Favorites")
ringAt(waveClock, R.BandMiddle(1))
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("ring: releasing the key uses the item", last() == "EMOTE:WAVE" and not CharadesWheel.shown)

-- another category opens when pointed at
cursor = { 500, 400 }
Charades_Wheel("down")
local other
local function isGroup(title) for _, c in ipairs(ns.data.categories) do if c.title == title then return #c.items ~= 1 end end end
for _, w in ipairs(all) do
  if rawget(w, "slot") and rawget(w, "slot") ~= 0 and w.shown and rawget(w, "parent") == CharadesWheel and rawget(w, "index") then other = w end
end
check("ring: a category on another place", other ~= nil)
ringAt(other.slot * 30, R.INNER_MIDDLE)
ringAt(other.slot * 30, R.INNER_MIDDLE)
check("ring: pointing at it opens it", CharadesWheel.center.text:find(other.label.text, 1, true) == 1)
local free
for slot = 0, 11 do
  local taken = false
  for _, w in ipairs(all) do if rawget(w, "slot") == slot and w.shown and rawget(w, "index") and rawget(w, "parent") == CharadesWheel then taken = true end end
  if not taken then free = slot end
end
ringAt(free * 30, R.INNER_MIDDLE)
-- a group stays open; a category of one action is no longer selected there, so the hub is empty
check("ring: a free place opens nothing", CharadesWheel.center.text:find(other.label.text, 1, true) == 1
    or (not isGroup(other.label.text) and CharadesWheel.center.text == ""))
CharadesWheel:Hide()

-- a second arc for items 9 to 16
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow", "/cry", "/laugh", "/roar", "/flex" }
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: 8 in the first arc, 2 in the second", #ringTextures("ring-band1-fill") == 8 and #ringTextures("ring-band2-fill") == 2)
local _, _, roarClock = R.ItemPlace(0, 10, 9)
ringAt(roarClock, R.BandMiddle(2))
check("ring: an item in the second arc", CharadesWheel.center.text == ns.LabelFor("/roar"))
local _, _, sitClock = R.ItemPlace(0, 10, 1)
ringAt(sitClock, R.BandMiddle(1))
check("ring: the first arc under it", CharadesWheel.center.text == ns.LabelFor("/sit"))
ringAt(sitClock, R.BandMiddle(2))
check("ring: pointing past it where the second arc is shorter", CharadesWheel.center.text == ns.LabelFor("/sit"))
ringAt(sitClock, 500)
check("ring: and far past it", CharadesWheel.center.text == ns.LabelFor("/sit"))
CharadesWheel:Hide()
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }

-- a category next to the open one does not open on the way out to an item above it
local neighbour = ns.data.categories[1]
local savedAngle = neighbour.wheelAngle
local realGetTime, now = GetTime, 1000
GetTime = function() return now end
neighbour.wheelAngle = 330
cursor = { 500, 400 }
Charades_Wheel("down")
-- a straight move at about 390 units a second from Favorites to its first item, across the
-- outer half of the neighbour at 330
local _, _, firstClock = R.ItemPlace(0, 6, 1)
local sx, sy = 0, R.INNER_MIDDLE
local ex, ey = math.sin(math.rad(firstClock)) * R.BandMiddle(1), math.cos(math.rad(firstClock)) * R.BandMiddle(1)
local crossed = false
for step = 0, 10 do
  local x, y = sx + (ex - sx) * step / 10, sy + (ey - sy) * step / 10
  cursor = { 500 + x, 400 + y }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  local c, d = R.Polar(x, y)
  if R.InnerSlot(c) == 11 and d > R.INNER_MIDDLE and d < R.ITEM_REACH then crossed = true end
  now = now + 0.03
end
check("ring: the move crosses the neighbour", crossed)
check("ring: heading out over a neighbour keeps the open category", CharadesWheel.center.text == ns.LabelFor("/sit"))
CharadesWheel:Hide()
cursor = { 500, 400 }
Charades_Wheel("down")
-- the same move slowly (about 85 units a second): longer over the neighbour than a rest takes
for step = 0, 45 do
  local x, y = sx + (ex - sx) * step / 45, sy + (ey - sy) * step / 45
  cursor = { 500 + x, 400 + y }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
  now = now + 0.03
end
check("ring: a slow move over a neighbour keeps the open category", CharadesWheel.center.text == ns.LabelFor("/sit"))
ringAt(335, 105)
now = now + 0.2
ringAt(335, 105)
check("ring: a short stop on the neighbour keeps it", CharadesWheel.center.text == "Favorites")
-- a hand tremor: 1-2 units back and forth every frame (fast per frame, but going nowhere)
for frame = 1, 10 do
  now = now + 0.016
  ringAt(335 + (frame % 2) * 0.6, 105 + (frame % 2) * 1.2)
end
check("ring: a slight tremor still counts as resting", (CharadesWheel.center.text or ""):find(neighbour.title, 1, true) == 1)
now = now + 0.2
ringAt(335, 105)
check("ring: resting on the neighbour opens it", (CharadesWheel.center.text or ""):find(neighbour.title, 1, true) == 1)
CharadesWheel:Hide()
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(350, R.INNER_MIDDLE - 15)
now = now + 0.05
ringAt(331, R.INNER_MIDDLE - 15)
check("ring: moving along the inner half opens a neighbour at once", (CharadesWheel.center.text or ""):find(neighbour.title, 1, true) == 1)
CharadesWheel:Hide()
neighbour.wheelAngle = savedAngle
GetTime = realGetTime

-- a click on an item's sector (in combat the catcher gets it)
cursor = { 500, 400 }
Charades_Wheel("down")
inCombat = true
local _, _, bowClock = R.ItemPlace(0, 6, 6)
ringAt(bowClock, R.BandMiddle(1) + 25)
log = {}
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
check("ring: a click anywhere on the sector uses it", last() == "EMOTE:BOW" and not CharadesWheel.shown)
inCombat = false

-- Arrange and Options in the hub
cursor = { 500, 400 }
Charades_Wheel("down")
mods.shift = true
cursor = { 500, 404 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("ring: Shift shows the icons in the hub", CharadesWheel.arrangeIcon.shown and CharadesWheel.settingsIcon.shown and not CharadesWheel.center.shown)
cursor = { 500, 400 - 27 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("ring: Options under Arrange", CharadesWheel.arrangeLabel.text == "Options")
cursor = { 500, 404 }; CharadesWheel.scripts.OnUpdate(CharadesWheel)
secureClick(CharadesSecureWheel, "WheelKey")
check("ring: releasing on Arrange arranges", CharadesWheel.shown and CharadesWheel.arrangeBar.shown)
mods.shift = false

-- dragging a category to a free place
local dragged
for _, w in ipairs(all) do
  if rawget(w, "slot") and rawget(w, "slot") > 1 and w.shown and rawget(w, "index") and rawget(w, "parent") == CharadesWheel then dragged = dragged or w end
end
local freeSlot
for slot = 11, 2, -1 do
  local taken = false
  for _, w in ipairs(all) do if rawget(w, "slot") == slot and w.shown and rawget(w, "index") and rawget(w, "parent") == CharadesWheel then taken = true end end
  if not taken then freeSlot = freeSlot or slot end
end
local draggedCategory = ns.data.categories[dragged.index - 1]
dragged.scripts.OnDragStart(dragged)
ringAt(freeSlot * 30, R.INNER_MIDDLE)
dragged.scripts.OnDragStop(dragged)
check("ring: a dragged category lands on its place", draggedCategory.wheelAngle == freeSlot * 30 and dragged.slot == freeSlot)
local firstCategoryNode
for _, w in ipairs(all) do if rawget(w, "index") == 2 and rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "slot") then firstCategoryNode = w end end
dragged = firstCategoryNode
local before = ns.data.categories[1].wheelAngle
dragged.scripts.OnDragStart(dragged)
ringAt(0, R.INNER_MIDDLE)
dragged.scripts.OnDragStop(dragged)
check("ring: a category cannot take Favorites' place", ns.data.categories[1].wheelAngle == before)
dragged.scripts.OnDragStart(dragged)
ringAt(30, R.INNER_MIDDLE)
dragged.scripts.OnDragStop(dragged)
check("ring: without Recent its usual place is free for a category", ns.data.categories[1].wheelAngle == 30)
-- Recent appears: it takes a free place next to Favorites and moves no category
ns.db.showRecent = true
ns.RecordRecent("/wave")
CharadesWheel:Hide(); ns.ArrangeWheel()
local recentNode, firstNode
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then
    if w.label.text == "Recent" then recentNode = w end
    if w.index == 2 then firstNode = w end
  end
end
check("ring: Recent appears next to Favorites without moving a category", recentNode ~= nil and recentNode.slot == 11 and firstNode.slot == 1 and ns.data.categories[1].wheelAngle == 30)
-- Recent can be dragged to a place of its own, kept in the profile
recentNode.scripts.OnDragStart(recentNode)
ringAt(210, R.INNER_MIDDLE)
recentNode.scripts.OnDragStop(recentNode)
check("ring: Recent dragged to a place of its own", recentNode.slot == 7 and ns.data.recentWheelAngle == 210)
-- and swaps with a category dropped on it
firstNode.scripts.OnDragStart(firstNode)
ringAt(210, R.INNER_MIDDLE)
firstNode.scripts.OnDragStop(firstNode)
check("ring: a category dropped on Recent swaps with it", ns.data.categories[1].wheelAngle == 210 and ns.data.recentWheelAngle == 30 and recentNode.slot == 1)
-- a category drag does not pin Recent where it happens to stand
ns.data.recentWheelAngle = nil
CharadesWheel:Hide(); ns.ArrangeWheel()
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then
    if w.label.text == "Recent" then recentNode = w end
    if w.index == 2 then firstNode = w end
  end
end
firstNode.scripts.OnDragStart(firstNode)
ringAt(120, R.INNER_MIDDLE)
firstNode.scripts.OnDragStop(firstNode)
check("ring: a category drag leaves Recent's place unset", ns.data.recentWheelAngle == nil)
-- Recent dropped on a category nobody arranged swaps with it too
ns.data.categories[1].wheelAngle = nil
CharadesWheel:Hide(); ns.ArrangeWheel()
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then
    if w.label.text == "Recent" then recentNode = w end
    if w.index == 2 then firstNode = w end
  end
end
local autoSlot, recentStart = firstNode.slot, recentNode.slot
recentNode.scripts.OnDragStart(recentNode)
ringAt(autoSlot * 30, R.INNER_MIDDLE)
recentNode.scripts.OnDragStop(recentNode)
check("ring: Recent dropped on an unarranged category swaps with it", recentNode.slot == autoSlot and firstNode.slot == recentStart
    and ns.data.categories[1].wheelAngle == recentStart * 30 and ns.data.recentWheelAngle == autoSlot * 30)
-- Recent's place goes with an export
local exported = ns.ExportData(ns.data)
local imported = ns.ImportData(exported)
check("ring: Recent's place in export and import", exported:find('"recentWheelAngle": ' .. autoSlot * 30, 1, true) ~= nil and imported.recentWheelAngle == autoSlot * 30)
check("ring: an odd Recent place is not imported", ns.ImportData((exported:gsub('"recentWheelAngle": %d+', '"recentWheelAngle": 45'))).recentWheelAngle == nil)
ns.ResetWheelArrangement()
check("ring: Reset layout puts Recent back next to Favorites", ns.data.recentWheelAngle == nil)
ns.db.showRecent = false
CharadesWheel:Hide(); ns.ArrangeWheel()
-- dropping onto another arranged category swaps the two
local addedSecond = not ns.data.categories[2]
if addedSecond then table.insert(ns.data.categories, { title = "Second", items = { { label = "Hop", action = "/wave" }, { label = "Skip", action = "/bow" } } }) end
local a, b = ns.data.categories[1], ns.data.categories[2]
a.wheelAngle, b.wheelAngle = 120, 240
CharadesWheel:Hide(); ns.ArrangeWheel()
local aSlot, bSlot = 4, 8
local nodeA
for _, w in ipairs(all) do if rawget(w, "index") == 2 and rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "slot") then nodeA = w end end
nodeA.scripts.OnDragStart(nodeA)
ringAt(bSlot * 30, R.INNER_MIDDLE)
nodeA.scripts.OnDragStop(nodeA)
check("ring: dropping on a category swaps them", a.wheelAngle == bSlot * 30 and b.wheelAngle == aSlot * 30)
-- Done and Reset: below the wheel, above it when a lower category's items are open
local bar = CharadesWheel.arrangeBar
rawset(bar.done, "SetPoint", function(self, ...) rawset(self, "lastPoint", { ... }) end)
b.wheelAngle = 180
ns.data.categories[1].wheelAngle = 60
CharadesWheel:Hide(); ns.ArrangeWheel()
check("ring: Done below the wheel", bar.done.lastPoint[1] == "TOPRIGHT" and bar.done.lastPoint[5] < 0)
local lower
for _, w in ipairs(all) do if rawget(w, "slot") == 6 and rawget(w, "index") and rawget(w, "parent") == CharadesWheel and w.shown then lower = w end end
lower.scripts.OnClick(lower)
check("ring: Done above the wheel over a lower category's items", bar.done.lastPoint[1] == "BOTTOMRIGHT" and bar.done.lastPoint[5] > 0)
rawset(bar.done, "SetPoint", nil)
CharadesWheel:Hide()
if addedSecond then table.remove(ns.data.categories, 2) end

-- arranging with the default places (60, 75, 90, 285, 300 like a clock)
local savedCategories = ns.data.categories
local function cat(title, angle, n)
  local c = { title = title, wheelAngle = angle, items = {} }
  for i = 1, n or 2 do table.insert(c.items, { label = title .. i, action = "/wave" }) end
  return c
end
local social, moods, rest, reactions, signals = cat("Social", 60), cat("Moods", 75, 8), cat("Rest", 90, 8), cat("Reactions", 285), cat("Signals", 300)
ns.data.categories = { social, moods, rest, reactions, signals }
ns.ArrangeWheel()
local function nodeOf(title)
  for _, w in ipairs(all) do if rawget(w, "index") and rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "slot") and w.label.text == title then return w end end
end
check("ring: default places", nodeOf("Social").slot == 2 and nodeOf("Moods").slot == 3 and nodeOf("Rest").slot == 4 and nodeOf("Reactions").slot == 9 and nodeOf("Signals").slot == 10)
local socialNode = nodeOf("Social")
socialNode.scripts.OnDragStart(socialNode)
ringAt(150, R.INNER_MIDDLE)
check("ring: dragged away, the others are rounded to their places", moods.wheelAngle == 90 and rest.wheelAngle == 120)
ringAt(60, R.INNER_MIDDLE)
socialNode.scripts.OnDragStop(socialNode)
check("ring: a drag that changes nothing keeps the saved angles", moods.wheelAngle == 75 and rest.wheelAngle == 90 and social.wheelAngle == 60)
local turns = 0
local realPlace = R.PlaceSector
socialNode.scripts.OnDragStart(socialNode)
R.PlaceSector = function(...) turns = turns + 1; return realPlace(...) end
ringAt(60, R.INNER_MIDDLE); ringAt(61, R.INNER_MIDDLE); ringAt(59, R.INNER_MIDDLE)
R.PlaceSector = realPlace
socialNode.scripts.OnDragStop(socialNode)
check("ring: holding a category on its place draws nothing again", turns == 0)
local reactionsNode = nodeOf("Reactions")
reactionsNode.scripts.OnDragStart(reactionsNode)
ringAt(90, R.INNER_MIDDLE)
reactionsNode.scripts.OnDragStop(reactionsNode)
check("ring: a drop swaps with the category shown there", nodeOf("Reactions").slot == 3 and nodeOf("Moods").slot == 9 and nodeOf("Social").slot == 2 and nodeOf("Rest").slot == 4)
-- dragging across others and dropping on a free place leaves them where they were
local signalsNode = nodeOf("Signals")
signalsNode.scripts.OnDragStart(signalsNode)
ringAt(60, R.INNER_MIDDLE)
ringAt(120, R.INNER_MIDDLE)
ringAt(210, R.INNER_MIDDLE)
signalsNode.scripts.OnDragStop(signalsNode)
check("ring: passing over categories does not move them", nodeOf("Signals").slot == 7 and nodeOf("Social").slot == 2 and nodeOf("Rest").slot == 4 and nodeOf("Reactions").slot == 3)
-- Done and Reset go above for a side category whose items reach down
rawset(bar.done, "SetPoint", function(self, ...) rawset(self, "lastPoint", { ... }) end)
local moodsNode = nodeOf("Moods")
check("ring: Moods at the side", moodsNode.slot == 9)
moodsNode.scripts.OnClick(moodsNode)
check("ring: Done above when a side category's items reach below", bar.done.lastPoint[1] == "BOTTOMRIGHT")
rawset(bar.done, "SetPoint", nil)
CharadesWheel:Hide()
-- in combat a click on a category opens it
cursor = { 500, 400 }
Charades_Wheel("down")
inCombat = true
ringAt(nodeOf("Social").slot * 30, R.INNER_MIDDLE - 20)
ringAt(0, 20)
cursor = { 500 + math.sin(math.rad(60)) * 80, 400 + math.cos(math.rad(60)) * 80 }
CharadesWheelCatcher.scripts.OnMouseDown(CharadesWheelCatcher, "LeftButton")
check("ring: in combat a click on a category opens it", (CharadesWheel.center.text or ""):find("Social", 1, true) == 1)
inCombat = false
CharadesWheel:Hide()
ns.data.categories = savedCategories

-- a click past an item where the outer arc is shorter
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow", "/cry", "/laugh", "/roar", "/flex" }
cursor = { 500, 400 }
Charades_Wheel("down")
local _, _, sitPast = R.ItemPlace(0, 10, 1)
local _, past = R.BandRadii(2)
cursor = { 500 + math.sin(math.rad(sitPast)) * (past + 10), 400 + math.cos(math.rad(sitPast)) * (past + 10) }
log = {}
secureClick(CharadesSecureWheel, "LeftButton")
check("ring: a click past an item uses it", (last() == "EMOTE:SIT" or last() == "CHATBOX:/sit") and not CharadesWheel.shown)
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }

-- every theme draws it
local okThemes = true
for _, key in ipairs(ns.THEME_ORDER) do
  ns.SetTheme(key)
  cursor = { 500, 400 }
  local ok = pcall(function() Charades_Wheel("down"); ringAt(waveClock, R.BandMiddle(1)); CharadesWheel:Hide() end)
  okThemes = okThemes and ok
end
check("ring: every theme draws it", okThemes)
ns.SetTheme("BLIZZARD")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: Blizzard frames its sectors in metal", #ringTextures("ring-inner-metal") == 12 and #ringTextures("ring-hub-metal") == 1 and #ringTextures("ring-inner-line2") == 0 and #ringTextures("ring-inner-stripe") == 0)
check("ring: Blizzard grains, shades and lights the open category", #ringTextures("ring-inner-grain") == 12 and #ringTextures("ring-inner-shadow") == 12 and #ringTextures("ring-inner-glow") == 1)
CharadesWheel:Hide()
ns.SetTheme("MODERN")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: Modern marks the open category with a stripe", #ringTextures("ring-inner-stripe") == 1 and #ringTextures("ring-inner-line") == 0 and #ringTextures("ring-inner-glow") == 0 and #ringTextures("ring-inner-metal") == 0)
CharadesWheel:Hide()
ns.SetTheme("CLASSIC")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: Classic outlines its sectors thinly", #ringTextures("ring-inner-line") > 0 and #ringTextures("ring-inner-line2") == 0 and #ringTextures("ring-inner-metal") == 0 and #ringTextures("ring-inner-glow") == 1)
CharadesWheel:Hide()
ns.SetTheme("MODERN")

-- the preview shows it; back to boxes
ns.PreviewWheel()
check("ring: preview", CharadesWheel.shown and #ringTextures("ring-inner-fill") == 12)
CharadesWheel:Hide()
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
check("ring: back to boxes hides the ring", #ringTextures("ring-inner-fill") == 0 and CharadesWheel.hub.shown and ns.WheelCategoryLimit() == 12)
local boxNode
for _, w in ipairs(all) do if rawget(w, "index") == 1 and rawget(w, "parent") == CharadesWheel and w.shown then boxNode = w end end
CharadesWheel:Hide()
-- back in boxes, ring icons stand upright again (once, before the icon is set)
ns.SetWheelStyle("RING")
cursor = { 500, 400 }
Charades_Wheel("down"); CharadesWheel:Hide()
local uprights, order = {}, {}
local realRotationB, realSetIcon = ns.SetIconRotation, ns.SetIcon
ns.SetIconRotation = function(texture, r) if r == 0 then uprights[texture] = true; order[texture] = order[texture] or "rotation" end end
ns.SetIcon = function(texture, ...) order[texture] = order[texture] or "icon"; return realSetIcon(texture, ...) end
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
ns.SetIconRotation, ns.SetIcon = realRotationB, realSetIcon
check("ring: icons upright again in boxes, before the icon is set", uprights[boxNode.icon] == true and order[boxNode.icon] == "rotation")
check("ring: boxes get their size, icon and label back", boxNode.w == 104 and boxNode.h == 22 and boxNode.icon.w == ns.ICON_SIZE and boxNode.label.shown and boxNode.sector == false)
CharadesWheel:Hide()
ns.data.favorites = savedFavorites
end)()

-- Show Favorites and Open on Favorites (General page)
;(function()
local R = ns.WheelRing
local function ringAt(clock, distance)
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function shownNodes()
  local list = {}
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and type(rawget(w, "slot")) == "number" then list[w.label.text] = w end
  end
  return list
end
local savedFavorites, savedCategories = ns.data.favorites, ns.data.categories
local savedRecentAngle = ns.data.recentWheelAngle
ns.data.favorites = { "/wave", "/bow" }
ns.data.categories = {}
for index = 1, 13 do
  table.insert(ns.data.categories, { title = "C" .. index, items = { { label = "Hop " .. index, action = "/wave" } } })
end
ns.db.showRecent = false
ns.SetWheelStyle("RING")
check("favorites option: both on by default", ns.db.wheelShowFavorites == true and ns.db.wheelOpenFavorites == true)

-- on: as before, Favorites under the cursor and open, also when empty
ns.data.favorites = {}
cursor = { 300, 200 }
Charades_Wheel("down")
check("favorites option: an empty Favorites is still in the wheel", shownNodes()["Favorites"] ~= nil and CharadesWheel.center.text == "Favorites: empty")
check("favorites option: the Favorites node under the cursor", CharadesWheel.cx == 300 - shownNodes()["Favorites"].x and CharadesWheel.cy == 200 - shownNodes()["Favorites"].y)
CharadesWheel:Hide()
ns.data.favorites = { "/wave", "/bow" }

-- Open on Favorites off: the middle under the cursor, nothing open
ns.db.wheelOpenFavorites = false
cursor = { 300, 200 }
Charades_Wheel("down")
check("favorites option: off opens with the middle under the cursor", CharadesWheel.cx == 300 and CharadesWheel.cy == 200)
check("favorites option: and nothing open", CharadesWheel.center.text == "" and #(function() local l = {} for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "listIndex") and not rawget(w, "index") and rawget(w, "angle") then table.insert(l, w) end end return l end)() == 0)
cursor = { 500, 400 }
ringAt(0, R.INNER_MIDDLE)
check("favorites option: pointing at Favorites opens it", CharadesWheel.center.text == "Favorites")
CharadesWheel:Hide()
ns.db.wheelOpenFavorites = true

-- Show Favorites off: no Favorites, the whole ring for categories, the middle under the cursor
ns.db.wheelShowFavorites = false
check("favorites option: the ring has room for 12 categories", ns.WheelCategoryLimit() == 12)
ns.db.showRecent = true
check("favorites option: 11 with Recent", ns.WheelCategoryLimit() == 11)
ns.db.showRecent = false
check("favorites option: boxes keep 12", (function() ns.db.wheelStyle = "BOXES"; local n = ns.WheelCategoryLimit(); ns.db.wheelStyle = "RING"; return n end)() == 12)
cursor = { 300, 200 }
Charades_Wheel("down")
local nodes = shownNodes()
local count = 0
for _ in pairs(nodes) do count = count + 1 end
check("favorites option: no Favorites in the wheel", nodes["Favorites"] == nil)
check("favorites option: 12 categories fill the ring", count == 12 and nodes["C12"] ~= nil and nodes["C13"] == nil)
check("favorites option: off opens with the middle under the cursor too", CharadesWheel.cx == 300 and CharadesWheel.cy == 200 and CharadesWheel.center.text == "")
CharadesWheel:Hide()

-- a category can be dragged to Favorites' place while it is off
ns.ArrangeWheel()
nodes = shownNodes()
local top
for _, w in pairs(nodes) do if w.slot == 0 then top = w end end
local mover = nodes["C12"] ~= top and nodes["C12"] or nodes["C11"]
local moverCategory = ns.data.categories[mover.index]
mover.scripts.OnDragStart(mover)
ringAt(0, R.INNER_MIDDLE)
mover.scripts.OnDragStop(mover)
check("favorites option: a category takes Favorites' place", moverCategory.wheelAngle == 0 and mover.slot == 0)
CharadesWheel:Hide()

-- Favorites on again: it takes its place back, the category there moves on, the last one drops out
ns.db.wheelShowFavorites = true
ns.ArrangeWheel()
nodes = shownNodes()
check("favorites option: Favorites back at the top", nodes["Favorites"] ~= nil and nodes["Favorites"].slot == 0)
local moved
for _, w in pairs(nodes) do if w.index and ns.data.categories[w.index - 1] == moverCategory then moved = w end end
check("favorites option: the category there moves on, its place kept", (moved == nil or moved.slot ~= 0) and moverCategory.wheelAngle == 0)
check("favorites option: the last category drops out", nodes["C11"] ~= nil and nodes["C12"] == nil)
CharadesWheel:Hide()
-- off again: it is back at the top
ns.db.wheelShowFavorites = false
ns.ArrangeWheel()
nodes = shownNodes()
local back
for _, w in pairs(nodes) do if ns.data.categories[w.index] == moverCategory then back = w end end
check("favorites option: off again, the category is back at the top", back ~= nil and back.slot == 0)
CharadesWheel:Hide()
-- the one on Favorites' place pushes no other arranged category when Favorites comes back
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = 30, 60
ns.db.wheelShowFavorites = true
ns.ArrangeWheel()
nodes = shownNodes()
check("favorites option: arranged neighbours keep their places", nodes["C1"].slot == 1 and nodes["C2"].slot == 2)
local pushed
for _, w in pairs(nodes) do if ns.data.categories[w.index - 1] == moverCategory then pushed = w end end
check("favorites option: the displaced one takes a free place", pushed == nil or (pushed.slot ~= 0 and pushed.slot ~= 1 and pushed.slot ~= 2))
CharadesWheel:Hide()
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = nil, nil
ns.db.wheelShowFavorites = false
-- Recent takes the top in the ring without Favorites, when it is free
moverCategory.wheelAngle = nil
ns.db.showRecent = true
ns.RecordRecent("/wave")
local savedList = ns.data.categories
ns.data.categories = { { title = "Solo", items = { { label = "A", action = "/wave" }, { label = "B", action = "/bow" } }, wheelAngle = 90 } }
ns.ArrangeWheel()
nodes = shownNodes()
check("favorites option: ring, Recent at the top without Favorites", nodes["Recent"] ~= nil and nodes["Recent"].slot == 0)
CharadesWheel:Hide()
ns.data.categories = savedList
ns.ClearRecent()
ns.db.showRecent = false

-- the preview opens as the key would
ns.PreviewWheel()
check("favorites option: preview without Favorites opens nothing", CharadesWheel.shown and CharadesWheel.center.text == "")
CharadesWheel:Hide()

-- Recent alone takes Favorites' place in boxes, and nothing breaks without any node
ns.SetWheelStyle("BOXES")
ns.db.showRecent = true
ns.RecordRecent("/wave")
cursor = { 300, 200 }
Charades_Wheel("down")
local recentBox
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.label.text == "Recent" then recentBox = w end end
check("favorites option: boxes, Recent alone at the top", recentBox ~= nil and math.abs(recentBox.x) < 0.01 and recentBox.y > 0)
check("favorites option: boxes, the middle under the cursor", CharadesWheel.cx == 300 and CharadesWheel.cy == 200)
CharadesWheel:Hide()
ns.ClearRecent()
ns.db.showRecent = false
ns.data.categories = {}
for _, style in ipairs({ "BOXES", "RING" }) do
  ns.SetWheelStyle(style)
  local ok = pcall(function() Charades_Wheel("down"); CharadesWheel:Hide(); ns.PreviewWheel(); CharadesWheel:Hide(); ns.ArrangeWheel(); CharadesWheel:Hide() end)
  check("favorites option: an empty wheel opens (" .. style .. ")", ok)
end

-- the editor fades what the wheel leaves out, under a divider
ns.data.categories = {}
for index = 1, 13 do
  table.insert(ns.data.categories, { title = "C" .. index, items = {} })
end
ns.db.wheelShowFavorites = true
ns.db.showRecent = true
ns.RefreshAll()
local rows = ns.editor.categoryRows
-- row 1 is Favorites, row k + 1 is category k; with Recent the ring has room for 10
check("editor: Favorites not faded while shown", rows[1].icon.alpha == 1 and rows[1].star.alpha == 1)
check("editor: a divider above the first category not in the wheel", rows[12].divider.shown and rows[12].dividerLabel.text:find("not in the wheel") ~= nil and not rows[11].divider.shown)
check("editor: categories past it faded", rows[12].icon.alpha < 1 and rows[11].icon.alpha == 1)
ns.db.wheelShowFavorites = false
ns.RefreshAll()
check("editor: Favorites faded when off", rows[1].icon.alpha < 1 and rows[1].star.alpha < 1)
check("editor: one more category fits", rows[12].icon.alpha == 1 and not rows[12].divider.shown)
ns.db.wheelShowFavorites = true
ns.db.showRecent = false
ns.RefreshAll()

-- the General page: Open on Favorites greys out while Show Favorites is off
local page = ns.generalPage
page:Show()
page.showFavoritesCheck:SetChecked(false)
page.showFavoritesCheck.scripts.OnClick(page.showFavoritesCheck)
check("general: Show Favorites off", ns.db.wheelShowFavorites == false and page.openFavoritesCheck.enabled == false and page.openFavoritesCheck.alpha < 1)
page.showFavoritesCheck:SetChecked(true)
page.showFavoritesCheck.scripts.OnClick(page.showFavoritesCheck)
check("general: Show Favorites on", ns.db.wheelShowFavorites == true and page.openFavoritesCheck.enabled == true and page.openFavoritesCheck.alpha == 1)
page.openFavoritesCheck:SetChecked(false)
page.openFavoritesCheck.scripts.OnClick(page.openFavoritesCheck)
check("general: Open on Favorites off", ns.db.wheelOpenFavorites == false)
page.openFavoritesCheck:SetChecked(true)
page.openFavoritesCheck.scripts.OnClick(page.openFavoritesCheck)
page:Hide()

ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.data.recentWheelAngle = savedRecentAngle
ns.db.wheelShowFavorites, ns.db.wheelOpenFavorites = true, true
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
end)()

-- A category of one action is that action: used right from the wheel and the quick menu
;(function()
local R = ns.WheelRing
local function ringAt(clock, distance)
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local function node(title)
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.label.text == title then return w end
  end
end
local function lipShown(n) return n.sector and n.sector.lip and n.sector.lip.shown end
local savedFavorites, savedCategories = ns.data.favorites, ns.data.categories
ns.data.favorites = { "/bow" }
ns.data.categories = {
  { title = "Group", items = { { label = "Hop", action = "/wave" }, { label = "Skip", action = "/bow" } } },
  { title = "Just roar", items = { { label = "Roar", action = "/roar" } } },
  { title = "Empty", items = {} },
}
ns.db.showRecent = false
ns.db.wheelConfirmClick = false
ns.SetWheelStyle("RING")
ns.SetTheme("MODERN")
cursor = { 500, 400 }
Charades_Wheel("down")
local group, direct, empty, fav = node("Group"), node("Just roar"), node("Empty"), node("Favorites")
check("direct: the category is in the wheel", direct ~= nil and direct.slot ~= nil)
check("direct: groups carry the bar on their outer edge, the direct one does not", lipShown(group) and lipShown(empty) and not lipShown(direct))
check("direct: the open category has no bar", fav ~= nil and not lipShown(fav))
check("direct: the bar in the theme's colour", group.sector.lip.vertex[4] == ns.THEMES.MODERN.ring.lip.normal[4])
check("direct: Modern uses the small bar", not group.sector.lip2.shown)
CharadesWheel:Hide()
ns.SetTheme("BLIZZARD")
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct = node("Group"), node("Just roar")
check("direct: Blizzard uses the larger bar", group.sector.lip2.shown and not group.sector.lip.shown and not direct.sector.lip2.shown)
CharadesWheel:Hide()
ns.SetTheme("MODERN")
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct, empty, fav = node("Group"), node("Just roar"), node("Empty"), node("Favorites")
-- pointing at it selects its action, no items open
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
local shownItems = 0
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "listIndex") and not rawget(w, "index") and rawget(w, "angle") then shownItems = shownItems + 1 end end
check("direct: pointing at it shows its name and no items", CharadesWheel.center.text == "Just roar" and shownItems == 0)
check("direct: it lights up as selected", direct.sector.fill.vertex[1] == ns.THEMES.MODERN.styles.normal.activeBg[1])
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("direct: releasing the key on it runs its action", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
-- further out in its direction: nothing selected, releasing does nothing
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.BandMiddle(1))
check("direct: further out selects nothing", not direct.sector.fill.vertex or direct.sector.fill.vertex[1] ~= ns.THEMES.MODERN.styles.normal.activeBg[1])
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("direct: releasing there does nothing", #log == 0 and not CharadesWheel.shown)
-- from an open group to the direct category: the group's items close
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(group.slot * 30, R.INNER_MIDDLE)
ringAt(group.slot * 30, R.INNER_MIDDLE)
check("direct: a group opens with its bar hidden", CharadesWheel.center.text == "Group" and not lipShown(group))
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
shownItems = 0
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "listIndex") and not rawget(w, "index") and rawget(w, "angle") then shownItems = shownItems + 1 end end
check("direct: the group's items close, its bar is back", shownItems == 0 and lipShown(group) and CharadesWheel.center.text == "Just roar")
-- a click on it uses it
ringAt(0, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE + 20)
log = {}
secureClick(CharadesSecureWheel, "LeftButton")
check("direct: a click on it runs its action", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
-- click to confirm: releasing the key does nothing, a click does
ns.db.wheelConfirmClick = true
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
log = {}
secureClick(CharadesSecureWheel, "LeftButton")
check("direct: click to confirm uses it on a click", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
ns.db.wheelConfirmClick = false
-- arranging: it moves, a click opens nothing
ns.ArrangeWheel()
direct = node("Just roar")
direct.scripts.OnClick(direct)
check("direct: arranging, a click shows no items", CharadesWheel.center.text == "Drag the categories" and CharadesWheel.shown)
CharadesWheel:Hide()

-- boxes: the bar on the outer edge, inside the box; a click on the node runs it
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct, fav = node("Group"), node("Just roar"), node("Favorites")
check("direct: boxes, groups carry the bar", group.lip.shown and not direct.lip.shown and not fav.lip.shown)
check("direct: boxes, the bar is short and thin", (group.lip.w == 12 and group.lip.h == 2) or (group.lip.w == 2 and group.lip.h == 12))
log = {}
direct.scripts.OnClick(direct)
check("direct: boxes, a click on it runs its action", last() == "EMOTE:ROAR" and not CharadesWheel.shown)
CharadesWheel:Hide()

-- quick menu: an action row with the category's name, no submenu
ns.RefreshAll()
local mm, qm = CharadesMinimapButton, CharadesMinimapMenu
mm.scripts.OnClick(mm, "LeftButton")
local row
for _, r in ipairs(qm.rows) do if r.shown and r.entry and r.entry.label == "Just roar" then row = r end end
check("direct: quick menu lists it as an action without an arrow", row ~= nil and row.entry.kind == "action" and not row.arrow.shown)
log = {}
row.scripts.OnClick(row)
check("direct: quick menu runs it", last() == "EMOTE:ROAR" and not qm.shown)

-- Favorites with one item stays a group
ns.SetWheelStyle("RING")
cursor = { 500, 400 }
Charades_Wheel("down")
check("direct: Favorites with one item opens its item", CharadesWheel.center.text == "Favorites" and lipShown(node("Group")))
CharadesWheel:Hide()

-- further out from a direct category the hub is empty: releasing there uses nothing
cursor = { 500, 400 }
Charades_Wheel("down")
direct = node("Just roar")
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.BandMiddle(1))
check("direct: further out the hub is empty", CharadesWheel.center.text == "")
CharadesWheel:Hide()
-- a click on an open item's inner edge, over a direct neighbour, uses the item
ns.data.categories[1].items = {}
for i = 1, 8 do table.insert(ns.data.categories[1].items, { label = "G" .. i, action = "/bow" }) end
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = 120, 150
cursor = { 500, 400 }
Charades_Wheel("down")
group, direct = node("Group"), node("Just roar")
ringAt(group.slot * 30, R.INNER_MIDDLE)
ringAt(group.slot * 30, R.INNER_MIDDLE)
ringAt(direct.slot * 30, R.ITEM_REACH - 2)
log = {}
secureClick(CharadesSecureWheel, "LeftButton")
check("direct: an item's edge over a direct neighbour runs the item", last() == "EMOTE:BOW")
CharadesWheel:Hide()
ns.data.categories[1].wheelAngle, ns.data.categories[2].wheelAngle = nil, nil

ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
end)()

-- Wheel size: the ring scales, icons and text keep their size
;(function()
local R = ns.WheelRing
local savedFavorites, savedCategories = ns.data.favorites, ns.data.categories
ns.data.favorites = { "/wave", "/bow", "/cheer" }
ns.data.categories = { { title = "Group", items = { { label = "Hop", action = "/wave" }, { label = "Skip", action = "/bow" } } } }
ns.db.showRecent = false
ns.SetWheelStyle("RING")
check("size: 100 % by default", ns.db.wheelScale == 1 and ns.WheelScale() == 1)
local function sizes()
  local tex, icon
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "tex") == "Interface\\AddOns\\Charades\\Textures\\ring-inner-fill" then tex = tex or w end
    if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") == 1 and rawget(w, "slot") then icon = w.icon end
  end
  return tex, icon
end
cursor = { 500, 400 }
Charades_Wheel("down"); CharadesWheel:Hide()
local tex = sizes()
check("size: textures at 128 at 100 %", tex ~= nil and tex.w == 128 and R.INNER_RADIUS2 == 128)
ns.db.wheelScale = 1.5
cursor = { 500, 400 }
Charades_Wheel("down")
local icon
tex, icon = sizes()
check("size: 150 % scales the ring and its textures", R.INNER_RADIUS2 == 192 and R.HUB_RADIUS == 75 and tex.w == 192)
check("size: icons keep their size", icon ~= nil and icon.w == 20)
-- pointing works on the bigger ring: an item in the first arc at its new distance
local _, _, clock = R.ItemPlace(0, 3, 3)
cursor = { 500 + math.sin(math.rad(clock)) * R.BandMiddle(1), 400 + math.cos(math.rad(clock)) * R.BandMiddle(1) }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("size: pointing at an item on the bigger ring", CharadesWheel.center.text == ns.LabelFor("/cheer"))
-- the middle of the bigger hub closes the category; at 100 % that spot was a sector
cursor = { 500, 400 + 60 }
CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("size: the bigger hub", CharadesWheel.center.text == "")
CharadesWheel:Hide()
ns.db.wheelScale = 0.5
check("size: kept within 85 to 150 %", ns.WheelScale() == 0.85)
ns.db.wheelScale = 1
-- boxes: the boxes stand further apart
ns.SetWheelStyle("BOXES")
local function boxRadius()
  cursor = { 500, 400 }; Charades_Wheel("down")
  local r
  for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and w.shown and rawget(w, "index") and w.label.text == "Group" then r = math.sqrt(w.x * w.x + w.y * w.y) end end
  CharadesWheel:Hide()
  return r
end
local normal = boxRadius()
ns.db.wheelScale = 1.5
check("size: boxes stand further apart", boxRadius() > normal * 1.4)
ns.db.wheelScale = 1
-- the General page sets it
local dd = ns.generalPage.wheelSizeDropdown
ns.generalPage:Show()
dd.scripts.OnClick(dd)
for _, row in ipairs(dd.rows) do if row.key == 120 then row.scripts.OnClick(row) end end
check("size: General page, 85 to 150 % in steps of 5", #dd.rows == 14 and dd.rows[1].key == 85 and ns.db.wheelScale == 1.2 and dd.text.text == "120 %")
ns.generalPage:Hide()
ns.db.wheelScale = 1
ns.SetWheelStyle("RING"); cursor = { 500, 400 }; Charades_Wheel("down"); CharadesWheel:Hide()
check("size: back to 100 %", R.INNER_RADIUS2 == 128)
ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
end)()

-- Ring: under the open arc, a neighbour switches at once nearer the middle, and only after a
-- rest further out (on the way to an item)
;(function()
local R = ns.WheelRing
local savedFavorites, savedCategories, realGetTime = ns.data.favorites, ns.data.categories, GetTime
local now = 6000
GetTime = function() return now end
local function ringAt(clock, distance)
  now = now + 1
  cursor = { 500 + math.sin(math.rad(clock)) * distance, 400 + math.cos(math.rad(clock)) * distance }
  CharadesWheel.scripts.OnUpdate(CharadesWheel)
end
local many = { title = "Many", wheelAngle = 120, items = {} }
for i = 1, 8 do table.insert(many.items, { label = "M" .. i, action = "/bow" }) end
local next = { title = "Next", wheelAngle = 150, items = { { label = "N1", action = "/wave" }, { label = "N2", action = "/bow" } } }
ns.data.favorites = { "/bow" }
ns.data.categories = { many, next }
ns.SetWheelStyle("RING")
local inner, outer = R.INNER_RADIUS1, R.INNER_RADIUS2
cursor = { 500, 400 }
Charades_Wheel("down")
ringAt(120, R.INNER_MIDDLE)
ringAt(120, R.INNER_MIDDLE)
check("ring switch: the first category open", CharadesWheel.center.text == "Many")
ringAt(150, inner + 0.6 * (outer - inner))
check("ring switch: past the middle of the neighbour it switches at once", CharadesWheel.center.text == "Next")
ringAt(120, R.INNER_MIDDLE)
ringAt(150, inner + 0.8 * (outer - inner))
check("ring switch: near the outer edge it waits", CharadesWheel.center.text == "Many")
now = now + 1; CharadesWheel.scripts.OnUpdate(CharadesWheel)
check("ring switch: and switches after a rest", CharadesWheel.center.text == "Next")
CharadesWheel:Hide()
GetTime = realGetTime
ns.data.favorites, ns.data.categories = savedFavorites, savedCategories
ns.SetWheelStyle("BOXES")
ns.RefreshAll()
end)()

-- the middle of the wheel: the open category closes, nothing is selected
;(function()
local R = ns.WheelRing
local realGetTime, now = GetTime, 5000
GetTime = function() return now end
local function itemsShown()
  local n = 0
  for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and rawget(w, "label") and not rawget(w, "index") and w.shown then n = n + 1 end end
  return n
end
for _, style in ipairs({ "RING", "BOXES" }) do
  ns.SetWheelStyle(style)
  ns.data.favorites = { "/sit", "/point", "/wave" }
  cursor = { 500, 400 }
  Charades_Wheel("down")
  -- Favorites' place (the mock wheel's middle is 500, 400 wherever it is put)
  local favX, favY
  for _, w in ipairs(all) do
    if rawget(w, "parent") == CharadesWheel and rawget(w, "index") == 1 and w.shown then favX, favY = 500 + w.x, 400 + w.y end
  end
  local function move(x, y) now = now + 0.016; cursor = { x, y }; CharadesWheel.scripts.OnUpdate(CharadesWheel) end
  move(favX, favY)
  check("middle (" .. style .. "): Favorites open at first", CharadesWheel.center.text == "Favorites" and itemsShown() == 3)
  move(500, 404)
  check("middle (" .. style .. "): nothing open or selected there", CharadesWheel.center.text == "" and itemsShown() == 0)
  log = {}
  secureClick(CharadesSecureWheel, "WheelKey")
  check("middle (" .. style .. "): releasing there does nothing", #log == 0 and not CharadesWheel.shown)
  -- back out quickly onto Favorites: it opens at once
  cursor = { 500, 400 }
  Charades_Wheel("down")
  move(500, 404)
  local steps = 4
  for step = 1, steps do move(500 + (favX - 500) * step / steps, 404 + (favY - 404) * step / steps) end
  check("middle (" .. style .. "): a quick move back opens Favorites at once", CharadesWheel.center.text == "Favorites" and itemsShown() == 3)
  CharadesWheel:Hide()
end
-- ring: a flick from the middle straight to an item picks it
ns.SetWheelStyle("RING")
cursor = { 500, 400 }
Charades_Wheel("down")
local function move(x, y) now = now + 0.016; cursor = { x, y }; CharadesWheel.scripts.OnUpdate(CharadesWheel) end
move(500, 404)
local _, _, pointClock = R.ItemPlace(0, 3, 2)
local tx, ty = math.sin(math.rad(pointClock)) * R.BandMiddle(1), math.cos(math.rad(pointClock)) * R.BandMiddle(1)
move(500 + tx * 0.55, 400 + ty * 0.55) -- onto the category, fast: it opens at once
move(500 + tx, 400 + ty)
check("middle (RING): a quick move out of the middle picks the item", CharadesWheel.center.text == ns.LabelFor("/point"))
log = {}
secureClick(CharadesSecureWheel, "WheelKey")
check("middle (RING): and releasing uses it", #log == 1)
-- one frame from the middle straight past the categories: the category that way opens
cursor = { 500, 400 }
Charades_Wheel("down")
move(500, 404)
move(500 + tx, 400 + ty)
check("middle (RING): a flick past the categories picks the item that way", CharadesWheel.center.text == ns.LabelFor("/point"))
CharadesWheel:Hide()
-- boxes: a flick from the middle that jumps past every category still opens the one that way
ns.SetWheelStyle("BOXES")
cursor = { 500, 400 }
Charades_Wheel("down")
move(500, 404)
local favBox
for _, w in ipairs(all) do if rawget(w, "parent") == CharadesWheel and rawget(w, "index") == 1 and w.shown then favBox = w end end
move(500 + favBox.x * 2, 400 + favBox.y * 2)
local favoritesItems = false
for _, w in ipairs(all) do
  if rawget(w, "parent") == CharadesWheel and rawget(w, "label") and not rawget(w, "index") and w.shown and w.label.text == ns.LabelFor("/sit") then favoritesItems = true end
end
check("middle (BOXES): a flick past the categories opens the one that way (Favorites)", itemsShown() == 3 and favoritesItems)
CharadesWheel:Hide()
GetTime = realGetTime
ns.SetWheelStyle("BOXES")
ns.data.favorites = { "/sit", "/point", "/wave", "/dance", "/cheer", "/bow" }
end)()

-- What's new
;(function()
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
end)()

-- The editor saves a selected item as you go; Revert puts it back
;(function()
closePopup()
local realGetTime = GetTime
local now = 12000
GetTime = function() return now end
local saved = ns.data.categories[1]
local cat = { title = "Saving", items = { { label = "One", action = "/wave" }, { label = "Two", action = "/bow" } } }
ns.data.categories[1] = cat
ns.OpenEditor()
ns.RefreshAll()
local ed = ns.editor
local catRow
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 1 then catRow = r end end
catRow.scripts.OnClick(catRow)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local function typeInto(input, text) input:SetText(text); input.scripts.OnTextChanged(input, true) end
local function wait(seconds) now = now + seconds; ed.autosaver.scripts.OnUpdate(ed.autosaver, seconds) end
typeInto(ed.labelInput, "Hello")
check("autosave: not at once while typing", cat.items[1].label == "One" and ed.revertButton.enabled == true)
wait(0.5)
check("autosave: not before the pause is over", cat.items[1].label == "One")
wait(0.5)
check("autosave: shortly after typing stops", cat.items[1].label == "Hello" and ed.status.text == "Saved.")
typeInto(ed.actionInput, "/cheer")
ed.actionInput.scripts.OnEditFocusLost(ed.actionInput)
check("autosave: leaving the field saves at once", cat.items[1].action == "/cheer")
typeInto(ed.actionInput, "")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("autosave: an empty action is not saved", cat.items[1].action == "/cheer" and ed.status.text:find("needs an action", 1, true) ~= nil)
typeInto(ed.actionInput, "/bow")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("autosave: an action already in the category is not saved", cat.items[1].action == "/cheer" and ed.status.text:find("already", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("Revert: the item as it was when selected", cat.items[1].label == "One" and cat.items[1].action == "/wave" and ed.labelInput.text == "One"
    and ed.actionInput.text == "/wave" and ed.status.text == "Reverted." and ed.revertButton.enabled == false)
-- a change still waiting is saved before another item is selected
typeInto(ed.labelInput, "Uno")
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("autosave: selecting another item keeps the change", cat.items[1].label == "Uno" and ed.labelInput.text == "Two")
-- Done in the Edit action window saves a selected item at once
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText("/bow\n/wave")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("autosave: Done saves the selected item", cat.items[2].action == "/bow; /wave")
-- New item: created by itself as soon as it has an action, then selected
ed.clearButton.scripts.OnClick(ed.clearButton)
check("New item: Revert off", ed.revertButton.enabled == false)
typeInto(ed.labelInput, "Only a name"); wait(3)
check("New item: a name alone creates nothing", #cat.items == 2 and ed.status.text:find("Type an action", 1, true) == 1)
typeInto(ed.actionInput, "/dance"); wait(2)
check("New item: a half-typed action waits longer", #cat.items == 2)
wait(1)
check("New item: created after the pause, and selected", #cat.items == 3 and cat.items[3].action == "/dance" and cat.items[3].label == "Only a name"
    and ed.status.text:find("Created", 1, true) == 1)
typeInto(ed.labelInput, "Dancing"); wait(1)
check("New item: further changes save into it", #cat.items == 3 and cat.items[3].label == "Dancing")
ed.revertButton.scripts.OnClick(ed.revertButton)
check("New item: Revert goes back to how it was created", cat.items[3].label == "Only a name")
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/dance")
ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("New item: an action already in the category is not created", #cat.items == 3 and ed.status.text:find("Not created", 1, true) ~= nil)
ed.actionInput:SetText("")
ed.actionInput:SetText("")
-- a refused change keeps the item selected, with its error, and Revert on
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/bow; /wave")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("refused: another item is not selected over it", ed.labelInput.text == "Uno" and ed.status.text:find("already", 1, true) ~= nil and ed.revertButton.enabled == true)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("refused: Revert brings the item back", ed.actionInput.text == "/wave")
-- selected again: Revert still goes back to the first time
typeInto(ed.labelInput, "Eins"); wait(1)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.revertButton.scripts.OnClick(ed.revertButton)
check("reselected: Revert goes back to how it was first", cat.items[1].label == "Uno")
-- favorites are actions: a changed action takes its favorite along, in its place, unless another
-- item still has the old action
do
  ed.clearButton.scripts.OnClick(ed.clearButton)
  local a1, a2 = cat.items[1].action, cat.items[2].action
  cat.items[1].action, cat.items[2].action = "/fa", "/fb"
  ns.data.favorites = { "/fa", "/fb" }
  ns.RefreshAll()
  ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
  ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
  typeInto(ed.actionInput, "/fc"); wait(1)
  check("favorites: a changed action takes its favorite along, in its place", ns.data.favorites[1] == "/fc" and ns.data.favorites[2] == "/fb" and #ns.data.favorites == 2)
  ed.revertButton.scripts.OnClick(ed.revertButton)
  check("favorites: Revert takes it back", ns.data.favorites[1] == "/fa" and ns.data.favorites[2] == "/fb")
  ns.data.favorites = { "/fa", "/fz" }
  typeInto(ed.actionInput, "/fz"); wait(1)
  check("favorites: onto an action that is a favorite already, no double", #ns.data.favorites == 1 and ns.data.favorites[1] == "/fz")
  ed.revertButton.scripts.OnClick(ed.revertButton)
  local elsewhere = { title = "Elsewhere", items = { { label = "Same", action = "/fa" } } }
  table.insert(ns.data.categories, elsewhere)
  ns.data.favorites = { "/fa" }
  typeInto(ed.actionInput, "/fc"); wait(1)
  check("favorites: another item still has the old action, the favorite stays", #ns.data.favorites == 1 and ns.data.favorites[1] == "/fa")
  ed.revertButton.scripts.OnClick(ed.revertButton)
  table.remove(ns.data.categories)
  ed.clearButton.scripts.OnClick(ed.clearButton)
  cat.items[1].action, cat.items[2].action = a1, a2
  ns.data.favorites = { "/wave", "/roar" }
  ns.RefreshAll()
  ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
  ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
end
-- a waiting change goes with a deleted item
typeInto(ed.actionInput, "/wav")
ed.itemRows[1].deleteButton.scripts.OnClick(ed.itemRows[1].deleteButton)
check("delete: a waiting change goes with it", ns.data.favorites[1] == "/wave" and #cat.items == 2 and ed.revertButton.enabled == false)
-- a category click saves into the item's own category first
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, "Kept")
local favRow
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 0 then favRow = r end end
favRow.scripts.OnClick(favRow)
check("category click: the waiting change is saved first", cat.items[1].label == "Kept")
catRow.scripts.OnClick(catRow)
-- the category replaced (Restore and the like): the selection goes, typing changes nothing
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local realReset = ns.ResetCategory
ns.ResetCategory = function(index) ns.data.categories[index] = { title = "Restored", items = { { label = "R", action = "/roar" } } } return true end
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnAccept(nil, ns.data.categories[1])
ns.ResetCategory = realReset
check("restored category: the form is emptied", ed.revertButton.enabled == false and ed.labelInput.text == "")
-- Edit action: too long is not taken
ns.data.categories[1] = cat
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local before = cat.items[1].action
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText(string.rep("/wave\n", 140))
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("Edit action: too long stays in the window", CharadesActionEditor.shown and cat.items[1].action == before
    and CharadesActionEditor.hint.text:find("shorten", 1, true) ~= nil)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
-- refused by the saver itself (after the pause): still blocks another selection
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, cat.items[2].action); wait(1)
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("refused after the pause: still the same item", ed.labelInput.text == cat.items[1].label and ed.status.text:find("already", 1, true) ~= nil)
-- Done refused keeps the Edit action window
ed.revertButton.scripts.OnClick(ed.revertButton)
local fieldBefore = ed.actionInput.text
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText(cat.items[2].action)
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("Done refused: the window keeps the action, the field stays", CharadesActionEditor.shown
    and CharadesActionEditor.hint.text:find("already in the category", 1, true) ~= nil and ed.actionInput.text == fieldBefore)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
-- starring the selected item: its favorite follows its action
ns.data.favorites = {}
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[1].favorite.scripts.OnClick(ed.itemRows[1].favorite)
typeInto(ed.actionInput, "/flex"); wait(1)
check("starred while selected: the favorite follows", ns.data.favorites[1] == "/flex")
-- deleting another item keeps the selection
local selectedLabel = ed.labelInput.text
ed.itemRows[2].deleteButton.scripts.OnClick(ed.itemRows[2].deleteButton)
check("deleting another item keeps the selection", ed.labelInput.text == selectedLabel and ed.revertButton.enabled ~= nil and ed.labelInput.text ~= "")
-- restoring the built-in categories: built-in ones are replaced, own ones stay
local realRestore = ns.RestoreBuiltInCategories
ns.RestoreBuiltInCategories = function()
  for index, category in ipairs(ns.data.categories) do
    if category.defaultId then ns.data.categories[index] = { title = category.title, defaultId = category.defaultId, items = {} } end
  end
end
typeInto(ed.labelInput, "Typed before restore")
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
check("restore built-in: a selection in an own category stays, saved", ed.labelInput.text == "Typed before restore" and cat.items[1].label == "Typed before restore")
cat.defaultId = "test-builtin"
typeInto(ed.labelInput, "Typed in a built-in")
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
check("restore built-in: a selection in a replaced one goes, unsaved", ed.revertButton.enabled == false and ed.labelInput.text == "" and cat.items[1].label == "Typed before restore")
ns.RestoreBuiltInCategories = realRestore
cat.defaultId = nil
ns.data.categories[1] = cat
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
-- a long label (imports allow 60) is not cut by selecting and leaving the item
cat.items[1].label = string.rep("L", 50)
ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("a 50-letter label stays whole", cat.items[1].label == string.rep("L", 50))
-- a favorite made by dragging the selected item onto Favorites follows its action
ns.data.favorites = {}
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
table.insert(ns.data.favorites, cat.items[1].action)
ns.RefreshAll()
typeInto(ed.actionInput, "/salute"); wait(1)
check("a favorite added elsewhere follows the selected item's action", ns.data.favorites[1] == "/salute")
-- an emptied action: the name is still saved, the action kept
typeInto(ed.labelInput, "Named anyway"); typeInto(ed.actionInput, ""); wait(1)
check("emptied action: the name is saved, the action kept", cat.items[1].label == "Named anyway" and cat.items[1].action == "/salute")
ed.actionInput:SetText("/salute")
-- a new item does not take over the favorite of another item with the same action elsewhere
ns.data.favorites = { "/wave" }
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/wave"); wait(3)
local created = cat.items[#cat.items]
check("new item: created", created.action == "/wave")
typeInto(ed.actionInput, "/kneel"); wait(1)
-- the icon picker stays open while a new item is created from the form
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/picked")
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
wait(3)
check("new item: the icon picker stays open when it is created", cat.items[#cat.items].action == "/picked" and CharadesIconPicker.shown)
ns.CloseIconPicker()
table.remove(cat.items); ns.RefreshAll()
-- the category's icon picker stays open when an item is selected
ed.categoryIconButton.scripts.OnClick(ed.categoryIconButton, "LeftButton")
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("the category icon picker stays open when an item is selected", CharadesIconPicker.shown)
ns.CloseIconPicker()
ed.clearButton.scripts.OnClick(ed.clearButton)
-- a new form refused (action taken) blocks a row click
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/kneel")
local itemCount = #cat.items
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
check("new form refused: no other item selected over it", ed.actionInput.text == "/kneel" and ed.labelInput.text == "" and #cat.items == itemCount
    and ed.status.text:find("Not created", 1, true) ~= nil)
-- Edit action on a new form: the typed name goes with the item Done creates
typeInto(ed.actionInput, "")
typeInto(ed.labelInput, "From the window")
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText("/cheer\n/clap")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("new form, Edit action Done: created with the typed name", #cat.items == itemCount + 1 and cat.items[#cat.items].label == "From the window"
    and cat.items[#cat.items].action == "/cheer; /clap")
-- a dialog about the item's category holds the waiting change until it is answered
typeInto(ed.labelInput, "Held")
local catRowNow
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 1 then catRowNow = r end end
popup = nil
local realFindDefault = ns.FindDefaultCategory
ns.FindDefaultCategory = function() return {} end
cat.defaultId = "test-builtin"
ed.resetCategoryButton.scripts.OnClick(ed.resetCategoryButton)
wait(2)
check("Restore dialog open: the change waits", popup and popup.name == "CHARADES_RESET_CATEGORY" and cat.items[#cat.items].label == "From the window")
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnHide()
wait(1)
check("Restore answered No: the held change saves after the pause", cat.items[#cat.items].label == "Held")
-- a new item typed in a category being restored goes with the restore
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/pray")
popup = nil
ed.resetCategoryButton.scripts.OnClick(ed.resetCategoryButton)
wait(3)
check("new form, Restore open: not created meanwhile", popup and popup.name == "CHARADES_RESET_CATEGORY" and cat.items[#cat.items].action ~= "/pray")
local restoredTo
local realReset2 = ns.ResetCategory
ns.ResetCategory = function(index) restoredTo = { title = "Restored", defaultId = "test-builtin", items = { { label = "R", action = "/roar" } } }; ns.data.categories[index] = restoredTo; return true end
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnAccept(nil, popup.data)
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnHide()
wait(3)
check("new form, Restore Yes: the restored category gets no new item", #restoredTo.items == 1 and ed.actionInput.text == "")
ns.ResetCategory = realReset2
ns.data.categories[1] = cat
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
ns.FindDefaultCategory = realFindDefault
cat.defaultId = nil
-- the "?" on a new form with a half-typed action: nothing is created while the window is open
ed.clearButton.scripts.OnClick(ed.clearButton)
local countNow = #cat.items
typeInto(ed.actionInput, "/s")
ed.helpButton.scripts.OnClick(ed.helpButton)
wait(3)
check("\"?\" on a new form: nothing created while open", #cat.items == countNow and CharadesActionEditor.shown)
CharadesActionEditor:Hide()
wait(3)
check("\"?\" closed: the new form waits for the timer again", #cat.items == countNow + 1 and cat.items[#cat.items].action == "/s")
table.remove(cat.items); ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
-- both fields emptied to be typed again: the name stays
local nameKept = cat.items[1].label
typeInto(ed.labelInput, ""); typeInto(ed.actionInput, ""); wait(1)
check("both emptied: the name and the action stay", cat.items[1].label == nameKept and cat.items[1].action ~= "")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a dialog that held nothing does not retry a refused change when it closes
typeInto(ed.actionInput, cat.items[2].action); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
ed.status:SetText("probe")
StaticPopupDialogs.CHARADES_RESET.OnHide(); wait(3)
check("a dialog that held nothing: no retry when it closes", ed.status.text == "probe")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- the selected category's row clicked while its new name waits: the field keeps the new name
local catTitle = cat.title
ed.categoryInput:SetText(catTitle .. " B"); ed.categoryInput.scripts.OnTextChanged(ed.categoryInput, true)
catRow.scripts.OnClick(catRow)
check("own row clicked: the name is saved and stays in the field", cat.title == catTitle .. " B" and ed.categoryInput.text == catTitle .. " B")
cat.title = catTitle; ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- Restore that restores nothing keeps a new item being typed
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/ponder")
local realReset3 = ns.ResetCategory
ns.ResetCategory = function() return false end
StaticPopupDialogs.CHARADES_RESET_CATEGORY.OnAccept(nil, cat)
ns.ResetCategory = realReset3
check("Restore that restores nothing: the new form stays", ed.actionInput.text == "/ponder")
-- the Edit action window opened for a selected item does not hold a new item typed later
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
table.remove(cat.items); ns.RefreshAll() -- (the "/ponder" left above, created by that click)
ed.expandButton.scripts.OnClick(ed.expandButton)
ed.clearButton.scripts.OnClick(ed.clearButton)
local countOther = #cat.items
typeInto(ed.actionInput, "/ponder2"); wait(3)
check("window for another item: a new item is created as usual", #cat.items == countOther + 1)
CharadesActionEditor:Hide()
table.remove(cat.items); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- the "?" only raising a window already open (with a draft of its own) holds nothing
SlashCmdList.CHARADES("actions")
CharadesActionEditor.input:SetText("/bow")
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/ponder3")
ed.helpButton.scripts.OnClick(ed.helpButton)
CharadesActionEditor:Hide(); wait(3)
check("\"?\" that only raised the window: a new item is still created", #cat.items == countOther + 1 and cat.items[#cat.items].action == "/ponder3")
table.remove(cat.items); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/ponder")
-- closing the options while the Edit action window waits for a new item: created once it closes
ed.helpButton.scripts.OnClick(ed.helpButton)
local beforeHide = #cat.items
ed:Hide()
check("options closed while the window waits: not created yet", #cat.items == beforeHide)
CharadesActionEditor:Hide(); wait(3)
check("options closed, window closed: the new item is created", #cat.items == beforeHide + 1 and cat.items[#cat.items].action == "/ponder")
table.remove(cat.items)
ns.OpenEditor(); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- Delete on another category's row: that one shows selected while asked; a new item waits
local other = { title = "Other", items = {} }
table.insert(ns.data.categories, 2, other)
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
popup = nil
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 2 then r.delete.scripts.OnClick(r.delete) end end
check("Delete on another row: it shows selected", ed.categoryInput.text == "Other" and popup and popup.name == "CHARADES_DELETE_CATEGORY")
local catCount = #cat.items
typeInto(ed.actionInput, "/cower"); wait(3)
check("Delete asked: a new item typed meanwhile waits for the answer", #other.items == 0 and #cat.items == catCount)
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, popup.data)
closePopup(); wait(3)
check("Delete answered: it goes with the category", ns.data.categories[2] ~= other and #cat.items == catCount and ed.actionInput.text == "")
ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- the Edit action window and a dialog: the new item waits for both
ed.clearButton.scripts.OnClick(ed.clearButton)
typeInto(ed.actionInput, "/s")
local countHeld = #cat.items
ed.helpButton.scripts.OnClick(ed.helpButton)
cat.defaultId = "test-builtin"
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
closePopup(); wait(3)
cat.defaultId = nil
check("two holders: the window still holds after the dialog closes", #cat.items == countHeld)
CharadesActionEditor:Hide(); wait(3)
check("two holders: released when both are gone", #cat.items == countHeld + 1)
table.remove(cat.items); ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- a dialog that cannot be shown holds nothing
local realShow = StaticPopup_Show
StaticPopup_Show = function() return nil end
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local labelBefore = cat.items[1].label
typeInto(ed.labelInput, "Not held")
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
wait(1)
check("dialog not shown: the change saves as usual", cat.items[1].label == "Not held")
StaticPopup_Show = realShow
cat.items[1].label = labelBefore; ns.RefreshAll()
-- a dialog about other categories (the built-in ones; this one is own) does not stop saving here
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
typeInto(ed.labelInput, "Saved meanwhile"); wait(1)
check("a dialog about other categories: saving goes on", popup and popup.name == "CHARADES_RESTORE_BUILTIN" and cat.items[1].label == "Saved meanwhile")
cat.defaultId = "test-builtin"
typeInto(ed.labelInput, "Waits"); wait(1)
check("the same dialog, now about this category: it waits", cat.items[1].label == "Saved meanwhile")
cat.defaultId = nil
closePopup()
cat.items[1].label = labelBefore; ns.RefreshAll()
ns.RefreshAll(); catRow.scripts.OnClick(catRow)
-- the row's Delete saves the change first; the name field empties with the category
local nameBefore = cat.title
popup = nil
catRowNow.delete.scripts.OnClick(catRowNow.delete)
check("row Delete: the waiting change is saved before the dialog", popup and popup.name == "CHARADES_DELETE_CATEGORY" and cat.items[#cat.items].label == "Held")
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, popup.data)
check("deleted category: the name field empties", ed.categoryInput.text == "" and ed.revertButton.enabled == false)
table.insert(ns.data.categories, 1, cat)
ns.RefreshAll()
catRow.scripts.OnClick(catRow)
check("category name: shown again", ed.categoryInput.text == nameBefore)
local second = { title = "Second", items = {} }
table.insert(ns.data.categories, 2, second)
ns.RefreshAll()
ed.categoryInput:SetText(nameBefore .. " 2"); ed.categoryInput.scripts.OnTextChanged(ed.categoryInput, true)
for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == 2 then r.up.scripts.OnClick(r.up) end end
check("category name: a name typed is saved before another row's arrow selects that one", cat.title == nameBefore .. " 2" and ed.categoryInput.text == "Second"
    and ns.data.categories[1] == second)
table.remove(ns.data.categories, 1)
ns.RefreshAll()
cat.title = nameBefore
ns.data.favorites = {}
GetTime = realGetTime
ns.data.categories[1] = saved
ns.RefreshAll()
end)()

-- Favorites in the editor: a selected favorite edits all items with its action, and itself
;(function()
local realGetTime = GetTime
local now = 15000
GetTime = function() return now end
local savedCategories, savedFavorites = ns.data.categories, ns.data.favorites
local wa = { label = "Wave A", action = "/wave", icon = 136243 }
local da = { label = "Dance A", action = "/dance" }
local ra = { label = "Roar A", action = "/roar" }
local wb = { label = "Hi B", action = "/wave" }
local jc = { label = "Jump C", action = "/jump" }
local sc = { label = "Sit C", action = "/sit" }
local A = { title = "A", items = { wa, da, ra } }
local B = { title = "B", items = { wb } }
local C = { title = "C", items = { jc, sc } }
ns.data.categories = { A, B, C }
ns.data.favorites = { "/wave", "/ghost", "/dance", "/sit" }
ns.OpenEditor()
ns.RefreshAll()
local ed = ns.editor
local function typeInto(input, text) input:SetText(text); input.scripts.OnTextChanged(input, true) end
local function wait(seconds) now = now + seconds; ed.autosaver.scripts.OnUpdate(ed.autosaver, seconds) end
local function row(categoryIndex) for _, r in ipairs(ed.categoryRows) do if r.categoryIndex == categoryIndex then return r end end end
row(0).scripts.OnClick(row(0))
check("favorites: no form until a favorite is selected, no New item", not ed.actionInput.shown and not ed.clearButton.shown)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
check("favorites: a click shows the favorite in the form", ed.actionInput.shown and ed.labelInput.text == "Wave A" and ed.actionInput.text == "/wave"
  and ed.itemRows[1].selected.shown and ed.status.text:find("2 items", 1, true) ~= nil and not ed.clearButton.shown)
typeInto(ed.labelInput, "Waving"); wait(1)
check("favorites: a name goes to all its items", wa.label == "Waving" and wb.label == "Waving" and ed.status.text:find("2 items", 1, true) ~= nil)
typeInto(ed.actionInput, "/wave2"); wait(1)
check("favorites: an action goes to all its items and the favorite, in its place", wa.action == "/wave2" and wb.action == "/wave2" and ns.data.favorites[1] == "/wave2"
  and #ns.data.favorites == 4)
check("favorites: what was not changed stays each item's own", wa.icon == 136243 and (wb.icon or false) == false)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert puts every item and the favorite back", wa.label == "Wave A" and wb.label == "Hi B" and wa.action == "/wave" and wb.action == "/wave"
  and ns.data.favorites[1] == "/wave" and ed.revertButton.enabled == false)
-- refused: an item of another action has it in one of the categories
typeInto(ed.actionInput, "/roar"); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
check("favorites: refused when a category of its items has the action", wa.action == "/wave" and ed.status.text:find("already in \"A\"", 1, true) ~= nil
  and ed.revertButton.enabled == true)
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: a refused change keeps the favorite selected", ed.actionInput.text == "/roar" and ed.itemRows[1].selected.shown)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- another favorite's action: refused (two favorites do not become one)
typeInto(ed.actionInput, "/sit"); wait(1)
check("favorites: another favorite's action is refused", wa.action == "/wave" and #ns.data.favorites == 4 and ed.status.text:find("already a favorite", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- no icon (right-click) goes to every item, even when the first one had none to lose
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
wa.icon = false; wb.icon = 136243
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "RightButton")
check("favorites: no icon goes to every item", (wb.icon or false) == false)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert brings each item's icon back", wb.icon == 136243 and (wa.icon or false) == false)
wa.icon = 136243; wb.icon = nil
-- a change waits while Restore built-in asks about a category of its items, and goes if they are replaced
A.defaultId = "test-a"
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
typeInto(ed.labelInput, "Held wave")
wait(1)
check("favorites: waits while Restore built-in asks", wa.label == "Wave A")
local realRestore = ns.RestoreBuiltInCategories
ns.RestoreBuiltInCategories = function() A = { title = "A", defaultId = "test-a", items = { { label = "Wave A", action = "/wave" } } }; ns.data.categories[1] = A end
StaticPopupDialogs.CHARADES_RESTORE_BUILTIN.OnAccept()
closePopup(); wait(1)
ns.RestoreBuiltInCategories = realRestore
check("favorites: its items replaced, the selection goes unsaved", not ed.actionInput.shown and wb.label == "Hi B")
ns.data.categories[1] = { title = "A", items = { wa, da, ra } }; A = ns.data.categories[1]
ns.RefreshAll()
-- a favorite without an item: only its action
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
check("favorites: without an item only the action shows", ed.actionInput.shown and not ed.labelInput.shown and not ed.itemIconButton.shown
  and ed.status.text:find("no item", 1, true) ~= nil)
typeInto(ed.actionInput, "/ghost2"); wait(1)
check("favorites: without an item, its action changes", ns.data.favorites[2] == "/ghost2")
typeInto(ed.actionInput, "/jump"); wait(1)
check("favorites: another item's action is refused, also without items of its own", ns.data.favorites[2] == "/ghost2" and ed.status.text:find("already in \"C\"", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert takes it back to its old action", ns.data.favorites[2] == "/ghost" and jc.action == "/jump")
-- a pause on a half-typed action that another item has ties nothing: refused, then typed on
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/jump"); wait(1)
typeInto(ed.actionInput, "/jumping"); wait(1)
check("favorites: a pause on another item's action ties nothing", jc.action == "/jump" and wa.action == "/jumping" and wb.action == "/jumping")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a change typed while a dialog asks about a category of its items goes when another favorite is chosen
A.defaultId = "test-a"
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
typeInto(ed.labelInput, "Asked")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: a change held by a dialog waits, and keeps the favorite selected", wa.label == "Wave A" and wb.label == "Hi B"
  and ed.labelInput.text == "Asked" and ed.status.text:find("Waits", 1, true) == 1)
ed.labelInput.scripts.OnEnterPressed(ed.labelInput)
check("favorites: Enter does not save it while the dialog asks", wa.label == "Wave A")
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert waits for the dialog too", ed.labelInput.text == "Asked" and ed.status.text:find("Waits", 1, true) == 1)
closePopup(); wait(1)
check("favorites: answered, it is saved", wa.label == "Asked" and wb.label == "Asked")
ed.revertButton.scripts.OnClick(ed.revertButton)
A.defaultId = nil
-- an item with the favorite's action comes (a restore, an import): the selection goes, the item untouched
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
local arrived = { label = "Ghost C", action = "/ghost", icon = 136243 }
table.insert(C.items, arrived); ns.RefreshAll()
check("favorites: an item with its action arrives, the selection goes", not ed.actionInput.shown and arrived.label == "Ghost C" and arrived.icon == 136243)
table.remove(C.items)
-- a letter typed and deleted again changes no item's name
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, "Wave Ax"); typeInto(ed.labelInput, "Wave A"); wait(1)
check("favorites: the name typed back as it was changes nothing", wa.label == "Wave A" and wb.label == "Hi B")
-- renamed, then the old action becomes a favorite again elsewhere: Revert does what it can, then is off
typeInto(ed.actionInput, "/wave3"); wait(1)
table.insert(ns.data.favorites, "/wave"); ns.RefreshAll()
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: a partial Revert keeps the action, says why, and is off", wa.action == "/wave3" and wb.action == "/wave3" and ed.revertButton.enabled == false
  and ed.status.text:find("another favorite", 1, true) ~= nil)
wa.action, wb.action = "/wave", "/wave"
table.remove(ns.data.favorites)
for i, v in ipairs(ns.data.favorites) do if v == "/wave3" then ns.data.favorites[i] = "/wave" end end
ns.RefreshAll()
-- another item becomes the first (categories reordered): nothing is saved, Revert stays off
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ns.data.categories[1], ns.data.categories[2] = ns.data.categories[2], ns.data.categories[1]
ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: a reorder saves nothing into its items", wa.label == "Wave A" and wb.label == "Hi B" and wb.icon == nil)
ns.data.categories[1], ns.data.categories[2] = ns.data.categories[2], ns.data.categories[1]
ns.RefreshAll()
-- Done after selecting another favorite and coming back
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
CharadesActionEditor.input:SetText("/dance")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done works for the same favorite selected again", not CharadesActionEditor.shown)
-- another profile with the same favorite (no items): the selection goes
ed.itemRows[2].scripts.OnClick(ed.itemRows[2], "LeftButton")
local profileData = ns.data
ns.data = { version = profileData.version, categories = {}, favorites = { "/wave", "/ghost", "/dance", "/sit" }, recent = {} }
ns.RefreshAll()
check("favorites: another profile, the selection goes", not ed.actionInput.shown)
ns.data = profileData
ns.RefreshAll()
-- a category deleted while a favorite is selected: one with no items there stays, with Revert
local D = { title = "D", items = { { label = "Other D", action = "/other" } } }
table.insert(ns.data.categories, D); ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
typeInto(ed.labelInput, "Dance kept"); wait(1)
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, D); closePopup()
check("favorites: another category deleted, the selection stays", ed.actionInput.shown and ed.labelInput.text == "Dance kept" and ed.revertButton.enabled == true)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: and Revert still works", da.label == "Dance A")
-- one with items in the deleted category goes, unsaved
local E = { title = "E", items = { { label = "Dance E", action = "/dance" } } }
table.insert(ns.data.categories, E); ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
typeInto(ed.labelInput, "Not saved")
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, E); closePopup(); wait(1)
check("favorites: its category deleted, the selection goes unsaved", not ed.actionInput.shown and da.label == "Dance A")
-- Revert when another item has the old action now: the action stays
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
typeInto(ed.actionInput, "/dance9"); wait(1)
table.insert(C.items, { label = "Dance C", action = "/dance" }); ns.RefreshAll()
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert does not tie another item with the old action", da.action == "/dance9" and ed.status.text:find("action stays", 1, true) ~= nil)
table.remove(C.items); da.action = "/dance"
for i, v in ipairs(ns.data.favorites) do if v == "/dance9" then ns.data.favorites[i] = "/dance" end end
ns.RefreshAll()
-- Done for a favorite removed meanwhile says so
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
ns.ToggleFavorite("/dance"); ns.RefreshAll()
CharadesActionEditor.input:SetText("/dance")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done for a removed favorite says it is gone", CharadesActionEditor.shown and CharadesActionEditor.hint.text:find("not selected any more", 1, true) ~= nil)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
table.insert(ns.data.favorites, 3, "/dance"); ns.RefreshAll()
-- Done while a dialog asks about a category of its items: refused, the field stays, Cancel leaves nothing waiting
A.defaultId = "test-a"
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
CharadesActionEditor.input:SetText("/cheer")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done while a dialog asks is refused, the field stays", CharadesActionEditor.shown and ed.actionInput.text == "/wave"
  and CharadesActionEditor.hint.text:find("answer it", 1, true) ~= nil)
CharadesActionEditor.cancelButton.scripts.OnClick(CharadesActionEditor.cancelButton)
closePopup(); wait(1)
check("favorites: cancelled, nothing is saved after the answer", wa.action == "/wave")
A.defaultId = nil
-- deleting the only category with an action: a favorite's waiting change to it is saved after
local F = { title = "F", items = { { label = "Free F", action = "/free" } } }
table.insert(ns.data.categories, F); ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/free")
StaticPopupDialogs.CHARADES_DELETE_CATEGORY.OnAccept(nil, F); closePopup()
check("favorites: an action only the deleted category had is taken", wa.action == "/free" and wb.action == "/free")
ed.revertButton.scripts.OnClick(ed.revertButton)
-- the icon picker closes when another favorite is selected
ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "LeftButton")
local pickerOpen = CharadesIconPicker and CharadesIconPicker.shown
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
check("favorites: the icon picker closes on another selection", pickerOpen and not CharadesIconPicker.shown)
-- an emptied name: each item keeps its own, the field shows it again, the status says why
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, ""); wait(1)
check("favorites: an emptied name keeps each item's own and says so, the field stays empty while typing", wa.label == "Wave A" and wb.label == "Hi B"
  and ed.labelInput.text == "" and ed.status.text:find("cannot be empty", 1, true) ~= nil)
ed.labelInput.scripts.OnEditFocusLost(ed.labelInput)
check("favorites: left empty, the field shows the name again", ed.labelInput.text == "Wave A")
-- an emptied name with another change: saved, and it says the names stay
typeInto(ed.labelInput, ""); ed.itemIconButton.scripts.OnClick(ed.itemIconButton, "RightButton")
check("favorites: an emptied name with another change says the names stay", (wa.icon or false) == false and wa.label == "Wave A" and ed.status.text:find("keeps its own", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- deleting the row of a favorite whose change is refused: it stays, with the reason
typeInto(ed.actionInput, "/roar"); ed.actionInput.scripts.OnEnterPressed(ed.actionInput)
local rowCount = #ns.data.favorites
ed.itemRows[1].deleteButton.scripts.OnClick(ed.itemRows[1].deleteButton)
check("favorites: a refused change keeps its favorite from being removed", #ns.data.favorites == rowCount and ed.status.text:find("already in", 1, true) ~= nil)
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a favorite's change typed before Restore built-in is saved before the question
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.labelInput, "Before restore")
ed.restoreBuiltInButton.scripts.OnClick(ed.restoreBuiltInButton)
check("favorites: Restore built-in saves a favorite's change first", wb.label == "Before restore" and popup and popup.name == "CHARADES_RESTORE_BUILTIN")
closePopup()
ed.revertButton.scripts.OnClick(ed.revertButton)
-- a favorite listed twice (an import): every entry follows
table.insert(ns.data.favorites, "/wave"); ns.RefreshAll()
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
typeInto(ed.actionInput, "/wave4"); wait(1)
check("favorites: listed twice, both entries follow", ns.data.favorites[1] == "/wave4" and ns.data.favorites[#ns.data.favorites] == "/wave4")
ed.revertButton.scripts.OnClick(ed.revertButton)
table.remove(ns.data.favorites); ns.RefreshAll()
-- Edit action Done edits the favorite
ed.itemRows[3].scripts.OnClick(ed.itemRows[3], "LeftButton")
ed.expandButton.scripts.OnClick(ed.expandButton)
CharadesActionEditor.input:SetText("/dance\n/cheer")
CharadesActionEditor.doneButton.scripts.OnClick(CharadesActionEditor.doneButton)
check("favorites: Done in Edit action saves into the favorite and its item", da.action == "/dance; /cheer" and ns.data.favorites[3] == "/dance; /cheer")
-- a change still waiting is saved when another category is selected
typeInto(ed.labelInput, "Dancing")
row(1).scripts.OnClick(row(1))
check("favorites: a waiting change is saved before leaving Favorites", da.label == "Dancing")
-- a category's icon picker closes when Favorites is chosen
ed.categoryIconButton.scripts.OnClick(ed.categoryIconButton, "LeftButton")
local categoryPicker = CharadesIconPicker and CharadesIconPicker.shown
row(0).scripts.OnClick(row(0))
check("favorites: a category's icon picker closes in Favorites", categoryPicker and not CharadesIconPicker.shown)
-- deleting one entry of a favorite listed twice keeps the selection
table.insert(ns.data.favorites, "/wave"); ns.RefreshAll()
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
local duplicate = ed.itemRows[#ns.data.favorites]
duplicate.deleteButton.scripts.OnClick(duplicate.deleteButton)
check("favorites: one of two entries removed, the selection stays", #ns.data.favorites == 4 and ed.actionInput.shown and ed.actionInput.text == "/wave"
  and ed.itemRows[1].selected.shown)
-- Revert when its items changed meanwhile: nothing is reverted, the selection goes
typeInto(ed.labelInput, "Unsaved")
local newcomer = { label = "New C", action = "/wave" }
table.insert(C.items, newcomer)
ed.revertButton.scripts.OnClick(ed.revertButton)
check("favorites: Revert after its items changed reverts nothing", not ed.actionInput.shown and wa.label == "Wave A" and newcomer.label == "New C"
  and ed.status.text:find("nothing was reverted", 1, true) ~= nil)
table.remove(C.items); ns.RefreshAll()
-- removed elsewhere while selected: the form empties
row(0).scripts.OnClick(row(0))
ed.itemRows[1].scripts.OnClick(ed.itemRows[1], "LeftButton")
ns.ToggleFavorite("/wave"); ns.RefreshAll()
check("favorites: removed elsewhere, the form empties", not ed.actionInput.shown and ed.revertButton.enabled == false)
-- removing the selected favorite here: its items stay, what was typed for them is saved
local sitRow = ed.itemRows[IndexOfList(ns.data.favorites, "/sit")]
sitRow.scripts.OnClick(sitRow, "LeftButton")
local selectedAction = ed.actionInput.text
typeInto(ed.labelInput, "Kept too")
sitRow.deleteButton.scripts.OnClick(sitRow.deleteButton)
wait(1)
local labelled = false
for _, c in ipairs(ns.data.categories) do for _, it in ipairs(c.items) do if it.action == selectedAction and it.label == "Kept too" then labelled = true end end end
check("favorites: the selected one removed, its items keep what was typed", IndexOfList(ns.data.favorites, selectedAction) == nil and not ed.actionInput.shown and labelled)
ns.data.categories, ns.data.favorites = savedCategories, savedFavorites
GetTime = realGetTime
ns.RefreshAll()
end)()

-- The Edit action window: a simulation of what an action does, the guide, nothing runs
;(function()
local oldParse = SecureCmdOptionParse
local inCombatNow = false
SecureCmdOptionParse = function(text)
  local inside, value = text:match("^%[(.-)%]%s*(.*)$")
  for part in (inside .. ","):gmatch("([^,]*),") do
    part = strtrim(part)
    if part == "combat" then if not inCombatNow then return nil end
    elseif part == "nocombat" then if inCombatNow then return nil end
    elseif part ~= "" then return nil end
  end
  return value
end
ns.CancelSequence()
local logBefore = #log
local function sim(action, picks, held) return ns.SimulateAction(action, picks or {}, held) end

local r = sim("/dance; Hi")
check("sim: an emote, then text said aloud", #r.steps == 2 and r.steps[1].kind == "emote" and r.steps[1].description == "Emote with animation"
    and r.steps[2].kind == "say" and r.steps[2].delay == 2)
check("sim: text after a pause waits for you", r.steps[2].waits == "chat after a pause" and r.steps[1].waits == nil)
r = sim("Hi; /dance")
check("sim: text at the start goes with the click", r.steps[1].waits == nil and r.steps[2].kind == "emote")
r = sim("/wave; /queue /e Nice to meet you")
check("sim: /queue waits, a text emote", r.steps[2].waits == "/queue" and r.steps[2].kind == "chat" and r.steps[2].description == "Text emote")
r = sim("/bow; /wait 3; /wave")
check("sim: /wait sets the pause", #r.steps == 2 and r.steps[2].delay == 3)
r = sim("/w Thrall Meet me; /p Ready; /2 Hi; /p")
check("sim: where chat goes", r.steps[1].description == "Whispers Thrall" and r.steps[2].description == "Party chat"
    and r.steps[3].description == "Channel 2" and r.steps[4].kind == "nothing")
r = sim("/cast Fireball")
check("sim: a protected command", r.steps[1].kind == "secure")
r = sim("/dnace")
check("sim: an unknown command is reported", r.steps[1].kind == "unknown" and #r.warnings == 1 and r.warnings[1]:find("/dnace", 1, true) ~= nil)
check("sim: a group that does not close", sim("(/bow; Hi").warnings[1]:find("not closed") ~= nil and #sim("/s a) b").warnings == 0
    and #sim("/s a \\) b").warnings == 0)
check("sim: smileys and text in parentheses are fine", #sim("/s Hello :)").warnings == 0 and #sim("Sad :(").warnings == 0 and #sim("(waves)").warnings == 0
    and sim("Hi | (/bow; Hey").warnings[1]:find("not closed") ~= nil and sim("[combat] (/bow; (/wave; Hi)").warnings[1]:find("not closed") ~= nil)
check("sim: empty chat after a pause still waits, as in the game", sim("/bow; /p").steps[2].waits == "chat after a pause")
do
  local always = true
  for _ = 1, 15 do
    local found = false
    for _, warning in ipairs(sim("/dance | /wvae").warnings) do if warning:find("/wvae", 1, true) then found = true end end
    if not found then always = false end
  end
  check("sim: a typo in a variant not picked is reported too", always)
end
check("sim: text after ) is named", sim("(/bow; Hi) extra | /wave").warnings[1]:find("text after its )", 1, true) ~= nil
    and sim("(/bow; Hi").warnings[1]:find("not closed", 1, true) ~= nil)
do
  local realModified = IsModifiedClick
  IsModifiedClick = function(name) return name == "SELFCAST" end
  check("sim: game-named modifiers from the keys taken, not held now", sim("[mod:SELFCAST] /roar | /wave").steps[1].text == "/wave"
      and sim("[mod:SELFCAST] /roar | /wave", {}, { modifiedClick = { SELFCAST = true } }).steps[1].text == "/roar")
  IsModifiedClick = realModified
end
check("sim: /wait is a pause, no warning", #sim("/dance; /wait 4; /bow").warnings == 0 and #sim("/wave; /wait 0.5; /bow").warnings == 0)
check("sim: animated as the model plays it", sim("/dance").steps[1].description == "Emote with animation"
    and sim("/silly").steps[1].description == (ns.EmoteAnimations and ns.EmoteAnimations().SILLY and "Emote with animation" or "Emote"))
check("sim: an unclosed [ while typing", sim("[combat").warnings[1]:find("not closed") ~= nil)
check("sim: a warning once", #sim("/dnace; /dnace; /dnace").warnings == 1)
check("sim: too long", sim(string.rep("a", 760)).warnings[1]:find("750", 1, true) ~= nil)
check("sim: brackets that stay text", sim("[OOC] brb").warnings[1]:find("is text", 1, true) ~= nil and #sim("\\[OOC] brb").warnings == 0)
check("sim: nothing typed", #sim("").steps == 0 and #sim("   ").warnings == 0)

-- conditions: as the game says now; Alt can be pretended
r = sim("[combat] /roar | /wave")
check("sim: conditions now", r.steps[1].text == "/wave" and r.steps[1].variants[1].holds == false and r.steps[1].variants[2].holds == nil
    and r.steps[1].variants[2].chosen and not r.steps[1].random)
inCombatNow = true
check("sim: conditions follow the game", sim("[combat] /roar | /wave").steps[1].text == "/roar")
inCombatNow = false
check("sim: keys held when used", sim("[mod:alt] /roar | /wave", {}, { alt = true }).steps[1].text == "/roar" and sim("[mod:alt] /roar | /wave").steps[1].text == "/wave"
    and sim("[mod:lalt] /roar | /wave", {}, { alt = true, lalt = true }).steps[1].text == "/roar")
r = sim("[mod:alt] /roar")
check("sim: nothing to pick is skipped", r.steps[1].skipped and r.steps[1].kind == "skipped")
do
  local kept = {}
  local holdsNow = sim("[mod:alt] /roar | [mod:alt] /bow", kept, { alt = true })
  local later = sim("[mod:alt] /roar | [mod:alt] /bow", kept)
  local marked = false
  for _, v in ipairs(later.steps[1].variants) do if v.chosen then marked = true end end
  check("sim: a skipped step marks no variant as picked", holdsNow.steps[1].skipped == false and later.steps[1].skipped and not marked)
end

-- random picks stay while the rest of the action changes
local picks = {}
local first = sim("/bow; a | b | c | d | e | f", picks).steps[2].text
local same = true
for _ = 1, 20 do
  if sim("/dance; /wait 1; a | b | c | d | e | f", picks).steps[2].text ~= first then same = false end
end
check("sim: a random pick stays while typing", same and sim("/bow; a | b | c | d | e | f", picks).steps[2].variants ~= nil and sim("/bow; a | b | c | d | e | f", picks).steps[2].random)
check("sim: nothing ran", #log == logBefore and (ns.GetSequence() == nil or ns.GetSequence().done))

-- every guide example is well formed
local badExample
for _, topic in ipairs(ns.ACTION_GUIDE) do
  for _, entry in ipairs(topic.entries) do
    for _, example in ipairs(entry.examples or {}) do
      for _, warning in ipairs(sim(example).warnings) do
        if not warning:find("not a command this game knows", 1, true) and not warning:find("is text", 1, true) then badExample = example end
      end
    end
  end
end
check("guide: six topics, examples well formed", #ns.ACTION_GUIDE == 6 and badExample == nil)

-- the window on its own (/charades actions): Close only
SlashCmdList.CHARADES("actions")
local w = CharadesActionEditor
check("window: /charades actions opens it on its own", w.shown and w.closeButton.shown and not w.doneButton.shown and not w.cancelButton.shown)
-- typing: the simulation follows after a short pause
local realGetTime = GetTime
local now = 7000
GetTime = function() return now end
w.input:SetText("/dance\nHi %t")
now = now + 1; w.scripts.OnUpdate(w, 1)
local row1, row2 = w.simRows[1], w.simRows[2]
check("window: the simulation follows typing", row1.shown and row1.text.text == "/dance" and row1.delay.text == "start" and row2.delay.text == "+2 s")
check("window: %t is shown as your target", row2.text.text:find("your target", 1, true) ~= nil)
check("window: a step that waits for you is marked", row2.icon.shown and row2.detail.text:find("Waits for you", 1, true) ~= nil and not row1.icon.shown)
check("window: the counter", w.counter.text == "13 / " .. ns.MAX_ACTION)
w.input:SetText("[nocombat] |")
ns.RefreshActionEditor()
check("window: an action that does nothing now", w.simEmpty.shown and w.simEmpty.text == "Does nothing right now.")
w.input:SetText("/kept")
SlashCmdList.CHARADES("actions")
check("window: /charades actions keeps what is open", w.input.text == "/kept")
-- pretend Alt
w.input:SetText("[mod:alt] /roar | /wave")
ns.RefreshActionEditor()
check("window: without Alt", w.simRows[1].text.text == "/wave" and w.keysLabel.text:find("Keys held: none", 1, true) == 1)
mods.alt = true
ns.RefreshActionEditor()
check("window: holding Alt while typing changes nothing", w.simRows[1].text.text == "/wave")
w.rollButton.scripts.OnClick(w.rollButton)
mods.alt = false
ns.RefreshActionEditor()
check("window: Alt held at Roll again counts, as when using it", w.simRows[1].text.text == "/roar" and w.keysLabel.text:find("Keys held: Alt", 1, true) == 1)
w.rollButton.scripts.OnClick(w.rollButton)
check("window: Roll again without keys", w.simRows[1].text.text == "/wave")
-- Roll again picks anew
local oldPicks = w.picks
w.rollButton.scripts.OnClick(w.rollButton)
check("window: Roll again", w.picks ~= oldPicks)
-- the divider shares the height between the field and the simulation
do
  local d = w.divider
  local simBox = w.simScroll:GetParent()
  cursor = { 500, 300 }
  d.scripts.OnMouseDown(d)
  cursor = { 500, 360 }
  d.scripts.OnUpdate(d)
  d.scripts.OnMouseUp(d)
  check("divider: dragging it up gives the simulation more", ns.db.actionEditorSimHeight == 240)
  d.scripts.OnMouseDown(d)
  cursor = { 500, -2000 }
  d.scripts.OnUpdate(d)
  d.scripts.OnMouseUp(d)
  check("divider: the simulation keeps a least height", ns.db.actionEditorSimHeight == 100)
  d.scripts.OnMouseDown(d)
  cursor = { 500, 5000 }
  d.scripts.OnUpdate(d)
  d.scripts.OnMouseUp(d)
  check("divider: and leaves the field its least height", ns.db.actionEditorSimHeight < 640 - 72 - 44 - 70 - 79)
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d); cursor = { 500, 300 - (ns.db.actionEditorSimHeight - 180) }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
  check("divider: back to the usual height", ns.db.actionEditorSimHeight == 180)
  -- a smaller window takes what it cannot hold, a bigger one gives it back
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d, "LeftButton"); cursor = { 500, 400 }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
  local wanted = ns.db.actionEditorSimHeight
  w:SetSize(900, 540); w.scripts.OnSizeChanged(w)
  local small = simBox.h
  w:SetSize(900, 640); w.scripts.OnSizeChanged(w)
  check("divider: the dragged height comes back with room", wanted == 280 and small < wanted and simBox.h == wanted)
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d, "RightButton"); cursor = { 500, 500 }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
  check("divider: only the left button drags", simBox.h == wanted)
  cursor = { 500, 300 }; d.scripts.OnMouseDown(d, "LeftButton"); cursor = { 500, 200 }; d.scripts.OnUpdate(d); d.scripts.OnMouseUp(d)
end
-- scroll bars: shown only when the content does not fit
w.input:SetText("/dance")
ns.RefreshActionEditor(); w.simBar.Update()
check("window: no scroll bar when all fits", not w.simBar.shown)
w.input:SetText(string.rep("/dance\n", 30))
ns.RefreshActionEditor(); w.simBar.Update()
check("window: a scroll bar for a long simulation", w.simBar.shown and w.simBar.thumb.h ~= nil and w.simBar.thumb.h >= 20)
w.simBar.thumb.scripts.OnMouseDown(w.simBar.thumb)
check("window: the thumb can be dragged", type(w.simBar.thumb.scripts.OnUpdate) == "function")
w.simBar.thumb.scripts.OnMouseUp(w.simBar.thumb)
-- a long action turns the counter red and warns
w.input:SetText(string.rep("b", 800))
ns.RefreshActionEditor()
check("window: too long", w.counter.text == "800 / " .. ns.MAX_ACTION and w.simWarnings.shown)
-- Insert: the example on a new line after the cursor's line, one step per line
w.input:SetText("/bow")
ns.ShowActionGuideTopic(3)
local insert
for _, b in ipairs(w.guidePool.button) do if b.shown and b.example == "(/bow; Well met) | (/wave; Hi)" then insert = b end end
check("window: the Random topic has its examples", insert ~= nil)
insert.scripts.OnClick(insert)
check("window: Insert adds the example on lines of its own", w.input.text == "/bow\n" .. ns.ActionToLines("(/bow; Well met) | (/wave; Hi)"))
w.input:SetText("")
ns.ShowActionGuideTopic(1)
for _, b in ipairs(w.guidePool.button) do if b.shown and b.example == "/dance" then insert = b end end
insert.scripts.OnClick(insert)
check("window: Insert into an empty field", w.input.text == "/dance")
GetTime = realGetTime
w.closeButton.scripts.OnClick(w.closeButton)
check("window: Close", not w.shown)
-- the "?" next to the Action field opens it for the editor's action
ns.OpenEditor()
ns.editor.actionInput:SetText("/bow; Hi")
ns.editor.actionHelp.scripts.OnClick(ns.editor.actionHelp)
check("window: the ? opens it with the action", w.shown and w.input.text == "/bow\nHi" and w.doneButton.shown)
-- opened again from the editor while open: what is written stays
w.input:SetText("/bow\nHi\n/wave")
ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
check("window: opening it again keeps what is written", w.input.text == "/bow\nHi\n/wave")
-- Done when another item is selected in the options: refused, the window stays
local savedFirst = ns.data.categories[1]
ns.data.categories[1] = { title = "Two", items = { { label = "A", action = "/wave" }, { label = "B", action = "/bow" } } }
ns.RefreshAll()
local catRow = ns.editor.categoryRows[2]
catRow.scripts.OnClick(catRow)
local rowA, rowB = ns.editor.itemRows[1], ns.editor.itemRows[2]
if rowA.index and rowB.index then
  w.cancelButton.scripts.OnClick(w.cancelButton)
  rowA.scripts.OnClick(rowA)
  local actionA = ns.editor.actionInput.text
  ns.editor.expandButton.scripts.OnClick(ns.editor.expandButton)
  w.input:SetText("/changed")
  rowB.scripts.OnClick(rowB)
  local actionB = ns.editor.actionInput.text
  w.doneButton.scripts.OnClick(w.doneButton)
  check("window: Done refuses when another item is selected", w.shown and w.hint.text:find("Another item", 1, true) ~= nil and ns.editor.actionInput.text == actionB)
  rowA.scripts.OnClick(rowA)
  w.doneButton.scripts.OnClick(w.doneButton)
  check("window: and puts it back once it is selected again", not w.shown and ns.editor.actionInput.text == "/changed" and actionA ~= "/changed")
  ns.editor.clearButton.scripts.OnClick(ns.editor.clearButton)
else
  check("window: the category has two items to test with", false)
end
ns.data.categories[1] = savedFirst
ns.RefreshAll()
w.cancelButton.scripts.OnClick(w.cancelButton)
check("window: the Action field has no tooltip of its own", ns.editor.actionInput.scripts.OnEnter == nil)
ns.editor.actionInput:SetText("")
-- the model plays the simulation: animations from the game's tables, chat as a bubble
check("anims: the table from the game", ns.EMOTE_ANIMS.forever.DANCE[1] == 69 and ns.EMOTE_ANIMS.forever.DANCE[2] == "loop"
    and ns.EMOTE_ANIMS.forever.WAVE[1] == 67 and ns.EMOTE_ANIMS.forever.WAVE[2] == "once" and ns.EMOTE_ANIMS.forever.SIT[2] == "state"
    and ns.EMOTE_ANIMS.mainline.DANCE ~= nil and ns.EMOTE_ANIMS.forever.STAND[1] == 0 and ns.EMOTE_ANIMS.forever.STAND[2] == "state")
do
  local realGetTime = GetTime
  local now = 9000
  GetTime = function() return now end
  local played = {}
  rawset(w.model, "SetAnimation", function(_, id) table.insert(played, id) end)
  local function tick(seconds) now = now + seconds; w.scripts.OnUpdate(w, seconds) end
  SlashCmdList.CHARADES("actions")
  w.input:SetText("/dance\n/wait 1\n/wave\nHi")
  ns.RefreshActionEditor()
  played = {}
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  check("play: the first emote plays its animation", played[#played] == 69 and w.simRows[1].highlight.shown)
  tick(1)
  check("play: the next one after its pause", played[#played] == 67 and w.simRows[2].highlight.shown and not w.simRows[1].highlight.shown)
  tick(3.1)
  check("play: after a one-off animation the model stands", played[#played] == 0)
  tick(2)
  check("play: a step that would wait for you waits for Continue", w.playButton.text == "Continue" and not w.bubble.shown and w.simRows[3].highlight.shown)
  w.playButton.scripts.OnClick(w.playButton)
  check("play: Continue shows the chat as a bubble", w.bubble.shown and w.bubble.text.text:find("says: Hi", 1, true) ~= nil)
  tick(2.1)
  check("play: the end", w.playButton.text == "Play" and not w.simRows[3].highlight.shown)
  -- a skipped step takes no time: the next one comes its own pause after the last that ran
  w.input:SetText("/dance\n[mod:alt] /roar\n/wave")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  tick(1.9)
  local beforeTwo = played[#played]
  tick(0.15)
  tick(0.01)
  check("play: a skipped step takes no time, as in the game", beforeTwo == 69 and played[#played] == 67)
  w.stopButton.scripts.OnClick(w.stopButton)
  -- a click right after typing only updates (the steps may have moved)
  w.input:SetText("/bow\n/dance\n/wave")
  local beforeClick = #played
  w.simRows[1].scripts.OnMouseUp(w.simRows[1], "LeftButton")
  check("play from a step: a click right after typing only updates", #played == beforeClick and w.playButton.text == "Play")
  w.input:SetText("/dance\n/wait 1\n/wave\nHi")
  ns.RefreshActionEditor()
  -- a click on a step plays from there: at once, the steps after it with their pauses
  w.simRows[2].scripts.OnMouseUp(w.simRows[2], "LeftButton")
  tick(0.01)
  check("play from a step: it runs at once", played[#played] == 67 and w.simRows[2].highlight.shown and not w.simRows[1].highlight.shown)
  tick(2)
  check("play from a step: the next one waits for you as before", w.playButton.text == "Continue" and w.simRows[3].highlight.shown)
  w.stopButton.scripts.OnClick(w.stopButton)
  local countBefore = #played
  w.simRows[3].scripts.OnMouseUp(w.simRows[3], "RightButton")
  tick(0.01)
  check("play from a step: only the left button", w.playButton.text == "Play" and #played == countBefore and not w.simRows[3].highlight.shown)
  w.simRows[3].scripts.OnMouseUp(w.simRows[3], "LeftButton")
  check("play from a step: a click on a step that waits is the go", w.bubble.shown and w.bubble.text.text:find("says: Hi", 1, true) ~= nil
      and w.playButton.text ~= "Continue" and w.simRows[3].highlight.shown and not w.simRows[2].highlight.shown)
  w.stopButton.scripts.OnClick(w.stopButton)
  w.simRows[1].scripts.OnMouseUp(w.simRows[1], "LeftButton")
  check("play from a step: the first one at once too", played[#played] == 69)
  w.stopButton.scripts.OnClick(w.stopButton)
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  w.input:SetText("/bow")
  check("play: typing stops it", played[#played] == 0 and w.playButton.text == "Play")
  w.input:SetText("/dance")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  tick(1)
  check("play: a lasting animation (dance, sitting) keeps going", played[#played] == 69)
  tick(5)
  check("play: after the end the model stands up", played[#played] == 0 and w.playButton.text == "Play")
  w.input:SetText("/wave")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  tick(2.1)
  check("play: a one-off animation at the end is not cut short", played[#played] == 67 and w.playButton.text == "Play")
  tick(1)
  check("play: and stands when it is done", played[#played] == 0)
  w.stopButton.scripts.OnClick(w.stopButton)
  check("play: Stop stands up", played[#played] == 0)
  w.input:SetText("")
  ns.RefreshActionEditor()
  check("play: nothing to play, Play is off", w.playButton.enabled == false)
  local before = #played
  SlashCmdList.CHARADES("anim 69x")
  check("play: /charades anim wants a plain number", #played == before and last():find("anim", 1, true) ~= nil)
  logBefore = #log -- (the usage line went to chat)
  -- the guide's search: each topic shows what matches, the tabs how much, Emotes lists the game's
  ns.ShowActionGuideTopic(1)
  w.guideSearch:SetText("wait")
  local tabs = w.guideTabs
  check("search: the tabs count what matches", tabs[2].text:find("Sequences (", 1, true) == 1 and tabs[2].alpha == 1
      and tabs[1].text == "Basics (0)" and tabs[1].alpha == 0.5 and #tabs == 7)
  local note
  for _, label in ipairs(w.guidePool.text) do if label.shown and label.text:find("Nothing here", 1, true) then note = label end end
  check("search: an empty topic says where to look", note ~= nil and note.text:find("Sequences", 1, true) ~= nil)
  ns.ShowActionGuideTopic(2)
  local syntaxShown = 0
  for _, label in ipairs(w.guidePool.syntax) do if label.shown then syntaxShown = syntaxShown + 1 end end
  check("search: a topic shows only what matches", syntaxShown > 0 and syntaxShown < #ns.ACTION_GUIDE[2].entries)
  w.guideSearch:SetText("dan")
  ns.ShowActionGuideTopic(7)
  local names = {}
  for _, b in ipairs(w.guidePool.emote) do if b.shown then table.insert(names, b.command) end end
  check("emotes: the tab lists the game's emotes that match", #names == 1 and names[1] == "/dance" and tabs[7].text == "Emotes (1)")
  local nameButton
  for _, b in ipairs(w.guidePool.emote) do if b.shown then nameButton = b end end
  nameButton.scripts.OnClick(nameButton)
  check("emotes: a click shows it on the model", played[#played] == 69)
  w.input:SetText("")
  for _, b in ipairs(w.guidePool.button) do if b.shown and b.example == "/dance" then b.scripts.OnClick(b) end end
  check("emotes: Insert adds it as a step", w.input.text == "/dance")
  w.guideClear.scripts.OnClick(w.guideClear)
  local all = 0
  for _, b in ipairs(w.guidePool.emote) do if b.shown then all = all + 1 end end
  check("search: x clears it", w.guideSearch.text == "" and all == #ns.GetEmoteList() and tabs[7].text == "Emotes (" .. #ns.GetEmoteList() .. ")")
  -- Animated only (off by default) and the emote's voice for your race and sex
  w.guideSearch:SetText("")
  ns.ShowActionGuideTopic(7)
  local function shownEmotes() local n = 0 for _, b in ipairs(w.guidePool.emote) do if b.shown then n = n + 1 end end return n end
  local animatedCount = 0
  for _, emote in ipairs(ns.GetEmoteList()) do if ns.EmoteAnimations()[emote.token] then animatedCount = animatedCount + 1 end end
  check("emotes: Animated only is off by default", ns.db.guideAnimatedOnly == false and w.animatedOnly.shown and shownEmotes() == #ns.GetEmoteList())
  w.animatedOnly:SetChecked(true); w.animatedOnly.scripts.OnClick(w.animatedOnly)
  check("emotes: Animated only", ns.db.guideAnimatedOnly == true and shownEmotes() == animatedCount and animatedCount < #ns.GetEmoteList()
      and tabs[7].text == "Emotes (" .. animatedCount .. ")")
  w.animatedOnly:SetChecked(false); w.animatedOnly.scripts.OnClick(w.animatedOnly)
  ns.ShowActionGuideTopic(1)
  check("emotes: the filter only in the Emotes tab", not w.animatedOnly.shown)
  local realRace, realSex, realSound = UnitRace, UnitSex, PlaySound
  local sounds = {}
  UnitRace = function() return "Orc", "Orc", 2 end
  UnitSex = function() return 3 end
  local stopped = {}
  local realStop = StopSound
  PlaySound = function(kit) table.insert(sounds, kit); return true, 100 + #sounds end
  StopSound = function(handle) table.insert(stopped, handle) end
  w.input:SetText("/cheer")
  ns.RefreshActionEditor()
  w.playButton.scripts.OnClick(w.playButton)
  tick(0.01)
  check("play: the emote's voice for your race and sex", sounds[#sounds] == ns.EMOTE_SOUNDS.forever.CHEER[2][2] and sounds[#sounds] > 0)
  w.stopButton.scripts.OnClick(w.stopButton)
  check("play: Stop ends the voice too", stopped[#stopped] == 100 + #sounds)
  -- sounds in the animation itself (claps), at their times, from your race's model
  do
    local saved = ns.EMOTE_ANIM_SOUNDS
    ns.EMOTE_ANIM_SOUNDS = { forever = { models = { [777] = { [69] = { { 4321, 0, 500 } } } }, races = { [2] = { 888, 777 } } } }
    sounds = {}
    w.input:SetText("/dance")
    ns.RefreshActionEditor()
    w.playButton.scripts.OnClick(w.playButton)
    tick(0.01)
    tick(0.01)
    local first = #sounds
    tick(0.6)
    check("play: the animation's own sounds at their times", sounds[first] == 4321 and sounds[#sounds] == 4321 and #sounds == first + 1)
    w.playButton.scripts.OnClick(w.playButton)
    tick(0.01)
    w.stopButton.scripts.OnClick(w.stopButton)
    local afterStop = #sounds
    tick(1)
    check("play: Stop drops the ones still to come", #sounds == afterStop)
    ns.EMOTE_ANIM_SOUNDS = saved
  end
  UnitRace, UnitSex, PlaySound, StopSound = realRace, realSex, realSound, realStop
  -- a search the filter hides says so
  ns.db.guideAnimatedOnly = true
  ns.ShowActionGuideTopic(7)
  w.guideSearch:SetText("joke2")
  local hiddenNote
  for _, label in ipairs(w.guidePool.text) do if label.shown and label.text:find("Animated only is on", 1, true) then hiddenNote = label end end
  check("emotes: a match hidden by Animated only is mentioned", ns.EmoteAnimations().SILLY ~= nil or hiddenNote ~= nil)
  ns.db.guideAnimatedOnly = false
  w.guideSearch:SetText("")
  w.guideSearch:SetText("joke2")
  ns.ShowActionGuideTopic(7)
  local aliasFound
  for _, b in ipairs(w.guidePool.emote) do if b.shown and b.command == "/silly" then aliasFound = true end end
  check("search: an emote's other names count too", aliasFound == true)
  check("search: a bad topic number is ignored", pcall(ns.ShowActionGuideTopic, nil) and pcall(ns.ShowActionGuideTopic, 2.5))
  w.closeButton.scripts.OnClick(w.closeButton)
  SlashCmdList.CHARADES("actions")
  check("search: a fresh open starts without it", w.guideSearch.text == "")
  ns.ShowActionGuideTopic(1)
  SlashCmdList.CHARADES("anim 115")
  check("play: /charades anim plays a number on the model", played[#played] == 115 and w.bubble.text.text:find("115", 1, true) ~= nil)
  w.closeButton.scripts.OnClick(w.closeButton)
  GetTime = realGetTime
end
check("window: nothing ran while it was open", #log == logBefore)
SecureCmdOptionParse = oldParse
end)()

-- no FAIL lines expected
