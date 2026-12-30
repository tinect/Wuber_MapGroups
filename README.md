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
- **Under quest icons:** the pins are drawn above the map's art and below quest icons. While
  "Wuber only" is on they keep Wuber's own level, or its dimming would cover them.
- **Age:** a group's tooltip and list say how long ago the last of its drivers was heard, the tooltip also how
  old its oldest entry is (from a minute on).
- **Drivers survive a `/reload`** or a short relog (`Cache.lua`, per character). Wuber forgets them and
  needs minutes to hear them all again. Each keeps the time it was last heard, so Wuber's own rule still
  drops it on time: 150 s after a word on a channel, 660 s after a whisper. Drivers known only from
  another driver's list are not kept, and a new Wuber version starts empty once.

With the game's Gamepad UI on there is no right-click; use the button in the list instead.

## Tuning

Constants at the top of `Wuber_MapGroups.lua`: `RADIUS` (50 px, how close pins must be to group),
`MIN_GROUP` (2 drivers), `ROWS` (12 rows in the list), `SMALLEST` (0.85, a group's size on a small map).

## After a Wuber update

If a function this addon needs is gone, it says so in chat and does nothing. With wrong pins or
errors, disable this addon first and check whether Wuber alone works.

Please report problems that only happen with this addon here, not to Wuber's author.

## License

GPL-3.0-only, the same as Wuber. See `LICENSE`.
