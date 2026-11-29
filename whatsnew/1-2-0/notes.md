---
version: 1.2.0
summary:
- "**Conditions**: actions react to your target, combat, mount, equipment and the keys you hold"
---
## Conditions

Start a variant, a step or a group with macro conditions:

- `[exists] /e waves at %t | /wave` waves at your target, or just waves without one.
- `[mod:alt] /cheer | /wave` cheers while you hold Alt.
- `/bow; [group] /p Thanks everyone!` thanks the group only when you are in one.

The conditions macros know work: `exists`, `combat`, `mounted`, `group`, `equipped:`, `mod:`, `@focus` and more. Each step is checked when its turn comes, so `/equip Fishing Pole; [equipped:Fishing Pole] /e casts a line` sees the pole.

The sequence panel shows the steps ahead as they would come out right now; a step that would be skipped is struck through.

Text such as `[OOC] brb` stays text, and saved actions that started with a bracket before keep working as text.
