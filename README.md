<p align="center"><img src="assets/logo.png" width="160" alt="Charades"></p>

# Charades

Emotes, commands and roleplay text at your fingertips: a searchable menu, a radial wheel and key bindings.

## Features

- **Menu** with favorites (gold) and collapsible categories. Resizable, scrollable, with search.
- **Recent**: the items you used last, right next to Favorites in the menu, the wheel and the quick menu. Off by default; turn it on and set how many items on the General page.
- **All emotes view**: every emote the game knows, with an *Animated only* filter. Left-click to use, right-click to add to favorites.
- **Themes**: Modern, Classic or Blizzard for the wheel and the sequence panel.
- **Radial wheel**: hold the wheel key, point at an item, release. Categories sit on the inner ring, Favorites open by default right under the cursor (*Open on Favorites* on the General page; off, the wheel opens with its middle under the cursor). *Show Favorites* takes Favorites out of the wheel and frees its place. A category with only one action is that action: pointing at it and releasing the key (or a click) uses it right away; the categories that open further carry a short bar on their outer edge. Past the categories only the direction counts: a category of one action stays selected as far out as you point its way, and an item stays selected past the end of its arc. *Pick by* on the General page: *Place* (the default, as described) or *Direction*: only the direction from the middle counts, as with a gamepad; point at a category and left-click to show its actions around the whole circle, then point at one (a click in the middle goes back). The actions take one slot each around the circle, or as many slots as set for the category in the editor (*Action slots*, 2 to 24: the most shown around the circle; the actions then keep their slots, the free ones pick nothing). Optional click-to-confirm (release the key to cancel). *Right button*: *Back* (the default) or *Close the wheel*: a right click closes the open category, which stays closed while you point its way, so another category is reached by direction alone; it never closes the wheel. *Arrange in wheel* (in the editor above the categories, or `/charades wheel`) lets you drag the categories along the ring, for example all to the left, and Favorites too (it starts at the top; *Reset layout* puts it back); click a category there to drag its actions into a new order. In the open wheel, hold Shift (or the modifier chosen on the General page) to get two icons in the middle: Arrange, and a round Options button for the addon settings.
- **Wheel size**: 85 % to 150 % on the General page; the ring (or the spacing of the boxes) changes, icons and text keep their size.
- **Text size** for the wheel: 80 % to 150 % on the General page; labels, the name in the middle and the icons grow or shrink with it, and nothing runs out of its place.
- **Gamepad**: bind the wheel to a gamepad button (or a pair such as LT+RT), hold it, point with the stick, let go. Enter opens a category (its items go around the circle), back returns to the categories; button hints under the wheel show what each button does, a dot shows where the stick points. While the wheel is open its stick leaves the camera alone and the other stick still walks, in combat too. The **Gamepad** page sets the stick, the dead zone, the buttons and the gamepad modifiers; `/charades gamepad` says what the game reports. In WoW Forever, where the game ignores its gamepad modifiers, Charades makes the pairs itself (in combat with a delay of up to 0.2 s).
- **In combat**: a favorite's key and the wheel (mouse or gamepad) send chat text and protected commands in combat too, and the Continue key (or using the action again) sends the steps waiting for a press. The sequence panel says which key to press. In WoW Forever with the gamepad UI off, Character, Spellbook, Talents and Professions open in combat from a favorite's key or the wheel.
- **Shortcuts**: `/charades open <window>` opens the game's windows (Character, Spellbook, Talents, Map, Bags, Collections and more; `/charades open` lists them), also as a step of an action, and a built-in **Shortcuts** category holds the common ones.
- **Wheel style**: *Ring* (the default), a round wheel, or *Boxes* (categories and items as boxes). The ring: a hub in the middle, the categories in 12 sectors around it (*Category slots* in the editor, under the categories: 2 to 12, the most it shows, or *Auto*, one per category) and the items of the open category in arcs of up to 8 sectors outside it, centred over the category (8 more items make another arc further out). Point anywhere in a sector; labels wrap to two lines at spaces when needed, are cut short when still too long, and the full name shows in the hub. The ring has room for Favorites, Recent and 10 categories (one more for each of Favorites and Recent turned off); Recent takes a free place (next to Favorites when it can, wherever Favorites is) and never moves a category. Arranging works on its places (drop a category, Favorites or Recent on another to swap them); the Arrange and Options icons sit in the hub. Both styles take their colours from the theme.
- **Actions are flexible**:
  - `/dance` plays an emote with its animation
  - `/anycommand` runs any slash command, including other addons' commands
  - `/e waves happily` sends a custom text emote (`/s` and `/y` work too)
  - `Hello there!` (no slash) is said aloud
  - `/bow; /wait 1; Well met!` runs a sequence
  - `/wave; /queue /e Nice to meet you.; /queue /bow` waits for you before each queued step
  - `/dance; Hello there | Well met | Hi` dances, then says one of the greetings, picked at random each time
  - `(/bow; Well met) | (/wave; Hi)` picks one of two whole sequences; `/queue (/bow; Hi) | (/wave; Hello)` waits for you before the picked one; write `\|` or `\(` for a `|` or `(` inside the text
  - `/e waves at %t` puts your target's name in chat text
  - `[exists] /e waves at %t | /wave` uses macro conditions: with a target it waves at it, otherwise it just waves. The conditions are the ones macros know (`exists`, `combat`, `mounted`, `group`, `equipped:Fishing Pole`, `mod:alt` and more; `,` is "and", `[a][b]` is "or", `no` negates, `@focus` asks about another unit; units go by their game names such as `focus`, `party2` or `targettarget`, not by a character's name). Variants whose conditions hold win over those without conditions; among them one is picked at random, and a step with nothing to pick is skipped (when that leaves nothing of the action, a line in chat says so). `[exists] (/bow; Hi) | /wave` puts conditions on a whole sequence, `[combat] | /dance` does nothing in combat. Each step is checked when its turn comes, so `/equip Fishing Pole; [equipped:Fishing Pole] /e casts a line` sees the pole; `mod:` counts the keys held when you used the item. Charades adds two conditions of its own, about you: `[drawn]` (a weapon in hand, `[nodrawn]` none) and `[item:6256]` (that item equipped; `[item:6256/6365]` either, or an item name). Brackets that are not all known conditions stay text (`[OOC] brb`); write `\[` for a `[` at the start of text.
- **Sequence panel**: shows a running action step by step; steps ahead show what they would do right now, a step that depends on conditions is lighter (point at it for its variants), and one that would be skipped is struck through. A step that waits for you (chat text after a pause, or `/queue`) is sent with *Continue*, its key, or by using the action again; *Cancel* stops the sequence. Shown when needed, while running or always (General page); move it while arranging the wheel.
- **55 animated emotes built in**, sorted into Social, Moods, Rest, Reactions and Signals, plus the Shortcuts category.
- **Icons** for everything: 276 bundled icons made for emotes and roleplay, plus the classic game icons, all searchable. Give any item or category its own icon colour, or no background at all.
- **In-game editor** (Options > AddOns > Charades): add, edit and drag items and categories, favorites, restore defaults.
- **Edit action window** (the button next to the Action field, the "?" there, or `/charades actions`): write an action one step per line, see what it would do right now (each step, its pause, where chat goes, which variant is picked and why, what waits for you, typos and unclosed parentheses), without anything being sent; *Play* shows it on a model of your character (emote animations, chat as bubbles); a guide with examples to insert covers everything an action can be.
- **Profiles**: shared across the account or separate per character. Export and import as readable JSON.
- **Key bindings** for the menu, the wheel and favorites 1 to 10, set right in the addon's options (keys, mouse buttons or gamepad buttons).
- **What's new**: after an update a small popup sums up the news in a few lines; *Show more*, *What's new* next to Close at the bottom of the options, or `/charades whatsnew` opens every version's notes. A new install gets a short welcome instead. The popup can be turned off on the General page.

## Usage

- Left-click the minimap button for a quick menu: open Charades, settings, your favorites (listed directly) and your categories as submenus. Click an item to use it.
- Right-click the minimap button, use the Addon Compartment, or type `/charades` to open the Charades window.
- With a broker display (Titan Panel, ChocolateBar, Bazooka and others built on LibDataBroker), Charades shows there too, with the same clicks as the minimap button.
- `/charades help` lists all commands.

## Limitations

- The game only lets some chat (`/s`, `/y`, `/e`, channels like `/2`, text without a slash outdoors) and protected commands (`/cast`, `/use`, `/target`) be sent by a click or key press, the way a macro sends them. Party, raid, guild and whispers go out on their own. Charades sends the protected ones at the start of an action with the click that starts it. Later ones (after a `/wait` or the 2 s pause between steps) cannot go on their own: the sequence stops there and waits until you continue it in the sequence panel, with its key, or by using the action again.
  - In combat the Continue key or using the action again by a favorite's key or the wheel sends them; from the menu they wait until combat ends.
  - Using the action again while it runs continues it: out of combat the next step runs now and the rest keep their pauses; in combat it sends the next step that needs a press, and the emotes before it run at once (in combat Charades cannot tell how far the sequence got).
- Emotes such as `/dance` are not affected and work everywhere, including in combat.
- Condition names with an argument are the game's own words in the client's language: `[equipped:Fishing Pole]` works on an English client only; other languages use their own name for the item type, so such actions do not carry over between languages.
- In the open wheel, the key that shows the Arrange and Options icons (Shift by default) also counts for a `[mod:shift]` variant: holding it on such an item shows the icons in the middle, and using the item still picks that variant.

## What's new notes

The notes the game shows live in `whatsnew/<version>/` (`1-3-0` for 1.3.0). They are separate from `CHANGELOG.md`, which is for CurseForge and GitHub and may say more.

```
whatsnew/1-5-0/
  notes.md       what you write: ordinary Markdown, previews anywhere
  picture.png    the pictures it shows (8-bit RGB or RGBA PNG)
  built/         generated, do not edit: notes.lua and the pictures as TGA for the game
```

1. Write `whatsnew/1-5-0/notes.md` and put its pictures next to it:

   ```markdown
   ---
   version: 1.5.0
   summary:
   - "One short line per news item, for the popup (2 to 4 lines)"
   ---
   ## A heading

   A paragraph with **bold** and `code`.

   - A list item

   ![A picture|512x256](picture.png)
   ```

   Summary lines go in quotes, so editors read the front matter as valid YAML even when a line starts with `` ` `` or holds `: `. Supported in the text: `##` and `###` headings, paragraphs, `- ` list items, `**bold**`, `` `code` `` and pictures with the size they show at (up to 528 wide, the notes column, and 1024 high; give the picture's own proportions, such as 512x341 for a 3:2 screenshot, so no empty band is left; the picture is scaled to fit and centred).
2. Generate `built/` for every version:

   ```
   python3 tools/whatsnew.py build
   ```

   `python3 tools/whatsnew.py check` fails when something in `built/` is out of date.
3. Add `whatsnew\1-5-0\built\notes.lua` to both `.toc` files, after `WhatsNew.lua`, and to the list of files `tests/harness.lua` loads (its What's new checks also count the versions). The popup shows the notes of the version in the TOC's `## Version`; a version without notes shows none.

The packaged addon leaves out `notes.md` and the PNGs; the game only needs `built/`.

## Credits

Icons in the `Icons` folder are drawn from [Lucide](https://lucide.dev) (ISC License).
