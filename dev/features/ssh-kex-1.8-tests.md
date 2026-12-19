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
| K6 | Empty list, as `KexAlgorithms -*` gives | `kex_first` fails; `kex_client_report` records the skip with MA-CREDENTIALS-011 |

### Reading the configuration

Each case writes configuration files under a temporary home folder and runs `ssh_cfg` and `kex_client_report`. Cases C1, C4, C6, C11, C15, and C19 depend on the installed OpenSSH, because `ssh` computes the list.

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
| C13 | One `Include` glob matches three files that each set a general value, named so that `compgen -G` returns them out of byte order | General value from the first file in byte order |
| C14 | Apple's chain: system config with `Include dir/*`; `dir/100-macos.conf` with `Host *` and `Include` of a link to a file with `KexAlgorithms ^ecdh-sha2-nistp256` | MA-CREDENTIALS-011 naming `ecdh-sha2-nistp256` |
| C15 | User config: top-level `KexAlgorithms +diffie-hellman-group1-sha1`; Apple's chain | Hybrid first; no finding |
| C16 | User config: `Include` of a file that holds Host blocks, then a top-level `KexAlgorithms` line | Result equals the oracle (O1) |
| C17 | User config: `Host example.com`, then `Include` of a file with `Host *` and `KexAlgorithms ^mlkem768x25519-sha256`; Apple's chain | Not the general value; MA-CREDENTIALS-011 from Apple's value |
| C18 | A file in an `Include` folder whose name holds a tab followed by `^mlkem768x25519-sha256 #`, setting a classical general value | MA-CREDENTIALS-011; the file name does not change the value |
| C19 | The guidance block (`Host *` with the hybrid line) at the end of a user config that has a `Host old` block with `KexAlgorithms +diffie-hellman-group1-sha1`; Apple's chain | No finding; the oracle for host `old` still lists `diffie-hellman-group1-sha1` |

| R1 | User config: `Host * # every host` with `KexAlgorithms ^mlkem768x25519-sha256` | No finding (pre-merge review finding 1) |
| R2 | User config: `KexAlgorithms ^ecdh-sha2-nistp384` followed by byte 0xFF, under `LC_ALL=en_US.UTF-8` | Skip, no finding, as `ssh` refuses the value (finding 2) |
| R3 | User config: `Host legacy` with `Include` of the system `crypto.conf` | MA-CREDENTIALS-011 from the system chain (finding 3) |

### Oracle

- O1. For each C case without `Match exec`, and for R1 and R3, write a config that includes the user file and then the system file. The list from `kex_client_report` must equal the list from `/usr/bin/ssh -F <that config> -G x`. `ssh -G` makes no connection. This compares the parser with OpenSSH itself, not with the design's rule.

### Server

| Case | `sshd -G` input | Pass |
|------|----------------|------|
| S1 | `KexAlgorithms ecdh-sha2-nistp256,mlkem768x25519-sha256,...` (stock) | No MA-SHARING-028; the line appears in the settings block |
| S2 | `KexAlgorithms ecdh-sha2-nistp256` | MA-SHARING-028 HIGH |
| S3 | `KexAlgorithms curve25519-sha256,sntrup761x25519-sha512` | No MA-SHARING-028 |
| S4 | The "Effective sshd settings" row of `SKIP_IDS` | Lists MA-SHARING-028 |

### Existing cases that cover the new IDs

- F15 and F16: every `finding` call names a valid literal ID.
- D1: `docs/CHECKS.md` and the script list the same IDs.
- P19: every skip label has a `SKIP_IDS` row, and every ID in it appears in `docs/CHECKS.md`.

## Agent checks

Run in the agent's session on the development Mac.

- A1. The computed list equals the list from `/usr/bin/ssh -F /etc/ssh/ssh_config -G x`. Also compare the user's real configuration, but only after checking that no file it includes holds `exec`.
- A2. A `--quick --offline --skip-du` run shows the new evidence lines and no new skip.

## Manual checks

Run by the user in iTerm outside tmux. Record the OpenSSH version (`ssh -V`) with each result.

- M1. A full run on the development Mac, whose `~/.ssh/config` puts a hybrid first: no MA-CREDENTIALS-011, and the source reads `~/.ssh/config`. With Remote Login on, the sshd block shows `KexAlgorithms`, and no MA-SHARING-028 fires.
- M2. A run on a second Mac with a stock SSH client (decision D3): MA-CREDENTIALS-011 HIGH names `ecdh-sha2-nistp256` and `/etc/ssh/crypto.conf`. On hold since 2026-12-19: no second Mac is available. It runs with the D3 second-Mac release check before the 1.8 release (the user, 2026-12-19). Agent check A1 and case C2/C14 cover the stock case on this Mac's real Apple files.

## Release checks

The two measured side-effect checks in `dev/SKELETON.md` (The audit changes nothing on the Mac), and the second-Mac run (decision D3). Record the results here.

## Results

- 2026-12-15, before the code: 38 cases failed, as expected; the cases that expect no finding passed by default.
- 2026-12-15, after the code: all cases pass, also under `LC_ALL=en_US.UTF-8`. ShellCheck 0.12.0 shows the 3 historical findings, 24 SC2337 warnings that the base branch also has, and no new finding (one SC2088 for the displayed literal `~` is suppressed inline as a false positive).
- A1: the computed list equals `/usr/bin/ssh -F /etc/ssh/ssh_config -G x` (source `/etc/ssh/crypto.conf`). The user's configuration includes no file with `exec`; its computed list equals `/usr/bin/ssh -G x`, with `mlkem768x25519-sha256` first.
- A2: a `--quick --offline --skip-du` run shows "mlkem768x25519-sha256 first (hybrid), set by ~/.ssh/config" and `KexAlgorithms` in the effective sshd settings; no MA-CREDENTIALS-011, no MA-SHARING-028, no new skip.
- M1, 2026-12-19: pass. A full run of 1.7.1+dev (`a8d2615`) by the user in iTerm on the development Mac, with the sudo rules (15 privileged checks ran). Section 11 shows "mlkem768x25519-sha256 first (hybrid), set by ~/.ssh/config" and 0 `KexAlgorithms` lines in Host or Match blocks; no MA-CREDENTIALS-011. Remote Login is on: the effective sshd settings list `KexAlgorithms` with the three default hybrids, and no MA-SHARING-028. One skip, the user TCC database, as before. The `ssh -V` output was not captured.

## Review findings

Plan review, 2026-12-15 (Fable, high effort), of commit `45c218c`. Each line gives the finding, its outcome, and the reason.

- PR1: `ssh_cfg` reads `Include` glob matches unsorted, while `ssh` reads them sorted. Fixed: sorted under `LC_ALL=C` (design, Client step 1); case C13. Reason: breaks requirement 1, with a trigger (a drop-in beside `100-macos.conf`). Verified: `compgen -G /etc/ssh/crypto/*` gives `fips.conf` first.
- PR2: the guidance line breaks `ssh` on an OpenSSH that lacks `mlkem768x25519-sha256`. Fixed: the guidance lists only the hybrids that `ssh -Q kex` prints; manual checks record `ssh -V`. Reason: the root rule to verify assumptions; macOS 15's OpenSSH version is unverified.
- PR3: a first-line guidance line disables later legacy Host blocks. Fixed: decision P5 (the user, A5); case C19. Verified with `ssh -F /dev/stdin -G old`.
- PR4: no decision records that the finding fires on Apple's default. Fixed: decision P7 (the user, A4), and the `--fail-on` note for `CHANGELOG.md`.
- PR5: `ssh_cfg` scope differs from `ssh`. Fixed: an `Include` under a specific Host block keeps the specific scope (Client step 1); case C17. Reason: requirement 1, with a trigger. The other differences (`Host foo *`, a file included twice, the `ssh_config.d` loop) are listed in Limitations; they need rare layouts.
- PR6: the record format is unspecified, and a tab in a file name could forge the value. Fixed: the file comes last and tabs in the value become spaces (Client step 1); case C18. Reason: `dev/SKELETON.md`, Text from the audited Mac is data.
- PR7: the test plan needs functions the design did not define. Fixed: `kex_first`, `kex_client_report`, and `sshd_kex_report`, above the `MACASSAY_LIB` line. Reason: the fixtures could not call inline code.
- PR8: the fixtures mirror the design's rule. Fixed: oracle O1 compares with `ssh -G`; cases C14 to C17 and S4 added. Reason: `../AGENTS.md`, no tests that mirror the implementation.
- PR9: step 7 and K6 disagreed on the empty list. Fixed: step 7 now names the empty list too. Reason: the design and test plan contradicted each other; the fix is one clause.
- PR10 (no requirement): M3, which changed `~/.ssh/config` on the second Mac. Dropped; case C19 tests the guidance block without changing a Mac.
- PR11 (no requirement): the count of Host and Match blocks. Kept: decision P2 (the user, A2) asks for it.

Pre-merge review, 2026-12-18 (Opus, high effort), of commit `9347336`. Each line gives the finding, its outcome, and the reason.

- PM1: a `Host *` line with a trailing comment counted as a named host, which gave a false MA-CREDENTIALS-011. Fixed: ` #` starts a comment in `ssh_cfg`; case R1. Reason: requirement 1, with a trigger (a comment on the guidance block).
- PM2: under a UTF-8 locale, an invalid byte cut the value short in `tr`, so the check gave a finding instead of the skip. Fixed: `LC_ALL=C tr`; case R2. Reason: `../AGENTS.md`, match the surrounding idiom (BSD tools run under `LC_ALL=C`).
- PM3: the read-once rule hid Apple's value when a user file included a system file under a named host. Fixed: `SSH_SEEN` keys each file by scope; case R3. Reason: requirement 1, with a trigger.
- PM4: `docs/CHECKS.md` named only the refused value as a skip cause, not the empty list. Fixed. Reason: docs must describe the final code (`../AGENTS.md`, Change Checklist).
- PM5: the first `CHANGELOG.md` Fixed entry overstated the effect of the glob order on 1.7.1. Fixed: replaced with the comment fix, which does change 1.7.1 results. Reason: doc accuracy.
- PM6 (coverage): no fixture for the `ForwardAgent` change of a `Host *` in an include under a named host. Dropped: no bug; case C17 covers the same scope code, and the reviewer verified the claim with `ssh -G`.
- PM7 (coverage): the `kx` helper leaves out the section 11 `ssh_config.d` loop. Dropped: no trigger; agent check A2 covers the call site.
- PM8 (no requirement): `\n` in the `tr` set for the value, and `</dev/null` on the `ssh` calls. Kept: harmless; the `\n` covers a file name with a newline.

