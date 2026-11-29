---
version: 1.3.0
summary:
- "A round **ring wheel**, now the default"
- "Prefer the old boxes? **Options > AddOns > Charades > General > Wheel style > Boxes**"
- "New conditions: `[drawn]` (weapon in hand) and `[item:ID]` (item equipped)"
---
## Ring wheel

The wheel is round now: your categories around the middle, and the actions of the open category in arcs outside it. Up to 8 actions fit in one arc; more go into another arc further out.

### Prefer the boxes? Switch back any time

**Options > AddOns > Charades > General > Wheel style > Boxes** brings back the wheel you know, with your categories and actions as they are. The ring has room for 10 categories, Boxes for 12.

![The ring wheel|512x512](ring.png)

- Point anywhere in a sector, or further out in its direction, to pick it.
- Back in the middle (in both styles) the category closes and nothing is picked.
- Long names wrap to two lines or are cut short; the middle shows the full name.
- Hold **Shift** (by default) in the open wheel for Arrange and Options.
- Arrange works on the ring too: drop a category onto another to swap them.
- Each theme has its own ring: Modern flat, Classic with thin lines, Blizzard with gilded frames.

## New conditions

Two conditions macros do not have, both about you:

- `[drawn]` while you have a weapon in hand, `[nodrawn]` while you do not.
- `[item:6256]` while that item is equipped. `[item:6256/6365]` means either, and a name works too: `[item:Fishing Pole]`.

They mix with the macro conditions: `[drawn, exists] /e points the blade at %t | /e looks around`.

Saved actions that start with such a bracket as text, like `[Drawn] blade`, keep working as text.

## Smaller changes

- **Recent** is off by default on a new install (yours stays as it was). In the ring it takes a free place, next to Favorites when one is free there.
- **What's new**: this window. A short summary shows once after an update; turn it off on the General page. **What's new** at the bottom of the options opens it any time.
