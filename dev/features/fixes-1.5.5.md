---
kind: feature
lifecycle: building
status: drafted 2026-11-28 from the review of decisions B1 and B2 in fixes-1.5.1.md; approved by the user (E1) and built on fix/1.5.5 2026-11-29
---

# Login items and background items (version 1.5.5)

This doc is the plan of record for version 1.5.5: four changes from the second review of decisions B1 and B2 in `fixes-1.5.1.md`, a README section, and a fix to `sig` from the design review. Test cases and review findings live in `fixes-1.5.5-tests.md`. The review item lives in `docs/ISSUES.md` (Next steps).

Investigated against macOS 27.2.1 (Darwin 27.2.0, arm64) and `macassay` 1.5.4 at commit `b5fd2dc`, on the development Mac. The `sfltool dumpbtm` facts below come from one run through the macAssay sudo rule on that Mac.

## Goal

Find login items in apps at any folder depth, judge background item paths for hidden folders, and stop hiding non-Apple items that claim an Apple identifier. No new finding ID, no new sudo rule, and no new side effect.

## Requirements

1. The login item search finds an app at any depth under `/Applications` and `~/Applications`. Source: the user's approval of C1 (2026-11-28).
2. MA-PERSISTENCE-023 also fires for a background item whose path is unusual. Source: the user's approval of C2 (2026-11-28).
3. The background items block leaves out an item only when Apple signed it. Source: the user's approval of C4 (2026-11-28); review finding R3 in `fixes-1.5.1-tests.md`.
4. The block shows a second disposition word when it is not `allowed`. Source: C4; review finding R5 in `fixes-1.5.1-tests.md`.
5. `README.md` explains why macAssay uses per-command sudoers rules instead of the other options evaluated. Source: the user's request of 2026-11-28.
6. Stock tools under `/bin/bash` 3.2 only. Source: `AGENTS.md` (Design Principles).
7. A path from the audited Mac never makes `sig` hang or read the audit's input. Source: design review finding DR1 (2026-11-28); `AGENTS.md` (Security Context, untrusted input).

## Change 1: a login item search with no depth limit

### Cause

`app_login_items` (`macassay:1267`) runs `find ROOTS -maxdepth 6` with path patterns. An app two folders below a root, such as `/Applications/Vendor/.hide/X.app`, puts its login item at depth 7. The search misses it, so MA-PERSISTENCE-023 cannot fire for it (decision B1 in `fixes-1.5.1.md` accepted this limit).

### Change

1. Find app bundles at any depth, and stop at each bundle's `Contents` folder: `find ROOTS -path '*.app/Contents' -prune -print`. The app is the parent of each printed path. The login item block gets the app from a login item's path with `login_item_app`, which cuts at `/Contents/Library/`, not at the first folder named `.app` (CR1). A plain folder named `X.app` has no `Contents`, so the search descends into it and finds the apps inside (DR4).
2. For each app, list the matches of six fixed globs: `*.app` and `.[!.]*.app` in `Contents/Library/LoginItems`, and `*.plist` and `.[!.]*.plist` in `Contents/Library/LaunchAgents` and `Contents/Library/LaunchDaemons`. The dot-name globs keep the current search's coverage of hidden names (DR4).
3. Skip a glob that matches nothing, which bash returns as the pattern itself: `[ -e "$p" ] || continue`.
4. Drop the two `! -path` exclusions. The globs match only direct children, so a file in a nested bundle or a subfolder cannot match.

Measured twice each on the development Mac: the 1.5.4 search took 2.39 s and 0.87 s, and the built search took 0.18 s and 0.06 s. Both listed the same 17 paths.

Neither search looks inside an app's `Contents` for another app, as before.

## Change 2: unusual background item paths

### Cause

The login item search covers only `/Applications` and `~/Applications`. An app elsewhere, such as in a hidden folder under `~/Library`, can register a login item that the search never sees. `sfltool dumpbtm` lists every registered item, wherever its path is.

### Change

1. For each background item, take its path: the `Executable Path`, or else the `URL` without a leading `file://` and without a trailing `/`.
2. Judge every item, before the 200-line cap of `block` and before the Apple filter of Change 3. An Apple binary copied into a hidden folder still counts (DR6).
3. Skip a `legacy` item only when the startup items table already judges its path. That holds when its plist (the `URL`) is in `/Library/LaunchDaemons`, `/Library/LaunchAgents`, or the audited user's `~/Library/LaunchAgents`, the plist name does not start with a dot, and the path matches the MA-PERSISTENCE-001 pattern. A new function, `startup_unusual`, holds that pattern for both checks. Other accounts' LaunchAgents get only a listing, so their items are judged here (DR5). The table's loop skips dot-named plists, and its pattern leaves out `/private/var/folders`, so those items are judged here too (CR2).
4. `btm_report BTX` writes each path that `unusual_path` matches to the file BTX (`$TMP/btx`). A new function, `unusual_login_items LIX BTX`, merges BTX with the login item list `$TMP/lix`, drops duplicates, and prints the MA-PERSISTENCE-023 text. It reads a missing BTX as empty. The login item block calls it after it fills `$TMP/lix`, so fixtures can test the merge (DR6, TR2).
5. Change the MA-PERSISTENCE-023 text to "Login or background item in an unusual path: PATHS". Update its guidance line and its row in `docs/CHECKS.md`.
6. Add MA-PERSISTENCE-023 to the `sfltool dumpbtm` row of `SKIP_IDS`. Otherwise `--compare` reports a background item's finding as resolved in a run without the sudo rules (DR7). The cost: a run without the rules lists MA-PERSISTENCE-023 as not checked, even though the login item search still runs.

On the development Mac this adds two HIGH paths: an app in `~/.Trash` and a development build in a hidden folder in the home folder. Question D1 in `fixes-1.5.5-tests.md` covers them.

## Change 3: Apple items judged by signature

### Cause

`btm_items` leaves out each item whose `Identifier` starts with a number and `.com.apple.`. Any app can claim such an identifier. On the development Mac the filter hides a Safari web app in `~/Applications` and its background task, which the user made and Apple did not sign (`codesign` reports an ad hoc signature).

### Change

1. `btm_items` prints each item as three tab-separated fields: a flag, the path, and the display line `TYPE | NAME | PATH | DISPOSITIONS`. The flag is `apple` for a non-legacy item whose identifier claims `com.apple.`, `judged` for a legacy item that Change 2 step 3 skips, and `-` otherwise. An empty path prints as `-`. Each value has its tabs replaced by spaces, and the display line comes last, so no text from the Mac can shift the flag or the path (DR2).
2. A new function, `btm_report`, reads those lines. It leaves out an `apple` item only when its path is absolute and `sig` reports `Apple`. It prints the display line of every other item.
3. `btm_report` calls `sig` only on an absolute path. A relative path, such as `Contents/PlugIns/X.appex`, would resolve against the folder that macAssay runs in.
4. A `legacy` item is never left out. Its path is the plist's program, and a shell or `osascript` that runs a third-party script is signed by Apple (DR3).

A flagged item without an absolute path is shown. On the development Mac this adds 11 lines, measured on the real dump: Xcode, Icon Composer, and four of their plug-ins (signed with an Apple team ID, not as Apple platform code), two background app refresh rows of Apple apps, the web app and its task, and `tftpd`. No line is lost. Rejected: letting an item without a path take the verdict of an item with the same identifier, because it adds matching code to save a few lines.

A missing path, such as a URL with percent escapes, makes `sig` report `missing`, so the item is shown. An error therefore shows an item and never hides one.

## Change 4: the second disposition word

`btm_items` keeps the first word of each Disposition, such as `enabled`. When the second word is not `allowed`, it keeps that word too, such as `enabled disallowed`. Distinct values still join with `/`.

All 179 dispositions on the development Mac read `allowed`, so its block does not change. The meaning of `disallowed` comes from training knowledge and is not verified; the change needs no assumption about it.

## Change 5: README section on the sudoers file

Add `### Why a sudoers file` under Privileged checks in `README.md`. It states what the rules allow, why the parsing code stays unprivileged, and why three options were rejected: a root run, the script pinned by SHA-256, and a password asked once. The sources are decisions A1 and approach B in `dev/features/sudo-rules.md` and decision K1 in `docs/ISSUES.md`.

## Change 6: `sig` reads only files and folders

`sig` (`macassay:885`) runs `codesign -dv` on any path that exists. On a named pipe, `codesign` hangs; measured on the development Mac, it was still waiting after 3 s. On `/dev/stdin`, it reads the caller's input, so a `while read` loop loses lines (DR1). A launchd plist can name such a path as its program, and the startup items table calls `sig` on it today.

1. `sig` calls `codesign` only for a regular file or a folder (`-f` or `-d`), and prints `not a file` for any other path that exists.
2. `sig` runs `codesign` with its input from `/dev/null`.

## Release

Version 1.5.5, a patch release. The sudo rules do not change. Update `CHANGELOG.md`, `docs/CHECKS.md` (the background items, login items, and MA-PERSISTENCE-023 rows, and the `sfltool` skip IDs), `VERSION` in `macassay`, and `docs/ISSUES.md`.

## Decisions

- C1 (2026-11-28, `firm`): replace the depth-limited login item search with the prune-at-app search. Supersedes B1 in `fixes-1.5.1.md`. The rejected option there, a deeper search, had two problems that this search does not have.
- C2 (2026-11-28, `firm`): run `unusual_path` over background item paths for MA-PERSISTENCE-023.
- C3 (2026-11-28, `firm`): background item lines stay as they are, with no developer name or team ID. Rejected: the developer name (68 of 144 item records read `(null)`, and it is unchecked display text) and the team ID on each line (an identifier with no lookup). A check that compares the stored team ID with the current signature goes to the 1.6 candidates in `docs/ISSUES.md`. B2 in `fixes-1.5.1.md` stands: developer rows stay out, because each holds only a developer name and a list of item IDs, and every item row has its own `Developer Name` field.
- C4 (2026-11-28, `firm`): leave out an Apple-claimed item only when `sig` reports Apple, and show a second disposition word other than `allowed`.
- D1 (2026-11-28, `firm`): keep the two new MA-PERSISTENCE-023 paths on the development Mac as HIGH; the user records them as accepted risks if they are expected.
- 2026-11-28: the independent design review gave findings DR1 to DR8 (`fixes-1.5.5-tests.md`). DR1 to DR7 are applied above as Change 6 and changes to Changes 1 to 3; DR8 is dropped.
- 2026-11-28: the independent test plan review gave findings TR1 to TR13 (`fixes-1.5.5-tests.md`), all applied; the MA-PERSISTENCE-023 merge moved into `unusual_login_items` so fixtures can reach it.
- E1 (2026-11-29, `firm`): the user approved the design and test plan.
- 2026-11-29: the pre-merge code review gave findings CR1 to CR5 (`fixes-1.5.5-tests.md`). CR1 to CR3 are fixed; CR4 and CR5 are dropped.
