# Plan: the wheel in combat

Status: plan for later, nothing implemented. Written 2026-12-04.

## Goal

Using an action from the wheel in combat sends its chat text and runs its secure commands
(`/cast`, `/target`, `/use`, ...) the same way it does out of combat, as far as the game allows.
What cannot work in combat is limited in a way the user can see, not silently.

## How it works today

- The wheel key, the Continue key and the favorite keys are override bindings that click secure
  buttons (`Secure.lua`, `ns.UpdateSecureKeys`). A click decides the action in insecure code and
  sets `macrotext` in `PreClick` (`ns.StartMacro`).
- Combat lockdown forbids insecure code to change secure buttons (attributes, show, hide, move)
  and to change bindings. So on `PLAYER_REGEN_DISABLED` the secure buttons step aside: the
  override bindings are cleared, the wheel key falls back to `Charades_Wheel(keystate)`, and an
  open wheel closes.
- In combat, emotes run (`DoEmote` is not protected); chat text and secure commands wait in the
  sequence with the note "after combat".

## The idea

The game forbids insecure code to change secure frames in combat, not secure code. The
restricted environment (SecureHandler templates, `SecureHandlerWrapScript`, frame handles) runs
small Lua snippets in combat that may set attributes on secure buttons, show and hide protected
frames and read attributes. Radial addons that cast in combat work this way (OPie is a known
example; its implementation has not been studied for this plan).

So the wheel gets a secure core:

1. Out of combat, everything the core needs is loaded into attributes: the layout (category and
   item angles), and for every action the macro its use sends.
2. In combat, restricted snippets decide what is selected and set `macrotext` on the click that
   uses it.
3. The insecure wheel only draws: it follows what the secure core decided (`OnAttributeChanged`)
   and never decides anything itself in combat.

## Restrictions in combat

These follow from the restricted environment and are part of the design, shown to the user:

| Feature | In combat |
|---|---|
| Emotes, chat text, secure commands at the start of an action | Work |
| Conditions the macro language has (`[combat]`, `[mod]`, `[harm]`, `[exists]`, ...) | Work: translated into macro conditionals |
| Charades' own conditions (`[drawn]`, `[item:]`, ...) | Frozen: the value from the last load before combat |
| Random variants | Limited: picked before combat (or a few prepared picks taken in turn) |
| Steps after a pause | Each protected step needs a press of Continue; no timers in restricted code |
| Editing actions, Arrange in wheel, the wheel preview | After combat, as today |
| Shortcuts (`/charades open <window>`) | Work as today: insecure code opens the windows the game does not protect; the protected ones (spellbook, talents, collections) only say so in chat. The secure core must keep this: a shortcut step runs in the insecure part, not in the compiled macro |
| Opening a category by resting or moving slowly | Simplified: secure code has no clock, so hover opens at once (mouse) or the enter button opens (gamepad) |

## Phases

### 1. Spikes (decide go or no-go)

Already known from reading ConsolePort's source (December 2026; not tested by us): its radial
reads the stick in restricted code with `GetGamePadState()` (`state.sticks[id]` with `x`, `y`,
`len`), and its TOC lists interface 16001 among the clients it supports. So the gamepad spike
below is likely to pass on retail; WoW Forever still needs a test.

Each spike is a small throwaway addon or branch, tested in game on retail and WoW Forever:

- A secure button whose restricted snippet sets `macrotext` in combat, with `/s` text and a
  `/cast` line: does both run from a key press and from a mouse click?
- Mouse position in restricted code (frame handle methods): accurate enough to compute the angle
  and distance from the wheel's middle?
- Gamepad: can restricted code read the stick direction? If not, does the gamepad's virtual
  cursor move the mouse position that restricted code reads, so the mouse path covers it?
- Limits: the longest `macrotext` that runs, and how many attributes and snippet size are
  practical for 14 categories of up to 24 items.
- Keeping the override bindings through combat: set before combat, not cleared, still clicking
  the secure buttons in combat.
- Whether the template set is there on the WoW Forever client (interface 16001).
- Sticks in combat. Out of combat the stick frame decides per event what it passes on
  (`SetPropagateKeyboardInput`), so the wheel keeps its own stick and the other one walks. In
  combat that flag is locked: today it keeps both sticks, so with the wheel open in combat you
  cannot walk (passing both on would turn the camera while you choose, which nobody wants). Two
  ways to test:
  - Leave the sticks to the game in combat and stop the camera instead: set the game's gamepad
    camera speed CVars (`GamePadCameraYawSpeed`, `GamePadCameraPitchSpeed`, to be confirmed) to 0
    while the wheel is open and back on close. Does the game allow these CVars to change in
    combat? The old values must be saved and put back after a /reload or a crash with the wheel
    open, or the camera stays frozen.
  - Can restricted code change what a frame passes on (a frame handle method), or does
    ConsolePort, which reads the stick in restricted code, keep the camera still some other way?

### 2. Pure selection logic

Move "where the cursor or stick points" to "which category or item" into pure functions without
WoW state (angles in, index out), shared by the insecure wheel and the generated snippet source.
The same tables (slot angles, arc widths, item counts) feed both, so they cannot drift apart.
Tests in `tests/cases` check the functions directly. This phase is worth doing early, already
with the gamepad work, because it costs little and keeps this plan open.

### 3. Action compilation

From an action string, build what combat needs: the macro of its start (steps at the very start,
conditions translated into macro conditionals where the macro language has them), and the macros
of its later protected steps for Continue. Charades' own conditions and random picks are resolved
at compile time. Compile on login, after every edit, on profile change and when combat ends;
`PLAYER_REGEN_DISABLED` is the last moment to load attributes. Tests cover the translation of
conditions and what gets frozen.

### 4. Secure wheel core

- A secure handler owns the wheel state: open, open category, selected item. Key down shows the
  secure catcher and the wheel's protected parts; key up (or the enter button / a click with
  "confirm by click") sets `macrotext` of the selected item and lets the click run it.
- Out of combat the current insecure path can stay as it is (it supports everything); the
  secure core takes over only in combat. This keeps the full action language outside combat and
  limits the risk of the change.
- Continue in combat: a secure button with the compiled later steps of the running action and an
  index the snippet advances on each press. The sequence panel keeps showing the steps (it is
  insecure and only reads).

### 5. Drawing and feedback

The insecure wheel redraws from the core's attributes. In combat the hub or the sequence panel
says when something is limited (for example "random pick made before combat",
"[drawn] as before combat"). The Edit action window could show what an action does in combat.

### 6. Release

CHANGELOG, What's new notes with the restrictions, a short section in the README.

## Risks

- Two implementations of selection (insecure and restricted) drift apart: phase 2 exists for
  this.
- Snippet and attribute limits with large profiles: measured in the spikes.
- Behaviour the user notices only in combat (frozen conditions): the restrictions must be shown,
  not just documented.
- The WoW Forever client may lack parts of the restricted environment: then combat support is
  retail only, detected at runtime.

## Open questions

- Should the out-of-combat path also move to the secure core later, for one implementation, or
  stay insecure for the full action language?
- How many prepared random picks per action, if any?
- Could the secure core open the protected windows too (a secure button with `/click` on the
  game's micro buttons in the compiled macro)? Today they only print a message in combat.
