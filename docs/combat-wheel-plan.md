# Plan: the wheel in combat

Status: in progress on branch `feature/combat-wheel`. Written 2026-12-04, revised 2026-12-06
after a review and a study of other addons and of Blizzard's UI source (what changed is listed at
the end).

Done (2026-12-06), not yet tested in game (the maintainer tests everything at once at the end):

- Phase 2, the channel rules (`Channels.lua`, `/charades chattest`).
- Phase 4 for favorites, the compiler (`CombatPlan.lua`), and phase 5, the runner
  (`CombatCore.lua`): favorites, Continue and Cancel in combat; tests run the real snippets in a
  restricted environment in `tests/mock.lua`.
- The gamepad stick method (phase 7, sticks only), in and out of combat (the old per-event
  blocker is gone, decided 2026-12-07).
- Chat the game blocks after all goes back to waiting for Continue at once.
- Phase 6, the secure wheel core for the mouse (`CombatWheel.lua`): the wheel key points at the
  runner in combat; it places a protected anchor at the cursor (`SetPoint` with `"$cursor"`),
  reads the cursor on it (`GetMousePosition`) on each press and five times a second (a state
  driver resets itself: `SecureStateDriver.lua` evaluates drivers every 0.2 s), and runs one
  selection snippet (`_point`, the rules of `Wheel.lua`'s `OnUpdate`) that the wheel on screen
  also runs every frame, through `loadstring`, on the runner's state. A protected full-screen
  button takes clicks; Escape is bound to the runner while the wheel is open. Tests check every
  item of every category, ring and boxes, against the frames the wheel draws.
- Phase 7, the gamepad wheel in combat: its button, enter and back point at the runner (enter
  and back bound by the snippet while the wheel is open); the runner reads the stick with
  `GetGamePadState` at each press (stick index from `C_GamePad.StickIndexToConfigName`, as
  ConsolePort does) and applies `Gamepad.lua`'s rules without hysteresis; the wheel on screen runs
  the same snippet (`_padpoint`) on the stick it reads itself. Gamepad.lua's own button frame
  stays hidden then, so the buttons reach the bindings.
- Combat starting with the wheel open: the secure wheel takes it over where it is (mouse: the
  anchor placed by Lua before lockdown; gamepad: mode, phase and open category as attributes, the
  stick reading moved to the twins). The release of the key pressed before combat may come to the
  out-of-combat wheel button: a wrapper on that button (`Core.Forward`) passes it to the runner.

Known limits of what is done: a sequence started in combat from the menu is not the runner's, so its chat waits until combat ends; a sequence cancelled with the panel's button (not
the Cancel key) in combat is still the runner's, and using its favorite again continues it.

## Goals

In order of priority:

1. Out of combat everything works as today. Combat support adds a path for combat and leaves
   what the user sees out of combat alone.
2. In combat, as much as the game allows works: emotes, chat text, secure commands (`/cast`,
   `/target`, `/use`, ...), conditions, random variants, favorites, the wheel with mouse and
   gamepad. What the game cannot do in combat is prepared before combat (the value of a Charades
   condition); what cannot be prepared either is limited in a way the user sees, never silently.
3. The user presses Continue only when the game requires a press, in and out of combat.
4. Gamepad in combat: the wheel keeps only its own stick; the other stick still walks (or turns
   the camera), as out of combat.
5. The code stays maintainable: one source of truth for what an action does and for what the
   wheel selects, shared by both paths and covered by the test harness.

## How it works today

- The wheel key, the Continue key and the favorite keys are override bindings that click secure
  buttons (`Secure.lua`, `ns.UpdateSecureKeys`). A click decides the action in insecure code and
  sets `macrotext` in `PreClick` (`ns.StartMacro`, `ns.ContinueMacro`). A marker line
  (`/charadessent <token>`) at the end of the macro tells the insecure code that the macro ran.
- Combat lockdown forbids insecure code to change secure buttons (attributes, show, hide, move)
  and to change bindings. So on `PLAYER_REGEN_DISABLED` (`ns.OnCombatStart`, which already relies
  on running before lockdown) the secure buttons step aside: the override bindings are cleared,
  the wheel key falls back to `Charades_Wheel(keystate)`, an open wheel closes, the menu overlay
  hides, and Forever's gamepad pairs are cleared.
- In combat, emotes run (`DoEmote` is not protected); every chat step and secure command waits
  in the sequence with the note "after combat".
- Every chat command counts as protected (`NeedsSecure` in `Actions.lua`), so each one after a
  pause needs Continue, in combat or not.
- Continue sends one step (`ns.ContinueMacro`); the start click sends every protected step before
  the first pause (`ns.StartMacro`).
- Gamepad: a frame (`blocker` in `Gamepad.lua`) takes the stick events and decides per event
  whether to pass them on (`SetPropagateKeyboardInput`), so it keeps the wheel's stick and passes
  the other one. In combat that flag is locked at "keep": both sticks are kept, and since a frame
  that keeps input keeps the gamepad buttons too, the buttons go to an insecure frame
  (`buttons`) instead of their bindings. So in combat the gamepad wheel can only run emotes.

## Facts the design rests on

Sources, read 2026-12-06 (nothing below was tested in game by us):

- **[UI]** Blizzard's UI source (github.com/Gethe/wow-ui-source), branches `forever` and `live`.
  The restricted environment (`Blizzard_RestrictedAddOnEnvironment`) is byte for byte the same on
  both.
- **[CP]** ConsolePort (github.com/seblindfors/ConsolePort): a gamepad addon whose rings work in
  combat. Its TOCs list interface 16001 (WoW Forever).
- **[GSE]** GSE (github.com/TimothyLuke/GSE-Advanced-Macro-Compiler): sequences that run one step
  per key press, in combat. Its TOCs list 16001.
- **[Wiki]** warcraft.wiki.gg pages `API_SendChatMessage` and `Patch_12.0.0/API_changes/notes`.
- **[Blz]** Blizzard forum post "Macro changes now live: target markers and chat messages" (staff,
  2026-03-01).
- **[QC]** QuickComms issue #6 on GitHub: one developer's in-game test of chat from a secure button
  during encounters.

| Fact | Status |
|---|---|
| Insecure code cannot change secure frames or bindings in combat | Known, the addon is built on it |
| `PLAYER_REGEN_DISABLED` runs before lockdown | Relied on today (`ns.OnCombatStart`) |
| The restricted environment exists on WoW Forever | Yes [UI]; CP and GSE use it there |
| Snippets get `random`, `atan2`, `deg`, string functions, `SecureCmdOptionParse`, modifier keys, `GetMouseButtonClicked` | Yes [UI] (`RestrictedEnvironment.lua`) |
| Snippets get no table constructors (`newtable` instead) and no `GetTime` | Yes [UI] |
| A snippet can set and clear override bindings in combat (`SetBindingClick`, `ClearBindings` on a handle) | Yes [UI]; CP binds its ring's buttons this way in combat |
| A snippet can call a method of the insecure frame (`CallMethod`), for drawing | Yes [UI]; CP and GSE use it |
| A snippet can read the mouse over a frame (`GetMousePosition`: 0 to 1 within the frame, nil outside) | Exists [UI]; not used by CP or GSE; to verify in game |
| A snippet can read the stick (`GetGamePadState`) | Yes [UI]; CP reads it once, at the release |
| A snippet can enable and disable a protected frame's gamepad input (`EnableGamePadStick`, `EnableGamePadButton` on a handle) | Exists [UI] |
| A repeating trigger in combat: a state driver that a snippet resets (`RegisterStateDriver(..., '1')`) | CP uses it ("the only timer that runs in combat"); `RegisterAutoHide` also exists [UI] |
| An insecure frame shown only between a raw stick event and its "virtual twin" swallows just that stick, in combat | CP does this; its comment says "Observed, not documented"; to verify in game |
| Chat needing a key press: `/s`, `/y` outdoors, channels always; `/e` too since 12.1.7; party, raid, guild, officer, whispers not | [Wiki] for retail; wording on indoors is unclear; Forever not covered; to verify |
| 12.0 restrictions: during an encounter, M+ or PvP match macros may still send group chat and whispers (throttled), not guild or custom channels | [Blz]; [QC] saw 2 of 3 presses 0.27 s apart arrive on a boss. Forever has the same restriction API (`C_RestrictedActions`, a `Chat` restriction type) [UI]; whether it applies there is unknown |
| Changing `GamePadCameraYawSpeed`, `GamePadCameraPitchSpeed` in combat | The CVars exist on Forever [UI]; CP changes other gamepad CVars in combat without a guard; not needed if the stick trick works |
| Remapping sticks (`C_GamePad.SetConfig`, `ApplyConfigs`) | Restricted [UI]: not an option in combat |
| The longest `macrotext` that runs; how much data a secure button holds | To measure. GSE loads its steps into the restricted environment in chunks of 253, because "a single secure string is length-limited" |

## Design

### Two paths, one compiled plan

Out of combat the insecure path stays: it decides at click time, with the full action language.
In combat a secure core decides. Both must agree on what an action does, so neither reads the
action string on its own:

- A pure compiler (no WoW calls; the game state it needs is passed in) turns an action into a
  **combat plan**: a list of steps, each with its kind (emote, unprotected chat, protected line,
  shortcut), its pause, whether it is queued, and its variants with their macro conditions and
  any Charades condition already resolved. It reuses the parse tree of `Actions.lua`.
- The combat plan is **data**. One generic secure runner (a handful of snippets written once)
  interprets it. No snippet is generated per action. GSE shows the loading: its steps go into the
  button's restricted environment as long strings in chunks, parsed there once, rather than one
  attribute per step; we measure which way holds a full profile.
- In combat the insecure sequence follows the plan the secure core runs (the runner tells it
  through `CallMethod`) instead of expanding the action again, so the sequence panel shows what
  really happens.

### When a press is needed

A press is needed only for a step the game protects. The compiler marks each step; the rule is
one table per client, consulted when the step's turn comes (it may depend on being in an
instance):

- **Emotes**: no press (as today).
- **Party, raid, instance, guild, officer, whispers**: no press by the sources above; sent by the
  insecure timer after their pause, in and out of combat, no secure core needed. During an
  encounter guild chat is blocked and group chat is throttled for everyone: the step then says so.
- **`/s`, `/y`, `/e` outdoors, numbered channels, secure commands**: a press. Since 12.1.7 this
  includes `/e`, so most roleplay text after a pause still needs Continue outdoors. Inside
  instances `/s`, `/y` and `/e` may not need it: the spike decides.
- **Batching**: one press sends every protected step that is due without a pause between them
  (an explicit `/wait 0`), not only the current one. Group chat in an encounter is throttled, so
  there batching sends at most one group line per press.
- **Shortcuts**: out of combat a window waits for a click (our code opening it taints the game's
  panel); in combat the insecure part opens the windows the game does not protect and says so for
  the rest (as today), except WoW Forever's Character, Spellbook, Talents and Professions without the gamepad UI:
  the runner's press sends `/click` on the game's micro button (Shortcuts.CombatClickLine).

The Edit action window shows which steps need a press and why ("`/s` outdoors needs a key
press"), so the user can write actions that need no Continue.

### Choices in combat

- **Macro conditions** (`[combat]`, `[harm]`, `[exists]`, `[equipped:...]`, ...): the runner
  evaluates them with `SecureCmdOptionParse` at the press that sends the step, so they stay lazy as
  out of combat (an `/equip` followed by `[equipped:...]` still works). Unprotected steps are
  evaluated by the insecure part when their turn comes, as today. (GSE leaves conditions to the
  macro; that is not enough for us, since `/s` has no conditions.)
- **`[mod:]`**: the state of the press that started the action (as out of combat); the start
  snippet stores it.
- **Charades' own conditions** (`[drawn]`, `[item:]`): the restricted environment cannot read
  them. Frozen at the value they had when combat started: `PLAYER_REGEN_DISABLED` loads only these
  values, not the whole plan.
- **Random variants**: the restricted environment has `random`, so the runner picks live in combat,
  as out of combat. Nothing is prepared before combat.
- A choice whose variants mix protected and unprotected steps is decided by the runner at the
  press, and the insecure part shows the result.

### The step runner

The pattern is GSE's: a secure button whose `OnClick` pre-handler (`WrapScript`) writes the next
step's macro into its own attributes, so the same press runs it, then advances its index and calls
the insecure part (`CallMethod`) to redraw. Keys run on release (`typerelease`), as Charades
already does.

Knowing that a step was sent: GSE advances blind. We start the same way, and the insecure part
watches `MACRO_ACTION_BLOCKED`, `MACRO_ACTION_FORBIDDEN` and today's marker line, so the panel
says when a step was not sent. In combat the insecure part cannot move the runner back (it cannot
set attributes), so such a step is lost until combat ends. If the spike shows this happens in
practice, the fix is a `/click` line at the end of each combat macro whose snippet advances the
index: the index then moves only when the macro reached its end.

Resets: when a sequence ends, is cancelled or combat ends, every piece of the runner's state
resets together (GSE resets only part of its state in places, a bug to avoid).

### Selection

"Where the cursor or stick points" to "which category or item" is a pure function, written once
in the subset of Lua both the restricted environment and normal code accept (no table
constructors). Its source is kept as a string: `loadstring` turns it into the insecure function
(and the tests'), and the same text goes into the snippet. The tables it reads (slot angles, arc
widths, item counts) are loaded out of combat and also feed the drawing.

Like ConsolePort, the core reads the stick or the mouse only at the press that decides (enter,
release, click), and the insecure wheel draws the highlight live from the same function. Restricted
code reading at a press has no history, so in combat the pick has no hysteresis on either side:
what is drawn is what the press uses. (ConsolePort has no hysteresis at all.)

Mouse: `GetMousePosition` on a protected frame that covers the wheel gives the cursor as a
fraction of the frame; the offset from the wheel's middle follows from the frame's size. The
restricted environment refuses to tell whether an insecure frame is under the mouse, so the box
style must also select by geometry, not by `IsMouseOver` on its boxes.

Opening a category without a press: secure code has no clock, but a state driver reset by its own
snippet pulses (ConsolePort's "layerpulse"). If the pulse is regular enough, the core can open a
category after the cursor rests on it, as out of combat; otherwise hover opens at once (mouse) and
the enter button opens (gamepad).

### Gamepad in combat

- The wheel's buttons (enter, back, release) are override bindings to the secure core, set by a
  snippet when the wheel opens and cleared when it closes (as ConsolePort does in combat).
- The sticks: ConsolePort's method. The game sends each stick's raw event (`Left`, `Right`, `Gyro`)
  and then a "virtual twin" (`Movement`, `Camera`, `Look`) it acts on. A frame whose propagation is
  fixed at "keep" is shown on the wheel stick's raw event and hidden at the end of the frame: it
  swallows only that stick's twin. Show and hide work in combat; the propagation flag never
  changes. The other stick walks or turns, the buttons reach their bindings, and it works for the
  left stick as well as the right.
- If the spike shows the trick failing on a client, the fallback is the camera speed CVars set to
  0 while the wheel is open (right stick only, saved and restored after a crash).
- The same mechanism keeps the stick out of combat too (one way of blocking, decided 2026-12-07):
  no delay, the buttons are never touched. Tried in game in WoW Forever, not on retail.
- Forever's gamepad pairs in combat (CombatPairs.lua): LT and RT switch Forever's action bars, so
  neither the modifier's button nor the pair's button may be taken. The runner asks the gamepad
  at each tick of the state driver clock (`GetGamePadState`, in the restricted environment of
  both clients [UI]) and, while the modifier's button is held, binds the pair's button to the
  runner (`SetBindingClick` in a snippet); let go, the button gets its own binding back. A delay
  of up to one tick. The clock's pace is the game's `SecureStateDriverManager` attribute
  `updatetime` (0.2 s): the Gamepad page may make it faster for the combat (every state driver
  of the game and of other addons then runs that often; the value before is put back, and the
  wheel's own tick skips every other one so its rest and hysteresis keep their pace). A button
  let go is switched at the second tick that sees it up. Not tried in game: whether Forever's
  gamepad state reports LT held in combat, and whether setting `updatetime` from an addon
  taints the game's state driver clock (it is set through the same attribute channel
  `RegisterStateDriver` uses; no addon looked at sets it). Test with `/console taintLog 1`.

### Entry points in combat

| Entry | In combat |
|---|---|
| Favorite keys | Their bindings stay through combat, each with its compiled plan; the runner applies conditions and picks at the press. No selection: the simplest part, delivered first |
| Continue key and using an action again | The runner runs the next protected step of the running plan |
| The wheel (mouse) | The secure core: selection, start of the action |
| The wheel (gamepad) | As above, with the stick method from "Gamepad in combat" |
| The menu window and the minimap quick menu | The overlay cannot move in combat: emotes and unprotected chat only, protected steps wait with "after combat" (as today). Possible later: a secure button per row, prepared before combat |

### Moving into and out of combat

- Combat starts with the wheel open: the core takes over the open category and the selection at
  `PLAYER_REGEN_DISABLED` (today the wheel closes).
- Combat starts while a sequence runs: its index and decided choices are loaded into the runner at
  `PLAYER_REGEN_DISABLED` (the plan is compiled already).
- Combat ends while a sequence runs: the insecure sequence takes over at the runner's index.
- Compile on login, after every edit, on profile change and when combat ends. Editing, Arrange in
  wheel and the preview stay out of combat; GSE queues changes made in combat until it ends, which
  is what Charades does by not allowing them.

## Restrictions in combat

| Feature | In combat |
|---|---|
| Emotes, chat text, secure commands at the start of an action | Work |
| Party, raid, guild, whisper chat after a pause | Works on its own (guild is blocked in encounters, group chat throttled) |
| `/s`, `/y`, `/e` outdoors and secure commands after a pause | Continue (the game requires a press) |
| Macro conditions | Work, evaluated at the press as out of combat |
| Random variants | Work, picked live |
| Charades' own conditions (`[drawn]`, `[item:]`) | Frozen at the start of combat |
| Opening a category (mouse) | Followed frame by frame (an auto-hide probe the size of a quick step); a quick flick does not open; after a fast move the probe is found again at the next tick (up to 0.2 s); the screen shows the open category as the runner has it |
| Picking (gamepad) | As out of combat, with the same hysteresis between two places |
| Past the categories (mouse) | As out of combat: only the direction counts, by the same snippet (`_point`); a click there in the ring uses what is selected. A test points in every direction from two open categories, ring and boxes, out of combat and in combat |
| Items around the circle (gamepad, Pick by: Direction), Boxes | Picked by the direction each box really has on its ellipse, as the wheel places it when combat starts (with and without the gamepad's button hints). Changing the button hints or the text size in combat moves the boxes but not what the runner picks until combat ends |
| Pick by: Direction (mouse) | The gamepad's rules (`_padpoint`, mode "dir"): the runner reads the cursor's direction from the middle on the anchor at each tick and each press, a left click is the enter button, the right button the back button unless it closes the wheel (on the categories, back closes the wheel) |
| Right button: Back (mouse, by place) | The runner keeps the category Back closed in `SHUT` (attribute "wshut", for the wheel shown): `_point` keeps it closed while the cursor is on it or points its way past the categories; the middle or any category opening ends it. Wheel.lua's `aim.shut` is the same rule |
| Wheel open when combat starts | Goes on in combat (mouse and gamepad) |
| Recent in the wheel | As it was when combat started |
| Gamepad sticks | The wheel keeps its stick, the other one works |
| Gamepad pairs made by Charades (Forever) | Work from up to one tick (0.2 s, or the Gamepad page's pace) after the modifier's button is pressed; the other order (the pair's button first) does not open the wheel. With the gamepad UI on, the game may bind the pair's button to its own while the wheel is open: the runner binds it again at each tick while it is held; a release missed all the same closes the wheel after three ticks (0.4 to 0.6 s at the game's pace) without using anything (a press shorter than a tick is not seen: Escape, back or the button pressed again ends it) |
| Shortcuts | Unprotected windows open, protected ones say so. WoW Forever's Character, Spellbook, Talents and Professions open with the runner's press through `/click` on the game's micro button (after a pause it waits for Continue), only when the gamepad UI is off as combat starts: with it on the window runs tainted, the game blocks its gamepad bindings and later secret-value comparisons (both tried in game). Lua's `ToggleCharacter` fails in combat with or without the gamepad UI |
| Menu window, quick menu | Protected steps after combat (as today) |
| Editing, Arrange in wheel, preview | After combat (as today) |
| The panel's Cancel button | Says to press the Cancel key (the runner cannot hear of the click); without that key it stops only what Lua runs |
| A `/queue` inside a `/queue` whose first step has nothing that holds | The inner `/queue` keeps the wait for the press to itself: when none of its steps holds either, the outer `/queue`'s next step goes without a press (the sequence would wait). Rare; the fix would merge the groups at the press |
| Using a favorite again | Continues while a step needing a press may still come, even during a pause before an emote, or after the sequence passed over a step whose condition has held since (the runner has no clock and hears of the sequence only through presses): it sends the next step that needs a press, and the emotes before it run at once. Out of combat it continues while the sequence runs, the next step now and the rest with their pauses |

## Phases

### 1. Spikes (decide go or no-go)

Much is now known from the sources. What remains, tested in a small throwaway addon on retail and
WoW Forever:

- Chat: each channel from a timer (no press) and from a press, outdoors, in an instance, in
  combat, in an encounter. This decides the channel table.
- The stick trick: in combat, wheel on the left and on the right stick, does only that stick stop?
  Do the buttons still reach bindings?
- `GetMousePosition` from a snippet over a full-screen protected frame: accurate and scaled right?
- A runner: a snippet writing `macrotext` with `/s` and `/cast` lines on release, in combat, from a
  key, a gamepad button and a mouse click; several lines in one press.
- The pulse: how regular is it, in combat, with a heavy UI?
- Limits: the longest `macrotext`; how much plan data a full profile needs and how it loads best.
- `MACRO_ACTION_BLOCKED` / `FORBIDDEN`: when do they fire, and do they catch a macro that did not
  run?

### 2. Channel rules (can ship before everything else)

The per-client channel table replaces "every chat command is protected". It removes Continue for
group, guild and whisper text in and out of combat, with no secure core. Tests cover the table and
the instance rule. Smaller than hoped: `/s`, `/y` and `/e` outdoors keep needing a press.

### 3. Pure selection

The mouse and stick selection as one shared source string (the ring style has most of it in
`WheelRing.lua`; the box style still asks the frames, `IsMouseOver`). Tests run it directly. Worth
doing early.

### 4. Compiler

Action to combat plan, with the test that for each default action and a fixed game state the plan
gives the same steps as today's `Expand`. The Edit action window shows what the action does in
combat and which steps need a press.

### 5. Runner: favorites and Continue in combat

The generic runner, favorites and Continue kept through combat. The first part the user sees,
without touching the wheel.

### 6. Secure wheel core (mouse)

Selection and start in the core; the insecure wheel draws from what the core tells it. Moving into
and out of combat with the wheel open. Resting to open, if the pulse allows it.

### 7. Gamepad in combat

The stick method (also out of combat, replacing today's per-event propagation), bindings from the
core.

### 8. Feedback and release

The hub or the sequence panel says when something is limited ("[drawn] as at the start of
combat"). CHANGELOG, What's new notes with the restrictions, a short README section.

## Code structure

- New files, so the big ones stay thin (`Wheel.lua` has 2535 lines, `Actions.lua` 1885, and Lua
  5.1 allows 200 locals per file):
  - `Selection.lua`: the shared selection source and its loader.
  - `CombatPlan.lua`: the compiler (pure) and the data layout it writes.
  - `CombatCore.lua`: the secure frames, the runner's snippets, loading, bindings in combat.
  - `Wheel.lua`, `Secure.lua`, `Gamepad.lua` get only hooks: "in combat, draw from the core".
- `Actions.lua` exposes its parse tree and step kinds (through `ns`) to the compiler, and the
  channel rule is one function both paths call.
- Snippets are short Lua source strings in `CombatCore.lua`, with comments; their logic lives in
  the shared source wherever possible. ConsolePort keeps snippets readable with a small rewriter
  (`self:::Method()` becomes `CallMethod`); we keep plain calls unless the snippets grow.
- Tests: `tests/mock.lua` gets a small restricted environment (handles with `SetAttribute`,
  `GetAttribute`, `Show`, `Hide`, `SetBindingClick`, `CallMethod`, `GetMousePosition`, `newtable`,
  `random`, a stubbed `SecureCmdOptionParse`, and none of the globals the real one lacks), running
  the real snippet strings. The equivalence test (phase 4) keeps the two paths from drifting.

## Risks

- The two paths drift apart: one compiler, one selection source, the equivalence test.
- The stick trick is observed behaviour, not documented: it may break with a client update.
  The CVar fallback and the spike on both clients cover it.
- Data limits with large profiles: measured in the spikes; load only what can be reached.
- Behaviour noticed only in combat (frozen conditions): shown in the Edit action window and in
  combat, not just documented.
- Chat rules keep changing (12.1.7 added `/e`): the channel table is data, easy to change, and the
  rule falls back to "needs a press" for anything unknown.
- Throttled group chat in encounters can drop lines sent close together.

## Decisions for the maintainer

- The channel rule (phase 2) also removes Continue presses out of combat. That changes today's
  behaviour, for the better: ship it on its own?
- Out-of-combat stick blocking: decided 2026-12-07, ConsolePort's method in and out of combat.
- Menu window in combat: leave as today, or a secure button per row later?
- Gamepad pairs (Forever) in combat: built by polling (see above), with the pace on the Gamepad
  page (0.2 s by default, the game's own). Is 0.2 s fast enough in game, or should the default
  be 0.1 s?
- The panel's Cancel button in combat now points at the Cancel key. A secure button on the panel
  would make the whole panel protected (it could not show, hide or move in combat), so not that.
- Using a favorite again: decided 2026-12-07. Out of combat it continues while the sequence runs
  (the running pause cut short, the steps after it keep theirs; started anew only once done). In
  combat it stays as it is: the runner has no clock, so it cannot tell a pause before an emote
  from a step waiting for a press, and sends the next step that needs one (the emotes before it
  run at once). A clock from the 0.2 s pulse was turned down (a timing model in snippets).

## Other addons looked at

- **ConsolePort** (supports 16001): rings in combat. Reads the stick in the snippet at release
  only; binds the ring's buttons from snippets in combat; writes the chosen slot's attributes onto
  its own button in `PreClick`; draws the live highlight in insecure code with the same angle
  maths; blocks one stick in combat by showing a frame between the raw and virtual stick events;
  a state-driver pulse as its only timer in combat. It sends no chat from rings.
- **GSE** (supports 16001): one step per press in combat through an `OnClick` pre-handler that
  writes the next step's attributes; steps loaded into the restricted environment in chunks;
  pauses only as counted presses; resets at combat end in insecure code; `CallMethod` to redraw;
  conditions left to the macro. Nothing about chat.
- **Easy Controller Forever** (CurseForge, Forever only): has wheels, but per its notes it is
  disabled in combat and never types into chat, so it offers nothing here.
- **OPie**: radial actions in combat, but its source was not found online for this review; it is
  in its CurseForge download.

## Changes in the 2026-12-06 review

- Goals ordered; "Continue only when required" and "the other stick walks in combat" added.
- Facts checked against Blizzard's UI source for Forever and retail, ConsolePort and GSE; most
  former spikes are answered.
- Chat channels: group, guild and whispers need no press; `/s`, `/y` and, since 12.1.7, `/e` do
  outdoors; 12.0 encounter limits noted.
- Macro conditions at the press with `SecureCmdOptionParse`; random picked live (`random` exists in
  the restricted environment); own conditions frozen at combat start.
- The combat plan as data with one generic runner (GSE's pattern), not generated snippets.
- Gamepad: ConsolePort's stick trick instead of CVars, for both sticks; the old blocker's locked
  flag kept the buttons from their bindings.
- Selection read at the press only, no hysteresis in combat; box style by geometry; resting to
  open a category possible with a state-driver pulse.
- Favorites and Continue first, the wheel after; menu window covered; code structure and a
  restricted environment in the test mock.
