---
version: 1.9.0
summary:
- "Only a few categories? Give them **bigger slices** of the ring"
- "With a gamepad, a category can have a **fixed number of slots**, so a new action no longer moves the others"
- "**Favorites** no longer has to sit at the top"
---
## Bigger slices for fewer categories

The ring always had 12 slots, even with only four categories in it. **Category slots** in the editor (Options > AddOns > Charades, under the categories) changes that:

- **12 slots** is the default and keeps the ring as it was.
- **2 to 11** makes each slot bigger and easier to hit. The ring shows no more categories than that, counting Favorites and Recent: with 2 slots and five categories you see the first two. The editor marks the rest as not in the wheel.
- **Auto** gives the ring one slot per category. Adding a category then shifts the others round, which a fixed number does not.

![Four categories, each a quarter of the ring; Rest open with its actions around the circle|480x481](wheel-places.png)

Arrange in wheel snaps to the slots you choose.

## Actions in fixed spots around the circle

With a gamepad, or with Pick by: Direction, a category's actions are laid out around the whole circle. A new setting in the editor, under Category slots, decides how: **Action slots**.

- **Auto** (the default): one slot per action, each as big as possible.
- **2 to 24**: a fixed layout. A new action takes the next free slot and the others stay where they were, so your thumb can learn where things are. Unused slots are drawn empty, and pointing at one does nothing. Only that many actions show around the circle; the editor marks where it ends.

**Set for all** applies the same number to every category and to Favorites. It works in combat too and is saved in exports.

## Move Favorites

In **Arrange in wheel**, Favorites can be dragged like any category. In the ring, drop it on another slot and the category there swaps with it. In Boxes, drop it on any free spot. Recent follows it, and Open on Favorites still opens the wheel with Favorites under the cursor. To put it back at the top, drag it there or use **Reset layout**.

## Other changes

- Around the circle there are no more gaps between actions: each one fills its share of the ring.
