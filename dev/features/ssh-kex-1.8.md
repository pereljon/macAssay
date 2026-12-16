---
kind: feature
lifecycle: designing
status: design and test plan drafted 2026-12-15; plan review next, then the user's approval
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

## Design

### Client

1. Extend `ssh_cfg`, which already follows `Include` and tracks Host scope for `ForwardAgent` and `StrictHostKeyChecking`. For each `KexAlgorithms` line it prints the scope, the file, and the value. It never runs the text.
2. Take the general value: the first `KexAlgorithms` line with scope `all`, in the order that `ssh_cfg` reads the files. That order is `~/.ssh/config`, then `/etc/ssh/ssh_config` with its includes, as `ssh` reads them. The first value wins, as in `ssh`.
3. Compute the effective list with `/usr/bin/ssh -F /dev/null -o "KexAlgorithms=VALUE" -G x`. Without a general value, run the same command without `-o` to get the compiled default.
4. Judge the list with a pure function. A method is a hybrid when its name starts with `mlkem` or `sntrup`. The check passes when the first method is a hybrid.
5. Write the evidence in section 11 (Credentials), after the `StrictHostKeyChecking` lines:
   - the first method and whether it is a hybrid;
   - the file that set the general value, with the home folder shown as `~`, or "compiled default";
   - the count of Host and Match blocks that set `KexAlgorithms`.
6. When the first method is not a hybrid, record MA-CREDENTIALS-011 HIGH (Credentials). The text names the first method and the file that set it.
7. When `ssh` refuses the value, record the skip "SSH client key exchange" with MA-CREDENTIALS-011 in `SKIP_IDS`.

The check judges `/usr/bin/ssh`, because the stock configuration files belong to it.

### Server

1. Add `kexalgorithms` to the keys that the "Effective sshd settings" block prints from `sshd -G`.
2. When the list holds no hybrid, record MA-SHARING-028 HIGH (Sharing).
3. The check runs only when port 22 listens, like the other `sshd -G` checks. The existing "Effective sshd settings" skip covers it; add MA-SHARING-028 to that `SKIP_IDS` row.

### Guidance and docs

- Add a guidance row for each new ID:
  - MA-CREDENTIALS-011: add `KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com` as the first line of `~/.ssh/config`, above any `Host` line. When a configuration file sets `KexAlgorithms` without a hybrid, put a hybrid first there.
  - MA-SHARING-028: put `mlkem768x25519-sha256` back in sshd's `KexAlgorithms`. When `/etc/ssh/crypto.conf` links to `crypto/fips.conf`, decide whether FIPS mode is needed.
- Add both IDs to `docs/CHECKS.md`. Add the KEX evidence to the "SSH client" rows and to the "Effective sshd settings" row.
- Set `VERSION` to `1.8.0+dev` on the branch. Add a `CHANGELOG.md` entry under Unreleased.

## Limitations

- The check fires on every stock Mac, because Apple's `crypto.conf` puts a classical method first. Decision S1 accepts this.
- `KexAlgorithms` values under a Host or Match block are counted, not judged. Which value wins for one host depends on the order of the files and blocks, because the first value wins.
- A Host pattern other than `*`, such as `* !example`, counts as a specific-host block. A `Match` line other than `Match all` also counts as specific.
- `ssh_cfg` skips an `Include` path that holds `%` or `$` tokens, as it does today.
- Homebrew's OpenSSH reads its own configuration files, not `/etc/ssh`. The check does not judge it.
- The check does not cover other accounts' `~/.ssh/config`.

## Decisions

- 2026-12-15 (P1, proposed): the check never runs `ssh -G` on a configuration file from the audited Mac, because `ssh -G` runs `Match exec` commands. It parses the files with `ssh_cfg` and passes one value to `ssh -F /dev/null -o`. Rejected: `ssh -G` on the real configuration, which executes configuration text; reimplementing the `^`, `+`, and `-` rules in the shell, which duplicates OpenSSH's logic.
- 2026-12-15 (P2, proposed): the client check judges the general value only. Host and Match blocks are counted as evidence. Rejected: a LOW finding for host-specific blocks, which needs the first-value-wins order per host.
- 2026-12-15 (P3, proposed): the sshd finding fires only when sshd offers no hybrid, because the client chooses the method. Rejected: judging sshd's order.
- 2026-12-15 (P4, proposed): MA-SHARING-028 is HIGH, like MA-CREDENTIALS-011, because the risk is the same: a recorded session can be decrypted later. Rejected: MEDIUM.
