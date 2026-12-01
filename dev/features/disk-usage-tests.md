# Disk usage in the background, and two fewer sudo rules: tests

This file holds the test plan for `disk-usage.md` and its review findings. Results go under `## Results` after the build.

## Test plan

Fixture cases run in `dev/test.sh`, with no root and no network. The suite sources `macassay`, which sets `PATH` to the stock folders (`macassay:63`), so each case sets its stub `PATH` after sourcing and restores `PATH` afterward.

Stubs and handshakes (TR2, TR7):
- The `du` stub writes `$$` to its own ready pipe, then blocks on reading its own release pipe, until the case opens the release pipe for writing or kills the stub. A stub that is released prints one fixed output line before it exits.
- The case reads each ready pipe before it acts, so it never acts before a stub runs, and it checks the process IDs that the stubs report, not only `DU_PIDS`.
- Every stub and background writer has its stdin, stdout, and stderr redirected away from the suite's, so none holds the caller's pipe open.
- Each stub logs its process ID to `$T/stubs`. The suite's EXIT trap kills each logged ID before `rm -rf "$T"`.
- No case uses `sleep`; the suite's 60-second watchdog fails a case that hangs.

### Change 1: the sudo rules

- R1. `gen_rules` on the fixture account list has no line that contains `/usr/bin/du`.
- R2. The fixture account list holds `sudoersd macassay` and `sudoersd extra_rules`. `gen_rules` writes `/bin/cat /etc/sudoers.d/extra_rules` and no line that ends in `/etc/sudoers.d/macassay`. This also covers a reinstall, where `collect_accounts` lists the installed file.
- R3. The rules from R1 still pass `visudo -c` (fixture F1).
- R5. `SKIP_IDS` has no row for `du /Users` or `du system folders`, and the script has no `priv "du` call (grep; the call sits below the `MACASSAY_LIB` line).
- R6. S1 and S2 pass: the example and the command table in `docs/SUDOERS.md` match `gen_rules`. `docs/SUDOERS.md` no longer says that the list always includes `macassay` (grep).

### Change 2 and Change 3: the scans

The scan cases run `du_start` on a fixture home folder and fixture system folders under `$T`, then `du_finish` with `TMP`, `BODY`, and `DU_LINE` set to fixture values.

- B1. A fixture home folder with `big` (2 MB), `small` (a few bytes), `.hidden` (1 MB), and `Library/Caches` (1 MB). The `*` glob also matches `Library`, so the home block has five lines: `big` first at `2.0M`, then `.hidden`, `Library`, and `Library/Caches` at `1.0M` in any order, then `small` (TR8).
- B2. Two fixture system folders of known sizes: the system block lists both paths and nothing else. Its title holds the word "partial".
- B3. A home folder with a file named `$(touch PWNED)` and a file named `-rf`: both names appear in the home block unchanged. No file named `PWNED` exists afterward, in the fixture home folder or in the folder the suite runs in (TR8).
- B4. A system folder with an unreadable subfolder (`chmod 000`). A direct `du -sh -x` call on it exits 1. After `du_start` and `du_finish`, the system block still lists the folder, and no `du:` line appears in the body. The case restores the mode afterward, so cleanup works (TR8).
- B5. `du_start` and `du_finish` write nothing to the fixture `findings.tsv` or `skipped.tsv`.
- B6. A home folder that does not exist: the home block reads `none`, and `du_finish` returns 0.
- B7. With a stub `du`, `du_finish` must wait. The case defines a `wait` function in its subshell that first releases the stubs through their release pipes and then calls `builtin wait`. Pass: the stubs' output lines are in the body, and `du_finish` printed nothing on stderr. Without the wait, the body holds no stub line (TR4).
- B8. After `du_finish`, `DU_PIDS` and `DU_LINE` are empty, and a second `du_finish` leaves the body byte-identical (DR3).
- B9. With `DU_LINE` empty, as under `--skip-du`, `du_finish` leaves the body byte-identical (DR3).

### Change 3: placing the block

- P1. `body_insert 3 FILE` on a five-line body gives lines 1 to 3, then FILE, then lines 4 and 5. The result is byte-identical to the expected file (`cmp`).
- P2. The body holds a byte `\377` on line 2 and on line 5. Run under `LC_ALL=en_US.UTF-8`: the result keeps both bytes, and P1's layout holds.
- P3. An empty FILE leaves the body byte-identical.
- P5. The agent runs `./macassay --quick --offline -o <temp path>`. In the report, after the `### Disk usage` heading and before `### Power`, both in section 1, stand the home block and the system block. The system block lists exactly `/Applications`, `/Library`, and `/opt`, and its title holds "partial". Limitations lists no `du` entry (TR5, TR10, Q1).
- P6. The agent runs `DU_LINE=5 ./macassay --quick --offline --skip-du -o <temp path>`. The report reads "Skipped (--skip-du)." under the Disk usage heading, has no "Largest items" block, and lists `--skip-du` under Limitations. After the `[1/14]` status line, `ps -ax -o pid,command` shows no `du -sh` process (TR6, TR10).

### Change 3: stopping the scans

- K1. `du_start` with the stub, then `du_stop`: each process ID that the stubs reported is gone (`kill -0` fails). With a copy of `du_start` that lacks `exec`, the case fails, because the stub outlives its killed subshell (TR2).
- K2. `du_stop` with an empty `DU_PIDS` returns 0 and prints nothing.
- K3. A script sources `macassay` with `MACASSAY_LIB=1`, sets its stub `PATH`, sets the same EXIT trap, runs `du_start`, reports ready, and blocks in `wait`. The case sends it TERM: the stubs are gone afterward, and so is the script's temp folder. The same with HUP, and with a variant that runs `exit 1` after `du_start`, for requirement 5's "by an error" (TR2, TR11).
- K4. The EXIT trap line in `macassay` calls `du_stop` before `rm -rf` (grep; the trap sits below the `MACASSAY_LIB` line).
- K5. `DU_PIDS` holds the process ID of a stub that a subshell started, so it is not a job of the calling shell: `du_stop` leaves it running. The case then kills it. This stands in for a process ID that the system gave to another process (DR1).
- K6. A stub job that is not in `DU_PIDS` survives `du_stop`. The case then kills it. A `du_stop` that kills every job, such as the suite's watchdog, fails here (TR3).
- K8. After the suite ends, `ps -ax -o pid,command` shows no process that runs the stub path. Checked once by hand after a run in which one stub case is made to fail on purpose (TR7).

### Change 4: `sig`

These cases call the real `codesign` on temp files and folders, except G9.

- G1. A plain temp folder gives `unsigned`. This replaces the `signed` expectation of 1.5.5 G3.
- G2. A temp folder `E.app` with `Contents` and no `Info.plist` gives `unsigned`.
- G3. A temp bundle with `Info.plist` and an unsigned executable gives `unsigned`, as before.
- G4. A temp file gives `unsigned`, and `/System/Applications/Calculator.app` gives `Apple`, as before.
- G5. The case pattern that collects MA-PERSISTENCE-022 apps still matches `unsigned` (grep of `unsigned|"ad hoc"` in the login item loop).
- G6. A temp folder named `x Platform identifier` with no bundle, and one named `y Signature=adhoc`, each give `unsigned` (DR2).
- G7. A copy of `/bin/ls` in a temp folder named `not signed`, re-signed ad hoc (`codesign --remove-signature`, then `codesign -f -s -`), gives `ad hoc`. Today's `sig` gives `unsigned` (DR2, TR1).
- G10. A `codesign` function stub exits 1 and prints `PATH: Permission denied`: `sig` gives `unreadable` (CR3, decision B1).
- G9. A `codesign` function stub, as in 1.5.2 W1, exits 0 and prints `Executable=/t/x Platform identifier/b` and `TeamIdentifier=ABCDE12345`. `sig` gives `Team ABCDE12345`. Today's `sig` gives `Apple` (TR1).

Known limit, not tested: a path with a newline followed by `Platform identifier=x` can still give `Apple` (design Change 4).

### Manual checks

- M1. Timing, run by the user in iTerm on the development Mac, with the sudo rules installed again. Run a full `--offline` run of 1.5.5 (`master`) and of the build, one after the other in the same terminal (TR9). For each, record the total time, the `[1/14]` time, and the sum of the `[2/14]` to `[14/14]` times. The 2026-11-29 figures (3 min 22 s, 2 min 49 s, 33 s) do not record which shell ran them, so they serve only as a rough guide. Pass: the build's total is at least 1 min 30 s shorter than 1.5.5's, and its `[1/14]` time is under 15 s. The findings match, apart from changes that trace to Change 4 (MA-PERSISTENCE-022, MA-PERSISTENCE-013, MA-PLATFORM-008, startup item severity). The sum of sections 2 to 14 shows the disk load of the background scans on the `find` and `codesign` checks.
- M2. Ctrl-C, run by the user in iTerm. List the `/tmp/macassay.*` folders, start a full run, and press Ctrl-C during section 2. Pass: `ps -ax -o pid=,comm= | awk '$2 ~ /(^|\/)du$/'` lists no `du`, and no `/tmp/macassay.*` folder exists beyond the ones listed before (TR10).
- M3. Rules. The agent checks that `./macassay --print-sudoers` shows no `du` rule and no `/etc/sudoers.d/macassay` rule. Before the rules are installed again, the agent confirms with the user and states the impact and the undo command (`AGENTS.md`, Security Context). After `sudo ./macassay --install-sudoers`, a full run shows 15 privileged checks run and 0 skipped, against 17 in the 1.5.5 full run (TR10).
- M4. Remote mode. The agent runs `./macassay --host 127.0.0.1 --offline -o <temp path>` if key login to 127.0.0.1 works from its shell; otherwise the user runs it. Pass: the report holds the two Disk usage blocks in section 1, at the place P5 names. Then the user starts the same command in iTerm, presses Ctrl-C during section 2, and runs `ps -ax -o pid=,comm= | awk '$2 ~ /(^|\/)du$/'`. Record whether a remote `du` still runs, and for how long, to check the known limit in the design (TR10).
- M5. Release checks: the two measured side-effect checks in `dev/SKELETON.md`, run by the user in iTerm.

## Questions

- Q1. Add `/opt` to the unprivileged system folder scan? G1 names only `/Applications` and `/Library`. On the development Mac, `/opt` holds Homebrew, which the user owns, so its size is complete; the scan took 8 s and runs in the background. Recommended: yes. (resolved 2026-11-30): yes, per the user.
- Q2. Which version number? Recommended: 1.5.6, a patch release. The report loses the `/Users` and `/private/var` totals, and no finding, format, or option changes. Version 1.6 stays for the new checks (decision A10). (resolved 2026-11-30): 1.5.6, per the user.

## Review findings

Design review, 2026-11-29 (independent subagent, Opus, high effort). One line per finding; each is fixed in the design unless it says otherwise:

- DR1. `du_stop` killed every saved process ID, though bash reaps a finished job at once and its ID can go to another process. Critical by definition (an unrelated process gets SIGTERM), unlikely. Fixed: kill only IDs that `jobs -rp` lists; cases K5 and K6. Verified: `jobs -rp` drops a finished job, also in the EXIT trap.
- DR2. `sig` matches substrings anywhere in `codesign` output, which holds the path, so a name such as `x Platform identifier` gives `Apple`, and the new case could be defeated the same way. Fixed: exit status, suffix, and whole-line matching (Change 4, requirement 9); cases G6, G7, and G9. The newline case stays a known limit.
- DR3. `du_finish` wrote blocks under `--skip-du`, and a second call inserted them again. Fixed: it returns when `DU_LINE` is empty and clears it; cases B8, B9, and P6.
- DR4. `DU_PIDS` and `DU_LINE` were never initialized, so the environment could set them before the trap ran. Fixed: defaults before the trap; case P6 (`DU_LINE=5` in the environment).
- DR5. The design did not place `du_finish` after the final `sect_end`, the functions above the `MACASSAY_LIB` line, or stub cleanup in the suite. Fixed; case K8 and the stub rules above.
- DR6. The time estimate did not follow from the measurements: about 1 min 20 s to 1 min 30 s, not 1 min 45 s, and an under-2-min pass line could not tell a working background scan from none. Fixed: M1 pass line.
- The reviewer listed the stderr waiting line as tracing to no requirement. Dropped from the design.

Test plan review, 2026-11-29 (independent subagent, Opus, high effort). One line per finding; each is fixed in the plan above unless it says otherwise:

- TR1. G7 did not exercise the DR2 spoof: its `Platform identifier` half passes against today's code, and `codesign -s -` on a copy of `/bin/ls` needs `-f`. Fixed: G7 uses a `not signed` folder and `-f`; new G9 stubs a Team-signed output under a spoofing path.
- TR2. K1 and K3 could not catch a missing `exec`, had no readiness handshake, and lost the stub `PATH` to `macassay:63`. Fixed: ready and release pipes per stub, a check of the reported IDs, a no-`exec` variant in K1, `PATH` set after sourcing.
- TR3. No case checked that `du_stop` leaves other jobs running. Fixed: K6.
- TR4. B7 did not reliably fail without the wait. Fixed: a `wait` wrapper releases the stubs, and the body must hold their output.
- TR5. Requirement 2 was not tested at the real call site. Fixed: P5 names the exact folders, the title, and Limitations.
- TR6. K6's run passed without the DR4 fix, because the `jobs -rp` filter already spares a non-job ID. Fixed: P6 runs with `DU_LINE=5`; K6 now covers TR3.
- TR7. Leftover stubs and writers could hold the caller's pipe open, and K8 was not a case. Fixed: redirected stubs, `$T/stubs` cleanup in the suite's trap, K8 checked by hand.
- TR8. B1, B3, and B4 expected values were imprecise. Fixed.
- TR9. M1's pass line did not allow for Change 4, and the baseline's shell is not recorded. Fixed: both builds timed in iTerm, Change 4 differences allowed.
- TR10. M2 to M4 and P5 to P6 lacked who runs them and when to sample. Fixed; M3 states the sudoers confirmation; M4 adds the remote Ctrl-C check.
- TR11. Requirement 5's "by an error" had no case. Fixed: the `exit 1` variant in K3.
- Cases the reviewer found weak: R4 (mirrors the implementation), P4 (cannot fail where P1 passes), K7 (every B and K case covers it), and G8 (a note): removed. B9 keeps only its byte-identical check.

Pre-merge code review, 2026-11-30 (independent subagent, Opus, high effort). One line per finding:

- CR1. The suite's EXIT trap killed every logged stub ID, including stubs that had ended, whose IDs may belong to another process. Critical by the DR1 classification, unlikely. Fixed: `stub_cleanup` kills only IDs whose command still runs the stub.
- CR2. Six checks of the form `check NAME A && B` ignored B (B3, B5, B10, B8, K2, B7). Fixed: each condition is its own check. The B7 `wait` wrapper now releases only the stub being waited for. Verified: waiting for the first job only now fails B7, and so does no wait.
- CR3. `sig` still prints `signed` when `codesign` exits non-zero with other text, such as "Permission denied" for the root-only helper `/Library/PrivilegedHelperTools/com.docker.socket` on the development Mac. This predates the change; the design kept the fall-through because no trigger was known, and now one is. Fixed by decision B1: such output prints `unreadable`; case G10.
- CR4. B4's "no `du:` line in the body" could not fail, because `du` errors go to stderr. Fixed: B4 also checks that `du_start` writes nothing to stderr. Verified: removing `2>/dev/null` fails it.
- CR5. A signing identifier with a newline can also add a `Platform identifier=` line. Fixed: the known limit in design Change 4 names it; the old code had the same limit.
- The reviewer listed three additions without a requirement: `VERSION` with `+dev`, which fixture P16 requires for a changed script (kept); the DR4 grep, which mirrors the code and is covered by P6 (removed); a fixture labelled P5, the ID of a real-run case (renamed B10).

## Results

Built 2026-11-30 on `feature/disk-usage` (commit `432970a`), on the development Mac (macOS 27.2.1), in the agent's shell (no terminal, no Full Disk Access).

- Fixture suite (after the pre-merge review fixes): 791 cases pass under the default locale and under `LC_ALL=en_US.UTF-8`; the suite takes about 10 s. Before the change, 728 cases passed. The 1.5.5 G3 folder case now expects `unsigned` (1.5.6 G1).
- ShellCheck: `macassay` shows the three historical findings and no new one; `dev/test.sh` shows the 29 of `master`.
- Mutation checks, each on a copy of the repo: removing `exec` fails K1 and K3; killing every job fails K6; dropping the `jobs -rp` filter fails K5 and K6; dropping the wait fails B7; dropping the empty-`DU_LINE` return fails B8 and B9; the old substring match for `Platform identifier` fails G9; an extra `du` rule fails R1, S1, and S2. A first version of K5 and K6 passed with the filter dropped, because a killed process stays visible to `kill -0` until it is reaped; they now log the IDs that `du_stop` would kill.
- P5: a `--quick --offline` run took 1 min 27 s, with `[1/14]` at 2 s; the sum of sections 2 to 14 was 24 s. The home block and the system block (`/Applications` 38G, `/opt` 7.8G, `/Library` 3.8G, title "partial") sit under `### Disk usage` in section 1, before `### Power`; Limitations lists no `du` entry. Pass.
- P6: `DU_LINE=5 ./macassay --quick --offline --skip-du` reads "Skipped (--skip-du)." with no "Largest items" block, lists the skip under Limitations, and had no `du` child after `[1/14]`. Pass.
- M4, first part: `./macassay --host 127.0.0.1 --quick --offline` took 1 min 41 s; both blocks sit in section 1 at the same place. Pass. The Ctrl-C part needs the user's terminal.
- After the pre-merge review fixes, the planted bugs fail as before, and also: `du` errors on stderr fail B4; waiting for the first job only fails B7. No stub process remains after a run with a planted bug.
- M1 (run by the user in iTerm, 2026-11-30 and 2026-12-01; reports read by the agent): pass. 1.5.5 with its old rules: 3 min 56 s in all, `[1/14]` 3 min 20 s, sections 2 to 14 together 36 s. The build with the new rules: 1 min 44 s, `[1/14]` 1 s, sections 2 to 14 together 44 s. The total is 2 min 12 s shorter. Section 14 (the log searches) rose from 13 s to 21 s, the largest share of the disk load from the background scans; the rest of the run waited about 59 s for the home folder scan. The finding ID counts match; two finding texts differ by the Mac's state (data volume use and swap). The system block lists `/Applications`, `/opt`, and `/Library`.
- M3: pass. `--print-sudoers` matched only the Undo line; after the install, every build run shows 15 privileged checks run and 0 skipped, against 17 for 1.5.5.
- M5 network (`nettop -P -x -L 300 -s 1` during a full `--offline` run, 2026-12-01): pass. The processes the audit started that had traffic were 13 `nc` and 12 `curl` probes and one `ssh` probe, answered by `sshd-auth` and `screensharingd`. Both `trustd` processes ran before the audit; their largest one-second change was 1.2 KB, so the burst in `docs/ISSUES.md` did not occur. Other traffic came from the user's apps and long-running daemons.
- M5 login records (2026-12-01): pass. `last | wc -l` read 170 before and after `script -q /dev/null ./macassay --quick --offline --skip-du`, with 15 privileged checks run.
- M2 (2026-12-01): pass. The user pressed Ctrl-C in iTerm during section 3, about 2 s into a full `--offline` run. Under a minute later, while the home folder scan alone takes about 60 s, the agent found no `du -sh` process, no `/tmp/macassay.*` folder, and no report file. zsh dropped the user's pasted check line after Ctrl-C, so the check ran from the agent's shell. A first attempt (`/tmp/m2`) was not stopped and ran to the end.
- M4 Ctrl-C part (2026-12-01): pass. The user pressed Ctrl-C about 14 s into `./macassay --host 127.0.0.1 --offline`, during section 5; the local side printed "Remote audit failed (exit 255)." Within about 30 s, the agent found no `du -sh` process, no remote `macassay` process, and no `/tmp/macassay.*` folder. The design's known limit did not show: the remote run writes a status line every few seconds, so it stops soon after the connection ends. A second try by the user (Ctrl-C in section 7) caught the remote `bash` still running 10 s after start, right after Ctrl-C, as the known limit predicts; a few minutes later it was gone, with no `du` and no temporary folder. A `ps` check must match process names, not command lines: the remote `bash -c` command line holds the whole script, including the text `du -sh`.
- K8: pass. After suite runs with a planted bug that leaves stubs blocked, no stub process remained (see the mutation checks above).
