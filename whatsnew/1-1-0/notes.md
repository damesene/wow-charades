---
version: 1.1.0
summary:
- "**Sequences and variants**: whole scenes on one key, random greetings"
- "A sequence panel, Recent items, an arrangeable wheel and three themes"
- "Chat text no longer causes ADDON_ACTION_BLOCKED"
---
## Sequences and variants

- `/dance; Hello there | Well met | Hi` dances, then says one greeting at random.
- `(/bow; Well met) | (/wave; Hi)` picks one of two whole sequences.
- `/wave; /queue /e Nice to meet you.` waits for you before the queued step.

## Sequence panel

Shows a running sequence step by step. Chat text after a pause can only be sent by a click, so the sequence waits for you: press **Continue**, its key, or use the action again.

![The sequence panel|256x128](queue.png)

## Wheel and looks

- **Recent**: the items you used last, next to Favorites.
- **Arrange the wheel**: drag categories around it and reorder their actions.
- **Themes**: Modern, Classic and Blizzard.
- Icon colours for every item and category, and 100 new icons.

![Arranging the wheel|512x256](arrange.png)

## Fixed

Chat text is sent the way a macro sends it, so it no longer causes ADDON_ACTION_BLOCKED. Party, guild, whisper and channel messages work too, and so do `/cast`, `/use` and `/target` (outside combat).
