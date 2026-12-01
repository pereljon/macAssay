---
kind: feature
lifecycle: building
status: drafted 2026-11-29; design approved 2026-11-30 (E1); built 2026-11-30; pre-merge review CR1 to CR5 fixed (CR3 by decision B1); manual tests M1 to M5 pass 2026-12-01; waiting for the user's merge decision
---

# Disk usage in the background, and two fewer sudo rules

This doc is the plan of record for four changes: the two `du` sudo rules and the unused `cat` rule are dropped, the disk usage scans run in the background, and `sig` stops reporting a folder that is not a bundle as signed. Test cases and review findings live in `disk-usage-tests.md`. The planned items live in `docs/ISSUES.md` (Planned, Later; Bugs).

Investigated against macOS 27.2.1 (Darwin 27.2.0, arm64) and `macassay` 1.5.5 at commit `561f9b8`, on the development Mac. The timings below come from the agent's shell, which has no Full Disk Access, unless they say otherwise.

## Goal

Cut a full run from about 3 min 22 s to under 2 min, and remove the only sudo rules that walk every account's files as root. No new finding ID, no new side effect, and no new sudo rule.

## Requirements

1. The sudo rules no longer include `du -h -d 1 -x /Users` or `du -sh -x /Library /Applications /opt /private/var`. Source: decision G1 in `docs/ISSUES.md` (2026-11-29, `ok`).
2. The report shows the size of `/Applications`, `/Library`, and `/opt` from a scan without sudo, labelled partial. It leaves out `/Users` and `/private/var`. Source: G1; Q1 (the user, 2026-11-30) added `/opt`.
3. The sudo rules no longer include `/bin/cat /etc/sudoers.d/macassay`. Source: the user's decision of 2026-11-26 and G1.
4. The disk usage scans run in a background process from the start of a run. The Disk usage block stays at its place in section 1. Source: decision H2 in `docs/ISSUES.md` (2026-11-29).
5. A run that stops early, by an error or a signal, also stops its background scans. Source: H2 (open point); `AGENTS.md` (Read-only).
6. `sig` reports a folder that `codesign` cannot read as a bundle as `unsigned`, so MA-PERSISTENCE-022 can fire for it. Source: the bug in `docs/ISSUES.md` (Bugs), found in TR11 of `fixes-1.5.5-tests.md`.
9. A file name never changes what `sig` reports. Source: `dev/SKELETON.md` (Text from the audited Mac is data: "A name on disk never decides a severity"); design review finding DR2.
7. Stock tools under `/bin/bash` 3.2 only. Source: `AGENTS.md` (Design Principles).
8. No text from the audited Mac decides where the Disk usage block goes in the report. Source: `AGENTS.md` (Security Context, untrusted input).

## Change 1: the sudo rules

### Cause

`gen_rules` (`macassay:110`) writes two `du` rules, and `collect_accounts` (`macassay:387`) always adds the line `sudoersd macassay`, so `gen_rules` writes `/bin/cat /etc/sudoers.d/macassay`. No finding uses the `du` output. The audit skips the `macassay` file when it reads `/etc/sudoers.d` (`macassay:2195`), so the `cat` rule is never used.

### Change

1. Remove the two `du` lines from `gen_rules`.
2. Remove the line `printf 'sudoersd macassay\n'` from `collect_accounts`.
3. In `gen_rules`, skip a `sudoersd` entry named `macassay`. Otherwise a reinstall writes the `cat` rule again, because the loop in `collect_accounts` lists the installed file.
4. Remove the `du /Users` and `du system folders` rows from `SKIP_IDS`. No code records those labels any more.
5. Update `docs/SUDOERS.md`: the example, the two `du` rows of the command table, and the note that the list always includes `macassay`. Fixtures S1 and S2 check the example and the table against `gen_rules`.
6. Update `README.md` (Privileged checks), which lists disk usage among the outputs that the rules let a program read.

A Mac that keeps its old rules file still works: the audit calls a subset of the old rules. The old file still grants the `du` rules, so the release notes tell the user to install the rules again. Requirement 1 holds on a Mac only after that.

## Change 2: the unprivileged system folder scan

`du -sh -x /Applications /Library /opt` runs as the user. The report shows its three lines in a block titled "Top-level usage (partial: without root; folders the user cannot read are not counted)". Error lines go to `/dev/null`, as for the home folder scan today.

Measured on the development Mac: the scan took 12 s, gave 38 GB for `/Applications` and 3.8 GB for `/Library`, and wrote 24 error lines. Six were "Operation not permitted" and 18 were "Permission denied". With Full Disk Access, fewer folders fail (inferred, not measured).

`/opt` is readable by the user on this Mac (`/opt/homebrew` is owned by the user), and a scan of it took 8 s. G1 named only `/Applications` and `/Library`; the user added `/opt` (Q1, 2026-11-30).

## Change 3: background scans

### Cause

The home folder scan and the two `du` rules run in section 1 and take most of a run. Measured on 2026-11-29 on the development Mac, in a full `--offline` run (the shell that ran it is not recorded): 3 min 22 s in all, 2 min 49 s in section 1, 33 s in the other 13 sections. The home folder scan took 77 s.

### Change

All four new functions go above the `MACASSAY_LIB` line (`macassay:1473`), so the fixtures can call them (DR5).

1. The option defaults (`macassay:1476`) set `DU_PIDS=""` and `DU_LINE=""`, before the EXIT trap is set. A value from the environment then never reaches `kill` (DR4).
2. A new function, `du_start HOME DIR...`, starts two background jobs and saves their process IDs in `DU_PIDS`:
   - `( cd HOME && exec du -sh -x -- .[!.]* * Library/* ) > "$TMP/du.home" 2>/dev/null &`
   - `du -sh -x -- DIR... > "$TMP/du.sys" 2>/dev/null &`

   `du` resolves to `/usr/bin/du`, because the script sets `PATH` to the stock folders (`macassay:63`).

   `exec` makes the subshell's process ID the process ID of `du`, so `kill` stops `du` itself. Verified with `sleep` and `ps` under `/bin/bash`.
3. The audit calls `du_start "$THOME" /Applications /Library /opt` right after it creates the data files, before the privileged data collection. With `--skip-du`, it does not call `du_start`.
4. At the Disk usage heading in section 1, without `--skip-du`, the audit saves the body's line count in `DU_LINE` and writes nothing else. With `--skip-du`, it writes the skip line and records the skip, as today, and `DU_LINE` stays empty.
5. After the final `sect_end` (`macassay:2283`), so that the wait counts in no section's time (DR5), a new function, `du_finish`, runs. It returns at once when `DU_LINE` is empty (DR3). Otherwise:
   1. It waits for each job in `DU_PIDS` and empties `DU_PIDS`. A non-zero `du` exit, which an unreadable folder causes, does not change the output.
   2. It empties `$TMP/du.md` and writes the two blocks to it, through `block` with `BODY` set to that file. The home block keeps today's title and its `sort -rh | head -25`. The system block uses the title from Change 2.
   3. It calls `body_insert "$DU_LINE" "$TMP/du.md"` and empties `DU_LINE`, so a second call changes nothing (DR3).
6. A new function, `body_insert LINE FILE`, inserts FILE into the body after line LINE. It uses `head -n` and `tail -n +`, which copy bytes and do no text processing. The body is not yet normalized at that point, and `/usr/bin/awk` has failed on an invalid byte under a UTF-8 locale before (`towc` failure in 1.5.1 R4). A plain `awk` print kept such a byte in the test plan review, so this choice avoids a risk rather than a measured failure.
7. The EXIT trap becomes `trap 'du_stop; rm -rf "$TMP"' EXIT`. `du_stop` kills only the process IDs in `DU_PIDS` that `jobs -rp` still lists, then waits for them, with stderr to `/dev/null`. Bash reaps a finished job at once, and its process ID can then go to another process, so a plain `kill` of every saved ID could stop an unrelated process (DR1). Verified under `/bin/bash`: `jobs -rp` lists a running job and drops a finished one, also inside the EXIT trap. `du_stop` does not kill every job, because `dev/test.sh` runs a watchdog job. Requirement 5.
8. The line "Measuring home folder usage..." goes away, and no new status line replaces it. A waiting line traced to no requirement and was dropped after the design review.

The background jobs write only `$TMP/du.home` and `$TMP/du.sys`. They never write the body, `findings.tsv`, or `skipped.tsv`, so the open point in H2 about the order of skip records from two processes does not arise. The Disk usage block records no skip after Change 1, apart from `--skip-du`.

Line numbers, not a marker line, place the block. The body grows only by appends, so line `DU_LINE` stays the same line until `du_finish`. A marker line could also appear in text from the audited Mac, such as a file name, and would then decide where the block goes (requirement 8).

Remote mode runs the same code on the remote Mac with `--bundle`. `du_finish` runs before `write_bundle`, so the bundle holds the finished body.

### Signals

Measured under `/bin/bash` 3.2 with a background `sleep`: TERM, HUP, and PIPE sent to the script run the EXIT trap, and the trap stops the job. SIGINT sent to the script's whole process group, as a terminal sends it for Ctrl-C, also ran the EXIT trap, both during a foreground command and during `wait` (design review, 2026-11-29). Bash starts background jobs with SIGINT ignored when job control is off, which it is in a script (`man bash` on macOS 27.2.1, SIGNALS). Without the trap, Ctrl-C would stop the audit but not `du`. A real terminal is not tested yet, because the agent's shell has no terminal; manual test M2 checks it.

Known limit: in remote mode, a local Ctrl-C ends the SSH connection, but the remote side has no terminal, so the remote script gets no SIGHUP. It dies of SIGPIPE at its next write to stderr, and its trap then stops `du`. Until then, a remote `du` can run on. Inferred by the design review. In manual test M4, no remote `du` remained about 30 s after Ctrl-C, because the remote run writes a status line every few seconds.

### Time

Expected full run on the development Mac: about 1 min 20 s to 1 min 30 s (DR6). Section 1 loses the home folder scan (77 s) and the two root scans (about 84 s), which leaves about 8 s; the other sections take about 33 s. The home folder scan then runs during the audit and sets the total. Dropping the rules without the background scans would give about 2 min 10 s. The `find` and `codesign` checks share the disk with `du`, so sections 2 to 14 may run slower; manual test M1 measures it.

## Change 4: `sig` reads `codesign` by its exit status and fixed text

### Cause

`sig` (`macassay:885`) matches substrings anywhere in the `codesign -dv` output, and prints `signed` for any output it does not recognize. Two problems follow:

- For a plain folder, and for a folder named `X.app` that has `Contents` but no `Info.plist`, `codesign` prints "bundle format unrecognized, invalid, or unsuitable" and exits 1. `sig` prints `signed`. Verified on temp folders, and on a copy of an Apple-signed app with its `Info.plist` removed.
- `codesign` prints the path, in its error line and in `Executable=`. A folder named `x Platform identifier` gives `Apple`, and a Team-signed binary in a folder of that name also gives `Apple` (DR2, verified by the reviewer). A path that holds `not signed` gives `unsigned`. A name on disk thus changes the signer, which hides MA-NETWORK-001 and MA-NETWORK-002, MA-PERSISTENCE-020, and background items in `btm_report`.

### Change

1. Keep the existing guards: `missing` and `not a file`.
2. Run `codesign -dv` as today, and keep its exit status.
3. On a non-zero exit, judge only the end of the output, which comes after the path:
   - `*": code object is not signed at all"` prints `unsigned`.
   - `*": bundle format unrecognized, invalid, or unsuitable"` prints `unsigned`.
   - Other output prints `unreadable`. On the development Mac, the root-only helper `/Library/PrivilegedHelperTools/com.docker.socket` gives "Permission denied" (pre-merge review CR3; decision B1).
4. On exit 0, judge whole lines only: a line `Signature=adhoc` prints `ad hoc`; a line that starts with `Platform identifier=`, or a line `Authority=Software Signing`, prints `Apple`.
5. Otherwise, after exit 0, print `Team <ID>` from a line that starts with `TeamIdentifier=`, or `signed`, as today.

Verified on the development Mac: `codesign -dv` exits 0 for an Apple app, a Team-signed app, and an ad hoc binary, and exits 1 for an unsigned binary and a folder that is not a bundle. At this verbosity the output has no `Authority=` lines; the `Authority` case stays for safety at no cost.

The callers that judge `unsigned` then treat a folder that is not a bundle as unsigned: MA-PERSISTENCE-022 (login items), MA-PERSISTENCE-013 (authorization plugins), MA-PLATFORM-008 (firewall allow rules), and the recent startup item severity. `codesign` found no signature it can check, so `unsigned` is true for each of them.

Known limit: a path that holds a newline can still add a line to the `Executable=` output, such as `Platform identifier=x`, and so can a signing identifier that holds a newline (`codesign -i`; verified by the pre-merge review, CR5). Whole-line matching does not stop either. An ad hoc signature still reads `ad hoc`, because that case comes first; a Team-signed file could read `Apple` or show a false team ID. The old code had the same limit. File names with newlines are already a known limit of the login item search (L8 in `fixes-1.5.5-tests.md`).

## Release

The rules file changes, so each Mac needs the rules installed again (`sudo ./macassay --install-sudoers`). Version 1.5.6, a patch release (Q2, the user, 2026-11-30). Update `CHANGELOG.md`, `README.md` (run time, Privileged checks), `docs/SUDOERS.md`, `docs/CHECKS.md` (the Top-level usage row), `dev/SKELETON.md` (Logic Flow), `VERSION` in `macassay`, and `docs/ISSUES.md`.

## Decisions

- Q1 (2026-11-30, `firm`): add `/opt` to the unprivileged scan. Rejected: only the two folders that G1 named.
- Q2 (2026-11-30, `firm`): version 1.5.6, a patch release. Rejected: 1.6.0, which stays for the new checks (decision A10).

Proposed, pending the user's approval of this design:

- Run the two scans as two concurrent jobs, not one after the other. Each `exec` job can be stopped by its own process ID. A single job that runs both scans needs a subshell, and killing that subshell leaves its `du` running. If M1 shows that sections 2 to 14 slow down by more than the time saved, run the system scan after the home scan.
- Place the block by line number. Rejected: a marker line, which text from the audited Mac could contain (requirement 8).
- Map "bundle format unrecognized" to `unsigned`. Rejected: a new value such as `not a bundle`, which each caller that judges `unsigned` would also have to match.
- Judge `codesign` output by exit status, suffix, and whole lines (DR2). Rejected: putting only the new case before the `Apple` case, which leaves the name-based `Apple` result in place for every caller.
- 2026-11-29: the independent design review gave findings DR1 to DR6 (`disk-usage-tests.md`), all applied above. The waiting line on stderr traced to no requirement and was dropped.
- 2026-11-29: the independent test plan review gave findings TR1 to TR11 (`disk-usage-tests.md`), all applied to the test plan; none changed the design.
- E1 (2026-11-30, `firm`): the user approved the design and test plan, without a second design review; the pre-merge code review checks the `sig` rewrite.
- 2026-11-30: the pre-merge code review gave findings CR1 to CR5 (`disk-usage-tests.md`). CR1, CR2, CR4, and CR5 are fixed; CR3 waits for the user, because it changes step 3 of Change 4.
- B1 (2026-11-30, `firm`): a failed `codesign` call with other text prints `unreadable` (CR3). Rejected: keeping `signed`, which states a signature that nobody checked. The authorization plugin check still gives MA-PERSISTENCE-014 LOW for any value other than `Apple`, `unsigned`, or `ad hoc`, as it did for `signed`.
