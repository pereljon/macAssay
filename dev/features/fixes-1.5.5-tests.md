# Login items and background items: tests (version 1.5.5)

This file holds the test plan for `fixes-1.5.5.md` and its review findings. Results go under `## Results` after the build.

## Test plan

Fixture cases run in `dev/test.sh`, with no root and no network. Cases that need `sig` replace it with a stub that reads a fixed table of paths, so the result does not depend on the Mac that runs the suite.

### Change 1: login item search

- V1 cases from 1.5.1 keep passing: an app directly under the root, in a vendor folder, and in a hidden folder; launch agent and daemon plists; the nested-bundle `Info.plist` and the plist in a `LaunchAgents` subfolder are skipped; a hostile app name is listed unchanged and not run.
- L1. An app two folders below the root in a hidden folder (`.hide/sub/X.app`) is listed.
- L2. An app four folders below the root is listed.
- L3. An app inside another app's bundle (`Top.app/Contents/Helpers/In.app`) is not listed.
- L4. A root that does not exist prints nothing and returns success.

### Change 2: unusual background item paths

- U1. A non-legacy item with a URL `file:///Users/u/.hide/A.app/` adds `/Users/u/.hide/A.app/` to the MA-PERSISTENCE-023 list.
- U2. A non-legacy item whose executable path is in `/Users/Shared` is added.
- U3. A `legacy agent` item whose executable path is in a hidden folder is not added.
- U4. An item with a normal path, and an item with no path, are not added.
- U5. A path with a hostile name (`$(touch PWNED)` and a leading `-`) is listed unchanged and not run.

### Change 3: Apple items

- A1. A `com.apple.` item whose path the stub signs as `Apple` is left out (the 1.5.1 V2 `tftpd` case).
- A2. A `com.apple.` item whose path the stub reports as `ad hoc` is shown.
- A3. A `com.apple.` item with a relative URL is shown, and the stub records no call for it.
- A4. A `com.apple.` item with no path is shown.
- A5. A non-Apple item is shown and the stub records no call for it.
- V2 cases from 1.5.1 keep passing: the merge across accounts, the URL fallback, one line per item, and the developer row left out.

### Change 4: dispositions

- P1. `[enabled, disallowed, notified]` shows `enabled disallowed`.
- P2. `[enabled, allowed, notified]` shows `enabled`.
- P3. The same item as `[enabled, allowed, ...]` in one account and `[enabled, disallowed, ...]` in another shows `enabled/enabled disallowed`.

### Change 5: README

- R1. The README names only options recorded in `dev/features/sudo-rules.md` or `docs/ISSUES.md` (K1), and states no behavior that the code lacks. Checked by reading.

### Manual checks

- M1. A full local run in iTerm with the sudo rules installed: the background items block shows the Safari web app; the Xcode rows, if any, read as expected; MA-PERSISTENCE-023 lists the two paths from D1; the run time of section 8 does not grow.
- M2. A run without the sudo rules: the background items block reads `skipped`, and MA-PERSISTENCE-023 comes only from the login item search.

## Questions

- C3. Show the developer name on each background item line? The user answered "all approved" to C1 to C4 on 2026-11-28, but the recommendation for C3 was no. Recommended: no; B2 stands either way.
- D1. On the development Mac, Change 2 gives two new HIGH paths: an app in `~/.Trash` that still has a registered item, and a development build in a hidden folder in the home folder. Keep both as HIGH, and let the user record them as accepted risks? Recommended: yes. The finding asks the reader to find out why, and an accepted risk records the answer.

## Review findings

None yet.
