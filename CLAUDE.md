# Charades

A World of Warcraft addon (Lua 5.1, no libraries): emotes, commands and roleplay text from a menu, a radial wheel and key bindings, edited in Options > AddOns > Charades. It loads in two clients: WoW Forever (interface 16001, `Charades_Camelot.toc`) and retail (120107, `Charades.toc`). Both TOCs list the same files in the same order.

## Files

All files share the addon table `ns` (`local _, ns = ...`). The TOC order is the load order: a file may use at load time only what files above it define.

| File | What it holds |
|---|---|
| `Defaults.lua` | Built-in categories and favorites, for the first run and Restore |
| `Core.lua` | Saved data, profiles, migration of old data, fonts, small shared helpers |
| `Themes.lua` | The look of the wheel and the sequence panel |
| `GameIcons.lua`, `Icons.lua` | Game icon names; icon values, colours, the icon picker |
| `Shortcuts.lua` | `/charades open <window>`: the game's windows per client, the combat check |
| `Channels.lua` | Which chat types need a key press; sending the others directly; a type the game blocks all the same |
| `Actions.lua` | The action language: steps, variants, conditions, running sequences, the simulation for Edit action |
| `Secure.lua` | Chat text and protected commands through secure buttons (a click or key press is required) |
| `CombatPlan.lua`, `CombatCore.lua` | Combat: an action compiled to text for secure code; the secure runner (favorites, Continue, Cancel) and the sequence following its reports |
| `CombatWheel.lua` | Combat: the secure wheel (mouse and gamepad), sharing its pick rules with the wheel on screen |
| `Panel.lua`, `MinimapMenu.lua` | The menu window; the minimap button's quick menu |
| `Gamepad.lua` | The gamepad in the wheel: stick and buttons, keeping the sticks from the character and camera, the pure rules of what they pick and do |
| `GamepadPairs.lua` | Gamepad pairs (a modifier's button held with another) made by Charades, where the game does not act on its gamepad modifiers (WoW Forever) |
| `CombatPairs.lua` | Those pairs in combat: the runner looks at the gamepad at each tick of the state driver clock |
| `GamepadHints.lua` | The button hints under the gamepad wheel: what they say (from the gamepad rules), where they go |
| `GamepadIndicator.lua` | The gamepad wheel's direction indicator: its kinds (a new kind is one entry), where it goes |
| `WheelRing.lua`, `Wheel.lua` | The ring style; the wheel itself, its layout and Arrange in wheel |
| `SequencePanel.lua` | The running action step by step |
| `Transfer.lua` | Export and import of a profile (JSON) |
| `ActionGuide.lua`, `EmoteAnims.lua`, `ActionEditor.lua` | The Edit action window: guide, emote animation tables (generated), window with simulation and model |
| `General.lua`, `KeyBindings.lua`, `GamepadOptions.lua` | Options pages (the others build with General's widgets, `ns.BuildOptionsPage`) |
| `EditorWidgets.lua`, `EditorLogic.lua`, `EditorDrag.lua`, `Editor.lua` | The main options page: widgets; what clicks and typing do (saving as you go, favorites, dialogs); dragging rows; building and drawing it |
| `WhatsNew.lua`, `whatsnew/<version>/` | What's new popup and window; notes per version |
| `Charades.lua` | Slash commands, bindings, start-up |

Data (`ns.data`, the active profile): `categories` (each `{ title, items, icon, iconColor, defaultId, wheelAngle }`, items `{ label, action, icon, iconColor }`) and `favorites`, a list of action strings (a favorite is an action, its key binding is its place in the list).

## Tests

```sh
lua5.1 tests/harness.lua
# or, without a local Lua:
docker run --rm -v "$PWD":/w -w /w charades-lua:5.1 lua5.1 tests/harness.lua
```

Every check prints `OK` or `FAIL`; there must be no `FAIL` and the run must end without an error (CI checks both, plus `luac -p` on every file). Check the exit code too: an error stops the run, and the checks after it never print, so a filter for `FAIL` alone shows nothing wrong.

- `tests/mock.lua` mocks the WoW API. What the cases share (`check`, `log`, `popup`, `cursor`, `ed`, ...) is global there on purpose.
- `tests/harness.lua` loads the addon as `Charades.toc` lists it, then runs `tests/cases/*.lua` in the order it lists them. The cases build on each other. A new check goes into the case file of its area.
- At the end the harness checks the globals: the addon may write only its own (`Charades*`, `BINDING_*`, `SLASH_CHARADES*`) and look up only globals the game has. A forgotten `local` or a local used before its declaration fails here.
- A new check should fail without the change it tests: break the change on purpose once and see it fail.

## Conventions

- English in code, comments, docs and commits. Comments say why, in plain sentences. No em dashes.
- Conventional Commits: `feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `ci:`, `chore:`, with a scope when it helps (`refactor(editor):`).
- User-visible changes go into `CHANGELOG.md` and, when worth telling, `whatsnew/<version>/notes.md`; then `python3 tools/whatsnew.py build` and commit the built files.
- Lua 5.1 allows 200 locals per function (a file is one): share through a table rather than adding more top-level locals to a big file.
- A local function used by code above its definition needs a forward declaration (`local Foo` above, `function Foo()` below; not `local function Foo()` again).
- Protected actions (chat, `/cast`, ...) only work from a hardware click or key press, and nothing secure changes in combat (`InCombatLockdown`).

## Combat

Plan, status and the decisions still open: `docs/combat-wheel-plan.md`. In combat Lua may not change secure frames, attributes or bindings, so what a key does in combat is decided by restricted snippets in the secure runner, loaded when combat starts (`PLAYER_REGEN_DISABLED`, the last moment Lua may). Things the code does not show:

- Out of combat everything must behave exactly as without the combat code; combat code acts only while combat lasts.
- Snippets are Lua strings in `[=[ ]=]` run by the game's restricted environment: no word `function`, no table constructors (`newtable()`), no `GetTime`, only the functions `RestrictedEnvironment.lua` lists, handle methods as `RestrictedFrames.lua` has them. In combat a handle may read only protected frames (`IsShown` of a normal frame errors).
- `tests/mock.lua` is more permissive than the game. Check any claim about secure code against the Blizzard UI source of both clients (`Blizzard_RestrictedAddOnEnvironment`, exported from the game; Gethe/wow-ui-source has retail); mocks of game behaviour follow that source (the hover driver, for example, hides a frame only after the cursor entered it).
- Nothing reaches secure code from Lua in combat except key presses and clicks: a button on the panel cannot tell the runner anything (and a secure button on it would make the whole panel protected). The only clock is a state driver's pulse: the game's 0.2 s, unless made faster for a combat (`CombatPairs.lua`; the wheel keeps its pace with `W.MatchGamePace`).
- The runner and the Lua sequence decide the same things twice: the steps, pauses and variants (`Actions.lua` Expand against `CombatCore.lua` WALK, START, CONTINUE), the wheel's picks (`_point`, `_padpoint` against Wheel.lua and Gamepad.lua). A rule changed on one side changes on the other, with a test in `tests/cases/combat.lua` that both agree.
- Gamepad pairs in WoW Forever are made twice: out of combat by `GamepadPairs.lua` (override bindings), in combat by `CombatPairs.lua` (the runner polls the gamepad at each state driver tick). A rule changed on one side changes on the other; `tests/cases/combat.lua` checks they bind alike. Every key the runner takes for a while is given back through `_ownkey` (CombatCore.lua), which reads "ownkeys" and marks the pairs' bookkeeping (`PBOUND`) as unknown.
- A new field of the combat wheel's layout goes into `HEAD` in `CombatWheel.lua` and the table `Load` builds by those names.

## Releases

Only when the maintainer asks. A release is a PR merged with rebase, then an annotated tag `vX-Y-Z` (for example `v1-5-0`); `.github/workflows/release.yml` packages it (`.pkgmeta` lists what stays out of the zip).
