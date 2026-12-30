# Wuber MapGroups

**[Download on CurseForge](https://www.curseforge.com/wow/addons/wuber-mapgroups)**

Unofficial companion addon for [Wuber](https://www.curseforge.com/projects/1813140) on WoW Forever. Not made or
endorsed by Wuber's author. It tidies up Wuber's drivers on the world map and changes no Wuber files.

Requires Wuber (3.0.0 or newer). OpenMap and Questie are supported but optional.

## What it does

- **Groups:** drivers whose pins would overlap become one marker that looks like Wuber's own pin,
  with their number in the middle and the cheapest open price below. Zooming in splits a group, zooming
  out joins it. Drivers on the very same spot stay together. The driver of your ride and your own pin are never grouped.
- **Single drivers:** an open driver in no group has the price below too.
- **Left-click on a group:** a list of its drivers (open, busy, paused; the lowest shown price first
  within each). A row works like a pin: left-click to request, right-click for its destination.
- **One tooltip:** Wuber's card for the place under the cursor stays away while the mouse is on a group.
- **Right-click on a group or a single pin:** opens Wuber's driver list filtered to that destination.
  A group with several destinations uses the most common one.
- **"Hide Wuber" button** in the map's bottom corner. It switches Wuber's own setting
  "Drivers on the world map" and stays there to switch it back on.
- **Status button** above it (`Status.lua`): how many drivers there are, when one was last heard, and whether Wuber
  is looking for more or why it can't (combat, instance, ride). Its tooltip says whether Wuber is live, and when the game server refuses its channel. A click is Wuber's own "Ping drivers", at most every 30 s.
- **Older drivers in grey:** with the map and its window closed Wuber leaves its channel after two minutes and its
  list runs empty some minutes later. Drivers it no longer lists stay for up to 30 minutes after their last word, with
  their age, wherever no current driver is near. Whoever closed, paused or can't be reached is not shown, and nobody is
  after ten minutes in the channel without a word. Saved per character. A click opens the place in Wuber.
- **Under quest icons:** the pins are drawn above the map's art and below quest icons. While
  "Wuber only" is on they are above every icon on the map instead.
- **Age:** a group's tooltip and list say how long ago the last of its drivers was heard, the tooltip also how
  old its oldest entry is (from a minute on).
- **Drivers survive a `/reload`** or a short relog (`Cache.lua`, per character). Wuber forgets them and
  needs minutes to hear them all again. Each keeps the time it was last heard, so Wuber's own rule still
  drops it on time: 150 s after a word on a channel, 660 s after a whisper. Drivers known only from
  another driver's list are not kept, and a new Wuber version starts empty once.

With the game's Gamepad UI on there is no right-click; use the button in the list instead.

## Options

In the game: Options > AddOns > Wuber MapGroups. Every change applies at once.

| Option | Default | |
|---|---|---|
| Grouping distance | 50 px | how close on the screen drivers become one group |
| Drivers needed for a group | 2 | |
| Rows in the driver list | 12 | the mouse wheel reaches the others |
| Price under single drivers | on | |
| Show the age of the data | on | the status button |
| Older drivers in grey | on | |
| Skip needless work | on | see below; the map looks the same |
| Update drivers at most every | as Wuber | up to 2 s; map, lists and nameplates can then be this far behind |
| Icons without rotation | off | the light round the icons and the portal in them stand still |

## Performance (`Speed.lua`)

"Skip needless work" covers what Wuber 3.0.0 does more often than needed:

- Place names are made plain again at every comparison: the results are kept.
- The card by the cursor sorts all drivers ten times a second: once a second is enough, and at once when they change.
- The glow of every pin compares its driver with all others: once per price.
- OpenMap reports every step of a pan or zoom and Wuber redraws all pins each time: now once, 0.3 s after the last.

## After a Wuber update

If a function this addon needs is gone, it says so in chat and does nothing. With wrong pins or
errors, disable this addon first and check whether Wuber alone works.

Please report problems that only happen with this addon here, not to Wuber's author.

## License

GPL-3.0-only, the same as Wuber. See `LICENSE`.
