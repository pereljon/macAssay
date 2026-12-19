---
kind: feature
lifecycle: building
status: built, pre-merge reviewed, and M1 passed on `feature/ssh-kex-1.8` (2026-12-19); next: the user's merge decision; M2 runs with the release's second-Mac check
---

# SSH key exchange without a post-quantum hybrid (version 1.8)

This doc is the plan of record for version 1.8: one check of the SSH key exchange, for the client and for sshd. Test cases and review findings live in `ssh-kex-1.8-tests.md`.

Investigated against `macassay` 1.7.1 at commit `0049b03` on the development Mac: macOS 27.2.1 (build 26B131), OpenSSH 10.5p1 with LibreSSL 3.3.6.

## Goal

The report says whether the SSH client on the audited Mac uses a post-quantum hybrid key exchange first, and whether sshd offers one at all. The check adds no sudo rule, no side effect, and no network traffic.

Terms used in this doc:
- Key exchange (KEX) is the step that sets up an SSH session's keys. The `KexAlgorithms` setting lists the methods in order of preference.
- A post-quantum hybrid is a key exchange that combines a classical method with a post-quantum one. OpenSSH 10.5 on macOS has four: `mlkem768x25519-sha256`, `mlkem768nistp256-sha256`, `sntrup761x25519-sha512`, and `sntrup761x25519-sha512@openssh.com` (`ssh -Q kex`, 2026-12-15).
- A classical key exchange is any other method, such as `ecdh-sha2-nistp256` or `curve25519-sha256`.

## Requirements

1. Flag an SSH client configuration whose `KexAlgorithms` does not put a post-quantum hybrid first, as HIGH. Source: decision S1 in `docs/ISSUES.md` (2026-12-05, `firm`), and the Version 1.8 item there (J2).
2. Flag an sshd configuration whose `KexAlgorithms` leaves out every post-quantum hybrid. Source: the Version 1.8 item in `docs/ISSUES.md`, which names `sshd_config` (`sshd -G`).
3. Never execute text from the audited Mac. Source: `dev/SKELETON.md` (Text from the audited Mac is data).
4. Add no side effect, no network traffic, and no sudo rule. Source: `dev/SKELETON.md` (The audit changes nothing on the Mac, Network promise, Least privilege).
5. Use only `/bin/bash` 3.2 and tools that ship with macOS. Source: `AGENTS.md` (Design Principles).
6. Give each new risk a new, stable finding ID listed in `docs/CHECKS.md`. Source: `dev/SKELETON.md` (Stable finding IDs).

## Verified facts

These facts were checked on the development Mac on 2026-12-15, unless another date is given.

- The client chooses the key exchange. The session uses the first method on the client's list that the server also offers. Observed 2026-12-05: `ssh -v nobody@127.0.0.1` negotiated `ecdh-sha2-nistp256`; with `-o KexAlgorithms=mlkem768x25519-sha256` it negotiated the hybrid. RFC 4253 section 7.1 states the same rule (training knowledge, matched by the observation).
- sshd's own order therefore does not decide the method. sshd matters only when it offers no hybrid, because then no client can use one.
- Apple's client and sshd configurations both include `/etc/ssh/crypto.conf`. The client includes it under `Host *` in `/etc/ssh/ssh_config.d/100-macos.conf`. sshd includes it in `/etc/ssh/sshd_config.d/100-macos.conf`.
- `/etc/ssh/crypto.conf` is a link to `crypto/apple.conf`. That file sets `KexAlgorithms ^ecdh-sha2-nistp256`, which moves `ecdh-sha2-nistp256` to the front of the default list.
- Apple also ships `crypto/fips.conf`, which sets `KexAlgorithms ecdh-sha2-nistp256` with no hybrid. Its comment says to link `crypto.conf` to it with `ln -fs`.
- Results of `ssh -G` on this Mac:
  - With no configuration (`-F /dev/null`), the compiled default starts with `mlkem768x25519-sha256`.
  - With the system configuration only (`-F /etc/ssh/ssh_config`), the list starts with `ecdh-sha2-nistp256`. A stock Mac client therefore uses a classical key exchange with any server that offers ECDH.
  - With the user's configuration, the list starts with `mlkem768x25519-sha256`. This Mac's `~/.ssh/config` already applies the fix.
- `sshd -G` runs without root and lists `ecdh-sha2-nistp256` first, then the three default hybrids.
- `ssh -G` runs `Match exec` commands. A test configuration with `Match exec "touch FILE"` created the file. The check therefore never runs `ssh -G` on a configuration file from the audited Mac.
- `/usr/bin/ssh -F /dev/null -o "KexAlgorithms=VALUE" -G x` applies one value to the compiled default and prints the result. It reads no configuration file and makes no connection.
  - It handles the `^`, `+`, and `-` prefixes and wildcards in a `-` list.
  - An unknown method name makes it exit 255.
  - A value that holds extra words or a newline is refused. A value with an embedded `Match exec` ran nothing in the test.
  - In the upstream OpenSSH 10.5p1 source, `ssh.c` exits right after `dump_client_config` for `-G`, before it connects, and it holds no `mkdir`. So `-G` creates no `~/.ssh`. Apple's patches to OpenSSH were not read.
- Under `/bin/bash` 3.2, `compgen -G` returns glob matches unsorted: `/etc/ssh/crypto/*` gives `fips.conf` before `apple.conf`. `ssh` reads an `Include` glob's matches in sorted order (plan review finding 1).

## Design

### Client

1. Extend `ssh_cfg`, which already follows `Include` and tracks Host scope for `ForwardAgent` and `StrictHostKeyChecking`. It never runs the text. Make three changes:
   - For each `KexAlgorithms` line, print `SCOPE<TAB>KexAlgorithms<TAB>VALUE<TAB>FILE`. Turn tabs in the value into spaces. The file comes last, so a tab in a file name cannot shift the value.
   - Read the matches of an `Include` glob in sorted order under `LC_ALL=C`, as `ssh` does.
   - Pass the scope into an included file as a limit. Under a specific Host block, a `Host *` or `Match all` line in the included file stays specific, as in `ssh`.
   - Read a file again when it is included in a different scope, and treat ` #` as the start of a comment (pre-merge review findings 1 and 3).
2. Take the general value: the first `KexAlgorithms` line with scope `all`, in the order that `ssh_cfg` reads the files. That order is `~/.ssh/config`, then `/etc/ssh/ssh_config` with its includes. The section 11 loop then reads each file in `/etc/ssh/ssh_config.d` that the Include did not already read. The first value wins, as in `ssh`.
3. Compute the effective list with `/usr/bin/ssh -F /dev/null -o "KexAlgorithms=VALUE" -G x`. Without a general value, run the same command without `-o` to get the compiled default.
4. Judge the list with `kex_first LIST`, which prints the first method and `hybrid` or `classical`, and fails on an empty list. A method is a hybrid when its name starts with `mlkem` or `sntrup`. The check passes when the first method is a hybrid.
5. Write the evidence in section 11 (Credentials), after the `StrictHostKeyChecking` lines:
   - the first method and whether it is a hybrid;
   - the file that set the general value, with the home folder shown as `~`, or "compiled default";
   - the count of `KexAlgorithms` lines in Host and Match blocks.
6. When the first method is not a hybrid, record MA-CREDENTIALS-011 HIGH (Credentials). The text names `/usr/bin/ssh`, the first method, and the file that set it.
7. When `ssh` refuses the value or prints an empty list, record the skip "SSH client key exchange" with MA-CREDENTIALS-011 in `SKIP_IDS`.

The check judges `/usr/bin/ssh`, because the stock configuration files belong to it.

Steps 2 to 7 live in `kex_client_report FILE`, which reads the `ssh_cfg` output. It sits above the `MACASSAY_LIB` line, so fixtures can call it.

### Server

1. Add `kexalgorithms` to the keys that the "Effective sshd settings" block prints from `sshd -G`.
2. When the list holds no hybrid, record MA-SHARING-028 HIGH (Sharing). `sshd_kex_report FILE` reads the `sshd -G` output and does this, above the `MACASSAY_LIB` line.
3. The check runs only when port 22 listens, like the other `sshd -G` checks. The existing "Effective sshd settings" skip covers it; add MA-SHARING-028 to that `SKIP_IDS` row.

### Guidance and docs

- Add a guidance row for each new ID:
  - MA-CREDENTIALS-011: add a `Host *` block at the end of `~/.ssh/config` with `KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com`, using only methods that `ssh -Q kex` lists, because `ssh` refuses a configuration with an unknown method. `ssh` reads that file before `/etc/ssh`, so the line beats Apple's `crypto.conf`, and Host blocks above it keep their own values. Fixture P15 limits a guidance text to 25 words, so the case of a config file that sets a classical value is left to the finding text, which names that file.
  - MA-SHARING-028: put `mlkem768x25519-sha256` back in sshd's `KexAlgorithms`. When `/etc/ssh/crypto.conf` links to `crypto/fips.conf`, decide whether FIPS mode is needed.
- Add both IDs to `docs/CHECKS.md`. Add the KEX evidence to the "SSH client" rows and to the "Effective sshd settings" row.
- Set `VERSION` to `1.7.1+dev` on the branch, as fixture P16 requires until the release. Add a `CHANGELOG.md` entry under Unreleased. The entry states that a stock Mac now gets a HIGH finding, so a `--fail-on high` run on it exits 3 (decision P7).

## Limitations

- The check fires on every stock Mac, because Apple's `crypto.conf` puts a classical method first (decision P7).
- `KexAlgorithms` values under a Host or Match block are counted, not judged. Which value wins for one host depends on the order of the files and blocks, because the first value wins.
- A Host pattern other than a bare `*` counts as a specific-host block, although `ssh` applies some of them to every host: `* !example` excepts one host, while `Host foo *`, `Host "*"`, and `Match host *` match all. A `Match` line other than `Match all` also counts as specific.
- `ssh_cfg` reads a file once for each scope it is included in. `ssh` reads a file again each time an `Include` line names it, so a value under a later Host block in the same scope is not seen twice; the first value wins, so this does not change the general value.
- The section 11 loop reads `/etc/ssh/ssh_config.d` even when `/etc/ssh/ssh_config` has lost its `Include` line, which `ssh` would not do.
- The check was verified on macOS 27.2.1 only. The layout of Apple's `crypto.conf` on macOS 15 and 26 is not verified.
- `ssh_cfg` skips an `Include` path that holds `%` or `$` tokens, as it does today.
- Homebrew's OpenSSH reads its own configuration files under its prefix (`--sysconfdir=#{etc}/ssh` in the `openssh` formula, 10.6p2, read 2026-12-15), not `/etc/ssh`. Its default puts a hybrid first. The check does not judge it, and the finding text names `/usr/bin/ssh` so that a reader knows which client was judged.
- The check does not cover other accounts' `~/.ssh/config`.

## Decisions

- 2026-12-15 (P1, approved by the user 2026-12-15 with the design, `firm`): the check never runs `ssh -G` on a configuration file from the audited Mac, because `ssh -G` runs `Match exec` commands. It parses the files with `ssh_cfg` and passes one value to `ssh -F /dev/null -o`. Rejected: `ssh -G` on the real configuration, which executes configuration text; reimplementing the `^`, `+`, and `-` rules in the shell, which duplicates OpenSSH's logic.
- 2026-12-15 (P2, approved by the user 2026-12-15 as A2, `firm`): the client check judges the general value only. Host and Match blocks are counted as evidence. Such a block usually serves an old device that offers only classical methods. The MA-CREDENTIALS-011 guidance states that such a block must come above the hybrid line. Rejected: a LOW finding for host-specific blocks, which needs the first-value-wins order per host.
- 2026-12-15 (P3, approved by the user 2026-12-15 with the design, `firm`): the sshd finding fires only when sshd offers no hybrid, because the client chooses the method. Rejected: judging sshd's order.
- 2026-12-15 (P4, approved by the user 2026-12-15 as A1, `firm`): MA-SHARING-028 is HIGH, like MA-CREDENTIALS-011, because the risk is the same: a recorded session can be decrypted later. Rejected: MEDIUM.
- 2026-12-15 (P5, approved by the user 2026-12-15 as A5, `firm`; supersedes the guidance sentence of P2): the MA-CREDENTIALS-011 guidance puts the hybrid line under a `Host *` block at the end of `~/.ssh/config`. Reason: plan review finding 3, verified: a first line wins for every host and disables a later legacy Host block, while `Host *` at the end still beats Apple's `crypto.conf`. Rejected: the first line of the file, with legacy blocks moved above it.
- 2026-12-15 (P6, approved by the user 2026-12-15 as A3, `firm`): Homebrew's OpenSSH is a limitation only, and the finding text names `/usr/bin/ssh`. Rejected: judging Homebrew's `ssh` too, which needs a second parser for its configuration files and runs a binary in a folder the user can write.
- 2026-12-15 (P7, approved by the user 2026-12-15 as A4, `firm`): MA-CREDENTIALS-011 fires on Apple's stock order, so every stock Mac gets the HIGH finding. This settles the open point in the Version 1.8 item of `docs/ISSUES.md`. Reason: the risk is in the default, and the fix is one block in `~/.ssh/config`. Decision S1 chose HIGH knowing the finding fires on every stock Mac client. Rejected: reporting only a user or admin override that removes the hybrids, which hides the common case.
