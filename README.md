# LootWatch

See at a glance who picked **Need**, **Greed** or **Pass** on every loot roll in your group or raid.

When an item is rolled on, LootWatch opens a small, clean window that tracks the roll live:

- **Who chose what:** Need, Greed, Pass (and Transmog / Disenchant where the game has them), color-coded
- **Roll numbers** next to each name, sorted from highest to lowest
- **Who is still deciding:** players who haven't picked yet, plus a "7 / 10" counter
- **The winner**, highlighted once the roll is done
- **One card per item**, with the item's quality color, tooltip on hover and Shift-click to link it in chat

## Built for WoW Forever

LootWatch is made and tested for **World of Warcraft: Forever**. It reads the game's own loot messages, so it works with any client language, and it handles Forever's first-and-last-name characters correctly.

## Clean and out of the way

- Long lists collapse automatically: if nobody in a group rolled (e.g. everyone greeded but someone won on Need), you just see "9 players", with the full list in a tooltip
- Finished rolls fade out after a while, and the window closes itself when nothing is left
- Right-click an item to remove it from the list yourself

## Settings

Click the gear icon in the window, type `/lw config`, or open **Options → AddOns → LootWatch**.

- Open the window automatically on rolls
- Close it when no rolls are left
- Show roll numbers / players who haven't chosen
- Lock the window in place
- Max items shown, how long finished rolls stay, window scale and background opacity

## Slash commands

| Command | What it does |
| --- | --- |
| `/lw` | Show or hide the window |
| `/lw config` | Open the settings |
| `/lw test` | Show a test entry |
| `/lw clear` | Clear the list |
| `/lw reset` | Reset the window position |

## Feedback

Found a bug or a loot message LootWatch doesn't pick up? Please open an issue on GitHub and, if you can, paste the loot lines from your chat.
