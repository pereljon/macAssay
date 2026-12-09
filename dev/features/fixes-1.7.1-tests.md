# Test plan: version 1.7.1

This file holds the test cases and review findings for `fixes-1.7.1.md`. The design and its reasons live there.

## Fixture cases

The cases are in `dev/test.sh`, labeled "1.7.1 L". They need no root and no network.

| Case | Input | Pass |
|------|-------|------|
| L1 | `netstat_gap tcp` when `netstat` lists no TCP sockets and privileged `lsof` did not run | One skip, "TCP listeners (own processes only)", with MA-NETWORK-001, -002, -008, -010 |
| L2 | `netstat` lists a TCP socket but no listener (review finding R1) | No skip |
| L3 | Privileged `lsof` ran | No skip |
| L4 | `netstat_gap tftp` with no UDP sockets | One skip, "TFTP listener", with MA-SHARING-001 |
| L5 | `netstat` lists a UDP socket | No skip |
| L6 | The `lsof UDP listeners` row | Names MA-NETWORK-008, -009, -010 |
| L7 | The `lsof listeners` row | Names no IDs |
| L8 | `--compare` against an old report with MA-NETWORK-002 and MA-BACKUPS-001, after the L1 skip | MA-NETWORK-002 is not checked; MA-BACKUPS-001 is resolved |

The existing P19 cases check that every skip label has a row and that every ID in `SKIP_IDS` appears in `docs/CHECKS.md`.

## Results

- 2026-12-04, before the fix: L1, L4, L6, and the first L8 case failed. L8 reproduced the bug: MA-NETWORK-002 read as resolved.
- 2026-12-04, after the fix: all cases pass. ShellCheck shows the 3 historical findings and no new one.
- 2026-12-04, real run in the agent's tmux session (`--quick --offline --skip-du`), where `netstat` lists no sockets and the sudo rules are installed:
  - No TCP listener skip, because privileged `lsof` ran.
  - A "TFTP listener" skip.
  - A "lsof UDP listeners" skip with the reason "refused or unavailable", although the rules are installed. Cause verified 2026-12-04: the installed rules file came from 1.5.5+dev and lacked the `lsof -nP -iUDP` rule; the user reinstalled the rules, and the installer's diff added that line.

## Manual check

- M1. In the user's terminal, where `netstat` lists sockets, a run records neither new skip. Passed 2026-12-04: a `--quick --offline --skip-du` run of 1.7.0+dev in iTerm, with the reinstalled rules, recorded neither skip, and all 14 privileged checks ran.

## Release checks

Run by the user in iTerm on 2026-12-09 with the 1.7.1 build and the sudo rules installed (`dev/SKELETON.md`, The audit changes nothing on the Mac; decision D3).

- R1. Login records: `last` counted 247 rows before and 247 after `script -q /dev/null ./macassay --quick --offline --skip-du`. Pass.
- R2. Network: `nettop -P -x -L 240 -s 1` logged a full `--offline` run from 00:38:31. Pass: the audit's processes with traffic were the `nc` probes (12 bytes in), the `curl` probes of the Mac's own listeners (at most about 200 bytes in), and the `ssh` probe as `nobody` to 127.0.0.1 (about 3 KB each way, answered by `sshd-auth`). No `softwareupdate`, `brew`, or `syspolicyd` row. `trustd` sent 42 bytes in 4 minutes, so no burst; the run started during 00:38, so the log may have missed its first seconds. Other traffic came from processes the audit does not start (inferred from names and start times).
- R3. Second Mac: a full run from the Mac mini against the MacBook (`--host`): 14 privileged checks ran, one skip (the user TCC database, as before), and neither new skip. Pass.

## Review findings

Pre-merge review, 2026-12-04 (opus, high effort), of commit `e483478`. Each line gives the finding, its outcome, and the reason.

- R1 (F1): the TCP skip fired when `netstat` worked but the Mac had no TCP listener, because the test read only the LISTEN lines. Fixed: `netstat_gap tcp` takes the full `netstat` output and tests `tcp_listed`. Reason: breaks requirement 2, with a trigger.
- R2 (F2): the listener-lines argument was always empty in production, so L2 tested a path the code never took. Fixed with R1; L2 now tests a socket that is not a listener.
- R3 (F3): no fixture checks the two call sites, and no `--compare` case follows the UDP skip. Dropped: breaks no requirement and has no trigger; L6 checks the UDP row's IDs, and L8 covers the comparison logic.
- R4 (F4): the debug-port check drops MA-APPS-003 to MA-APPS-004 for a root-owned process in a run without the rules, and no skip names MA-APPS-003. Pre-existing, outside D2. Breaks requirement 1, with a rare trigger. Logged in `docs/ISSUES.md`, not fixed in 1.7.1 (the user, G1, 2026-12-04).
- R5 (F5): `netstat` may list the account's own sockets but hide root-owned ones; then no skip fires. Dropped as unverified, with no confirmed trigger. Recorded in `docs/ISSUES.md` with the listener table bug.
- R6 (F6): `docs/CHECKS.md` line 26 left out the two new skips. Fixed. Reason: Change Checklist and one-place rule in `AGENTS.md`.
