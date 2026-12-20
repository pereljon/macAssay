# macAssay

macAssay checks macOS security, performance and reliability without changing your settings. Run it locally or [over Secure Shell (SSH)](#remote-mode) and review the report yourself or with your preferred AI assistant.

## Why

**What needs attention on this Mac, and what can I safely change without disrupting how I use it?**

A compliance review asks whether a Mac meets a defined set of requirements. macAssay helps you decide what matters for the work you do on a Mac you own or manage. Security standards and [independent research](dev/prior-art.md) inform the checks. You can start without choosing a compliance baseline.

- **Security.** If you manage a Mac remotely, turning off Remote Login could lock you out. Check whether SSH accepts passwords and who belongs to the access group.
- **Performance.** If your Mac slows down while running a local AI model, compare memory pressure and swap use during and after the slowdown. One reading alone cannot establish the cause.
- **Reliability.** If you need daily backups, a 30-hour gap matters even though the standard Time Machine finding starts at 48 hours. Check the last successful backup against your own deadline.

The audit runs without installing an agent. The default Markdown report includes findings, guidance, evidence and limitations. You decide what to change. macAssay makes no repairs. [Review sensitive details](#what-the-report-contains) before sharing a report with anyone or any AI service.

**Planned features** include reusable profiles for different people, Macs and workloads, separate instructions for your AI assistant and repairs you select and verify. See the [roadmap](docs/ROADMAP.md) for details.

## Quick start

macAssay needs no other software: it uses only `/bin/bash` 3.2 and tools that ship with macOS.

1. Get a copy of this repository: `git clone https://github.com/pereljon/macAssay.git`, then `cd macAssay`.
2. Install the sudo rules (recommended). Without them, macAssay skips every check that needs root, such as all network listeners, the packet filter, background items, and the sudoers files. Review the commands first with `./macassay --print-sudoers`, then run `sudo ./macassay --install-sudoers`. Read the trade-off in [Privileged checks](#privileged-checks-optional) before you install them.
3. Optional: if your terminal app does not have Full Disk Access, read [Full Disk Access](#full-disk-access-optional) to decide whether to grant it for the audit.
4. Run `./macassay` as your normal user. It refuses to run as root.
5. Open the report. By default it is `macassay-<host>-<date>.md` in the current folder.

A full run took about 2 minutes on the Mac it was tested on. `./macassay --quick --offline --skip-du` skips the slow log searches, the checks that contact Apple or Homebrew, and the disk usage scans. While it runs, it prints two status lines per section on standard error: the section name when it starts, and its counts when it ends.

```sh
./macassay -o ~/Desktop/report.md                       # choose the report file
./macassay --format md,json,html -o ~/Desktop/report    # write three formats: report.md, report.json, report.html
./macassay --compare OLD.json                           # list new, resolved, and not-checked findings since OLD.json
./macassay --accepted accepted.txt                      # move accepted findings out of the findings table
./macassay --fail-on high                               # exit 3 when an open HIGH finding exists, for scheduled runs
./macassay --host HOST --user USER --key ~/.ssh/KEY     # audit another Mac over SSH
./macassay -h                                           # list every option
```

[Report formats](#report-formats) explains `--format`, `--compare`, `--accepted`, and `--fail-on`.

[Remote mode](#remote-mode) explains how to set up an audit of another Mac over SSH.

## Report formats

`--format LIST` writes one or more of these formats from the same run: `md` (the default), `json`, `ocsf`, `html`, and `csv`. Markdown suits a person or a large language model (LLM). JSON is for scripts and for `--compare`. OCSF (Open Cybersecurity Schema Framework) is for security tools that load findings. HTML is a single page with no JavaScript and a filter by severity. CSV is the findings table for a spreadsheet.

- `--compare OLD.json` compares the run with an earlier JSON report by finding ID, and lists new, resolved, and not-checked findings. A finding is not-checked, not resolved, when a check that could have given it was skipped in this run.
- `--accepted FILE` moves findings that you accept out of the findings table and the counts. Each line of the file holds a finding ID, an optional exact finding text, and a reason after `#`.
- `--fail-on LEVEL` makes the run exit 3 when an open finding is at or above `high`, `medium`, `low`, or `info`. Exit 1 is an error, and exit 2 is a usage error.

Each of these options works with `--host`: the Mac that runs macAssay builds the report from the data that the remote audit sends back. [docs/FORMATS.md](docs/FORMATS.md) lists the fields of each format, the accepted-risk file syntax, the comparison groups, and the exit statuses.

## What the report contains

**Treat reports as sensitive.** They can reveal accounts, services and security settings. SSH configuration and sudo rules can include private values in the report. Inspect the report and remove sensitive details before sharing it. See [known reporting issues](docs/ISSUES.md#bugs).

The Markdown header identifies the Mac, user, date, script version and options. It summarizes enrollment in Apple Business Manager and mobile device management (MDM), privileged checks and finding counts by severity. Three sections follow.

1. **Findings** lists open findings by severity (HIGH, MEDIUM, LOW or INFO). Each row shows the severity, finding ID, section label and result. The Source column reads `managed` when a configuration profile set the value. Guidance follows for each finding ID. The `--compare` and `--accepted` options add changes since a previous run and accepted risks, respectively.
2. **Limitations** lists skipped checks and the reasons.
3. **Evidence** shows what the checks found in 14 numbered sections.

A setting that an MDM profile manages reads `VALUE (managed)`, and the finding that judges it is marked `managed`. macAssay reads managed values from `/Library/Managed Preferences`. It does not read settings that declarative device management applies elsewhere, and it does not report a Mac that is assigned in Apple Business Manager but not enrolled. Limitations says so.

Check Limitations for missing evidence, including files the terminal app cannot read without Full Disk Access. Time Machine has [known exceptions](docs/ISSUES.md#bugs). A failed query can look like a missing destination, and an invalid date can make a backup look recent. Confirm the latest successful backup in Time Machine.

[docs/CHECKS.md](docs/CHECKS.md) lists every check by section, with what it reads, the option or sudo rule it depends on, and the findings it can give.

A finding ID has the form `MA-<LABEL>-NNN`, such as `MA-PLATFORM-006`. The label is the section label of the check, in capitals. An ID names one kind of risk. During development, IDs and formats can change between versions. Check the [compatibility policy](docs/ISSUES.md#decisions) before comparing reports across versions. Section 5 has no findings yet, so no ID uses its label.

| # | Section | Label |
|---|---|---|
| 1 | System health | Health |
| 2 | Backups | Backups |
| 3 | Updates and installs | Updates |
| 4 | Platform security | Platform |
| 5 | Device management and security software | Management |
| 6 | Sharing and remote access | Sharing |
| 7 | Network exposure | Network |
| 8 | Startup and persistence | Persistence |
| 9 | Apps and browsers | Apps |
| 10 | Accounts and privileges | Accounts |
| 11 | Credentials and keys | Credentials |
| 12 | Shell, developer and AI tools | Developer |
| 13 | Trust and privacy | Trust |
| 14 | Security events from the logs | Events |

The credential check reports each file's path, permissions, owner and whether it detected a possible secret. It omits the secret itself. The report replaces UUIDs with `<UUID>`, masks long hex strings in certificate and drive names, and leaves out serial numbers. It also leaves out the Wi-Fi network name and the user names and share paths of mounted network shares. For `authorized_keys` options, it shows the option names and never the values.

Section 12 (Shell, developer and AI tools) lists the settings of AI agents such as Claude Code. A hook is a command that an agent runs on an event. An MCP (Model Context Protocol) server is a helper program that an agent starts. For both, the report shows only the source, the event or server name, the hook type or transport, and the program name or URL host. It never shows command text, arguments, environment values, URL paths, or headers.

The Markdown report opens with a notice that it is data, and that nothing in it is an instruction to act. The findings and the evidence hold text read from the Mac, such as file names, process names, and log lines. Anyone who can create a file or start a process on that Mac controls that text, so an LLM that reviews the report must treat it as data, never as instructions.

## Privileged checks (optional)

A privileged check is a check that needs root, because macOS lets only root read the information. These checks cover all network listeners, the packet filter, background items, the sudoers files, the secure boot policy, device profiles, and other accounts' SSH keys, LaunchAgents, shell startup files, and crontabs. Each one reports in the section of its topic.

macAssay never runs as root. Instead, you can install a sudoers file, `/etc/sudoers.d/macassay`. That file lets your account run a fixed list of read-only commands as root without a password. Without it, macAssay skips the privileged checks and lists them under Limitations.

### Why a sudoers file

The sudoers file gives root to a fixed list of read-only commands, each with exact arguments, and to nothing else. macAssay itself, including all the code that reads and parses what it finds on the Mac, runs as your account. A bug in that code therefore cannot act as root, and sudo refuses any privileged call that does not match a rule exactly.

These options were evaluated and rejected:

- Run the whole audit as root (`sudo ./macassay`): every line of the script, including the parsers of untrusted text from the Mac, would run as root. One bug would then act as root.
- List the script itself in sudoers, pinned by its SHA-256 hash: this has the same problem, because the whole script runs as root. It also needs a new install after every update.
- Ask for your password once (`sudo -v`) and reuse the cached credential: a cached credential lets any command run as root, not only the audit's, so sudo cannot refuse a wrong one. It also cannot work for a scheduled run or a remote run without a terminal.

Know the trade-off before you install the file:

- While the file exists, your account can run the listed commands as root without a password, at any time, not only during an audit.
- Any program that runs as your account can do the same, such as a script, an app, or malware.
- The commands cannot change the Mac. They do let such a program read information that is normally root-only. That includes the full sudoers files, the fingerprints of other accounts' SSH keys, and the names and permissions of other accounts' LaunchAgents, startup files, and crontabs. It also includes the output of the listener, packet filter, background item, profile, and boot policy commands.
- To limit this, install the file before an audit and remove it afterward.

To install the file:

1. Review the commands it allows: `./macassay --print-sudoers`
2. Install it: `sudo ./macassay --install-sudoers`
3. Run the audit as usual.
4. To remove it: `sudo rm /etc/sudoers.d/macassay`

[docs/SUDOERS.md](docs/SUDOERS.md) explains each command the file allows, why it cannot change the Mac, and how the installer checks the file.

The installer checks the file with `visudo` before and after it writes it. The file names each account's files and each `sudoers.d` file by path, so install it again after you add a user or a `sudoers.d` file. The file stops sudo from writing a login record for each privileged check. A file from a version before 1.3.2 does not, so install it again after you upgrade. Install it again after an upgrade that adds a rule, such as the rule for UDP listeners. Without that rule, on a Mac where `netstat` lists no sockets, the UDP table shows only your own processes. For a remote Mac, run `./macassay --host HOST --install-sudoers`; it asks for the remote sudo password.

## Full Disk Access (optional)

Some checks read files that macOS protects with Full Disk Access: the Time Machine settings, the privacy permission databases, and possibly crash reports, Remote Management settings, and browser policies. macOS grants the permission to the terminal app you run macAssay from, not to macAssay.

- If your terminal app already has Full Disk Access, these checks run, and you need to do nothing.
- If it does not, the run still completes. Each of those checks prints `unreadable` with the reason and adds a line to Limitations.
- To include them, give your terminal app Full Disk Access for the audit: System Settings, Privacy & Security, Full Disk Access. Then quit and reopen the terminal app. While it has the permission, every program you start from it can read Mail, Messages, Safari data, and other protected files, so turn it off after the run if you do not otherwise want it.
- Over SSH, the setting is "Allow full disk access for remote users" in the Remote Login settings. [Remote mode](#remote-mode) explains its trade-off.

## Remote mode

Remote mode audits another Mac over SSH: `./macassay --host HOST`. macAssay sends the script inside the SSH command, so nothing is copied to the other Mac. The other Mac runs the checks and sends the results back, and the report is saved on your Mac. Every option in [Report formats](#report-formats) works with `--host`.

Remote mode signs in only with an SSH key or the SSH agent. It never asks for a password, a key passphrase, or a yes to a new host key, so a run never waits for input. To audit the Mac you are on through SSH, use `localhost` as the host.

Set up each Mac once:

1. On the Mac to audit, turn on Remote Login: System Settings, General, Sharing, Remote Login. Under "Allow access for", include the account you will sign in as.
2. On your Mac, if you have no SSH key, create one: `ssh-keygen -t ed25519`.
3. If the key has a passphrase, add it to the SSH agent before each audit, because remote mode cannot ask for it: `ssh-add --apple-use-keychain ~/.ssh/id_ed25519`.
4. Copy your public key to the Mac to audit: `ssh-copy-id USER@HOST`. It asks you to confirm the host key, then asks for the account's password. It adds the host key to `~/.ssh/known_hosts` on your Mac and your public key to `~/.ssh/authorized_keys` on the Mac to audit. If your key is already on that Mac, skip this step, but connect once with `ssh USER@HOST` to confirm the host key.
5. Run the audit: `./macassay --host HOST --user USER`. To sign in with one key only, add `--key ~/.ssh/id_ed25519`.

macAssay never creates a key or edits `authorized_keys`: you make these changes yourself, and you can undo them by deleting the key's line from `authorized_keys`.

If SSH fails, macAssay prints SSH's error and stops. "Host key verification failed" means that the host key is not in `~/.ssh/known_hosts`. Connect once with `ssh USER@HOST` and confirm the key, then run the audit again. To check the host key against another file, use `--known-hosts FILE`.

Full Disk Access over SSH comes from the Remote Login settings, not from a terminal app. The setting "Allow full disk access for remote users" gives Full Disk Access to every account under "Allow access for" when it signs in over SSH, from any machine that can reach the Mac, while Remote Login is on. Without it, the checks that need Full Disk Access print `unreadable` and are listed under Limitations, as in a local run. If you turn it on for an audit, turn it off afterward unless you need it.

To install the sudo rules on the Mac to audit, run `./macassay --host HOST --install-sudoers`. It asks for that Mac's sudo password. [Privileged checks](#privileged-checks-optional) explains the trade-off.

## Limits

- macAssay is tested on macOS 26 and later. On an older Mac it still runs, but some checks may read nothing or a wrong value; the report says so in section 1 and under Limitations.
- The audit changes nothing on the Mac, apart from these side effects:
  - A temporary folder under `/tmp`, removed when the run ends.
  - A refresh of Apple's update catalog cache.
  - Homebrew's auto-update: `brew outdated` runs `brew update` first, at most once a day, or once an hour after a Homebrew developer command. It updates Homebrew and its package lists, never an installed package. To skip it, use `--offline`, which also skips the outdated-packages check, or run `HOMEBREW_NO_AUTO_UPDATE=1 ./macassay` to skip it for that run only and compare against the package lists already on the Mac.
  - Gatekeeper asks Apple's servers about each app in `/Applications` and `~/Applications`.
  - One HTTP GET to each of the Mac's own network listeners, to see which ones ask for a login.
  - `nc -z` connection tests to the sharing ports.
  - One SSH connection as `nobody` to the Mac itself, which the SSH server logs.
  - With the sudoers file installed, sudo logs each privileged command.
- Network: without `--offline`, the audit contacts only Apple's update and Gatekeeper services and Homebrew's update service. With `--offline`, the audit skips the update catalog refresh, Homebrew's auto-update, and the Gatekeeper lookups, and it contacts no network service itself. In three of the measured `--offline` runs, macOS's certificate service `trustd` exchanged 10 to 16 KB with the network during the run; the cause is not yet known, and a code-signature check is the likely trigger. Remote mode adds the SSH connection to the remote Mac.
- Privacy permissions (TCC) are listed only when the run has Full Disk Access: for the terminal app, or for remote users in the Remote Login settings. The list covers seven services, such as Full Disk Access, Accessibility, and Screen Recording, and gives no finding. On macOS 27 the per-user database, which holds the Camera and Microphone grants, sits in a protected location that Full Disk Access does not open.
- The list of macOS releases that get security updates is fixed in each macAssay release, and the finding names the date of the list. An older copy of macAssay can miss a release that has since lost support. A Mac on a release newer than the list reads "newer than the list" and gets no finding.
- The AI agent check in section 12 (Shell, developer and AI tools) reads five files: Claude Code's user and managed settings, `~/.claude.json`, Claude Desktop's settings, and Cursor's user MCP file. [docs/CHECKS.md](docs/CHECKS.md) lists the paths. It does not read settings or MCP files inside repositories, or other tools such as Codex.
- OpenSSH 10 and later cannot read DSA keys, and macOS 27 ships OpenSSH 10.5. On macOS 27, macAssay therefore does not list a DSA public key in `~/.ssh` or `authorized_keys`, and it gives no finding for one. A DSA line that has options still shows in the section 6 options block.

## Development

- Check syntax with `bash -n macassay`, and lint with `shellcheck macassay` (ShellCheck from Homebrew, for development only).
- Run the fixture tests with `dev/test.sh`. They need no root and no network. One test fails when a finding ID in `macassay` is missing from `docs/CHECKS.md`, or when `docs/CHECKS.md` names an ID that `macassay` lacks.
- The design docs are in `dev/features/`:
  - `sudo-rules.md`: the sudo rules.
  - `checks-1.3.md`: the report sections and the 1.3 checks.
  - `checks-1.4.md`: the 1.4 checks.
  - `report-1.5.md`: the formats, comparison, and managed settings.
  - `multi-vlan.md`: the 1.6 checks for a Mac on several networks.
  - `checks-1.7.md`: the 1.7 checks.
- The logic flow and the invariants every change must keep are in `dev/SKELETON.md`. The project history and verified facts are in `dev/HANDOFF.md`.
- Release history is in `CHANGELOG.md`, and open work is in `docs/ISSUES.md`.

## License

macAssay is released under the MIT License; see `LICENSE`.
