# Login items and background items: tests (version 1.5.5)

This file holds the test plan for `fixes-1.5.5.md` and its review findings. Results go under `## Results` after the build.

## Test plan

Fixture cases run in `dev/test.sh`, with no root and no network. Cases that need `sig` replace it with a stub, as 1.5.2 W1 replaces `codesign`. The stub returns the value from a fixed table of paths, returns `missing` for any other path, and logs every argument to a file. Cases that check "no call" read that log.

### Change 1: login item search

- V1 cases from 1.5.1 keep passing: an app directly under the root, in a vendor folder, and in a hidden folder; launch agent and daemon plists; the nested-bundle `Info.plist` and the plist in a `LaunchAgents` subfolder are skipped; a hostile app name is listed unchanged and not run.
- L1. An app two folders below the root in a hidden folder (`.hide/sub/X.app`) is listed.
- L2. An app four folders below the root is listed.
- L3. An app inside another app's bundle (`Top.app/Contents/Helpers/In.app`) that has its own `Contents/Library/LoginItems/Y.app`: that login item is not listed.
- L4. A root that does not exist prints nothing and returns success.
- L5. A plain folder named `Hide.app`, with no `Contents`, that holds `Real.app` with a login item: the login item is listed.
- L6. A dot-named login item (`LoginItems/.L.app`) and a dot-named plist (`LaunchAgents/.x.plist`) are listed.
- L7. An app with no `LoginItems`, `LaunchAgents`, or `LaunchDaemons` folder prints nothing for that app, and no output line contains `*`.
- L9. `login_item_app` returns the folder above `Contents/Library` for a login item and for a launchd plist, including an app in a hidden folder inside a plain folder named `Vendor.app` (CR1).
- L8. Known limit, not tested: an app name that holds a newline splits into two lines, so its login item is missed. The current search has the same limit (TR9).

### Change 2: unusual background item paths

The cases run `btm_items | btm_report BTX` on a fixture dump, with `THOME` set, and read the file BTX. The finding cases run `unusual_login_items LIX BTX`, the function that merges both lists and prints the finding text (TR2).

- U1. A non-legacy item with a URL `file:///Users/u/.hide/A.app/` writes the whole line `/Users/u/.hide/A.app` to BTX.
- U2. A non-legacy item whose executable path is in `/Users/Shared` is written.
- U3. A `legacy agent` item whose executable path is in a hidden folder is not written, once for each plist folder the startup items table judges: `/Library/LaunchDaemons`, `/Library/LaunchAgents`, and `$THOME/Library/LaunchAgents`.
- U4. An item with a normal path, and an item with no path, are not written.
- U5. A path with a hostile name (`$(touch PWNED)` and a leading `-`) is written unchanged and not run.
- U6. A `legacy agent` item whose plist is in another account's `LaunchAgents`, and one whose plist is in `$THOME/Library/LaunchAgentsX`, each with an executable path in a hidden folder: both are written.
- U7. An item with a `com.apple.` identifier that the stub signs `Apple`, in a hidden folder, is written, though `btm_report` does not print it.
- U8. A dump of 205 items whose last item has an unusual path: BTX holds that path. `btm_report` prints all 205 lines; `block` applies the cap later.
- U9. `unusual_login_items` with `/Users/u/.hide/X.app` in LIX and the same path in BTX lists it once.
- U10. The `sfltool dumpbtm` row of `SKIP_IDS` names MA-PERSISTENCE-023.
- U11. `unusual_login_items` with one path in LIX and no BTX file (a run without the sudo rules) lists that path and writes nothing to stderr.
- U12. An empty dump prints nothing and leaves BTX empty.
- U14. A legacy item whose plist is dot-named, and one whose program is in `/private/var/folders`, are written; `startup_unusual` matches a hidden folder and not `/private/var/folders` (CR2).
- U13. The finding text reads "Login or background item in an unusual path:", the guidance line for MA-PERSISTENCE-023 matches it, and the `docs/CHECKS.md` row names both sources (grep).

### Change 3: Apple items

- A1. A non-legacy `com.apple.` item with URL `file:///Applications/Real.app/`, which the stub signs `Apple`, is left out. The stub log holds exactly `/Applications/Real.app`.
- A2. A `com.apple.` item whose path the stub reports as `ad hoc` is shown.
- A3. A `com.apple.` item with a relative URL is shown, and the stub log has no entry for it.
- A4. A `com.apple.` item with no path is shown.
- A5. A non-Apple item is shown, and the stub log has no entry for it.
- A6. A `legacy daemon` item with a `com.apple.` identifier and an Apple-signed program (stub) is shown, and the stub log has no entry for it. This replaces the 1.5.1 V2 `tftpd` assertion.
- A7. An item with no path and no executable path shows its display line, with the dispositions in the dispositions field.
- A8. A `com.apple.` item whose Name holds a tab and `/System/Applications/X.app`, and whose real path the stub reports as `ad hoc`: the item is shown, and the stub log holds only the real path. A second item has a tab inside its Executable Path: its flag and path stay in their fields.
- A9. A `com.apple.` item with a percent-escaped URL (`file:///Applications/My%20App.app/`), run with the real `sig`: the item is shown, because the path does not exist.
- V2, rewritten for the three-field output: `btm_items | btm_report BTX` with the stub prints three lines (`Helper`, `Viewer`, and `tftpd`), merges the dispositions across accounts, falls back to the URL, and leaves out the developer row.

### Change 4: dispositions

- P1. `[enabled, disallowed, notified]` shows `enabled disallowed`.
- P2. `[enabled, allowed, notified]` shows `enabled`.
- P3. The same item as `[enabled, allowed, ...]` in one account and `[enabled, disallowed, ...]` in another shows `enabled/enabled disallowed`.

### Change 5: README

- R1. Checked by reading: the README has the heading `Why a sudoers file`; it states what the rules allow and why the parsing code stays unprivileged; it names each of the three rejected options with its reason. Each option and reason traces to `dev/features/sudo-rules.md` or decision K1 in `docs/ISSUES.md`, and no sentence states behavior that the code lacks.

### Change 6: `sig`

- G1. `sig` on a named pipe returns `not a file` at once. Without the fix, it hangs until the suite's watchdog fails it.
- G2. A `while read` loop over a three-line file, given by redirection, calls `sig /dev/stdin` on each line, with a `codesign` stub that reads its input: the loop reads all three lines. A redirected file makes `/dev/stdin` a regular file, so only the `/dev/null` input of step 2 protects the loop. The real `codesign` does not move the shared file offset, so the stub stands in for any reader (CR3).
- G3. `sig` on an unsigned temp file gives `unsigned`, and on a plain temp folder gives `signed`, as before. The `signed` result for an unsigned folder is an existing bug, recorded in `docs/ISSUES.md` (TR11).

### Manual checks

- M1. A full local run in iTerm with the sudo rules installed, against a 1.5.4 run on the same Mac.
  1. The background items block shows the 11 new lines that Change 3 lists: Xcode, Icon Composer, and four plug-ins, two background app refresh rows, the web app and its task, and `tftpd`. No other line is added or lost.
  2. MA-PERSISTENCE-023 lists the two paths from D1.
  3. The `[8/N]` duration on stderr is within a few seconds of the 1.5.4 run. Record both, and the time of the new `find` alone.
- M2. A run without the sudo rules, with `--compare` against the M1 report: the background items block reads `skipped`, and MA-PERSISTENCE-023 reads as not checked, not as resolved.

## Results

Built 2026-11-29 on `fix/1.5.5`, on the development Mac (macOS 27.2.1).

- Fixture suite: 728 cases pass, after the pre-merge review fixes, under the default locale and under `LC_ALL=en_US.UTF-8`. Before the code change, the four rewritten V2 cases failed and G1 hung until the watchdog stopped the suite.
- ShellCheck: `macassay` shows the three historical findings (SC2010, SC2012) and no new one; `dev/test.sh` shows the same count as on `master`.
- Real `sfltool` dump (179 records, read once through the macAssay sudo rule on 2026-11-28): 1.5.4 printed 109 lines, the build prints 120. The 11 added lines are the ones Change 3 lists; no line is lost. BTX holds exactly the two D1 paths.
- Login item search on `/Applications` and `~/Applications`: 0.18 s and 0.06 s, against 2.39 s and 0.87 s for 1.5.4; both list the same 17 paths.
- M1 (run by the user in iTerm, 2026-11-29; reports compared by the agent): items 1 and 2 pass. The 1.5.5 background items block has 120 lines against 109 for 1.5.4; the 11 added lines are the ones Change 3 lists, and none is lost. MA-PERSISTENCE-023 lists the two D1 paths, and it is the only finding that differs between the reports (72 against 71 rows). Item 3, the `[8/14]` durations, is not yet recorded.
- M1 item 3: accepted by the user from the agent's measurements (2026-11-29, H3); the user's terminal durations are not recorded. The agent's full `--offline` run of the build on 2026-11-29 (no Full Disk Access) took 5 s for section 8; the changed login item search measured 0.06 s to 0.18 s against 0.87 s to 2.39 s for 1.5.4.
- M2 (run by the user in iTerm, 2026-11-29, with the sudo rules removed and then installed again): pass. The background items block reads "skipped (macassay sudo rules not installed)"; with `--compare` against the M1 JSON report, MA-PERSISTENCE-023 is listed under "Not checked in this run", and "Resolved" is empty. The agent confirmed afterward that the sudo rules work again.


### Release checks

The two measured side-effect checks in `dev/SKELETON.md` (The audit changes nothing on the Mac), run by the user in iTerm on 2026-11-29 on `master` at `9bff066`:

1. Login records: pass. `last | wc -l` read 158 before and after `script -q /dev/null ./macassay --quick --offline --skip-du`, with the sudo rules installed; the report shows 15 privileged checks run, 0 skipped.
2. Network: pass. `nettop -P -x -L 300 -s 1` logged a full `--offline` run (17 privileged checks). The processes the audit started that had sockets were 13 `nc` and 13 `curl` probes and one `ssh` probe as `nobody` to 127.0.0.1, all to the Mac's own listeners; `sshd-auth` and `screensharingd` answered them. Other processes with traffic were running before the audit or are not started by it: `dataaccessd` (PID 1009, a long-running system daemon, active from about 33 s into the run), two short `node` processes (macassay never runs `node`), and the user's apps. `trustd` showed only its steady background, about 1 KB each way in 5 minutes.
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

Test plan review, 2026-11-28 (independent subagent, Opus, high effort). One line per finding; each is fixed in the plan above unless it says otherwise:

- TR1. A1 and the V2 carry-over expected `tftpd`, a legacy item, to be left out, against Change 3 step 4, and V2 asserted the old one-field output. Fixed: A1 uses a non-legacy item, A6 covers `tftpd`, V2 is rewritten.
- TR2. U8 and U9 targeted code in the main body, which the fixtures cannot run. Fixed: `btm_report BTX` and a new function `unusual_login_items LIX BTX` (design Change 2 step 4).
- TR3. G2 fed by a pipe passes with either step of Change 6 alone. Fixed: fed by a redirected file. Verified: `[ -f /dev/stdin ]` is true for a redirected file and false for a pipe. The fix was not enough; see CR3.
- TR4. A8 could pass with a `-` flag whatever the field order. Fixed: a `com.apple.` item, a stubbed real path, and a tab in Executable Path.
- TR5. The stub had no default and no log. Fixed: unknown paths return `missing`, and every call is logged.
- TR6. U1 expected a trailing `/`, which Change 2 step 1 removes. Fixed.
- TR7. U3 named no plist folder. Fixed: one case per judged folder, `THOME` set, and a near-miss folder in U6.
- TR8. No case for a run without the rules or an empty dump. Fixed: U11 and U12.
- TR9. No case for a newline in an app name or a percent-escaped URL. Fixed: A9; the newline is recorded as known limit L8, as the current search has it too.
- TR10. L3 and L7 could pass with nothing to list. Fixed.
- TR11. G3's folder case had no expected value; `sig` reports a plain unsigned folder as `signed`. Fixed: G3 expects `signed`. Verified: `codesign -dv` on a temp folder prints "bundle format unrecognized". The existing bug goes to `docs/ISSUES.md`.
- TR12. M1 and M2 could not tell pass from fail. Fixed: a reference list, a 1.5.4 timing baseline, and `--compare` in M2.
- TR13. R1 checked only for extra claims, and the new finding text had no case. Fixed: R1 lists the required content, and U13 greps the texts.

Pre-merge code review, 2026-11-29 (independent subagent, Opus, high effort). One line per finding:

- CR1. The login item block took the first folder named `.app` in a path as the app, so an app in a hidden folder inside a plain `Vendor.app` folder escaped MA-PERSISTENCE-023 and MA-PERSISTENCE-022. Change 1 made this layout reachable. Fixed: `login_item_app`, case L9.
- CR2. The legacy skip left two gaps: the startup items table skips dot-named plists, and its pattern leaves out `/private/var/folders`. Fixed: such items are written to BTX (`startup_unusual`, case U14). Switching MA-PERSISTENCE-001 to `unusual_path` would be a separate change.
- CR3. G2 passed with both steps of Change 6 removed, because the real `codesign` does not move the file offset. Fixed: a `codesign` stub that reads its input. Verified: with the `/dev/null` input removed from a copy of the script, the loop read 1 line of 3.
- CR4. A non-legacy agent that runs an Apple program under a `com.apple.` label may stay hidden. Dropped: not Critical, no trigger shown (whether SMAppService accepts a program outside the bundle is training knowledge), and 1.5.4 hid every such item.
- CR5. The block title still says "non-Apple", though it now shows `tftpd` and unsigned Apple-claimed items. Dropped: no requirement.
