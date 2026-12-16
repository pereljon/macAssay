# Test plan: version 1.8

This file holds the test cases and review findings for `ssh-kex-1.8.md`. The design and its reasons live there.

## Fixture cases

The cases go in `dev/test.sh`, labeled "1.8 K". They need no root and no network. Cases that call `/usr/bin/ssh -G` make no connection.

### Judging a list

| Case | Input list | Pass |
|------|-----------|------|
| K1 | `mlkem768x25519-sha256,curve25519-sha256` | Hybrid first |
| K2 | `sntrup761x25519-sha512@openssh.com,ecdh-sha2-nistp256` | Hybrid first |
| K3 | `mlkem768nistp256-sha256` | Hybrid first |
| K4 | `ecdh-sha2-nistp256,mlkem768x25519-sha256` (Apple's order) | Not hybrid first; first method `ecdh-sha2-nistp256` |
| K5 | `ecdh-sha2-nistp256` (Apple's FIPS file) | Not hybrid first |
| K6 | Empty list | Not judged; the caller records the skip |

### Reading the configuration

Each case writes configuration files under a temporary home folder and runs `ssh_cfg` and the general-value step.

| Case | Files | Pass |
|------|-------|------|
| C1 | User config: top-level `KexAlgorithms ^mlkem768x25519-sha256`; system config includes a file with `Host *` and `KexAlgorithms ^ecdh-sha2-nistp256` | General value from the user config; no finding |
| C2 | No user config; the same system files | General value `^ecdh-sha2-nistp256` from the included file; MA-CREDENTIALS-011 HIGH naming `ecdh-sha2-nistp256` and the file |
| C3 | User config sets `KexAlgorithms` only under `Host example.com` | Block count 1; general value from the system files |
| C4 | User config: `Host example.com`, then `Host *` with `KexAlgorithms ^mlkem768x25519-sha256` | General value from the `Host *` block |
| C5 | User config: `KexAlgorithms` under `Match host example.com` | Counted as a block, not the general value |
| C6 | No `KexAlgorithms` line anywhere | Compiled default; source "compiled default"; no finding on OpenSSH 10.5 |
| C7 | User config: `Include extra.conf`; `extra.conf` sets a top-level value | General value from `extra.conf`; source shown under `~` |
| C8 | User config holds `Match exec "touch MARKER"` and a `KexAlgorithms` line under it | MARKER is not created; the line counts as a block |
| C9 | General value `curve25519-sha256 Match exec "touch MARKER"` | `ssh` refuses it; skip "SSH client key exchange" with MA-CREDENTIALS-011; MARKER is not created |
| C10 | General value `bogus-kex` | Skip with MA-CREDENTIALS-011; no finding |
| C11 | General value `-mlkem*,sntrup*` | Effective list has no hybrid; MA-CREDENTIALS-011 |
| C12 | A file name in the source path with Markdown and a backtick | Evidence and finding text keep it in a code span or table cell (existing escaping) |

### Server

| Case | `sshd -G` input | Pass |
|------|----------------|------|
| S1 | `KexAlgorithms ecdh-sha2-nistp256,mlkem768x25519-sha256,...` (stock) | No MA-SHARING-028; the line appears in the settings block |
| S2 | `KexAlgorithms ecdh-sha2-nistp256` | MA-SHARING-028 HIGH |
| S3 | `KexAlgorithms curve25519-sha256,sntrup761x25519-sha512` | No MA-SHARING-028 |

### Existing cases that cover the new IDs

- F15 and F16: every `finding` call names a valid literal ID.
- D1: `docs/CHECKS.md` and the script list the same IDs.
- P19: every skip label has a `SKIP_IDS` row, and every ID in it appears in `docs/CHECKS.md`.

## Agent checks

Run in the agent's session on the development Mac.

- A1. For a configuration without `Match exec`, the computed list equals the list from `/usr/bin/ssh -G` on the same files. Check the user's real configuration and `-F /etc/ssh/ssh_config`.
- A2. A `--quick --offline --skip-du` run shows the new evidence lines and no new skip.

## Manual checks

Run by the user in iTerm outside tmux.

- M1. A full run on the development Mac, whose `~/.ssh/config` puts a hybrid first: no MA-CREDENTIALS-011, and the source reads `~/.ssh/config`. With Remote Login on, the sshd block shows `KexAlgorithms`, and no MA-SHARING-028 fires.
- M2. A run on a second Mac with a stock SSH client (decision D3): MA-CREDENTIALS-011 HIGH names `ecdh-sha2-nistp256` and `/etc/ssh/crypto.conf`.
- M3. On the Mac from M2, apply the guidance line, run again: MA-CREDENTIALS-011 is gone.

## Release checks

The two measured side-effect checks in `dev/SKELETON.md` (The audit changes nothing on the Mac), and the second-Mac run (decision D3). Record the results here.

## Results

None yet.

## Review findings

None yet.
