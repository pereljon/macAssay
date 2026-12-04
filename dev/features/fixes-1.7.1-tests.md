# Test plan: version 1.7.1

This file holds the test cases and review findings for `fixes-1.7.1.md`. The design and its reasons live there.

## Fixture cases

The cases are in `dev/test.sh`, labeled "1.7.1 L". They need no root and no network.

| Case | Input | Pass |
|------|-------|------|
| L1 | `netstat_gap tcp` with no listeners and no privileged `lsof` | One skip, "TCP listeners (own processes only)", with MA-NETWORK-001, -002, -008, -010 |
| L2 | `netstat` lists a listener | No skip |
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
  - A "lsof UDP listeners" skip with the reason "refused or unavailable", although the rules are installed. The installed rules file may predate the UDP rule (`README.md` asks for a reinstall after an upgrade that adds it); not verified, because the file is readable only by root.

## Manual check

- M1. In the user's terminal, where `netstat` lists sockets, a full run records neither new skip. Not run yet.

## Review findings

None yet.
