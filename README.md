# RollTally

See at a glance who picked **Need**, **Greed** or **Pass** on every loot roll in your group or raid.

When an item is rolled on, RollTally opens a small, clean window that tracks the roll live:

- **Who chose what:** Need, Greed, Pass (and Transmog / Disenchant where the game has them), color-coded
- **Roll numbers** next to each name, sorted from highest to lowest
- **Who is still deciding:** players who haven't picked yet, plus a "7 / 10" counter
- **The winner**, highlighted once the roll is done
- **One card per item**, with the item's quality color, tooltip on hover and Shift-click to link it in chat

## Group loot overview

Switch the window to **Group** to see how many items each member has won in the current dungeon or raid:

- Wins on **Need** and **Greed** are counted separately, plus a total
- Every group member is listed, including those who haven't won anything yet
- Hover a name to see the items they won
- Counting starts fresh when you enter a new instance, or click **Reset** to start over
- The counts survive `/reload` and disconnects

Only won rolls of uncommon (green) quality and above are counted. Items picked up directly, master-looted or traded afterwards are not tracked.

## Loot history

The **Items** view lists every item won in the current dungeon or raid, newest first:

- One slim line per item: who won it and the winning roll, colored by Need or Greed
- Hover for the item tooltip and the time it was won, Shift-click to link it in chat
- Scroll with the mouse wheel when there are more than 10 items

It uses the same counting as the group overview, so it resets with it.

## Built for WoW Forever

RollTally is made and tested for **World of Warcraft: Forever**. It reads the game's own loot messages, so it works with any client language, and it handles Forever's first-and-last-name characters correctly.

## Clean and out of the way

- Long lists collapse automatically: if nobody in a group rolled (e.g. everyone greeded but someone won on Need), you just see "9 players", with the full list in a tooltip
- Finished rolls fade out after a while, and the window closes itself when nothing is left
- Right-click an item to remove it from the list yourself

## Settings

Click the gear icon in the window, type `/rt config`, or open **Options → AddOns → RollTally**.

- Open the window automatically on rolls
- Close it when no rolls are left
- Show roll numbers / players who haven't chosen
- Lock the window in place
- Max items shown, how long finished rolls stay, window scale and background opacity

## Slash commands

| Command | What it does |
| --- | --- |
| `/rt` | Show or hide the window |
| `/rt group` | Open the group loot overview |
| `/rt items` | Open the loot history |
| `/rt config` | Open the settings |
| `/rt test` | Show a test entry |
| `/rt clear` | Clear the list |
| `/rt reset` | Reset the window position |

## Feedback

Found a bug or a loot message RollTally doesn't pick up? Please open an issue on GitHub and, if you can, paste the loot lines from your chat.
