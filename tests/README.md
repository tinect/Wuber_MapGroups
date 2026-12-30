# Tests

They run the addon outside the game, together with the real map modules of an installed Wuber (3.0.0 or newer).
Needs Node.js.

```
cd tests
npm install
npm test
```

Wuber is looked for next to this addon's folder, as in `Interface/AddOns`. Elsewhere: `node run.js /path/to/Wuber`.
`-v` also shows what the tests print.

GitHub runs them with every push and every two hours (`.github/workflows/tests.yml`), with Wuber 3.0.0 and with Wuber's newest
release.

- `map_test.lua`: groups, list, prices, clicks, frame levels, "Wuber only" and the hide button; and that the addon
  leaves a Wuber older than 3.0.0 alone.
- `status_test.lua`: the words of the status button, its click, and which older drivers are shown in grey.
- `speed_test.lua`: the options, and that each part of `Speed.lua` saves the work it is meant to.
- `cache_test.lua`: which drivers survive a `/reload`, a relog and a restart of the client.

The game's map is a simple stand-in (`stub.lua`). How things look, and what is really drawn above what, only shows in the game.
