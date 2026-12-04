---
kind: feature
lifecycle: building
status: built on fix/1.7.1 (2026-12-04), not merged
---

# Listener skips that name their findings (version 1.7.1)

This doc is the plan of record for version 1.7.1: one fix found by the outside product review of 1.7.0 and the counter-review on 2026-12-04 (decision D2 in `docs/ISSUES.md`). Test cases and review findings live in `fixes-1.7.1-tests.md`.

Investigated against `macassay` 1.7.0+dev at commit `2a61fb4` on the development Mac (macOS 27.2.1).

## Goal

When a listener check cannot see every socket, `--compare` reports that check's vanished findings as "not checked", not "resolved". No new finding ID, no new sudo rule, and no new side effect.

## Requirements

1. A run that cannot see a check's evidence must not report that check's old findings as resolved. Source: `docs/FORMATS.md` (Not checked covers a run without the sudo rules); decision D2, approved by the user 2026-12-04.
2. A run that sees all the evidence still reports vanished findings as resolved. Source: the same definition in `docs/FORMATS.md`.
3. Stock tools under `/bin/bash` 3.2. Source: `AGENTS.md` (Design Principles).

## Cause

`--compare` marks an old finding "not checked" only when a skip record of the current run names its ID (`macassay:1338`). Three listener checks give findings from incomplete data without such a skip:

- **TCP listeners.** When `netstat` lists no listeners for the account and the sudo rules did not run `lsof`, the table falls back to unprivileged `lsof`. That shows only the account's own processes, so findings for root-owned listeners vanish. The `lsof listeners` skip names no IDs, and it is recorded on every run without the rules (`macassay:1987`), also when `netstat` fills the table.
- **UDP listeners.** The `lsof UDP listeners` skip is recorded only on the fallback path, but its row names no IDs.
- **TFTP.** MA-SHARING-001 reads only `netstat` output (`macassay:2258`). When `netstat` lists no UDP sockets, the check finds nothing and records no skip, with or without the rules.

`netstat` lists no sockets when the process that runs the audit lacks a macOS privacy grant. The agent's tmux session on the development Mac is one such case (`docs/ISSUES.md`, the listener table bug). A run from launchd may be another, but that is not verified.

## Change

1. Add `netstat_gap`, which records a skip in two cases:
   - `tcp`: `netstat` lists no TCP sockets (`tcp_listed` fails) and privileged `lsof` did not run. A Mac whose `netstat` works but shows no listener gets no skip. The skip is "TCP listeners (own processes only)".
   - `tftp`: `netstat` lists no UDP sockets. The skip is "TFTP listener".
2. Call `netstat_gap tcp` on the TCP fallback path, and `netstat_gap tftp` after the TFTP check.
3. In `SKIP_IDS`, give the IDs that each check can produce:
   - TCP listeners (own processes only): MA-NETWORK-001, -002, -008, -010.
   - lsof UDP listeners: MA-NETWORK-008, -009, -010.
   - TFTP listener: MA-SHARING-001.
4. Leave the `lsof listeners` row without IDs, because that skip does not mean the table is incomplete.

MA-NETWORK-008 is the summary finding for a Mac on several networks; it counts the non-Apple listeners on all interfaces, so an incomplete table can hide it.

## Trade-off

During a run limited to the account's own processes, a finding for one of the account's own listeners that has really gone away reads "not checked", not "resolved". That error leaves a finding open for review, which is the safe direction. Decided with D2, 2026-12-04.

## Decisions

- 2026-12-04 (D2, `firm`): record the skip where the table falls back, not where privileged `lsof` fails. Rejected: adding IDs to the `lsof listeners` row, which would report findings as "not checked" on runs where `netstat` saw every listener.
