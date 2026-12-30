# Release

1. Set `## Version` in `Wuber_MapGroups.toc` and add an entry to `CHANGELOG.md`.
2. Run the tests (`tests/README.md`).
3. Run `python3 release/build.py`. It writes `dist/Wuber_MapGroups-<version>.zip` (not in git).
4. Upload the ZIP to CurseForge for WoW Forever. Required dependency: Wuber. Optional: OpenMap, Questie.

For the project page: `curseforge-description.md`, `logo-400.png` and `screenshots/` (in gallery order).
License there: GPL-3.0.
