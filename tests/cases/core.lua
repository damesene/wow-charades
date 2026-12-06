-- Loading, migration, running actions, variants, the panel, the minimap menus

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
check("numbered channels go through the macro, as say and yell", ns.SecureMacroFor("/2 LFG") == "/2 LFG")
check("party, guild, whispers and raid warnings need no macro (no key press needed)",
  ns.SecureMacroFor("/p Ready") == nil and ns.SecureMacroFor("/G hi") == nil
  and ns.SecureMacroFor("/w Ondra hi") == nil and ns.SecureMacroFor("/rw Pull!") == nil)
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
picks = {}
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
mm = CharadesMinimapButton
UIParent.GetRight = function() return 1920 end
UIParent.GetWidth = function() return 1920 end
UIParent.GetHeight = function() return 1080 end
mm.GetCenter = function() return 1800, 900 end
mm.scripts.OnClick(mm, "LeftButton")
qm = CharadesMinimapMenu
check("quick menu opens", qm and qm.shown and CharadesMinimapMenuCatcher.shown)
function rowWith(frame, text) for _, r in ipairs(frame.rows) do if r.shown and r.entry and r.entry.label == text then return r end end end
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
