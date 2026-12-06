-- A mocked WoW API for the tests: frames, fonts, popups, secure buttons, time. Loaded by
-- tests/harness.lua. What the cases share (log, check, popup, ...) is global on purpose.
log = {}
all = {}
local function Widget(name)
  local w = { scripts = {}, shown = true, text = "" }
  local mt = {}
  mt.__index = function(t, k)
    return function(self, ...)
      local a = {...}
      if k == "SetScript" then self.scripts[a[1]] = a[2]; return end
      if k == "HookScript" then local old, fn = self.scripts[a[1]], a[2]; self.scripts[a[1]] = function(...) if old then old(...) end fn(...) end return end
      if k == "SetAttribute" then rawset(self, "attrs", rawget(self, "attrs") or {}); self.attrs[a[1]] = a[2]; return end
      if k == "SetFrameRef" then rawset(self, "frameref-" .. a[1], a[2]); return end
      if k == "GetName" then return rawget(self, "wname") end
      if k == "GetAttribute" then return (rawget(self, "attrs") or {})[a[1]] end
      if k == "IsMouseOver" then
        -- a frame a snippet put at the cursor: over it while the cursor is within its size
        local acx, acy = rawget(self, "acx"), rawget(self, "acy")
        if rawget(self, "mouseOver") == nil and acx then
          return math.abs(cursor[1] - acx) <= (rawget(self, "w") or 0) / 2 and math.abs(cursor[2] - acy) <= (rawget(self, "h") or 0) / 2
        end
        return rawget(self, "mouseOver")
      end
      if k == "GetFrameLevel" then return 5 end
      if k == "GetFrameStrata" then return "MEDIUM" end
      if k == "GetScript" then return self.scripts[a[1]] end
      if k == "SetPropagateKeyboardInput" then rawset(self, "propagate", a[1]); return end
      if k == "RegisterEvent" then rawset(self, "events", rawget(self, "events") or {}); self.events[a[1]] = true; return end
      if k == "Show" then self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end return end
      if k == "Hide" then self.shown = false; if rawget(self, "wrapHide") then self.wrapHide() end if self.scripts.OnHide then self.scripts.OnHide(self) end return end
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
      if k == "SetFrameStrata" then rawset(self, "strata", a[1]); return end
      if k == "SetFont" then rawset(self, "fontSize", a[2]); return end
      if k == "SetMaxLines" then rawset(self, "maxLines", a[1]); return end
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
function CreateFrame(_, name, parent) local w = Widget(name); rawset(w, "parent", parent); rawset(w, "wname", name); w.shown = true; return w end
function CreateFont(name) return Widget(name) end
UIParent = Widget(); Minimap = Widget("Minimap"); UISpecialFrames = {}
GameTooltip = Widget(); GameTooltip_Hide = function() end
DoEmote = function(t) table.insert(log, "EMOTE:" .. t) end
-- The game's windows the Shortcuts open, as retail has them (no stopwatch: a window the client
-- lacks). Opening one is logged as OPEN:<what>.
local function Opens(what) return function(...) table.insert(log, "OPEN:" .. what .. (select("#", ...) > 0 and ":" .. tostring((...)) or "")) end end
PaperDollFrame = Widget("PaperDollFrame"); CharacterFrame = Widget("CharacterFrame")
ToggleCharacter = Opens("character"); ToggleWorldMap = Opens("map"); ToggleQuestLog = Opens("quests")
ToggleAllBags = Opens("bags"); PVEFrame_ToggleFrame = Opens("groupfinder"); ToggleAchievementFrame = Opens("achievements")
ToggleCollectionsJournal = Opens("collections"); ToggleProfessionsBook = Opens("professions")
PlayerSpellsUtil = { ToggleSpellBookFrame = Opens("spellbook"), ToggleClassTalentOrSpecFrame = Opens("talents") }
C_ChatInfo = { SendChatMessage = function(m, t) table.insert(log, t .. ":" .. m) end }
cursor = { 500, 400 }
GetCursorPosition = function() return cursor[1], cursor[2] end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
GetFramerate = function() return 60 end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(log, "PRINT:" .. m) end }
SlashCmdList = {}; SecureCmdList = { CAST = function() end }; SLASH_CAST1 = "/cast"
StaticPopupDialogs = {}; YES = "Yes"; NO = "No"; CLOSE = "Close"
popup = nil
function IndexOfList(list, value) for i, v in ipairs(list) do if v == value then return i end end end
-- One popup at a time, as in the game: a new one closes the one before (its OnHide runs)
function closePopup()
  local open = popup
  popup = nil
  if open and StaticPopupDialogs[open.name] and StaticPopupDialogs[open.name].OnHide then StaticPopupDialogs[open.name].OnHide() end
end
StaticPopup_Show = function(name, a, b, data) closePopup(); popup = { name = name, data = data, text = a } return popup end
UnitName = function() return "Ondra" end
ChatEdit_ChooseBoxForSend = function() return Widget() end
ChatEdit_SendText = function(box) table.insert(log, "CHATBOX:" .. box.text) end
cvars = {}
GetCVar = function(name) return cvars[name] end
inCombat = false
InCombatLockdown = function() return inCombat end
overrides = {}
SetOverrideBindingClick = function(owner, priority, key, name, button) overrides[key] = { owner = owner, name = name, button = button } end
SetOverrideBinding = function(owner, priority, key, command) overrides[key] = { owner = owner, command = command } end
ClearOverrideBindings = function(owner) for key, o in pairs(overrides) do if o.owner == owner then overrides[key] = nil end end end
-- What SecureActionButtonTemplate does with a press and release: PreClick, the macro, PostClick
local function runMacro(text)
  for line in text:gmatch("[^\n]+") do
    local cmd, rest = line:match("^(%S+)%s*(.-)$")
    if cmd == "/charadessent" then SlashCmdList.CHARADESSENT(rest) else table.insert(log, "MACRO:" .. line) end
  end
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
-- WoW's strsplit: every piece, empty ones too
function strsplit(sep, text)
  local pieces, start = {}, 1
  while true do
    local at = text:find(sep, start, true)
    if not at then table.insert(pieces, text:sub(start)); break end
    table.insert(pieces, text:sub(start, at - 1))
    start = at + #sep
  end
  return unpack(pieces)
end
-- The restricted environment of secure snippets, as far as Charades uses it. The game refuses
-- a snippet with the word "function" or a brace in it; so does this. A frame's snippets share
-- one environment; "self" is a handle with the methods snippets have.
local function Restricted(frame)
  local env = rawget(frame, "renv")
  if env then return env end
  local base = {
    newtable = function(...) return { ... } end, pairs = pairs, ipairs = ipairs, tinsert = table.insert,
    gmatch = string.gmatch, strsub = string.sub, strfind = string.find, strmatch = string.match, strlen = string.len, strsplit = strsplit,
    tonumber = tonumber, tostring = tostring, random = math.random, floor = math.floor, math = math,
  }
  env = setmetatable({}, { __index = function(_, k)
    if base[k] ~= nil then return base[k] end
    -- the game's functions snippets may call, looked up when called (the cases change them)
    if k == "SecureCmdOptionParse" or k:match("^Is%a*KeyDown$") or k == "IsModifiedClick" then
      return function(...) local fn = _G[k]; if fn then return fn(...) end end
    end
    -- (the game's GetGamePadState is C_GamePad.GetDeviceMappedState of the active gamepad)
    if k == "GetGamePadState" then
      return function() return C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState() end
    end
    if false then
      return function(...) local fn = _G[k]; if fn then return fn(...) end end
    end
  end })
  rawset(frame, "renv", env)
  return env
end
function compileSnippet(body, signature)
  assert(not body:find("function"), "a snippet may not contain the word function")
  assert(not body:find("[{}]"), "a snippet may not contain braces")
  local chunk = assert(loadstring("return function(" .. signature .. ") " .. body .. "\nend"))
  return chunk()
end
local function Handle(frame)
  local handle = rawget(frame, "rhandle")
  if handle then return handle end
  handle = {}
  function handle:SetAttribute(k, v) frame:SetAttribute(k, v) end
  function handle:GetAttribute(k) return frame:GetAttribute(k) end
  function handle:RunAttribute(name, ...)
    local fn = compileSnippet(frame:GetAttribute(name), "self, ...")
    setfenv(fn, Restricted(frame))
    return fn(handle, ...)
  end
  function handle:CallMethod(name, ...) return frame[name](frame, ...) end
  function handle:GetName() return rawget(frame, "wname") end
  function handle:GetFrameRef(label) local ref = rawget(frame, "frameref-" .. label); return ref and Handle(ref) end
  function handle:Show() frame:Show() end
  function handle:Hide() frame:Hide() end
  function handle:ClearAllPoints() rawset(frame, "acx", nil) end
  -- (only what the secure wheel does: centred on the cursor, screen scale 1)
  function handle:SetPoint(point, rel, x, y)
    assert(point == "CENTER" and rel == "$cursor")
    rawset(frame, "acx", cursor[1] + x); rawset(frame, "acy", cursor[2] + y)
  end
  function handle:GetMousePosition()
    -- (placed by the snippet, or by Lua at the screen's bottom left)
    local w, h = rawget(frame, "w"), rawget(frame, "h")
    local cx, cy = rawget(frame, "acx") or rawget(frame, "cx"), rawget(frame, "acy") or rawget(frame, "cy")
    if not (w and cx) then return nil end
    local fx, fy = (cursor[1] - (cx - w / 2)) / w, (cursor[2] - (cy - h / 2)) / h
    if fx < 0 or fx > 1 or fy < 0 or fy > 1 then return nil end
    return fx, fy
  end
  function handle:SetBindingClick(priority, key, target, button)
    overrides[key] = { owner = frame, name = type(target) == "table" and target:GetName() or target, button = button }
  end
  function handle:SetBinding(priority, key, action) overrides[key] = action and { owner = frame, command = action } or nil end
  function handle:ClearBinding(key) if overrides[key] and overrides[key].owner == frame then overrides[key] = nil end end
  function handle:IsShown() return frame.shown end
  function handle:RegisterAutoHide(ttl) autoHide[frame] = { x = rawget(frame, "acx"), y = rawget(frame, "acy"), state = "new" } end
  function handle:UnregisterAutoHide() autoHide[frame] = nil end
  rawset(frame, "rhandle", handle)
  return handle
end
SecureHandlerWrapScript = function(frame, script, header, preBody)
  assert(script == "OnClick" or script == "OnHide")
  local fn = compileSnippet(preBody, script == "OnClick" and "self, button, down" or "self")
  local env = Restricted(header)
  rawset(env, "control", Handle(header))
  setfenv(fn, env)
  if script == "OnHide" then
    rawset(frame, "wrapHide", function() return fn(Handle(frame)) end)
  else
    rawset(frame, "wrapClick", function(button, down) return fn(Handle(frame), button, down) end)
  end
end
-- The game's auto-hide (SecureHoverDriver.lua): every frame, a registered frame the cursor
-- left is hidden; one the cursor was not on at its first look waits for the cursor to enter
-- it first. autoHideFrame() is one such frame.
autoHide = {}
function UnregisterAutoHide(frame) autoHide[frame] = nil end
function autoHideFrame()
  local hide = {}
  for frame, at in pairs(autoHide) do
    local w, h = rawget(frame, "w") or 0, rawget(frame, "h") or 0
    local over = at.x and math.abs(cursor[1] - at.x) <= w / 2 and math.abs(cursor[2] - at.y) <= h / 2
    if over then
      at.state = true
    elseif at.state == "new" then
      at.state = false
    elseif at.state == true then
      autoHide[frame] = nil
      table.insert(hide, frame)
    end
  end
  for _, frame in ipairs(hide) do frame:Hide() end
end
-- State drivers: the game sets each one's value every 0.2 seconds when it changed and the
-- frame's "_onstate-<name>" snippet runs; stateTick() is one such moment
local stateDrivers = {}
function RegisterStateDriver(frame, name, value) stateDrivers[frame] = stateDrivers[frame] or {}; stateDrivers[frame][name] = value end
function UnregisterStateDriver(frame, name) if stateDrivers[frame] then stateDrivers[frame][name] = nil end end
-- (its "updatetime" is the pace of the game's state drivers, 0.2 s unless an addon sets it)
SecureStateDriverManager = CreateFrame("Frame", "SecureStateDriverManager")
function stateDriverCount() local n = 0; for _, list in pairs(stateDrivers) do for _ in pairs(list) do n = n + 1 end end return n end
function stateTick()
  for frame, list in pairs(stateDrivers) do
    for name, value in pairs(list) do
      local new = tonumber(value) or value
      if frame:GetAttribute("state-" .. name) ~= new then
        frame:SetAttribute("state-" .. name, new)
        local body = frame:GetAttribute("_onstate-" .. name)
        if body then
          local fn = compileSnippet(body, "self, stateid, newstate")
          setfenv(fn, Restricted(frame))
          fn(Handle(frame), name, new)
        end
      end
    end
  end
end
-- One half of a key press: down (press) or up (release)
function secureHalf(b, button, down)
  if b.scripts.PreClick then b.scripts.PreClick(b, button, down) end
  if rawget(b, "wrapClick") then b.wrapClick(button, down) end
  local attrs = rawget(b, "attrs") or {}
  if attrs.type == "macro" then runMacro(attrs.macrotext) end
  if b.scripts.PostClick then b.scripts.PostClick(b, button, down) end
end
function secureClick(b, button, skipMacro)
  for _, down in ipairs({ true, false }) do
    if b.scripts.PreClick then b.scripts.PreClick(b, button, down) end
    if rawget(b, "wrapClick") then b.wrapClick(button, down) end
    local attrs = rawget(b, "attrs") or {}
    if attrs.type == "macro" and not skipMacro then runMacro(attrs.macrotext) end
    if b.scripts.PostClick then b.scripts.PostClick(b, button, down) end
  end
end
timers = {}
local nextFrame = {}
C_Timer = { NewTimer = function(d, fn) local t = { d = d, fn = fn, Cancel = function(self) self.cancelled = true end }; table.insert(timers, t); return t end,
  After = function(d, fn) table.insert(nextFrame, fn) end }
function runNextFrame() local list = nextFrame; nextFrame = {}; for _, fn in ipairs(list) do fn() end end
EMOTE1_TOKEN = "DANCE"; EMOTE1_CMD1 = "/dance"; EMOTE2_TOKEN = "WAVE"; EMOTE2_CMD1 = "/wave"
EMOTE3_TOKEN = "BOW"; EMOTE3_CMD1 = "/bow"; EMOTE4_TOKEN = "CHEER"; EMOTE4_CMD1 = "/cheer"; EMOTE5_TOKEN = "ROAR"; EMOTE5_CMD1 = "/roar"
EMOTE7_TOKEN = "SILLY"; EMOTE7_CMD1 = "/silly"; EMOTE7_CMD2 = "/joke2"
-- the same command under two tokens, as some clients define /incoming
EMOTE8_TOKEN = "INCOMING"; EMOTE8_CMD1 = "/incoming"; EMOTE9_TOKEN = "INCOMING2"; EMOTE9_CMD1 = "/Incoming"
bindings, saved = {}, 0
-- as in the game, an action's keys come back in the order they were bound
do
local bindingOrder = {}
SetCVar = function(name, value) cvars[name] = value end
SetBinding = function(key, action)
  for i = #bindingOrder, 1, -1 do if bindingOrder[i] == key then table.remove(bindingOrder, i) end end
  bindings[key] = action
  if action then table.insert(bindingOrder, key) end
end
GetBindingKey = function(action) local keys = {} for _, k in ipairs(bindingOrder) do if bindings[k] == action then table.insert(keys, k) end end return keys[1], keys[2] end
end
GetBindingAction = function(key, checkOverride)
  local o = checkOverride and overrides[key]
  if o then return o.command or ("CLICK " .. o.name .. ":" .. (o.button or "LeftButton")) end
  return bindings[key] or ""
end
SaveBindings = function() saved = saved + 1 end
GetCurrentBindingSet = function() return 1 end
GetBindingText = function(k) return k end
mods = {}
IsAltKeyDown = function() return mods.alt end; IsControlKeyDown = function() return mods.ctrl end; IsShiftKeyDown = function() return mods.shift end
subpage = nil
subpages = {}
registered = nil
Settings = {
  RegisterCanvasLayoutSubcategory = function(parent, frame, name) subpages[name] = frame; if name == "Key Bindings" then subpage = frame end end,
  RegisterCanvasLayoutCategory = function(frame) registered = frame; return { GetID = function() return 42 end } end,
  RegisterAddOnCategory = function() end,
  OpenToCategory = function() registered:Show() end,
}
clockShift = 0
GetTime = function() return os.clock() * 1000 + clockShift end
function check(name, cond, detail) print((cond and "OK   " or "FAIL ") .. name .. ((not cond and detail and detail ~= "") and ("  [" .. detail .. "]") or "")) end
function last() return log[#log] end
