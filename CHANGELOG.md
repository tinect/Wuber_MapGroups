# Changelog

## 1.2.0

- New: a status button on the map says how many drivers there are, when one was last heard and whether Wuber is looking for more. A click on it searches at once
- New: drivers Wuber no longer lists stay on the map in grey for up to 30 minutes, with their age, so a map opened after a while is not empty
- Both can be switched off in the options
- The option "Update drivers at most every" now names the pace of Wuber 3.0.3

## 1.1.2

- Fixed: with Wuber 3.0.2, the tooltip of a driver could name other drivers nearby as well

## 1.1.1

- Fixed: after zooming, the background of a price tag could cover a large part of the map

## 1.1.0

For Wuber 3.0.0, which this version requires.

- Groups work again: Wuber 3.0.0 draws its pins anew, and version 1.0.0 switched itself off with it
- Groups, list and button follow Wuber's new look and its themes
- Drivers known only by their place, which Wuber now lays round one spot, form one group
- A row of the list takes no click for half a second after it turned into another driver under the mouse
- With "Wuber only" switched on, the pins are above every icon on the map, also the flight points and dungeons of OpenMap and Leatrix Maps
- The price is also shown under an open driver who is in no group
- Options in the game's settings: grouping distance, drivers per group, rows in the list, price under single drivers
- Less work for Wuber on the map: sorting, place names and the pins' glow are not worked out anew each time, and pins are redrawn after OpenMap was moved, not during it
- Optional: update the drivers less often (up to every 2 seconds), and icons without rotation
- A group's tooltip stays away while its list is open
- With a Wuber older than 3.0.0 the addon says so in chat and does nothing
- Removed: asking for drivers while the map is open. Wuber 3.0.0 does that itself

## 1.0.0

First public release, for Wuber 2.9.33.

- Overlapping drivers on the world map become one marker with their number and the cheapest open price
- Left-click lists a group's drivers, right-click opens Wuber filtered to the destination
- Wuber's pins are drawn below quest icons
- "Hide Wuber" button on the map
- The open world map keeps its drivers up to date without Wuber's window
- Age of the information in a group's tooltip and list
- Drivers survive a /reload or a short relog, within Wuber's own expiry times
