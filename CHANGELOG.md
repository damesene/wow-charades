# Changelog

## Unreleased

### New

- **Favorites and Continue in combat.** A favorite's key now sends its chat text and secure commands in combat too, and the Continue key sends the steps waiting for a press, as out of combat. The game lets addons decide this in combat only in secure code, so Charades loads the favorites when combat starts and decides there: variants at random, macro conditions (`[combat]`, `[exists]`, ...) at the press that sends the step, `[mod:]` from the keys held when the action started. Only Charades' own conditions (`[drawn]`, `[item:]`) keep the value they had when combat started. A sequence running when combat starts goes on with the Continue key. The sequence panel shows the key to press ("press F9"). Cancel works in combat too. The menu in combat still works as before (chat text and secure commands wait until combat ends).

- **The wheel in combat** (with the mouse): its key opens it in combat too, and what you pick sends its chat text and secure commands, as out of combat. Pointing at a category opens it, the middle closes it, a click on an item uses it, Escape closes the wheel, and click-to-confirm and right-click-cancels work as set. The differences: a category opens about a fifth of a second after you point at it (secure code looks at the cursor five times a second), a click near an item in Boxes uses it even when not right on it, and Recent keeps the actions it had when combat started. The arrange and options icons are not there in combat.

- **The gamepad wheel in combat keeps only its own stick:** the other stick walks (or turns the camera) while you choose, as out of combat. Before, both sticks stopped in combat. `/charades gamepad twins` uses the same way out of combat, to try it.

### Changed

- **Continue only where the game needs a key press.** Party, raid, raid warning, instance, battleground, guild and officer chat and whispers go out on their own after their pause, in and out of combat; only say, yell, text emotes (`/e`, which the game protects since 12.1.7), numbered channels and secure commands (`/cast`, ...) still wait for Continue after a pause. Should the game block a chat type all the same, the text is not lost: it waits for Continue right away (unless a step after it ran already, or in combat while the Continue key follows the sequence), Charades says so once, and from then on that chat type waits for Continue. `/charades chattest <type>` tries a chat type without a key press and says whether it arrived (`/charades chattest reset` forgets what was blocked).

## 1.6.0

### New

- **Text size** for the wheel on the General page (80 to 150 %, under *Wheel size*): the labels, the name in the middle and the icons grow or shrink with it, in the ring and in Boxes (where the boxes grow with them). Nothing runs out of its place: a label too long ends in "...", an icon in the ring is only as big as its sector has room for (on a small ring the categories' icons stay as they are; a bigger *Wheel size* gives them room), and the name in the middle keeps inside the hub (in Boxes, clear of the boxes beside it).
- **The wheel with a gamepad** (retail; in WoW Forever where the client supports gamepads). Bind the wheel to a gamepad button on the Key Bindings page (it now takes gamepad buttons, for every binding), hold it, point with the stick and let go. Only the stick's direction counts: the wheel opens in the middle of the screen, on Favorites' items when it opens on Favorites, otherwise on the categories. Pointing at a category shows its items faintly around the whole circle; the enter button (the other trigger by default) enters it, and then the stick picks one of its items around the circle (the first at the top), while the other categories show faintly: in the ring evenly spread with the arc's sectors (24 items take the second arc), in Boxes on an ellipse around the categories sized to fit the screen, each box picked in the direction it really is. The enter button also uses an item, or a category of one action; with the stick in the middle it goes back to the categories, and so does the back button (B / Circle by default). Only letting go of the wheel button closes the wheel: it uses what the stick points at, or nothing when the stick points nowhere or at a category of several items. "Use an item: Left click" on the General page works here too: the enter button uses an item, letting go only closes. While the wheel is open its stick moves neither the camera nor the character, and still pushed when the wheel closes it stays away from the camera until it rests; the other stick goes on, so you can walk while choosing (in combat neither moves). In combat it works as the mouse does: chat text and secure commands wait until combat ends.
- **Gamepad** page under Options > AddOns > Charades: the stick (right by default, or left), the dead zone (5 to 50 %, 10 % by default), and the enter and back buttons (click and press a gamepad button; right-click for the default). Without a gamepad in use the page says its settings wait for one; it warns when enter and back, or one of them and the wheel, are the same button.
- **Button hints** under the gamepad wheel (Gamepad page, on by default): the enter and back buttons and the wheel button as you bound them, each with what it does right now ("Open Social", "Use Wave", "Back", "Let go: Close"); a button that does nothing at the moment is dimmed. They stay in one place while the wheel is open and never cover it: the wheel moves up a little when it must, the hints go over the wheel when the sequence panel is under it, and they are left out when the screen has no room. The Gamepad page shows a preview with your buttons.
- **Direction indicator** in the gamepad wheel: a small dot in the theme's colour round the middle shows where the stick points, so you can see when it is near the edge of a category or item. It shows only the direction (it does not move further out the more the stick is pushed) and hides while the stick rests. The Gamepad page has it under *Direction* (Dot or Off); more kinds can come later.
- **Two gamepad buttons together** for the wheel (LT+RT, for when the single buttons are taken by the game): one of them must be one of the game's gamepad modifiers (Shift, Ctrl or Alt); on the Gamepad page or the Key Bindings page hold it and press the other. The wheel opens with both and works as with one button; enter and back work with the first still held, and the button hints show the pair ("RT+RB"). The Gamepad page and `/charades gamepad` warn when the game's gamepad options no longer give the modifier, so the gamepad cannot press the pair. WoW Forever keeps the game's gamepad modifiers but does not act on them: there Charades makes the pairs itself (while the modifier's button is held, the other button does the pair; let go, it does its own thing again), out of combat only. For the wheel the other order works too: its button held first (it does its own thing in the game), then the modifier opens the wheel; letting go of it then chooses without the secure click, so chat text and protected commands wait in the sequence panel.
- The Gamepad page sets the wheel's gamepad button or pair (*Wheel button*, the same binding as on the Key Bindings page), and the **game's gamepad modifiers**: which gamepad button is Shift, Ctrl and Alt. These are the game's own setting for all of WoW, so the page asks first when a change costs something (a button's own action, the other modifier that had the button, the wheel's pair), says when the game does not take a change (with the `/console` command that does), and *Restore previous* puts them back as they were before the first change. Not in combat.
- Gamepad buttons the game uses as Shift, Ctrl or Alt (its gamepad options) are modifiers when binding: the Key Bindings page waits for the button they modify, and the Gamepad page does not take them as enter or back (the automatic enter button skips them too).
- `/charades gamepad` lists what the game reports: gamepad support, whether one is in use, its sticks, what the wheel is bound to, the game's gamepad modifiers, what each of the wheel's gamepad buttons does now (another addon's binding coming first shows there), and why the wheel would not open from the gamepad (no gamepad button bound, or one the game uses as Shift, Ctrl or Alt). `/charades gamepad debug` shows in chat every gamepad button and wheel click, for finding out what the game keeps from the wheel.
- **Shortcuts**: `/charades open <window>` opens one of the game's windows (Character, Reputation, Currency, Spellbook, Talents, Professions, Map, Quest log, Bags, Group finder, PvP, Achievements, Collections and its tabs, Adventure guide, Friends, Guild, Communities, Raid, Calendar, Macros, Stopwatch, Help, and Skills and Honor where the client has them), also as a step of an action. It works in combat; a window the game does not let addons open in combat (Spellbook, Talents, Collections) only says so in chat and does not open later. `/charades open` alone lists the windows this client has. A click or key press on an item (also in the wheel, with the gamepad, or a favorite's key) opens the window through the game's own button where it has one (Character, Spellbook, Talents, Professions, Quest log, Group finder, PvP, Achievements, Collections, Adventure guide, Friends, Guild, Calendar, Help, and Map in WoW Forever), so the window works as when you open it yourself. Out of combat such a window, like chat text, waits in the sequence panel for a click or key press when nothing sent it (after a pause, for example); in combat it opens directly. The Edit action window has a *Shortcuts* tab beside *Emotes* with all of them to insert.
- A new built-in category **Shortcuts** at the bottom of the wheel: Character, Spellbook, Talents, Professions, Quest log (the map with it), Bags, Group finder, Achievements, Collections and Stopwatch (the ones the client has; WoW Forever has no Achievements). Shortcuts show the game's own icons (a map, a bag, a pocket watch, ...). New profiles get it, and *Restore* brings it to existing ones; existing profiles do not get it otherwise.

### Fixed

- Key Bindings page: setting Key 2 could put the new key in Key 1 and replace the key there, in a client that lists an action's keys in another order than they were bound. Each key now stays in the slot it was set in, also Key 2 with Key 1 empty (removing Key 1 no longer moves Key 2 up).
- Key Bindings page: a gamepad button the game uses as Shift, Ctrl or Alt (its gamepad options) says so while waiting, instead of seemingly doing nothing: it cannot be bound alone, only held with another button.

## 1.5.0

### New

- **Edit action window**, opened by the button next to the Action field, by the "?" there, or with `/charades actions`. Write the action one step per line (as before) and see what it would do right now, without anything being sent or played: each step with its pause, whether it is an emote (with animation or not), chat and where it goes, or a command; which random variant is picked (*Roll again* picks anew; picks stay while you type) and which conditions hold now; what would wait for you and why. Hold Alt, Ctrl or Shift while clicking *Roll again* to see `[mod:]` variants: as in the game, the keys held when you use an action count (the window shows which), and typing does not change them. `[drawn]`, `[item:]` and macro conditions follow the game as it is now. It warns about commands the game does not know (typos), parentheses that do not close, brackets that stay text and actions over 750 characters. Steps look as in the sequence panel (lighter: depends on conditions; struck through: skipped now). Beside the simulation a model of your character: *Play* walks the steps in real time, emotes play their animation and, where the game has one, their voice for your character's race and sex, and the sounds in the animation itself such as the claps of `/applaud` (taken from the game's own emote tables and character models for WoW Forever and retail, `tools/emote_anims.py`), chat shows as a bubble in its chat colour, other commands as a note, and a step that would wait for you waits for *Continue*; *Stop* ends it. A click on a step in the simulation plays from that step. Drag the model to turn it, the mouse wheel zooms. `/charades anim <number>` plays any animation on it. On the right a guide in six topics (Basics, Sequences, Random, Conditions, Text & escapes, Tips & limits) with examples that *Insert* adds to the action, and an *Emotes* tab with every emote the game knows (animated or text only; *Animated only* hides the others, off by default): a click shows it on the model, *Insert* adds it as a step. One *Search* over all of it: each topic shows what matches, the tabs how much, and an empty topic says where to look. The window can be resized and remembers its size, and the line under the action field can be dragged to share the height between the field and the simulation (remembered too); *Done* puts the action back into the Action field, *Cancel* leaves it as it was.
- **Favorites can be edited in the options**: click a favorite to change its name, icon, colour or action, and the change goes to every item with that action, in every category, so the favorite stays tied to them. *Revert* puts them all back. A favorite whose item is gone has only its action to change.
- **Broker displays**: with Titan Panel, ChocolateBar, Bazooka or another display built on LibDataBroker, Charades shows there as a launcher: left-click for the quick menu, right-click for the Charades window, as the minimap button. Charades uses the display's own LibDataBroker and brings no library.

### Changed

- **The editor saves as you go**: a selected item saves a new name or action shortly after you stop typing (or on Enter, or when you leave the field), and an icon, a colour or *Done* in Edit action at once; the same goes for the selected category's name. *New item* (now above the Action field) empties the form, and it becomes an item as soon as it has an action; *New* (now above the category name) creates a category ready to be named. *Add*, *Save* and *Rename* are gone; *Revert* puts an item back as it was when you selected (or created) it. An empty action or name keeps the old one; an action already in the category is not saved, and the item stays selected with the reason until you fix or revert it.
- *Choose emote* is gone: the Emotes tab of Edit action lists every emote and shows it on your character.
- The editor's *Try* button is gone: it ran the action for real (chat text too). The Edit action window shows what an action does instead.
- The Action field has no tooltip any more; the "?" next to it keeps a short one and opens the guide.

### Fixed

- Resizing the Charades window from its corner no longer makes it jump first when it was still in the middle of the screen; it stays centred afterwards.

## 1.4.0

### New

- **Retail**: the addon now loads in retail (12.1.7) as well as in WoW Forever.
- **Wheel size** on the General page (Appearance, under the wheel style): 85 % to 150 % in steps of 5. The ring grows or shrinks (its sectors, arcs and frames); icons and text keep their size, so a bigger ring gives labels more room. In Boxes the boxes stand further apart or closer (never overlapping). *Preview* and *Arrange* show it.
- **Show Favorites** on the General page (Wheel section, on by default): off, the wheel has no Favorites and its place is free; in the ring a category or Recent can be arranged there, and the ring has room for one more category. Turned on again, Favorites takes its place back at the top: what stood there moves to the next free place, without pushing other arranged categories (its arranged place is kept, so it returns when Favorites is off again) and the last category that no longer fits drops out of the wheel. Favorites stay in the menu, the quick menu and their key bindings either way.
- **A category of one action is that action**: in the wheel it opens nothing, pointing at it selects its action (the hub shows the category's name) and releasing the key or a click uses it; further out in its direction nothing is selected. The quick menu lists it as an action, without a submenu. Favorites and Recent stay groups however many items they have; the main window is unchanged. Categories that open further carry a short bar along the middle of their outer edge (in the ring inside the sector; in Boxes inside the box on the side away from the middle), in each theme's colours and hidden while the category is open, so the ones that run right away are told apart without taking room from the label.
- **Open on Favorites** right under it (on by default, the behaviour so far): off, the wheel opens with its middle under the cursor and nothing open. Without Favorites in the wheel it always opens that way. *Preview* opens the same way.

### Changed

- **Key Bindings** page: two keys per action, *Key 1* and *Key 2*, as in the game's Keybindings screen. Each is set and removed on its own (right-click removes only that key; a Key 2 left alone becomes Key 1, as in the game). Before, binding a key here replaced both.
- Ring: moving from the open category onto a neighbour under its items switches at once over a larger part of the neighbour (up to 65% of its depth, before half); only near its outer edge, on the way to an item, the neighbour waits for the cursor to rest.
- The ring's room for categories follows what it shows: 12 places minus Favorites and Recent when they are turned on (10 with both, 11 with one, 12 with neither). Before, it was always 10.
- The editor marks the categories the wheel has no room for with a *not in the wheel* line above the first of them, and fades them (icon too); Favorites is faded while *Show Favorites* is off.
- Without Favorites, Recent takes the top place when it is free (in Boxes it has the top spot alone).

## 1.3.0

### New

- **Ring wheel**, now the default: the wheel is round. *Wheel style* on the General page (next to the theme) brings back the boxes (*Boxes*). The ring: a hub in the middle, the categories in 12 sectors around it and the items of the open category in arcs of up to 8 sectors outside it, centred over the category; 8 more items make another arc further out (up to 24). Each sector shows its icon near the middle and its label further out. Icons turn with their sector (upright at the top, bottom and sides); labels stay level. A label of several words that does not fit wraps to two lines; one still too long is cut short, and the hub shows the full name of the item under the cursor. Items in the further arcs are as wide as in the first. Pointing anywhere in a sector, or further out in its direction, selects it; a click anywhere on an item's sector uses it. The ring has room for Favorites, Recent and 10 categories (the editor marks the rest). *Arrange* works on the ring too: drag a category to another place (onto another category to swap them), click it to reorder its items; Favorites stays at the top. Recent takes a free place, next to Favorites when one is free there (or the place you drag it to, kept in the profile and in export), and never pushes a category aside; nothing is kept free for it. Dropping a category or Recent on another swaps the two. A drag on the ring puts the arranged categories exactly on the ring's places, so in Boxes they may then stand up to 15 degrees from where they were. Holding Shift shows Arrange and Options inside the hub. All three themes have their own ring, each with a soft shadow under it: Modern flat with a blue stripe on the active sector, Classic with thin outlines and a blue light on the active sector, Blizzard with gilded metal frames and diamond caps, a grained fill and a golden light on the active sector. *Preview* shows the chosen style.
- **What's new**: after an update a small popup sums up what is new; *Show more* opens a window with every version's notes (newest first, with pictures). *What's new* at the bottom of the options (next to Close) and `/charades whatsnew` open it any time, and the options title shows the version. A new install gets a short welcome with where to start instead. *Show what's new after an update* on the General page turns the popup off.
- **Conditions of Charades** that macros do not have, about you: `[drawn]` holds while you have a weapon in hand (`[nodrawn]` while you do not), and `[item:6256]` while that item is equipped. Several items with `/` hold when any of them is equipped (`[item:6256/6365]`), and an item name works too (`[item:Fishing Pole]`). They mix with the macro conditions: `[drawn, combat] /y Charge! | /e draws a blade`.

### Fixed

- `/queue (...)` in a variant other than the first (`/wave | /queue (/bow; Hi)`) is now a whole sequence; before, the `;` inside it split the step.

### Changed

- Back in the middle of the wheel (both styles), the open category closes and nothing is selected, so releasing the key there does nothing; pointing at a category opens it again.
- Recent is off by default on a new install (turn it on on the General page); an existing install keeps its setting.
- Items from 1.2 (saved or imported) whose text starts with brackets that now read as these conditions, such as `[Drawn] blade`, get a `\` in front, so they keep saying what they said.

## 1.2.0

### New

- **Conditions.** A variant, a step or a group may start with macro conditions: `[exists] /e waves at %t | /wave` waves at your target when you have one and just waves otherwise. The conditions are the ones macros know (`exists`, `help`, `harm`, `dead`, `combat`, `mounted`, `group`, `stealth`, `equipped:<type>`, `mod:alt` and more), written the same way: `,` is "and", `[a][b]` is "or", `no` in front negates, `@focus` asks about another unit (by its game name such as `focus`, `party2` or `mouseover`; a character's name, as in `[@Thrall]`, is not read as a unit, so such brackets stay text). Variants whose conditions hold win over variants without conditions (the fallback); among them one is picked at random. A step with nothing to pick is skipped and takes no time of its own; when the conditions leave nothing of the action, a line in chat says so. `[exists] (/e waves at %t | /e nods to %t) | /wave` puts one condition on a whole group, `[combat] | /dance` does nothing in combat.
- Each step is checked when its turn comes: after its pause, or for a step that waits for you, on the click that sends it. So `/equip Fishing Pole; [equipped:Fishing Pole] /e casts a line` sees the pole the first step put on. `mod:` is the exception: it counts the modifier keys held when you used the item.
- The sequence panel shows the steps ahead as they would come out right now and follows the game while the sequence runs: a step that depends on conditions is lighter, a step that would be skipped is struck through, and pointing at a step lists its variants with their conditions. The step that waits for you always shows exactly what the next click sends.
- Brackets count as conditions only when every condition in them is one the game knows, so text such as `[OOC] brb` stays text; `\[` is a `[` of the text.
- Item tooltips say when an item has conditions; the action help ("?") has examples.

### Changed

- Items from 1.1 (saved or imported) whose text starts with brackets that would now read as conditions, such as `[Help] Need a healer` or `[Party] inv`, get a `\` in front (`\[Help] Need a healer`), so they keep saying what they said. A `\[` they already had gets one more `\`, so it stays a backslash and a bracket.
- An action can now be up to 750 characters long (was 500), so 1.1 actions keep their end after getting a `\`.
- `/queue` in front of a step with variants now holds for whichever variant is picked: `/queue /e hugs %t | /e waves` waits for you before either one. Before, only the first variant waited.

## 1.1.1

### Changed

- New, more modern Charades icon on the minimap button, in the sequence panel and in the AddOns list. The drama masks icon you can pick for your own items stays as it was.

## 1.1.0

### Fixed

- Chat text (`/e`, `/s`, `/y`, text without a slash) caused an ADDON_ACTION_BLOCKED error on clients that protect chat. It is now sent through a secure button, the way a macro sends it: when you click an item in the menu, the quick menu or the wheel, release the wheel key, or press a favorite's key. Party, guild, officer, raid, raid warning, instance, whisper, reply and channel messages (`/p`, `/g`, `/o`, `/raid`, `/rw`, `/i`, `/w`, `/r`, `/1` to `/9`) work the same way; before, they were only put into the chat box. `/cast`, `/use`, `/target` and other protected commands now work too, outside combat.
- Export and import broke some accented letters (such as í and č) in names and texts.
- Emotes that the client defines twice (such as `/incoming`) appeared twice in the All emotes view.
- Clicking a category row in the minimap quick menu raised a Lua error.

### New

- **Sequence panel and waiting steps.** Chat text after a pause in a sequence can only be sent by a click or key press, so the sequence stops there and waits for you instead of sending it early; the next steps follow after it. Continue with the panel's *Continue* button, the new *Continue the sequence* key binding, or by using the same action again; *Cancel* (button or key binding) stops the sequence. `/queue <step>` makes any step wait for you. The panel shows every step (done, running, counting down, waiting for you); show it when needed (default), while running or always, with an optional soft sound when a step waits. In combat, waiting chat text waits until combat ends.
- **Recent**: the last used items, right next to Favorites: its own section in the menu, a node beside Favorites in the wheel and a submenu with Favorites in the quick menu. Turn it on or off and set how many items (1 to 20, default 8, also typed) on the General page; *Clear recent* empties it. Kept in the profile, not exported.
- **Arrange the wheel.** *Arrange in wheel* (in the editor above the categories, or `/charades wheel`) opens the wheel in the middle of the screen: drag categories along the ring (15° steps); other categories move aside right away, and a new category never moves the ones you placed. Click a category there to show its actions and drag them into a new order (the same order as in the menu and the editor). *Reset layout* puts the built-in categories back to their default places. The sequence panel can be moved there too. Kept in the profile and in export.
- **Arrange and Options icons in the wheel**: hold a key (Shift by default; Ctrl or Alt on the General page) in the open wheel to see two icons in the middle, Arrange and a round Options button. Click one, or release the wheel key right on it. Can be turned off; hidden in combat.
- **Themes** for the wheel and the sequence panel: Modern (default), Classic and Blizzard, with a Preview of the wheel on the General page.
- **Icon colours**: every item and category can have its own icon colour from a palette next to its icon in the editor (the first row holds the icons' own colours), its default colour, or None for the symbol alone without a tile. The Modern theme draws icon tiles flat. Kept in the profile and in export.
- **100 new bundled icons** (food and drink, weather and nature, animals, fantasy and adventure, gestures and moods, music and things), 276 in all.
- **Variants**: a step can offer several versions separated by `|`, and one is picked at random each time: `/dance; Hello there | Well met | Hi` dances, then says one of the greetings. Parentheses make a whole sequence one version: `(/bow; Well met) | (/wave; Hi)`, and `/queue (/bow; Hi) | (/wave; Hello)` waits for you before the picked one. `\|` and `\(` are those characters inside the text. Parentheses in ordinary text (such as `:)` or `(waves)`) stay text, and so does `(OOC: brb; back soon)` on its own; as one of several versions, or with a command such as `/bow` inside, parentheses with `;` inside are a sequence. Item links, colours and other game codes in an action stay as they are.
- *Try* in the editor runs the typed action without saving it; an icon button next to the Action field opens it in a larger field, one step per line; a whole sequence used as a variant spreads over lines between `(` and `)`, and nothing else in the action changes.
- Item tooltips say when an item has variants or sends chat text.
- `%t` (your target's name) in chat text is documented.

### Changed

- Wheel: the actions of a category stand in a curved column beside it (Favorites to the left, Recent to the right), up to 8 per column, filled in order so adding an action moves nothing else. A category opens as soon as the cursor moves slowly over it or stops on it; a quick flick across it on the way to an action does not switch. The ring is never too small for a few categories, and the wheel shows up to 12 categories and 24 actions per category. The built-in categories have default places (Signals and Reactions on the left; Social, Moods and Rest on the right); places you set yourself are kept, saved as clock degrees (0 at the top, clockwise). Boxes show the icon on the left and the text on the right; the Favorites node shows a star.
- Editor: categories have move and delete buttons in their rows; selecting a category puts its name in the field, ready to rename with Enter; one Add / Save button and *New item*; example text in empty fields; a "?" with the action help; a scroll bar for long lists; lines where the wheel starts a new column or stops showing actions, and a note when it has no room for a category. *Restore* next to a built-in category's actions restores it; *Restore* next to Categories restores all built-in categories and brings back deleted ones, without touching your own categories or favorites.
- General page in two columns with short descriptions; choices are dropdowns (theme, how to use an item in the wheel, the icon key, the sequence panel, the profile). *Restore all* is now *Restore items and favorites*.
- The icon picker has a scroll bar.

## 1.0.0

First public release.

- Resizable, scrollable menu with favorites (gold) and collapsible categories, search, and an All emotes view with an "animated only" filter.
- Minimap button with a quick menu: open Charades, settings, your favorites listed directly, and categories as submenus; right-click opens the window.
- Radial wheel: hold a key, point at an item and release. Favorites open right under the cursor; optional click-to-confirm and right-click to cancel.
- Actions can be emotes, any slash command, custom text emotes, spoken text or sequences with `/wait`.
- 55 built-in animated emotes in five categories (Social, Moods, Rest, Reactions, Signals), each with its own icon.
- 175 bundled icons plus the classic game icons, with search.
- In-game editor with drag and drop, restore defaults, per-character profiles, and export and import as readable JSON.
- Options split into the editor, General and Key Bindings pages; key bindings for the menu, the wheel and up to 10 favorites can be set right there.
