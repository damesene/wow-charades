---
version: 1.8.0
summary:
- "**Pick by: Direction**: the wheel picks by the cursor's direction alone, as with a gamepad"
- "Past the categories **only the direction counts**, and the **right button goes back**"
- "A **Recommended layout** for the gamepad, in one click"
---
## Pick by: Direction

A new setting on the General page, **Pick by**:

- **Place** (the default): the wheel as you know it.
- **Direction**: only the cursor's direction from the middle counts, however far out you go, as with a gamepad. The wheel opens with its middle at the cursor. Point at a category and left-click to see its actions around the whole circle, then point at one and let go of the key (or click). A click in the middle goes back to the categories.

![Picking by direction: the Shortcuts category's actions around the whole circle|510x480](wheel-direction.png)

Arrange in wheel and the preview show the actions around the circle too, and it works in combat.

## Past the categories only the direction counts

Picking by place, once the cursor is past the categories its distance no longer matters:

- A category of one action stays selected as far out as you point its way, also after a quick flick out of the middle.
- An item stays selected a little past the end of its arc.
- In the ring a click anywhere past the categories uses what is selected.
- A small **dot** round the hub shows the direction that counts (the Gamepad page's *Direction* setting turns it off).

## The right button goes back

**Right button** on the General page: **Back** or **Close the wheel**. Back closes the open category and keeps it closed while you point its way, so the category its actions covered is reached by direction alone. Picking by direction it goes back to the categories. It never closes the wheel. Back is the default for new installs; your current setting stays as it was.

## Recommended layout for the gamepad

The **Recommended layout** button on the Gamepad page sets the wheel on **LT+LB**, the right stick to point, **RB** to enter and the right stick's press to go back. Its tooltip lists it, and before anything changes you are asked, with what it would change.

## Fixes

- The ring is sharp at a larger wheel size (150 %) or a large UI scale.
- The wheel no longer stays open after a click while its key is held.
- The gamepad wheel in combat, style Boxes, picks the box the stick points at in a large category (it could pick its neighbour).
