# Changelog

Released versions of macassay and what changed in each, in the Keep a Changelog format. Current behavior is in `README.md`; open work is in `docs/ISSUES.md`.

## Unreleased

The sudo rules are the same as in 1.7.1; an upgrade needs no new install of them.

### Added

- Section 11 reports the SSH client's key exchange: the first method that `/usr/bin/ssh` uses for any host, the file that set it, and the number of `KexAlgorithms` lines in Host or Match blocks. MA-CREDENTIALS-011 (HIGH) fires when the first method is not a post-quantum hybrid (a method whose name starts with `mlkem` or `sntrup`). Recorded sessions with a classical key exchange could be decrypted later.
- Apple's `/etc/ssh/crypto.conf` puts `ecdh-sha2-nistp256` first, so a Mac with a stock SSH client gets MA-CREDENTIALS-011, and a `--fail-on high` run on it now exits 3. The guidance gives the one block for `~/.ssh/config` that clears it.
- Section 6 shows sshd's `KexAlgorithms` in the effective sshd settings. MA-SHARING-028 (HIGH) fires when sshd offers no post-quantum hybrid, as with Apple's `crypto/fips.conf`.

### Fixed

- A `Host *` or `Match all` line with a trailing comment, such as `Host * # every host`, now counts for every host, as in `ssh`. Before, it read as a named host for `ForwardAgent` and `StrictHostKeyChecking`.
- A `Host *` block in a file included under a named Host block now counts for that host only, as in `ssh`. Before, `ForwardAgent yes` there read as on for every host (MA-CREDENTIALS-006) instead of for some hosts (MA-CREDENTIALS-008), and the same for `StrictHostKeyChecking`.

## [1.7.1] - 2026-12-09

The sudo rules are the same as in 1.7.0; an upgrade needs no new install of them.

### Fixed

- `--compare` no longer reports listener findings as resolved when the run could not see every listener. When `netstat` lists no sockets for the account and the sudo rules are absent, the TCP listener table records a skip that names MA-NETWORK-001, -002, -008, and -010. The UDP `lsof` skip now names MA-NETWORK-008, -009, and -010.
- The TFTP check records a skip that names MA-SHARING-001 when `netstat` lists no UDP sockets, instead of finding nothing.

### Changed

- `README.md` (Limits) states that macOS's `trustd` exchanged data with the network in three `--offline` runs, cause not yet known.

## [1.7.0] - 2026-12-03

The sudo rules are the same as in 1.6.0; an upgrade needs no new install of them.

### Added

- Section 3 reports whether the macOS release still gets security updates. It compares the release with a list written into the script, and the report names the date of the list.
- MA-UPDATES-012 (MEDIUM) fires for a release that the list leaves out and that is older than its newest entry. A release newer than the list gives no finding.
- Section 3 reports the XProtect launch and background scans. XProtect is the malware scanner built into macOS. MA-UPDATES-013 (MEDIUM) fires when either scan is not enabled.
- Section 6 shows the owner and mode of the SSH server's config files and private host keys, whether or not Remote Login is on. The config files include `/etc/ssh/crypto.conf`. MA-SHARING-027 (HIGH) fires for a risky owner or mode.
- Section 6 lists the option names of each `authorized_keys` line that has options, never the values or the comment. A name that is not one of sshd's option names prints as `?`.
- MA-CREDENTIALS-010 (LOW) fires for RSA keys of 2048 bits or more and for ECDSA keys. It checks `~/.ssh/*.pub`, the user's `authorized_keys`, and, with the sudo rules, the other accounts' `authorized_keys`.
- MA-CREDENTIALS-010 never fires for Ed25519 keys, or for keys held on a hardware security key (key types that start with `sk-`).
- MA-NETWORK-010 (HIGH or MEDIUM, by port) fires for a listener that other devices can reach on a risky port, such as Telnet or Redis. Apple's own programs are not rated, except `launchd`.
- `launchd` is the macOS service manager. It holds the sockets of daemons that start on demand, so a third-party daemon can hide behind it. MA-NETWORK-010 rates it, and a listener with no known process, on every risky port except 111 and 2049, which macOS serves itself.
- Section 7 reports the Wi-Fi security type, never the network name or the BSSID (the access point's hardware address). MA-NETWORK-011 fires for an open or WEP network (MEDIUM), and for WPA without WPA2 or WPA3 (LOW).
- Section 7 lists mounted network shares (SMB, NFS, and AFP) by server and mount point, without user names, share paths, or mount options.
- MA-PERSISTENCE-024 (MEDIUM) fires for a privileged helper that is unsigned or has an ad hoc signature, which carries no developer identity. A privileged helper runs as root when an app asks for it.
- MA-PERSISTENCE-025 (MEDIUM) fires for a launch item whose label starts with `com.apple.`, in `/Library/LaunchDaemons`, `/Library/LaunchAgents`, or the user's `LaunchAgents`. It ignores the item's program. It assumes that Apple installs no launch item in these folders.
- Section 10 reports the global password policy: the minimum length and the lockout threshold.
- Section 12 lists the settings of AI agents from Claude Code, Claude Desktop, and Cursor. A hook is a command that an agent runs on an event. An MCP (Model Context Protocol) server is a helper program that an agent starts.
- For hooks and MCP servers, section 12 shows only the source, the event or server name, the hook type or transport, and the program name or URL host.
- MA-DEVELOPER-002 (MEDIUM) fires for Claude Code's bypass mode, which skips every permission prompt, or for an allow rule that covers every shell command.
- MA-DEVELOPER-003 (HIGH) fires for a program or script in a temporary, shared, or Downloads folder. MA-DEVELOPER-004 (LOW) fires for an MCP server package without an exact version.

### Changed

- MA-NETWORK-010 replaces MA-NETWORK-002 and MA-NETWORK-009 for a listener on a risky port. An accepted-risk entry (`--accepted`) matches by finding ID, so an old entry for those IDs no longer accepts such a listener. Add an entry for MA-NETWORK-010. Entries for other listeners still match.
- MA-CREDENTIALS-005 now also fires for an RSA key under 2048 bits in `authorized_keys`, as it does in `~/.ssh`. An accepted-risk entry for MA-CREDENTIALS-005 with no finding text now accepts these findings too.

## [1.6.0] - 2026-12-02

The sudo rules gain a rule for UDP listeners: install them again on each Mac (`sudo ./macassay --install-sudoers`) to use it.

### Added

- Section 7 reports IP forwarding for IPv4 and IPv6 and the strict interface check. MA-NETWORK-006 fires when forwarding is on while Internet Sharing is off (LOW when a VM network bridge explains it).
- Section 7 lists each bridge with its members and their hardware ports. MA-NETWORK-007 fires when a bridge joins interfaces other than Thunderbolt ports (LOW for a VM network bridge).
- Section 7 lists each interface's IPv4 and IPv6 subnets and VLAN tag. MA-NETWORK-008 fires when the Mac has addresses on two or more IPv4 subnets while a non-Apple listener is on all interfaces or a sharing service listens.
- Section 7 lists UDP listeners reachable from other devices, leaving out client sockets. MA-NETWORK-009 fires for a non-Apple UDP listener on all interfaces.
- A sudo rule for `lsof -nP -iUDP`, used when `netstat` lists no sockets.

### Fixed

- Remote mode works with macOS 10.14, whose 256 KiB argument limit the script had outgrown: the script is sent compressed.
- The report says when the macOS version is older than macOS 26, the oldest version macAssay is tested on, and lists it under Limitations.
- The signature check reports Apple code that has no platform identifier, such as programs under `/Library/Apple`, as Apple, after it verifies the chain to Apple's root. Before, it read as `Team not set`, and a non-Apple finding could fire for it.
- A file name with a newline followed by `Platform identifier=1` no longer makes the signature check report Apple; the check now verifies the chain to Apple's root for platform code too.

## [1.5.6] - 2026-12-01

The sudo rules change: install them again on each Mac (`sudo ./macassay --install-sudoers`), so that the old file's `du` rules are removed.

### Changed

- The disk usage scans run in the background from the start of a run, and their blocks still appear in section 1. Section 1 no longer waits for them, so a full run is shorter.
- Top-level usage covers `/Applications`, `/Library`, and `/opt`, scanned without sudo and marked partial. The `/Users` and `/private/var` totals are gone.
- The sudo rules no longer include the two `du` commands or `cat` of the macassay sudoers file, which the audit never read.

### Fixed

- The signature check reports a folder that is not a bundle as unsigned, so MA-PERSISTENCE-022 can fire for an unsigned app folder.
- The signature check reports a file that `codesign` cannot read, such as a root-only helper tool, as unreadable instead of signed.
- A file or folder name can no longer change the signer that the signature check reports, such as a folder named `x Platform identifier` reading as Apple.

## [1.5.5] - 2026-11-29

The sudo rules are the same as in 1.5.4; an upgrade needs no new install of them.

### Changed

- The search for login items inside apps finds apps at any folder depth, and hidden login item and plist names. It is also faster.
- MA-PERSISTENCE-023 also fires for a background item from `sfltool` in a temporary, shared, or hidden folder. Its text reads "Login or background item in an unusual path".
- The background items block shows an item that claims a `com.apple.` identifier unless Apple signed it, and always shows launchd plist items.
- The background items block shows a second disposition word when it is not `allowed`, such as `enabled disallowed`.
- `README.md` explains why macAssay uses sudoers rules for single commands instead of a root run, a pinned script, or a cached password.

### Fixed

- The signature check no longer hangs on a named pipe or reads the audit's input from `/dev/stdin`, a path that a launchd plist can name as its program.

## [1.5.4] - 2026-11-28

The sudo rules are the same as in 1.5.3; an upgrade needs no new install of them.

### Added

- A Remote mode section in `README.md`: turning on Remote Login, the one-time SSH key setup, the first host-key check, and Full Disk Access over SSH.

### Changed

- When the first SSH connection of remote mode fails, the message now says that remote mode signs in with an SSH key or the SSH agent, and points to the README section.

## [1.5.3] - 2026-11-27

The sudo rules are the same as in 1.5.2; an upgrade needs no new install of them.

### Fixed

- The HTTP probe of each listener followed the `http_proxy` and `ALL_PROXY` environment variables, so with a proxy set, the probe of the Mac's own address went to the proxy, also under `--offline`. The probe now bypasses every proxy.
- Text read from the audited Mac, such as a program path, could render as a remote image, a link, or HTML when the Markdown report was opened in a viewer. The Markdown report now escapes `\`, `[`, `]`, and `<` in that text. The HTML, JSON, CSV, and OCSF reports are unchanged.
- A report written over an existing file kept that file's permissions, so it could stay readable by other accounts. Each report file now has mode 0600. As a result, `-o /dev/null` now fails; use `--stdout >/dev/null` instead.

## [1.5.2] - 2026-11-27

The sudo rules are the same as in 1.5.1; an upgrade needs no new install of them.

### Fixed

- The privacy permissions check reported no grants on macOS 27 and blamed Full Disk Access. macOS 27 moved the user TCC database to a protected location, and the grants for Full Disk Access, Accessibility, Screen Recording, and Input Monitoring live in the system database, which the audit never read. With Full Disk Access, the audit now reads the system database as the user, with no new sudo rule. A missing user database records a skip with that reason, and a query that fails, for example after a format change, records a skip instead of reading `none`.
- MA-APPS-001 (HIGH) fired for iPhone and iPad apps, which macOS runs from a temporary folder. An app that passes Apple's App Store signature check for iPhone apps no longer counts; the path alone never decides.
- Full Disk Access skip reasons now name the Remote Login setting for remote users as well as the terminal app, since an SSH run gets its access there.

## [1.5.1] - 2026-11-27

The sudo rules are the same as in 1.5.0; an upgrade needs no new install of them.

### Fixed

- MA-PERSISTENCE-023 could never fire. The login items search stopped one level short of an app inside any folder, so it also missed apps in vendor folders. It now covers apps one folder below `/Applications` and `~/Applications`, including a hidden folder.
- The background items block (`sfltool`) repeated items once per account and was cut off at 200 lines. It now prints one line per item, with the dispositions of all accounts, and leaves out Apple's items and developer group rows. On the development Mac it went from 792 lines to 109.
- When `netstat` lists no TCP sockets for the account, the outbound connections list records a skip instead of disappearing. When no connection is outbound, it prints `none`.
- Piping `dev/test.sh` no longer waits 60 seconds after the last case.

### Added

- A fixture test that `.gitignore` covers the file name of every report format.

## [1.5.0] - 2026-11-27

The sudo rules are the same as in 1.4.0; an upgrade needs no new install of them.

### Fixed

- The 1.4.0 report could contain UUIDs. `redact_ids` ran under the user's locale, and under a UTF-8 locale BSD `sed` stopped at the first invalid byte, so the unredacted report was written. Each data file now passes through `iconv -c` and a removal of the invalid sequences that macOS `iconv -c` keeps, then `LC_ALL=C redact_ids`. When a step fails, no report is written and the exit status is 1.
- A check that cannot read its evidence no longer reports a clean value. It prints `unreadable (REASON)` and records a skip with the finding IDs it could have given. This covers Time Machine settings, the Jetsam and kernel panic folders, the 7-day log searches, Homebrew outdated packages, the XProtect version, the enrollment state, browser policies, Remote Management settings, Find My, firewall stealth mode, and screen lock. A failed `profiles status` no longer turns MA-APPS-007 INFO into MA-APPS-005 HIGH, and a `socketfilterfw` error text no longer suppresses MA-PLATFORM-004.
- A finding whose text held an invalid UTF-8 byte, such as one from a file name, lost its whole text under a UTF-8 locale. The text is now kept.
- C1 control characters and the Unicode line and paragraph separators in text from the audited Mac are replaced with spaces in every format, as other control characters already were.

### Added

- `--format LIST` writes `md` (the default), `json`, `ocsf`, `html`, and `csv` from one run. `-o` is a base path when there are several formats. `docs/FORMATS.md` documents each format.
- JSON: the schema `macassay-report/1`. OCSF: one Compliance Finding event (class 2003, schema 1.10.0) per finding and per skipped check, as `.ocsf.jsonl`. HTML: one page with no JavaScript, a blocking Content-Security-Policy, and a severity filter. CSV: the findings table, with formula starts quoted.
- `--compare OLD.json` lists new, resolved, and not-checked findings by ID. A finding that a skipped check could have given is not-checked, not resolved. `--format` must include `md`, `html`, or `json`, which show the comparison.
- `--accepted FILE` moves accepted findings to an Accepted risks section and out of the counts. A line holds an ID, an optional exact finding text, and a reason after `#`.
- `--fail-on LEVEL` exits 3 when an open finding is at or above LEVEL.
- Remote mode renders on the local Mac from a data bundle, so every output option works with `--host`, and `--stdout` now works in remote mode. The local Mac validates each value from the bundle before it uses it.
- Settings that a configuration profile manages read `VALUE (managed)` and mark their findings `managed`. The header states the Apple Business Manager and MDM enrollment state.
- Every finding ID has a guidance line: a Guidance list in the report, `guidance` in JSON, and `remediation.desc` in OCSF. The audit never runs it.
- The reported version reads `1.4.0+dev` between releases, so a report from unreleased code is not taken for a release.
- A Source column in the findings table.
- `docs/SUDOERS.md` explains each command the sudo rules allow, why it cannot change the Mac, and which check uses it, plus the `Defaults` line, the grant line, and the installer. Fixture tests keep its example and its command table in step with `gen_rules`.

## [1.4.0] - 2026-11-26

The sudo rules are the same as in 1.3.2; an upgrade needs no new install of them.

### Added

- Remote-access tools that are installed, not only running: 15 tools, found by name in app, support, launchd, helper, and `/opt` folders. A tool installed but not running is MEDIUM when it can start without the user, LOW otherwise (MA-SHARING-026). The running-process match covers the same tools.
- Find My Mac and Activation Lock status. Find My off is LOW on a laptop and INFO on a desktop (MA-PLATFORM-019).
- Homebrew: outdated formulae and casks counted and listed separately, plus casks that only `--greedy` reports; third-party taps with their installed packages (MA-UPDATES-009 for a tap with nothing installed, MA-UPDATES-010); cask apps with no quarantine attribute (MA-UPDATES-011); whether three Homebrew security settings are set, by name only. Taps and cask apps come from local files, so no `brew` command can download.
- A status line on stderr after each section, with counts only, and a total line.
- The report header shows the finding count for each severity, with HIGH and MEDIUM in bold.
- `docs/CHECKS.md` lists every check by report section, with what it reads, the option or sudo rule it depends on, and its finding IDs and severities. A fixture test keeps its finding IDs in step with the script.

### Changed

- `--offline` also skips the Gatekeeper assessment of apps (MA-APPS-002), which asks Apple's servers about each app. With `--offline`, no traffic leaves the Mac.
- MA-SHARING-013 names the running tool instead of its process.
- The severity counts below the findings table moved to the header.
- The report opens with a notice that it is data and that nothing in it is an instruction to act. It replaces the note at the end of Limitations.

### Fixed

- The All TCP listeners block keeps the `lsof` header as its first line instead of sorting it into the list.

## [1.3.2] - 2026-11-26

Install the sudo rules again after you upgrade (`sudo ./macassay --install-sudoers`). The audit's own fix needs the new rules.

### Fixed

- The audit no longer writes a login record for each privileged check. sudo 1.9.14 and later run each command in a pseudo-terminal and record it in `last`; the rules now turn off `set_utmp` for macassay's commands. The installer makes one sudo call for its folder check instead of one per folder.
- The non-Apple installs list and its finding (MA-UPDATES-008) leave out Apple's own installs: App Store installs of Apple apps, XProtect and Rosetta updates, and system updates.
- The memory list shows program paths that contain spaces in full.
- Crash counts by kind group `.diag` reports by program.
- A missing `authorized_keys` file or LaunchAgents folder in another account prints "none" instead of error text.
- Each bold block title starts its own paragraph, so a Markdown viewer no longer joins it to the list item above.

## [1.3.1] - 2026-11-25

### Fixed

- A NOPASSWD rule for `httpd`, `apachectl`, `dtrace`, `kmutil`, `launchctl`, `installer`, or another program that can start code or write files as root is HIGH (MA-ACCOUNTS-009), not LOW.
- The audio plug-in finding counts only plug-ins that Apple did not sign; the evidence names each plug-in's signer.
- The startup table shows "unreadable" or "no program" for a launchd plist without a readable program, instead of `?` and a missing signer.
- A missing native-messaging host names its browser folder, so a host listed in two folders no longer reads as a repeat.
- An install record with an empty name shows its package identifier.
- The XProtect versions block lists the latest version of each component; it was empty.
- Repeated background items (`sfltool`) print once.
- Outbound connections show full process names, including names with spaces.
- Shown commands keep their quoting.
- A check whose evidence is empty prints "none" instead of an empty code block.

## [1.3.0] - 2026-11-25

### Added

- Each finding has a stable ID, `MA-<LABEL>-NNN`, where LABEL names the report section.
- New checks: boot arguments and code-signing settings; update safety settings and XProtect age; recent non-Apple installs; user-domain certificate trust; authorization plugins, PAM modules, StartupItems, ScriptingAdditions, directory service and audio plug-ins; login items inside app bundles; extra UID 0 and hidden accounts; home folders writable by others; stronger sudoers checks (`NOPASSWD: ALL`, NOPASSWD for programs that can load code or that a non-root account can write, weak `Defaults`, sudoers file owner and mode); browser policies that force-install extensions; native-messaging hosts; programs with a debug port; quarantine turned off; credential files and SSH private keys (mode and passphrase state, never contents); SSH client options; more sharing services (Remote Apple Events, printer sharing, Internet Sharing, AirDrop); Time Machine policy; battery health on laptops; remote-support tools; the global git `hooksPath`.

### Changed

- The report has 14 themed sections: System health; Backups; Updates and installs; Platform security; Device management and security software; Sharing and remote access; Network exposure; Startup and persistence; Apps and browsers; Accounts and privileges; Credentials and keys; Shell, developer and AI tools; Trust and privacy; Security events from the logs. Privileged checks show in their topic sections, not in a separate section.
- Severities follow the decision record in `dev/features/checks-1.3.md`, which changes several 1.2 findings.

### Fixed

- Long hex identifiers in certificate and drive labels are masked.
