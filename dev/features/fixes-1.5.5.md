---
kind: feature
lifecycle: designing
status: drafted 2026-11-28 from the review of decisions B1 and B2 in fixes-1.5.1.md
---

# Login items and background items (version 1.5.5)

This doc is the plan of record for version 1.5.5: four changes from the second review of decisions B1 and B2 in `fixes-1.5.1.md`, plus a README section. Test cases and review findings live in `fixes-1.5.5-tests.md`. The review item lives in `docs/ISSUES.md` (Next steps).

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

## Change 1: a login item search with no depth limit

### Cause

`app_login_items` (`macassay:1267`) runs `find ROOTS -maxdepth 6` with path patterns. An app two folders below a root, such as `/Applications/Vendor/.hide/X.app`, puts its login item at depth 7. The search misses it, so MA-PERSISTENCE-023 cannot fire for it (decision B1 in `fixes-1.5.1.md` accepted this limit).

### Change

1. Find app bundles at any depth, and do not descend into them: `find ROOTS -name '*.app' -prune -print`.
2. For each app, list the matches of three fixed globs: `Contents/Library/LoginItems/*.app`, `Contents/Library/LaunchAgents/*.plist`, and `Contents/Library/LaunchDaemons/*.plist`.
3. Drop the two `! -path` exclusions. The globs match only direct children, so a file in a nested bundle or a subfolder cannot match.

Measured twice each on the development Mac: the current search took 2.39 s and 0.87 s, and the new search took 0.11 s and 0.04 s. Both listed the same 17 paths.

Neither search looks inside an app bundle for another app, as before.

## Change 2: unusual background item paths

### Cause

The login item search covers only `/Applications` and `~/Applications`. An app elsewhere, such as in a hidden folder under `~/Library`, can register a login item that the search never sees. `sfltool dumpbtm` lists every registered item, wherever its path is.

### Change

1. For each background item that the block shows, take its path: the `Executable Path`, or else the `URL` without a leading `file://`.
2. Skip items whose type starts with `legacy`. They come from launchd plists in the three standard folders, which the startup items table already judges (MA-PERSISTENCE-001).
3. When `unusual_path` matches the path, add it to the MA-PERSISTENCE-023 list.
4. Change the MA-PERSISTENCE-023 text to "Login or background item in an unusual path: PATHS". Update its guidance line and its row in `docs/CHECKS.md`.

On the development Mac this adds two HIGH paths: an app in `~/.Trash` and a development build in a hidden folder in the home folder. Question D1 in `fixes-1.5.5-tests.md` covers them.

## Change 3: Apple items judged by signature

### Cause

`btm_items` leaves out each item whose `Identifier` starts with a number and `.com.apple.`. Any app can claim such an identifier. On the development Mac the filter hides a Safari web app in `~/Applications` and its background task, which the user made and Apple did not sign (`codesign` reports an ad hoc signature).

### Change

1. `btm_items` prints each item as tab-separated fields: type, name, path, dispositions, and a flag for an identifier that claims `com.apple.`.
2. A new function, `btm_report`, reads those lines. It leaves out a flagged item only when its path is absolute and `sig` reports `Apple`. It prints every other item as `TYPE | NAME | PATH | DISPOSITIONS`, as today.
3. `btm_report` calls `sig` only on an absolute path. A relative path, such as `Contents/PlugIns/X.appex`, would resolve against the folder that macAssay runs in.

A flagged item without an absolute path is shown. On the development Mac this adds about nine lines: Xcode and its four plug-ins (signed with an Apple team ID, not as Apple platform code), two background app refresh rows of Apple apps, and the web app and its task. Rejected: letting an item without a path take the verdict of an item with the same identifier, because it adds matching code to save a few lines.

A missing path, such as a URL with percent escapes, makes `sig` report `missing`, so the item is shown. An error therefore shows an item and never hides one.

## Change 4: the second disposition word

`btm_items` keeps the first word of each Disposition, such as `enabled`. When the second word is not `allowed`, it keeps that word too, such as `enabled disallowed`. Distinct values still join with `/`.

All 179 dispositions on the development Mac read `allowed`, so its block does not change. The meaning of `disallowed` comes from training knowledge and is not verified; the change needs no assumption about it.

## Change 5: README section on the sudoers file

Add `### Why a sudoers file` under Privileged checks in `README.md`. It states what the rules allow, why the parsing code stays unprivileged, and why three options were rejected: a root run, the script pinned by SHA-256, and a password asked once. The sources are decisions A1 and approach B in `dev/features/sudo-rules.md` and decision K1 in `docs/ISSUES.md`.

## Release

Version 1.5.5, a patch release. The sudo rules do not change. Update `CHANGELOG.md`, `docs/CHECKS.md` (the background items, login items, and MA-PERSISTENCE-023 rows), `VERSION` in `macassay`, and `docs/ISSUES.md`.

## Decisions

- C1 (2026-11-28, `firm`): replace the depth-limited login item search with the prune-at-app search. Supersedes B1 in `fixes-1.5.1.md`. The rejected option there, a deeper search, had two problems that this search does not have.
- C2 (2026-11-28, `firm`): run `unusual_path` over background item paths for MA-PERSISTENCE-023.
- C3 (2026-11-28): open. Whether to show the developer name on each background item line; see the question in `fixes-1.5.5-tests.md`. B2 in `fixes-1.5.1.md` stands: developer rows stay out, because each holds only a developer name and a list of item IDs, and every item row has its own `Developer Name` field.
- C4 (2026-11-28, `firm`): leave out an Apple-claimed item only when `sig` reports Apple, and show a second disposition word other than `allowed`.
