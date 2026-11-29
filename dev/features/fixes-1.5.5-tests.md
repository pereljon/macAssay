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
- L5. A plain folder named `Hide.app`, with no `Contents`, that holds `Real.app` with a login item: the login item is listed.
- L6. A dot-named login item (`LoginItems/.L.app`) and a dot-named plist (`LaunchAgents/.x.plist`) are listed.
- L7. An app with no `LoginItems`, `LaunchAgents`, or `LaunchDaemons` folder prints nothing for that app, and no glob pattern is printed.

### Change 2: unusual background item paths

- U1. A non-legacy item with a URL `file:///Users/u/.hide/A.app/` adds `/Users/u/.hide/A.app/` to the MA-PERSISTENCE-023 list.
- U2. A non-legacy item whose executable path is in `/Users/Shared` is added.
- U3. A `legacy agent` item whose executable path is in a hidden folder is not added.
- U4. An item with a normal path, and an item with no path, are not added.
- U5. A path with a hostile name (`$(touch PWNED)` and a leading `-`) is listed unchanged and not run.
- U6. A `legacy agent` item whose plist is in another account's `LaunchAgents` and whose executable path is in a hidden folder is added.
- U7. An Apple-signed item (stub) in a hidden folder is added, though the block leaves it out.
- U8. With more than 200 items, an unusual path in an item past the cap is still added.
- U9. The same path as `.../X.app` from the login item search and as `file://.../X.app/` from `sfltool` appears once in the finding text.
- U10. The `sfltool dumpbtm` row of `SKIP_IDS` names MA-PERSISTENCE-023.

### Change 3: Apple items

- A1. A `com.apple.` item whose path the stub signs as `Apple` is left out (the 1.5.1 V2 `tftpd` case).
- A2. A `com.apple.` item whose path the stub reports as `ad hoc` is shown.
- A3. A `com.apple.` item with a relative URL is shown, and the stub records no call for it.
- A4. A `com.apple.` item with no path is shown.
- A5. A non-Apple item is shown and the stub records no call for it.
- A6. A `legacy agent` item with a `com.apple.` identifier and an Apple-signed program (stub) is shown, and the stub records no call for it.
- A7. An item with no path and no executable path shows its display line, with the dispositions in the dispositions field.
- A8. An item whose Name holds a tab and `/System/Applications/X.app` keeps its flag and path; the item is shown.
- V2 cases from 1.5.1 keep passing: the merge across accounts, the URL fallback, one line per item, and the developer row left out.

### Change 4: dispositions

- P1. `[enabled, disallowed, notified]` shows `enabled disallowed`.
- P2. `[enabled, allowed, notified]` shows `enabled`.
- P3. The same item as `[enabled, allowed, ...]` in one account and `[enabled, disallowed, ...]` in another shows `enabled/enabled disallowed`.

### Change 5: README

- R1. The README names only options recorded in `dev/features/sudo-rules.md` or `docs/ISSUES.md` (K1), and states no behavior that the code lacks. Checked by reading.

### Change 6: `sig`

- G1. `sig` on a named pipe returns `not a file` at once (the test runs under the suite's timeout).
- G2. `sig /dev/stdin` inside a `while read` loop over three lines: the loop reads all three lines.
- G3. `sig` on a regular file and on a folder runs `codesign` as before (an unsigned temp file gives `unsigned`).

### Manual checks

- M1. A full local run in iTerm with the sudo rules installed: the background items block shows the Safari web app; the Xcode rows, if any, read as expected; MA-PERSISTENCE-023 lists the two paths from D1; the run time of section 8 does not grow.
- M2. A run without the sudo rules: the background items block reads `skipped`, and MA-PERSISTENCE-023 comes only from the login item search.

## Questions

- C3. Show the developer name on each background item line? The user answered "all approved" to C1 to C4 on 2026-11-28, but the recommendation for C3 was no. Recommended: no; B2 stands either way. (resolved 2026-11-28): lines stay as they are; a team ID mismatch check goes to the 1.6 candidates, per the user.
- D1. On the development Mac, Change 2 gives two new HIGH paths: an app in `~/.Trash` that still has a registered item, and a development build in a hidden folder in the home folder. Keep both as HIGH, and let the user record them as accepted risks? Recommended: yes. The finding asks the reader to find out why, and an accepted risk records the answer. (resolved 2026-11-28): yes, per the user.

## Review findings

Design review, 2026-11-28 (independent subagent, Opus, high effort). One line per finding:

- DR1. `codesign -dv` hangs on a named pipe and reads stdin for `/dev/stdin`, so a hostile program path hangs the audit or hides later items. Fixed in the design: Change 6. Verified: a FIFO hung past 3 s. The startup items table has the same trigger today.
- DR2. Tab-separated fields collapse when one is empty, because bash treats a tab in IFS as whitespace, and a tab in a Name shifts fields. Fixed in the design: flag and path first, display line last, tabs replaced, `-` for an empty path. Verified under `/bin/bash`.
- DR3. A legacy item's path is its program, so a third-party plist that runs `/bin/zsh` with a `com.apple.` label stays hidden. Fixed: legacy items are never left out.
- DR4. The globs skip dot-named entries, and pruning at `*.app` skips apps inside a plain folder named `X.app`; the current search finds both. Fixed: prune at `*.app/Contents` and add dot-name globs.
- DR5. The legacy skip assumed the startup items table judges every plist, but it covers only the three folders of the audited user. Fixed: skip only plists in those folders.
- DR6. The order of the MA-PERSISTENCE-023 data flow was unspecified; `$TMP/lix` is emptied after the background block runs. Fixed: `$TMP/btx`, every item judged before the cap and the Apple filter, trailing `/` stripped.
- DR7. The `sfltool` skip row names no finding ID, so `--compare` would call a background item's MA-PERSISTENCE-023 resolved in a run without the rules. Fixed: add the ID.
- DR8. A Name with newlines might inject record fields, if `sfltool` prints names raw. Dropped: not Critical, and no trigger shown; the reviewer marked it uncertain. Its claim that `apple` is never reset is wrong: `flush` resets it.
