---
version: 1.5.0
summary:
- "**Edit action** shows what an action would do, and plays it on a model of your character"
- "A **guide** to writing actions, with examples to insert"
- "The options **save as you edit**: no Add, Save or Rename to forget, **Revert** puts an item back"
---
## See what an action does

Where to find it: **Options > AddOns > Charades**, select an item (or start a new one) and click the button at the right end of its **Action** field, or the **?** next to "Action". `/charades actions` opens it too, also outside the options.

The **Edit action** window: write the action one step per line, and under it see what it would do right now. Nothing is sent to the game.

![The Edit action window|512x341](edit-action.png)

- Each step with its pause: an emote (with animation or not), chat and where it goes, or a command.
- Which random variant is picked; **Roll again** picks anew.
- Which conditions hold now, and what would wait for you and why.
- Hold **Alt**, **Ctrl** or **Shift** while clicking Roll again to see `[mod:]` variants.
- It warns about typos in commands, groups that do not close and actions that are too long.

**Play** shows it on a model of your character in real time: emotes play their animation and voice, chat appears as a bubble, and a step that would wait for you waits for **Continue**. Click a step to play from it. Drag the model to turn it.

Drag the line under the action field to give the field or the simulation more room; the window can be resized from its corner.

**Done** puts the action into the Action field.

## A guide to writing actions

On the right of the window: everything an action can be, in six topics, from emotes and chat to sequences, random variants and conditions. **Insert** adds an example to your action.

The **Emotes** tab lists every emote the game knows: click one to see it on your character, **Insert** adds it. **Search** above the tabs finds things in all of it.

## Smaller changes

- The options **save as you edit**: an item's name or action shortly after you stop typing, an icon, a colour or Done in Edit action at once, and a category's name too. **New item** (now above the Action field) starts a new item, created as soon as it has an action; **New** (above the category name) creates a category ready to be named. **Add**, **Save** and **Rename** are gone; **Revert** puts an item back as it was when you selected it.
- **Favorites** can be edited in the options: click one, and a new name, icon, colour or action goes to every item with that action, in every category.
- Charades shows in **broker displays** such as Titan Panel or ChocolateBar, with the same clicks as the minimap button.
- **Choose emote** is gone: the Emotes tab in Edit action lists every emote and shows it on your character.
- The **Try** button is gone: it ran the action for real, chat too. Edit action shows what an action does instead.
