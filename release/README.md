# Release

1. Set `## Version` in `Wuber_MapGroups.toc` and add an entry to `CHANGELOG.md`.
2. Commit, then push the version as a tag: `git tag v1.2.3 && git push origin main v1.2.3`.

GitHub (`.github/workflows/release.yml`) then runs the tests and lets the BigWigs packager (`.pkgmeta`) publish the ZIP on
GitHub and CurseForge. It needs a CurseForge API token as the repository secret `CF_API_KEY`. Started by hand under "Actions"
it only tests and packages.

By hand: `python3 release/build.py` writes `dist/Wuber_MapGroups-<version>.zip` (not in git), to be uploaded on CurseForge.

For the project page: `curseforge-description.md`, `logo-400.png` and `screenshots/` (in gallery order).
License there: GPL-3.0.
