---
kind: feature
lifecycle: shipped
status: drafted 2026-12-02 from the approved shortlist (A1) and decisions A2, B1 to B5; independent review DR1 to DR20 and TR1 to TR10 triaged 2026-12-02; C1 to C3 approved; design and test plan approved by the user 2026-12-02 (E1); built on `feature/checks-1.7` 2026-12-02 to 2026-12-03; build task reviews, the pre-merge review, and four re-review waves triaged 2026-12-03 (decisions I1, J1, K1 added); docs written 2026-12-03; manual checks M1 to M5 and the merge decision open; merged into master 2026-12-03, released as v1.7.0 on 2026-12-03
---

# New checks from the prior-art register (version 1.7)

This doc is the plan of record for version 1.7: twelve new or extended checks, chosen from the Version 1.7 candidates in `docs/ISSUES.md` and the ideas register `dev/prior-art-ideas.md` (IDs such as I104 refer to its rows). Test cases and review findings live in `checks-1.7-tests.md`. The checks list itself lives in `docs/CHECKS.md` once built.

Investigated against macOS 27.2.1 (Darwin 27.2.0, arm64), OpenSSH 10.5, and `macassay` 1.6.0 at commit `ee79914`.

## Goal

Report services that other devices can reach on well-known risky ports, weak SSH key types and SSH file modes, XProtect scans turned off, an unsupported macOS release, the Wi-Fi security type, network shares, unsigned privileged helpers, launch items that imitate Apple, AI-agent settings that run code or skip confirmation, and the password policy.

## Requirements

Each requirement traces to `docs/ISSUES.md` (Version 1.7), a user decision of 2026-12-02 (below), or `AGENTS.md`.

1. Each check under "Checks" runs as specified there. Source: decision A1.
2. A non-Ed25519 key gives a LOW finding in `~/.ssh/*.pub` and in `authorized_keys`. Hardware-backed `sk-` keys never do. Source: the user, 2026-12-02 (`docs/ISSUES.md`); decision A2.
3. A listener that other devices can reach on a known risky port gives one finding rated by port, in place of the generic all-interfaces finding. Source: decisions B1, B2.
4. The report never copies AI-agent command text, arguments, environment values, URLs beyond the host, or headers. Source: `AGENTS.md` (No secrets in the report).
5. No new sudo rule, no new side effect, and no new network traffic. Stock tools under `/bin/bash` 3.2 only. Source: `AGENTS.md` (Design Principles); `dev/SKELETON.md` (Network promise).
6. Every judging function sits above the `MACASSAY_LIB` line, so the fixture tests can call it. Source: `dev/SKELETON.md` (Logic Flow).
7. Each new finding ID is listed in `docs/CHECKS.md` and has a guidance line. Source: `dev/SKELETON.md` (Stable finding IDs); fixtures D1, F15, F16.
8. A check that ran but could not read its evidence prints `unreadable (REASON)` and records a skip, never a clean value. Each new skip label has a `SKIP_IDS` row. Source: `docs/CHECKS.md` (the unreadable-evidence rule); fixture P19.

## Decisions

- 2026-12-02 (A1): the 1.7 list is the twelve checks below, as presented to the user: it includes Claude Code managed settings, Claude Desktop, and `/Library/PrivilegedHelperTools` (I025 narrowed to installed helpers). Deferred: Tailscale Funnel or Serve (I030) and Docker container mounts (I103), because each would run an installed third-party program, which macAssay does only for Homebrew today; the background item team ID check, because it rests on two unverified facts about `sfltool dumpbtm`; shell history patterns (I106), because it adds a read of shell history; browser extension permissions (I108), because ad blockers would make it noisy. Rejected: the full candidate list in one release.
- 2026-12-02 (A1): `authorized_keys` options and the password policy are evidence only, with no finding. A `command=` option usually restricts a key, and a stock Mac has no lockout policy, so a finding would fire on every Mac. Rejected: I017's MEDIUM for `command=`, and a LOW for no lockout (I024).
- 2026-12-02 (A2): non-Ed25519 keys in `authorized_keys` also get the LOW finding, the same ID as for `~/.ssh/*.pub`. The user chose this over the recommendation to show the type only. Rejected: evidence only for `authorized_keys`.
- 2026-12-02 (B1): the port rating covers every TCP and UDP listener that other devices can reach, and replaces MA-NETWORK-002 and MA-NETWORK-009 for that listener. MA-NETWORK-001 (HTTP 200 without a login) still fires on its own, because it names a different risk. Rejected: rating listeners on all interfaces only; a port finding in addition to MA-NETWORK-002.
- 2026-12-02 (B2): Apple-signed listeners get no port rating. Apple's NFS and rpcbind services already give sharing findings when NFS is on. Rejected: rating every listener.
- 2026-12-02 (B3): the AI-tools HIGH finding fires for a program in a temp folder, `/Users/Shared`, or the Downloads folder, not for any hidden folder. Hooks normally live in `~/.claude/hooks`, a hidden folder. Rejected: I020's hidden-folder rule.
- 2026-12-02 (B4): the list of supported macOS releases is written into the script. An old copy of macAssay can miss a release that has since lost support; the finding text states the date of the list. Rejected: fetching a list, which breaks the network promise.
- 2026-12-02 (B5): Cursor is covered through `~/.cursor/mcp.json`, with the parser for Claude Desktop. The path is unverified; if the build cannot confirm it, Cursor is dropped from 1.7. Rejected: leaving Cursor out from the start.
- 2026-12-02 (C1, approved by the user 2026-12-02): a DSA key, or an RSA key under 2048 bits, in `authorized_keys` gives MA-CREDENTIALS-005 MEDIUM, as it does in `~/.ssh/*.pub`. Under A2 alone, such a key would get no finding while a stronger RSA key gets LOW (review DR5). Rejected: LOW for every non-Ed25519 key in `authorized_keys`, which rates a 1024-bit key like a 4096-bit one.
- 2026-12-02 (C2, approved by the user 2026-12-02): the rule in `dev/SKELETON.md` that "a name on disk never decides a severity" becomes "text that an attacker can choose, such as a file name, a label, or a process name, never lowers a severity or hides a finding. It may add one". Checks 10 and 12 add findings from a label or a path, and the root `AGENTS.md` requires the rule's old statement to change in the same change (review DR17). Rejected: keeping the old wording, which checks 10 and 12 would contradict.
- 2026-12-02 (C3, approved by the user 2026-12-02): a listener whose process is `launchd` or unknown is rated by port, except on 111 and 2049, the ports macOS serves itself. launchd owns the socket of a daemon started on demand, so a third-party daemon with a `Sockets` key would show as Apple and escape the rating; without the sudo rules, a root-owned port shows with no process (review DR4). Rejected: no rating for these listeners, which misses a third-party daemon on 23 or 6379; rating them on every port, which rates Apple's own NFS.
- 2026-12-02 (F3, approved by the user): check 5 also judges `/etc/ssh/crypto.conf`, as a config file. On macOS 27, `sshd_config.d/100-macos.conf` includes it, so sshd reads it, and it sets the ciphers. Rejected: the original file list, which left it out.
- 2026-12-02 (F4, approved by the user): an empty or non-numeric macOS major prints `unknown` in check 1 with no skip of its own, because section 1 already records the `macOS version` skip in that case. Rejected: a second skip for the same cause.
- 2026-12-02 (F5, approved by the user): the build adds the Cursor file and tries to confirm its path from Cursor's documentation. If neither that nor manual check M2 confirms it, the build removes it before the merge (decision B5). Rejected: leaving Cursor out from the start.
- 2026-12-02 (F1, approved by the user): a hook's program prints `?` unless the whole first word holds only path characters (`^[A-Za-z0-9._+/~-]+$`). A quoted word such as `"$HOME/x y/run.sh"` would otherwise print a fragment, which can be part of a secret. Rejected: the base name of any first word.
- 2026-12-02 (F2, approved by the user): a listener with no known process, or owned by `launchd`, on port 111 or 2049 gives no finding at all, not even MA-NETWORK-002 or MA-NETWORK-009. It is almost always Apple's NFS, which B2 exempts and the NFS sharing check reports. Rejected: MA-NETWORK-002 for such a listener on all interfaces.
- 2026-12-02 (F6, approved by the user): `AGENTS_JS` strips quote characters from a word before the temp-folder test, so a quoted path still gives MA-DEVELOPER-003 (C2). Section 12 records a skip when `osascript` fails (requirement 8). Rejected: leaving out either.
- 2026-12-03 (I1, approved by the user): `net_shares` splits a mount line at the last ` on ` before the last ` (`, not the first. A source that holds ` on ` then stays whole in the source column, where the server step strips it, so no share path or `user:password@` part can leak. A mount point that holds ` on ` is shortened, which is cosmetic. Found by the Task 6 review (T6.1). Rejected: the first ` on `, which leaks an NFS path fragment, and an SMB `user:password@` part unless macOS percent-encodes spaces (unverified).
- 2026-12-03 (J1, approved by the user): check 10 fires for every `com.apple.*` label in `/Library/LaunchDaemons`, `/Library/LaunchAgents`, and the user's `LaunchAgents`, whatever the program. The pre-merge review showed that the system-folder exemption could be defeated by path tricks and by Apple launchers such as `nohup` (CR3, CR4). Assumption: Apple installs no launch item in these folders (training knowledge; none on the development Mac); the accepted risk is a false MEDIUM where Apple software does. Rejected: adding launchers to the interpreter patterns and normalizing paths, which leaves the list open-ended.
- 2026-12-03 (K1, approved by the user): a hook command whose first word has the form `NAME=VALUE` prints program `?`, and its `temp` flag checks every quote-stripped word; words split on spaces, tabs, and newlines only. In `ak_options`, a `"` where an option name is expected prints `?` and ends the names. The re-review of the pre-merge fixes found seven more prefix shapes (`${...}`, `$'...'`, escaped quotes, a non-breaking space) that printed part of a value as the program (CR1-R), and an escaped quote in a name position of a malformed line (CR2-R). Rejected: hardening the prefix parser case by case, which stays a parser of shell syntax that the next shape can defeat.
- 2026-12-03 (B5 resolved): Cursor stays in the AI agent check. Its path and key were confirmed from Cursor's own code (see Assumptions), which meets decision B5's condition. Recorded by the controller from M2 and the app bundle.

## Verified facts

Checked on the development Mac (macOS 27.2.1), 2026-12-02, as the user without sudo:

- `xprotect status` exits 0 and prints `XProtect launch scans: enabled` and `XProtect background scans: enabled`.
- `pwpolicy getaccountpolicies` runs without root. It prints `Getting global account policies` and then a plist, both on stdout. The only policy here is `policyAttributePassword matches '^$|.{4,}+'`: four characters or more, or blank. No lockout policy is set.
- `stat` reads the owner and mode of `/etc/ssh/sshd_config` (`root:wheel -rw-r--r--`), `/etc/ssh/sshd_config.d/100-macos.conf`, and the `ssh_host_*_key` files (`-rw-------`) without root. Without `-L`, `stat` reports a symlink's own mode, not its target's.
- `ipconfig getsummary en1` prints a `Security : WPA3_SAE` line for the connected Wi-Fi network. It also prints `SSID` and `BSSID` lines. `networksetup -listallhardwareports` names `en1` as the Wi-Fi device.
- `/sbin/mount` prints one line per mount, in the form `SOURCE on MOUNTPOINT (TYPE, OPTIONS)`. The options can include `mounted by USER`.
- `ssh-keygen -l -f` reads `authorized_keys` lines that carry options, such as `command="echo a, b",from="10.0.0.1",no-pty`. It prints one line per key, with the type as the last field: `(ED25519)`, `(ECDSA)`, `(RSA)`, `(ED25519-SK)`. It reads RSA 1024 keys; OpenSSH 10.5 cannot make or import DSA keys.
- `/Library/LaunchDaemons` holds no `com.apple.*` plist on this Mac.
- `/Library/PrivilegedHelperTools` is listed in section 8 with each helper's signer from `sig`; no finding uses it.
- In JXA, `URL` is undefined. `$.NSURL.URLWithString(u).host` returns the host without a `user:password@` part.
- In bash 3.2, `IFS=$'\t' read` merges two tabs, so an empty field shifts the next field into its place.
- `dev/test.sh` takes 44.3 s against its 60-second watchdog.

From the Claude Code documentation, fetched 2026-12-02 by a research subagent (URLs in `checks-1.7-tests.md`, Sources):

- The user settings file is `~/.claude/settings.json`. The managed settings file on macOS is `/Library/Application Support/ClaudeCode/managed-settings.json`.
- Hooks sit at `hooks.<Event>[].hooks[]`. A handler of `type` `command` holds its shell text in `command`. Other handler types are `http`, `mcp_tool`, `prompt`, and `agent`.
- `permissions.defaultMode` takes `default` (alias `manual`), `acceptEdits`, `plan`, `auto`, `dontAsk`, or `bypassPermissions`. Only `bypassPermissions` skips every prompt.
- `skipDangerousModePermissionPrompt` exists, in user, local, or managed settings. It only hides the warning shown before `bypassPermissions` mode and does not turn that mode on. Claude Code sets it to `true` in `~/.claude/settings.json` when the user accepts the warning (permission-modes page).
- An allow rule of `Bash` or `Bash(*)` allows every shell command.
- MCP servers at local scope sit in `~/.claude.json` under `projects.<path>.mcpServers`. A stdio server has `command`, `args`, and `env`. A remote server has `type` (`http`, `sse`, `ws`), `url`, and `headers`.
- Claude Desktop reads `~/Library/Application Support/Claude/claude_desktop_config.json`, with a top-level `mcpServers` object of the same shape (MCP documentation).

## Assumptions to verify during the build

- User-scope MCP servers sit in `~/.claude.json` under a top-level `mcpServers` key. The docs excerpt did not show the key path (training knowledge). Result: verified 2026-12-03 by the user's manual check M2: the top-level `mcpServers` key is present.
- Cursor reads `~/.cursor/mcp.json` with a top-level `mcpServers` object. Source: a search snippet only, because Cursor's docs redirected off-domain (decision B5). Result: verified 2026-12-03 from Cursor's own code (Cursor 3.32.25, `workbench.desktop.main.js`): the user MCP file is the home folder joined with `.cursor` and `mcp.json`, the reader takes `JSON.parse(...).mcpServers`, and a new file is created as `{"mcpServers":{}}`. The file does not exist on the development Mac (M2), so no live run read it. Cursor stays (decision B5).
- `xprotect status` prints `disabled` for a scan that is off, and is missing on macOS releases before 15 (training knowledge). Result: unverified, because testing it needs a scan turned off. The code prints the word it finds and fires for any value other than `enabled`, and a missing command records a skip. M2 checks it only if a Mac with a scan off is available.
- `ipconfig getsummary` prints `Security` values such as `Open`, `WEP`, `WPA_PSK`, `WPA2_PSK`, and `WPA3_SAE`. Only `WPA3_SAE` was seen (training knowledge for the rest). Result: unverified for the other values. `wifi_sev` matches by pattern (`Open`, `None`, `*WEP*`, `*WPA2*`, `*WPA3*`, `*WPA*`). M4 shows the value on the MacBook.
- Apple gives security updates to the newest macOS release and the two before it. Apple publishes no end date. Sonoma 14 still received security fixes in September 2026 ([Apple, 14.8.8](https://support.apple.com/en-us/128072)), before macOS 27 shipped (search, 2026-12-02). Result: unchanged; no build check exists for it.
- `netstat` and `lsof` name `launchd` as the owner of a socket that launchd holds for a daemon started on demand (training knowledge; check on a Mac with Remote Login on, where port 22 is such a socket). Decision C3 rests on it. Result: moved to manual check M3, which needs Remote Login on and the sudo rules.
- A lockout policy set by an MDM reads `policyAttributeFailedAuthentications < policyAttributeMaximumFailedAuthentications`, with the number under `policyParameters` (training knowledge). With no global policy, `pwpolicy` prints no `policyCategoryAuthentication` entry (unverified). Result: the second half is verified on the development Mac (no lockout policy there, and no such entry). The MDM form is unverified; fixture Y3 covers it.
- `ssh-keygen -l` in OpenSSH 10.5 skips a DSA line in `authorized_keys`, because it cannot read DSA keys (inferred from the review; test K4 checks it). If so, the check cannot see a DSA key there, and the design records that as a limit. Result: verified (2026-12-02 in the build, and again 2026-12-03). The OpenSSH 10.0 release notes (https://www.openssh.org/txt/release-10.0, fetched 2026-12-03) say that release removes support for DSA. `ssh -Q key` on OpenSSH 10.5 lists no `ssh-dss`. For a hand-built DSA line, `ssh-keygen -l -f` skips it among other keys and exits 0, and on a file that holds only that key it prints `is not a public key file` and exits 255. That the hand-built blob is well formed is inferred.
- `mount` never shows a password in an SMB source. The parser removes everything up to the last `@` anyway. Result: unverified, because testing it needs a share mounted with a password. Fixture N1 covers the parser.

## Checks

| # | Check | Section | Finding |
|---|---|---|---|
| 1 | Supported macOS release | 3 | `MA-UPDATES-012` MEDIUM |
| 2 | XProtect scans | 3 | `MA-UPDATES-013` MEDIUM |
| 3 | `authorized_keys` option names | 6 | none |
| 4 | Non-Ed25519 and weak SSH keys | 6, 8, 11 | `MA-CREDENTIALS-010` LOW; `MA-CREDENTIALS-005` MEDIUM extended (C1) |
| 5 | SSH server file modes | 6 | `MA-SHARING-027` HIGH |
| 6 | Risky ports on reachable listeners | 7 | `MA-NETWORK-010` HIGH or MEDIUM |
| 7 | Wi-Fi security type | 7 | `MA-NETWORK-011` MEDIUM or LOW |
| 8 | Mounted network shares | 7 | none |
| 9 | Unsigned privileged helpers | 8 | `MA-PERSISTENCE-024` MEDIUM |
| 10 | Launch items that imitate Apple | 8 | `MA-PERSISTENCE-025` MEDIUM |
| 11 | Password policy | 10 | none |
| 12 | AI-agent hooks, MCP servers, and confirmation settings | 12 | `MA-DEVELOPER-002` MEDIUM, `-003` HIGH, `-004` LOW |

Eleven new IDs. The function names below are the names in `macassay`. Each judging function takes its input as arguments or on stdin and prints its result, so the fixture tests call it without real processes, files, or network.

### Check 1: supported macOS release

`macos_supported MAJOR` judges the major number of `sw_vers -productVersion` (already read into `OSV` in section 1) against a constant list, `MACOS_SUPPORTED="27 26 15"`, and the date of the list, `MACOS_LIST_DATE=2026-12`. It prints `supported`, `unsupported`, `newer`, or `unknown`.

- A major in the list: `supported`.
- A major above the highest entry: `newer`, because the release is newer than the list.
- A major that is not all digits, or empty: `unknown`. It never reaches arithmetic.
- Any other major: `unsupported`, which gives `MA-UPDATES-012` MEDIUM: "macOS 14 is not among the releases that get security updates (macAssay list of 2026-12: 27, 26, 15)."

Section 3 prints one line: `- macOS security support: supported (list of 2026-12)`, or `not supported`, `newer than the list`, or `unknown`. The release procedure gains no step; updating the list is part of the first release after each macOS major ships, recorded in `docs/ISSUES.md` when that happens.

### Check 2: XProtect scans

`xprotect status` runs next to `xprotect version` in section 3. `xprotect_scans` reads its output and prints one line per scan kind, `launch` or `background`, with the value `enabled`, `disabled`, or the raw word.

- Either value other than `enabled` gives `MA-UPDATES-013` MEDIUM, naming the scan kinds.
- A missing command, a non-zero exit, or output with neither line records a skip (`XProtect scans`) and prints `unreadable`.

### Check 3: `authorized_keys` option names

`ak_options` reads `authorized_keys` and prints one line for each key line that has options: the key type, then the option names joined by commas, such as `ssh-ed25519: command, from, no-pty`. It never prints an option value or a key comment. It parses each line as `sshd` does:

1. It skips blank lines and lines that start with `#`, after leading spaces.
2. A line whose first word is a key type from the closed list in item 4 has no options.
3. Otherwise the options run to the first space outside double quotes. They are separated by commas outside double quotes, and a backslash escapes a quote inside a value. The name of each option is the text before `=`.
4. It prints the line only when the word after the options is in the closed list of OpenSSH key types: `ssh-ed25519`, `ssh-rsa`, `ssh-dss`, `ecdsa-sha2-nistp256`, `ecdsa-sha2-nistp384`, `ecdsa-sha2-nistp521`, `sk-ssh-ed25519@openssh.com`, `sk-ecdsa-sha2-nistp256@openssh.com`, `ssh-mldsa44-ed25519@openssh.com` (OpenSSH 10.5, per `ssh -Q key` and sshd(8) on the development Mac), and the `-cert-v01@openssh.com` form of each. A prefix test is not enough: `sk-` also starts API keys (pre-merge re-review item A). Any other line prints nothing, so a pasted private key or a note never reaches the report (review PR1).
5. An option name prints only when it is in sshd's closed list of `authorized_keys` options, compared without case (sshd(8): option keywords are case-insensitive): `agent-forwarding`, `cert-authority`, `command`, `environment`, `expiry-time`, `from`, `no-agent-forwarding`, `no-port-forwarding`, `no-pty`, `no-touch-required`, `no-user-rc`, `no-X11-forwarding`, `permitlisten`, `permitopen`, `port-forwarding`, `principals`, `pty`, `restrict`, `tunnel`, `user-rc`, `verify-required`, `X11-forwarding`. Any other name prints as `?`; sshd rejects a line with an unknown option, so `?` hides no documented option. Two undocumented forms that sshd likely accepts, `touch-required` and `no-verify-required`, also print `?`; nothing leaks (pre-merge re-reviews NEW-1 and W4.b).
6. An option value that does not start with `"`, or that has text after its closing quote before a `,` or a blank, prints as `?` and ends the names on that line, so no part of a value is read as a name (pre-merge review CR2). A `"` where an option name is expected does the same (decision K1).

The existing block in section 6 ("SSH authorized_keys") gains a second block, "SSH authorized_keys options (key type, option names)", only when a line has options. No finding.

### Check 4: non-Ed25519 and weak SSH keys

`key_findings SOURCE` reads lines of `NAME<TAB>BITS<TAB>TYPE` on stdin and prints `ID<TAB>SEVERITY<TAB>TEXT` rows:

- `(DSA)`, or `(RSA)` under 2048 bits: weak. All weak keys of one source give one `MA-CREDENTIALS-005` MEDIUM.
- `(RSA)` of 2048 bits or more, and `(ECDSA)`: not Ed25519. All such keys of one source give one `MA-CREDENTIALS-010` LOW.
- `(ED25519)`, any `-SK` type, and any other type: nothing.
- A non-numeric bit count with `(RSA)` counts as weak; it never reaches arithmetic.

It applies to three sources, all already read:

1. `~/.ssh/*.pub` in section 11 (`ssh_pub_summary`). The text names the files: "2 SSH keys are RSA or ECDSA, not Ed25519: id_rsa.pub (RSA 3072), id_ecdsa.pub (ECDSA 256)." This replaces the inline MA-CREDENTIALS-005 judgment there, with the same result.
2. The user's `authorized_keys` in section 6 (`ssh-keygen -l -f`).
3. Other accounts' `authorized_keys` in section 8, read through the existing sudo rule (`privblk`), one source per account. Its `SKIP_IDS` row, `authorized_keys (*)`, then lists MA-CREDENTIALS-005 and MA-CREDENTIALS-010, so that `--compare` marks those findings as not checked in a run without the sudo rules, not as resolved (review PR4).

OpenSSH 10 and later cannot read DSA keys. The OpenSSH 10.0 release notes say that release removes DSA support, and macOS 27 ships OpenSSH 10.5. On macOS 27, `ssh-keygen -l` lists no DSA key, so the DSA branch of `key_findings` runs only where `ssh-keygen` can read one. On macOS 27, a DSA key in `~/.ssh` or `authorized_keys` gives no finding. A DSA line with options still shows in the section 6 options block, because `ak_options` accepts `ssh-dss` as a key type. `README.md` (Limits) says so.

For `authorized_keys`, `NAME` is `-` and the text counts keys by type, such as "authorized_keys holds SSH keys that are not Ed25519: 1 RSA, 1 ECDSA.", because the comment is the only name a key has. The weak case for `authorized_keys` is decision C1.

The finding texts and guidance lines rate keys by classical strength only. They never suggest that Ed25519 resists a quantum computer: RSA, ECDSA, and Ed25519 are all public-key algorithms that a quantum computer would break. The NSA advisory of 2026-12-02 on post-quantum cryptography is the reason for this rule (news coverage; the NSA page refused automated fetches).

### Check 5: SSH server file modes

`ssh_file_modes` reads the owner and mode of each file that sshd reads, one `stat -L -f '%Su:%Sg %Sp'` call per file, so a file name never enters the output that is judged:

- `/etc/ssh/sshd_config`.
- The folder `/etc/ssh/sshd_config.d` and each file in it.
- `/etc/ssh/crypto.conf`, which `sshd_config.d/100-macos.conf` includes on macOS 27 (decision F3).
- Each private host key, `/etc/ssh/ssh_host_*_key` (not `.pub`).

`ssh_mode_judge PATH OWNER:GROUP MODE` prints `HIGH` or nothing:

- A private host key not owned by root, or that group or others can read: `HIGH`.
- A config file or the folder not owned by root, or that others can write, or that its group can write when the group is not `wheel`: `HIGH`. Group `wheel` holds only root on macOS, as the existing admin-group rule assumes.

Section 6 shows the owner and mode of each file in a block. Each `HIGH` gives `MA-SHARING-027`, naming the file. A `stat` that fails on a file that exists prints `unreadable` for that file and records a skip (`SSH server file modes`). The check runs whether or not Remote Login is on, because the files exist on every Mac and sshd reads them when it starts.

### Check 6: risky ports on reachable listeners

`port_risk PROTO PORT` prints `SEVERITY<TAB>SERVICE` for a known port, or nothing. A port that is not all digits prints nothing.

| Protocol | Port | Service | Severity |
|---|---|---|---|
| TCP | 21 | FTP | HIGH |
| TCP | 23 | Telnet | HIGH |
| TCP | 2375 | Docker API without TLS | HIGH |
| TCP | 6379 | Redis | HIGH |
| TCP, UDP | 11211 | Memcached | HIGH |
| TCP | 27017 | MongoDB | HIGH |
| TCP | 9200 | Elasticsearch | HIGH |
| TCP | 514 | rsh | MEDIUM |
| TCP, UDP | 111 | rpcbind | MEDIUM |
| TCP, UDP | 2049 | NFS | MEDIUM |
| TCP | 5432 | PostgreSQL | MEDIUM |
| TCP | 3306 | MySQL | MEDIUM |
| TCP | 1433 | SQL Server | MEDIUM |
| TCP | 11434 | Ollama | MEDIUM |

UDP 514 is syslog, not rsh. UDP 69 (TFTP) is left out, because MA-SHARING-001 already fires for any listener on it (B1: one finding per listener).

`listener_findings PROTO HOST PORT PATH SIGNER CODE` prints the finding rows for one listener. The TCP and UDP loops of section 7 call it in place of their inline judgment. A reachable listener is one the loops already list: any address that is not loopback, which includes VPN and virtual machine addresses. Rules:

1. Signer `Apple` and a program other than `launchd`: no port rating (B2).
2. Program `launchd`, or no program (empty `PATH`), on port 111 or 2049: no port rating (C3).
3. Otherwise a port in the table gives `MA-NETWORK-010` at the listed severity: "Redis port 6379 is reachable from other devices on 192.168.1.5.6379 (redis-server)." It replaces MA-NETWORK-002 or MA-NETWORK-009 for that listener.
4. MA-NETWORK-001 (HTTP 200 without a login) still fires for a TCP listener on its own terms.
5. The counts for MA-NETWORK-008 (`NWL`, `NWU`) still count every non-Apple listener on all interfaces, as before.

The port decides the severity; the process name does not. Docker Desktop's published ports show as listeners of its backend process, so this check covers them without running `docker`. The fixture test F16 allows an ID to have more than one `finding` call only from a list; MA-NETWORK-010 is called from `listener_findings` once, and MA-CREDENTIALS-010 and -005 from the loop over `key_findings` rows, so the list changes only if the build adds calls.

### Check 7: Wi-Fi security type

`wifi_device` takes the Wi-Fi device from the hardware ports already parsed in section 7 (`$TMP/hwp`). `ipconfig getsummary DEVICE` gives the summary; `wifi_sec` reads only its `Security` line and prints the value. It never prints the network name or the BSSID.

- `Open`, `None`, or a value with `WEP`: `MA-NETWORK-011` MEDIUM.
- A value with `WPA` that has no `WPA2` or `WPA3`: `MA-NETWORK-011` LOW.
- A value with `WPA2` or `WPA3`, or another value: no finding.

Section 7 prints one line:
- `- Wi-Fi security: WPA3_SAE`, the value.
- `no Wi-Fi device`, when `wifi_device` finds none.
- `not connected`, when the summary has no `Security` line.
- `unreadable`, with a skip (`Wi-Fi security`), when `ipconfig getsummary` fails or prints nothing.

### Check 8: mounted network shares

`net_shares` reads `/sbin/mount` and prints `TYPE<TAB>SERVER<TAB>MOUNTPOINT` for each mount of type `smbfs`, `nfs`, or `afpfs`:

1. The type is the first word after the last ` (` on the line. The options after it are never printed.
2. The source is the text before the last ` on ` that comes before the last ` (`; the mount point is the text between them (decision I1). A source that holds ` on ` then stays whole in the source column, where step 3 strips it, so it never leaks a share path or a `user:password@` part. A mount point that holds ` on ` is shortened, which is cosmetic.
3. The server is the source without everything up to its last `@`, and without the share path: for `//...` sources, the text up to the next `/`; for NFS `server:/path`, the text before `:`.

Section 7 shows the list in a block, or `none`. A failed `mount` prints `unreadable` and records a skip (`Network shares`). No finding.

### Check 9: unsigned privileged helpers

`helper_findings` reads `PATH<TAB>SIGNER` lines on stdin and prints one `MA-PERSISTENCE-024` MEDIUM row for each signer of `unsigned` or `ad hoc`, naming the helper file. A privileged helper runs as root when an app asks for it. The section 8 code builds the lines from a glob over `/Library/PrivilegedHelperTools/*`, not from the `ls -l` text that the existing block parses, so a name with a space resolves correctly. A signer of `unreadable` records a skip (`Privileged helper signatures`). The existing block is unchanged.

### Check 10: launch items that imitate Apple

`apple_label_judge LABEL PROGRAM SIGNER SCRIPT SCRIPT_SIGNER` prints `MA-PERSISTENCE-025` MEDIUM or nothing. In the launch items loop of section 8, for each plist in `/Library/LaunchDaemons`, `/Library/LaunchAgents`, and the user's `LaunchAgents`, the loop passes the `Label` key, the program, and its signer. When the program is a shell or an interpreter, it also passes `ProgramArguments.1` and that file's signer, or `-` when the argument is not an absolute path.

The rule (decision J1): when the label starts with `com.apple.`, the finding fires, whatever the program, its signer, or its folder. Apple installs its own launch items under `/System/Library`, not in these three folders, so any `com.apple.*` label here imitates Apple. The program, signer, and script only add detail to the text. This replaces the earlier rule, which exempted an Apple-signed program in a system folder that is not a shell or interpreter: the pre-merge review showed that path tricks (`/System/Volumes/Data/…`, `/../`, `//`) and Apple launchers (`nohup`, `nice`, `xargs`) defeated it (CR3, CR4).

The shells and interpreters are one set of base-name patterns, `INTERP_NAMES`. Check 10 uses it only to decide whether to name a script in the finding text; `AGENTS_JS` uses it for the `temp` flag: `sh`, `bash`, `zsh`, `dash`, `ksh`, `csh`, `tcsh`, `python*`, `perl*`, `ruby*`, `tclsh*`, `wish*`, `expect`, `osascript`, `node`, `php*`, `swift`, `awk`, `env`, and `arch`. The patterns cover versioned names such as `perl5.34` and `tclsh8.5`, which macOS ships in `/usr/bin` (review T7.1). The MA-PERSISTENCE-004 loop keeps its own list unchanged, because no 1.7 requirement changes that check.

That Apple installs no launch item in these folders is training knowledge, verified on the development Mac only (none there); a false MEDIUM on a Mac where Apple software does is the accepted risk of J1. The finding names the plist and the label.

### Check 11: password policy

`pw_policy` reads `pwpolicy getaccountpolicies` after its first line, through `plutil -convert json` and a fixed JXA or `plutil -extract` step. It prints two lines:

- Minimum length: the largest `N` from a `policyContent` that matches `.{N,}` exactly, a dot followed by `{N,}`. A complexity rule such as `(.*[0-9].*){1,}+` does not count. `blank allowed` is added when the same content allows `^$`. With no such content: `not set`.
- Lockout: the number `N` from `policyParameters` key `policyAttributeMaximumFailedAuthentications`, or from a `policyContent` of the form `policyAttributeFailedAuthentications < N`: `after N failed attempts`. With none: `not set`.

A failed command, empty output, or output that is not a plist records a skip (`Password policy`) and prints `unreadable` for both lines. Per-user policies are out of scope. No finding.

### Check 12: AI-agent hooks, MCP servers, and confirmation settings

One JXA script, `AGENTS_JS`, parses the files with `JSON.parse`, as `BREW_RECEIPTS_JS` does, and prints tab-separated rows. Each file has its own `try`, so a bad file never hides another file's rows. A file that exists but cannot be read or parsed prints a `file<TAB>PATH<TAB>unreadable` row, which the shell turns into a skip (`AI agent settings`); a missing file prints nothing.

Files read (all paths are fixed; `~` is the audited user's home):

| File | What is read |
|---|---|
| `~/.claude/settings.json` | `hooks`, `permissions.defaultMode`, `permissions.allow`, `skipDangerousModePermissionPrompt` |
| `/Library/Application Support/ClaudeCode/managed-settings.json` | the same keys |
| `~/.claude.json` | `mcpServers` and `projects.<path>.mcpServers` |
| `~/Library/Application Support/Claude/claude_desktop_config.json` | `mcpServers` |
| `~/.cursor/mcp.json` | `mcpServers` (B5) |

Rows, with every empty field printed as `-`:

- `hook<TAB>SOURCE<TAB>EVENT<TAB>TYPE<TAB>PROGRAM<TAB>FLAGS`: one per hook handler.
- `mcp<TAB>SOURCE<TAB>NAME<TAB>TRANSPORT<TAB>PROGRAM<TAB>FLAGS`: one per MCP server. For a remote server, `PROGRAM` is the URL's host from `$.NSURL.URLWithString(url).host`, or `-` when that is empty.
- `setting<TAB>SOURCE<TAB>KEY<TAB>VALUE`: `defaultMode` with its value; `skipDangerousModePermissionPrompt` when true; `allow-all-bash` when an allow rule is `Bash` or `Bash(*)`.

`SOURCE` is a fixed label for the file: `claude-user`, `claude-managed`, `claude-json`, `claude-desktop`, or `cursor`. A project path from `~/.claude.json` is never printed.

The program word:
- For an MCP server, it is `command`.
- For a command hook, the script splits `command` on spaces, tabs, and newlines only. When the first word has the form `NAME=VALUE`, the prefix is never parsed: the program prints `?`, and the `temp` flag is set if any word of the command, with quotes stripped, is a temp path (decision K1; C2 lets the over-flag add a finding but never hide one). Otherwise the program word is the first word. Whenever the program prints `?` or is `env`, the `temp` flag checks every quote-stripped word (pre-merge re-reviews item B and NEW-3).

`PROGRAM` is the base name of that word, printed only when it matches `^[A-Za-z0-9._+-]+$`, otherwise `?`. A handler of another type has `PROGRAM` `-`. No other part of the command, its arguments, or its environment is printed.

`FLAGS` is computed inside the script, and prints only these words, or `-`:

- `temp`: the program word, or for a shell or interpreter program its first argument that is not an option, is a path under `/tmp/`, `/private/tmp/`, `/var/folders/`, `/private/var/folders/`, `/Users/Shared/`, or the Downloads folder, written as the absolute path, `~/Downloads/`, or `$HOME/Downloads/` (B3). Arguments that a program only reads or writes, such as a log file or a folder an MCP server may access, never count.
- `unpinned`: the program is `npx`, `bunx`, `uvx`, or `pnpm` followed by `dlx`, and the package has no exact version. The package is the value of `-p`, `--package`, or `--from` when present, else the first argument that does not start with `-` and is not the value of `--python` or `--with`. An exact version is `@` and a digit after the name (for a scoped `@scope/name`, after the second `@`), or `==` and a digit for `uvx`. `@latest`, a range (`^`, `~`, `>`, `<`, `*`, `x`), or no version is unpinned. No package found: no flag.

Every string printed passes through a cleaner that replaces every control character (U+0000 to U+001F, U+007F to U+009F, U+2028, U+2029) and UTF-16 surrogate code units (U+D800 to U+DFFF) with a space, as `c()` in `REPORT_JS` does for the control characters, and turns an empty string into `-`. The weaker tab and newline cleaner of `BREW_RECEIPTS_JS` is not enough: BSD `awk` cuts a row at a NUL byte, which would hide a finding (review PR2, decision C2). A lone surrogate in a name, valid in JSON as `\ud800`, leaves `osascript` as invalid UTF-8, and `sed` in `block` and `finding` then fails under a UTF-8 locale and drops rows (task 9 review, decision C2). In the shell, rows reach the report only through `block` and `finding`.

Report, section 12:

- A block of hooks: source, event, type, program.
- A block of MCP servers: source, name, transport, program or host.
- One line per setting row.

Findings:

- `MA-DEVELOPER-002` MEDIUM, once per source: `defaultMode` is `bypassPermissions`, or an allow rule allows every shell command. `auto` gives no finding, because a classifier still screens its actions. `skipDangerousModePermissionPrompt` gives no finding: it only hides the warning before bypass mode, and Claude Code writes it once the user accepts that warning (review DR15).
- `MA-DEVELOPER-003` HIGH, once per hook or server with the `temp` flag, naming the source and the event or server name.
- `MA-DEVELOPER-004` LOW, once per source, listing the servers with the `unpinned` flag.

Project files (`.mcp.json` and `.claude/settings.json` inside each repository) are out of scope: finding them means searching the disk.

## Side effects

No new side effect. Every command is read-only and local: `xprotect status`, `pwpolicy getaccountpolicies`, `ipconfig getsummary`, `/sbin/mount`, `stat`, `ssh-keygen -l`, `plutil`, `codesign` (through `sig`), and `osascript` running the fixed script `AGENTS_JS`. No check sends traffic. The two measured side-effect checks in `dev/SKELETON.md` run before the release as usual.

## Invariants touched

- Text from the audited Mac is data: MCP server names, hook event names, mount points, server names, option names, and labels are untrusted. They reach the report only through `block`, `finding`, `mdesc`, and `mdcode`. `AGENTS_JS` parses with `JSON.parse`, which runs no code. The rule's wording in `dev/SKELETON.md` changes in the build, per decision C2.
- No secrets in the report: requirement 4 for the AI-agent files; option names only from `authorized_keys`; no `user@` and no mount options from mounts; no Wi-Fi network name or BSSID.
- Stable finding IDs: eleven new IDs, listed in `docs/CHECKS.md` with guidance lines.
- Data files are untrusted until validated: no new data file. The new findings go through `finding` into `findings.tsv`.

## Out of scope

- The deferred items in decision A1: Tailscale (I030), Docker mounts (I103), the background item team ID check, shell history (I106), extension permissions (I108).
- Codex, Gemini, and Windsurf configuration; Codex uses TOML, which no stock tool parses.
- Per-user password policies, and MCP or settings files inside repositories.
- The application firewall's block-all setting in the MA-NETWORK-010 text (review DR19, dropped).

## How to continue if interrupted

1. Read `docs/ISSUES.md` (Version 1.7 and Next steps).
2. Read this doc and `checks-1.7-tests.md`, including the review record.
3. Run `git status` on `feature/checks-1.7`.
