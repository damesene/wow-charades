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
| `Actions.lua` | The action language: steps, variants, conditions, running sequences, the simulation for Edit action |
| `Secure.lua` | Chat text and protected commands through secure buttons (a click or key press is required) |
| `Panel.lua`, `MinimapMenu.lua` | The menu window; the minimap button's quick menu |
| `Gamepad.lua` | The gamepad in the wheel: stick and buttons, keeping the sticks from the character and camera, the pure rules of what they pick and do |
| `GamepadPairs.lua` | Gamepad pairs (a modifier's button held with another) made by Charades, where the game does not act on its gamepad modifiers (WoW Forever) |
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

Every check prints `OK` or `FAIL`; there must be no `FAIL` and the run must end without an error (CI checks both, plus `luac -p` on every file).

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

## Releases

Only when the maintainer asks. A release is a PR merged with rebase, then an annotated tag `vX-Y-Z` (for example `v1-5-0`); `.github/workflows/release.yml` packages it (`.pkgmeta` lists what stays out of the zip).
