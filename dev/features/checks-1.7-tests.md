# New checks from the prior-art register (version 1.7): tests

This file holds the test plan for `checks-1.7.md` and its review findings. Results go under `## Results` after the build.

## Test plan

Fixture cases run in `dev/test.sh`, with no root and no network. Each case calls a judging function above the `MACASSAY_LIB` line with fixture input, as arguments or on stdin. No case depends on a real process, a real listener, or the test Mac's own files. No case uses `sleep`; the suite's 60-second watchdog fails a case that hangs. Case IDs carry the prefix `1.7`, such as `1.7 K1`.

Run time (TR9): the suite takes 44.3 s today. The cases generate their SSH keys once, into `$T`, and pass all `AGENTS_JS` fixtures to one `osascript` call per case group. If the suite still nears 60 s, the build reports it to the user before changing the watchdog.

### Shared

- D1, F15, F16 (existing): pass with the eleven new IDs. Each new ID has a row in `docs/CHECKS.md` and a guidance line. F16's list of IDs with more than one `finding` call changes only if the build adds such calls (TR3).
- P19 (existing): passes with the new skip labels in `SKIP_IDS`: `XProtect scans`, `SSH server file modes`, `Wi-Fi security`, `Network shares`, `Privileged helper signatures`, `Password policy`, `AI agent settings`.

### Check 1: supported macOS release

- U1. `macos_supported` on 27, 26, and 15: `supported`. On 14 and 11: `unsupported`. On 28: `newer`.
- U2. An empty or non-numeric major (`""`, `abc`, `27a`, `$(touch PWNED)`): `unknown`, no shell error, and no `PWNED` file afterward.
- U3. The finding text names the list date and the list.

### Check 2: XProtect scans

- X1. Fixture output with both lines `enabled`: two lines, no finding.
- X2. `launch scans: disabled`: the finding names `launch` only.
- X3. Both `disabled`: one finding, naming both kinds.
- X4. Output with neither line, and a stub `xprotect` that exits 1: a skip record, and the line reads `unreadable`.
- X5. An unknown word such as `paused`: the word is printed, and the finding fires, because the value is not `enabled`.

### Check 3: `authorized_keys` option names

- O1. `command="echo a, b",from="10.0.0.1",no-pty ssh-ed25519 KEY c`: prints `ssh-ed25519: command, from, no-pty`. `echo`, `10.0.0.1`, and the comment appear nowhere in the output.
- O2. A line that starts with a key type: nothing. Also for a certificate type, `ssh-ed25519-cert-v01@openssh.com` (TR7).
- O3. `restrict ecdsa-sha2-nistp256 KEY c`: `ecdsa-sha2-nistp256: restrict`. `cert-authority ssh-rsa KEY c`: `ssh-rsa: cert-authority` (TR7).
- O4. A quoted value with an escaped quote and a comma, `command="a \"b, c\"",no-pty`: `command, no-pty`.
- O5. Comment lines, blank lines, and a key line with leading spaces: nothing for the first two; the third is parsed like O2 (TR7).
- O6. An unquoted option name with no space, holding a backtick, a pipe, and `$(touch${IFS}PWNED)`: it prints as `?`, no `PWNED` file exists afterward, and the block keeps the line inside one code block (PR1).
- O7. A pasted OpenSSH private key (all its lines) and a free-text line in `authorized_keys`: nothing printed, and no base64 text in the output (PR1).
- O8. Lines `environment=API_KEY=abc,tokSECRET9 ssh-ed25519 KEY c` (an unquoted value) and `command="a"b,tok2SECRET ssh-ed25519 KEY c` (text after the closing quote): each prints `ssh-ed25519: ?`, and no `SECRET` text appears. `no-pty,command="a"b,from="10.0.0.1",tok3SECRET ssh-ed25519 KEY c` prints `ssh-ed25519: no-pty, ?`: the names before the bad value stay, and none after it print (CR2). A `"` where a name is expected also prints `?` and ends the names (decision K1, CR2-R): `a\"b",SECRET1,c\"" ssh-ed25519 KEY c` prints `ssh-ed25519: ?`, and `no-pty,x\"y",SECRET2,z\"" ssh-ed25519 KEY c` prints `ssh-ed25519: no-pty, ?`, with no `SECRET` text.
- O9. The word after the options must be exactly an OpenSSH key type: `ssh-ed25519`, `ssh-rsa`, `ssh-dss`, `ecdsa-sha2-nistp256`, `ecdsa-sha2-nistp384`, `ecdsa-sha2-nistp521`, `sk-ssh-ed25519@openssh.com`, `sk-ecdsa-sha2-nistp256@openssh.com`, `ssh-mldsa44-ed25519@openssh.com`, or one of them with `-cert-v01@openssh.com` inserted the OpenSSH way. Each of the eighteen is accepted after an option (`no-pty ssh-mldsa44-ed25519@openssh.com KEY c` prints `ssh-mldsa44-ed25519@openssh.com: no-pty`). A line that starts with one prints nothing, even when the next word is also a key type (`ssh-ed25519 ssh-rsa KEY c`); with the leading-word test removed that line prints `ssh-rsa: ?`, so the case fails without the test (NEW-4). Lines `OPENAI_API_KEY: sk-proj-SECRET4`, `ANTHROPIC_API_KEY=x sk-ant-api03-SECRET5`, `a\"b" sk-ant-SECRET3" ssh-ed25519 KEY c`, `no-pty ssh-SECRET6 KEY`, and `from="a" ecdsa-sha2-SECRETI KEY` print nothing, so no `SECRET` text appears; near misses such as `ssh-ed25519x` and `sk-ssh-ed25519` print nothing (CR-A, NEW-2).
- O10. An option name prints only when it is one of the 22 sshd options, compared without case and printed in the spelling of the list (`no-X11-forwarding`, `X11-forwarding`, the rest lowercase). Each of the 22 prints after `NAME ssh-ed25519 KEY c`, and `NO-PTY,From,x11-forwarding,NO-X11-FORWARDING` prints `no-pty, from, X11-forwarding, no-X11-forwarding`. A pasted token in a name position prints `?`: `sk-proj-SECRETA ssh-ed25519 KEY c` and `ssh-SECRETB ssh-ed25519 KEY c` print `ssh-ed25519: ?`, `sk-ant-api03-SECRETC,no-pty ssh-ed25519 KEY c` prints `ssh-ed25519: ?, no-pty`, `no-pty,sk-proj-SECRETD ssh-ed25519 KEY` prints `ssh-ed25519: no-pty, ?`, and `ecdsa-sha2-SECRETE ssh-rsa KEY c` prints `ssh-rsa: ?`, with no `SECRET` text (NEW-1).

### Check 4: non-Ed25519 and weak SSH keys

The keys are made once with `ssh-keygen` in `$T`: RSA 3072, RSA 1024, ECDSA 256, and Ed25519. OpenSSH 10.5 cannot make DSA keys, so DSA is covered by a fixture `NAME<TAB>BITS<TAB>TYPE` line only.

- K1. `key_findings` on lines for RSA 2048 and RSA 2047 (the A2 boundary), ECDSA 256, Ed25519, ED25519-SK, ECDSA-SK, and DSA 1024: one MA-CREDENTIALS-010 row naming the RSA 2048 and ECDSA keys, and one MA-CREDENTIALS-005 row naming RSA 2047 and DSA.
- K2. A non-numeric bit count with `(RSA)`: counted as weak, no shell error.
- K3. `ssh_pub_summary` piped into `key_findings` on the four generated `.pub` files: MA-CREDENTIALS-010 names the RSA 3072 and ECDSA files; MA-CREDENTIALS-005 names the RSA 1024 file. The result matches the old inline judgment for MA-CREDENTIALS-005.
- K4. `ssh-keygen -l -f` on a fixture `authorized_keys` with all four generated keys, one line with options, and one hand-made `sk-ssh-ed25519@openssh.com` key (the verified-facts sample): MA-CREDENTIALS-010 counts one RSA and one ECDSA key; MA-CREDENTIALS-005 counts the RSA 1024 key (C1, DR5); no key comment appears in either text.
- K5. Fixture `ssh-keygen -l` output for an account `alice` with one RSA 3072 key: one MA-CREDENTIALS-010 row naming `alice`.

### Check 5: SSH server file modes

- S1. `ssh_mode_judge` on `/etc/ssh/ssh_host_ed25519_key root:wheel -rw-------` and `/etc/ssh/sshd_config root:wheel -rw-r--r--`: nothing.
- S2. A host key with `-rw-r--r--`; a host key owned by `alice`: `HIGH` each.
- S3. A config file with `-rw-rw-rw-`; one owned by `alice`; one `root:staff -rw-rw-r--`: `HIGH` each. `root:wheel -rw-rw-r--`: nothing (DR12).
- S4. The folder `/etc/ssh/sshd_config.d` as `root:wheel drwxrwxrwx`: `HIGH` (DR12).
- S5. `ssh_file_modes` on a fixture `etc/ssh` tree in `$T`: it lists no `.pub` file; a config file that is a symlink to a mode-0666 file is judged by the target's mode (DR12); a file name with a newline gives one result line, not two (TR4).
- S6. A file whose `stat` fails (a stub `stat` that exits 1 for it): `unreadable` and a skip record (TR8).

### Check 6: risky ports on reachable listeners

`listener_findings` takes all its inputs as arguments, so no case calls `curl`, `ps`, or `codesign` (TR1).

- P1. `port_risk`: `tcp 6379` gives `HIGH Redis`, `tcp 5432` gives `MEDIUM PostgreSQL`, `udp 11211` gives `HIGH Memcached`. `udp 514`, `udp 69`, `tcp 69`, `tcp 80`, and `tcp 443` give nothing. An empty or non-numeric port gives nothing, with no shell error (TR10).
- P2. `listener_findings tcp '*' 6379 /usr/local/bin/redis-server 'Team X' 000`: one MA-NETWORK-010 HIGH and no MA-NETWORK-002.
- P3. A LAN address `192.168.1.5`, port 5432, non-Apple: MA-NETWORK-010 MEDIUM (B1).
- P4. Signer `Apple`, program `/usr/sbin/nfsd`, port 2049: nothing (B2).
- P5. No program (empty path), signer `missing`, port 2049 and port 111: nothing. No program on port 6379: MA-NETWORK-010 HIGH (C3, DR4).
- P6. Program `/sbin/launchd`, signer `Apple`, port 23: MA-NETWORK-010 HIGH. The same on port 111: nothing (C3).
- P6b. A program named `launchd` outside `/sbin`, on port 111: MA-NETWORK-010 MEDIUM, because only `/sbin/launchd` counts as launchd (decision C2).
- P7. Non-Apple `*` port 8080: MA-NETWORK-002, as before.
- P8. Non-Apple `*` port 9200 with code 200: both MA-NETWORK-001 and MA-NETWORK-010 (B1). The MA-NETWORK-001 text matches today's text exactly (PR9).
- P9. UDP: non-Apple `*` 11211 gives MA-NETWORK-010 HIGH and no MA-NETWORK-009. Non-Apple `*` 69 gives MA-NETWORK-009 only; MA-SHARING-001 covers TFTP (DR14). The MA-NETWORK-009 text matches today's text exactly (PR9).
- P10. A process name holding `$(touch PWNED)` and a newline: one finding row, no `PWNED` file.

### Check 7: Wi-Fi security type

- W1. `wifi_sec` on fixture `ipconfig getsummary` output with `Security : WPA3_SAE`: `WPA3_SAE`, no finding.
- W2. `Open`, `None`, and `WEP`: MEDIUM. `WPA_PSK`: LOW. `WPA2_PSK` and `WPA2_WPA3`: none.
- W3. Output with no `Security` line: `not connected`, no finding.
- W4. The fixture holds `SSID : home-net` and `BSSID : 00:11:22:33:44:55`: neither value appears in any output (TR7).
- W5. `wifi_device` on a fixture `$TMP/hwp` with no Wi-Fi port: empty, and the line reads `no Wi-Fi device` (TR5).
- W6. A stub `ipconfig` that exits 1 or prints nothing: `unreadable` and a skip record (TR8).

### Check 8: mounted network shares

- N1. `net_shares` on fixture `mount` output with an APFS line and these four: `//alice@nas.local/share on /Volumes/share (smbfs, nodev, mounted by alice)`, `//WORK;bob:pw@srv/x on /Volumes/x (smbfs)`, `nas:/export on /private/nfs (nfs)`, and an `afpfs` line. Four rows; no `alice`, `bob`, `pw`, `WORK`, `share` path, or `mounted by` text in the output; no APFS row.
- N2. A mount point with spaces and ` (`, `/Volumes/My Share (old)`: kept whole, and the type still reads `smbfs` (TR7).
- N3. No network mounts: the block reads `none`. A stub `mount` that exits 1: `unreadable` and a skip record (TR8).
- N4. A source that holds ` on `: `//a on bob:pw@host/x on /Volumes/x (smbfs)` gives server `host` and mount point `/Volumes/x`, with no `bob` or `pw` in the output; `nas:/e on f on /mnt (nfs)` gives server `nas` and mount point `/mnt`, with no `/e` or `f on` in the output (I1).

### Check 9: unsigned privileged helpers

- H1. `helper_findings` on lines with signers `unsigned`, `ad hoc`, `Team ABCDE12345`, and `Apple`: MA-PERSISTENCE-024 for the first two only (TR2).
- H2. A line with signer `unreadable`: no finding, and a skip record (TR8).
- H3. The glob in a fixture folder holding `Vendor Helper` (a name with a space): the line carries the whole path (DR16).

### Check 10: launch items that imitate Apple

`apple_label_judge` takes the label, program, signers, and script as arguments (TR2).

- L1. Label `com.apple.update`, program signer `Team ABCDE12345`: MA-PERSISTENCE-025.
- L2. Label `com.apple.x`, program unsigned, missing, or unreadable: MA-PERSISTENCE-025 each.
- L3. Label `com.apple.x`, program `/bin/bash`, script signer `unsigned`: MA-PERSISTENCE-025.
- L4. Label `com.apple.x`, program `/bin/sh`, script `-` (inline code, `-c`): MA-PERSISTENCE-025 (DR3).
- L5. Label `com.apple.x`, program `/usr/libexec/x` with signer `Apple`: MA-PERSISTENCE-025 (J1).
- L6. Label `com.vendor.x` with an unsigned program: no MA-PERSISTENCE-025.
- L7. Label `com.apple.x`, an Apple-signed program outside the system folders, such as a renamed copy of `/bin/zsh` under `~/Library/Application Support`: MA-PERSISTENCE-025 (PR3).
- L8. Label `com.apple.x`, program `/bin/tcsh` with inline code, and program `/usr/bin/env`: MA-PERSISTENCE-025 each (PR3).
- L9. Label `com.apple.x` with Apple-signed `/usr/bin/perl5.34`, `/usr/bin/tclsh8.5`, `/usr/bin/expect`, `/usr/local/bin/updater`, `/usr/libexec/x`, or `/usr/bin/nohup`: MA-PERSISTENCE-025 each (J1). `interp_prog` matches patterns with `case`, so a working folder holding files named like the patterns changes nothing (review T7.1, T7.2).

### Check 11: password policy

- Y1. `pw_policy` on the saved development Mac output: `minimum length: 4 (blank allowed)` and `lockout: not set`.
- Y2. A fixture with `.{12,}` and a complexity rule `(.*[0-9].*){1,}+`: `minimum length: 12` (DR11).
- Y3. A fixture in the MDM form, `policyAttributeFailedAuthentications < policyAttributeMaximumFailedAuthentications` with `policyAttributeMaximumFailedAuthentications` 10 under `policyParameters`: `lockout: after 10 failed attempts` (DR11). This form is training knowledge, recorded as an assumption in the design.
- Y4. Empty output, and output that is not a plist: a skip record, and both lines read `unreadable`.

### Check 12: AI-agent hooks, MCP servers, and confirmation settings

Fixtures are JSON files under `$T`, passed to `AGENTS_JS` by path in one `osascript` call per group (TR9).

- A1. A `PreToolUse` command hook `bash /Users/x/.claude/hooks/check.sh --token SECRET1`: one hook row with program `bash` and flags `-`. `SECRET1` and `check.sh` appear nowhere in the output.
- A2. A hook command splits on spaces, tabs, and newlines only. When its first word has the form `NAME=VALUE`, the prefix is not parsed (decision K1): the program is `?`, the `temp` flag is set when any word of the command, with quotes stripped, is a temp path, and no word of the command appears in the rows, the findings, or the report (DR1, TR7, CR1, CR1-R). Otherwise the program is the first word: `node /x/h.js` gives `node` and no flag, and `"$HOME/x y/run.sh" go` gives `?`.
  - Program `?` and no flag, with a secret word that must not appear: `API_KEY=SECRET5 node hook.js`, `TOKEN=a/SECRET6 run`, `CREDS="user s3cr3tPart extra" node /x/h.js`, `TOKEN=abc\ secretPart2 run`, `K='one s3cr3tSingle two' node /x/h.js`, `A=$(echo tok ) node /x/h.js`, ``B=`echo tok2 ` run``, `A=\"x" SECRETa "y node`, `A=\'x' SECRETb 'y node`, `A=${T:-a SECRETc b} node`, `A=$'x\' SECRETd ' node`, `A="${X:-"a SECRETk b"}" node`, `A=$[ SECRETh ] node`, and `A=abc` followed by U+00A0, U+000B, or U+000C and `SECRETe node`. Also `A="x" node /x/h.js` and `FOO=bar node /x/h.js`, with no secret word.
  - Program `?`, the `temp` flag, and MA-DEVELOPER-003 HIGH each, because a word is a temp path: `A=\"x" y "z /tmp/evil.sh`, `A=${T:-a b} /tmp/evil2.sh`, `CREDS="a b" /tmp/n.sh`, and `A=$(x y) /Users/Shared/z.sh`. The ambiguity adds a finding and never hides one (C2).
  - Whenever the program prints `?`, for any reason, or is `env`, the `temp` flag checks every quote-stripped word. Hooks `A+=x /tmp/evil.sh`, `A[0]=x /tmp/evil.sh`, `2>&1 /tmp/evil.sh`, `>/dev/null /tmp/evil.sh`, and `</dev/null A=x /tmp/evil.sh`: program `?`, the `temp` flag, and MA-DEVELOPER-003 HIGH each. Hooks `env A=x /tmp/evil.sh`, `env A="x y" /tmp/evil.sh`, `env "A=x y" /tmp/evil.sh`, and `env A=x node /tmp/x.js`: program `env`, the `temp` flag, and MA-DEVELOPER-003 HIGH each; `env A=x /x/h.js` has program `env` and no flag (CR-B, NEW-3). An MCP server whose `command` is `env` with arguments `["A=x", "/tmp/s.sh"]` also gets `temp`: the `flags` function skips the `NAME=VALUE` arguments there, because MCP arguments are not shell text.
- A3. A hook that runs `/tmp/x.sh`, and one that runs `bash /Users/Shared/y.sh`: `temp` flag, and MA-DEVELOPER-003 HIGH each. A hook under `~/.claude/hooks`: no flag (B3). Hooks that run `$HOME/Downloads/a.sh`, `~/Downloads/b.sh`, `HOME/Downloads/c.sh` with the absolute home folder, and a quoted `"/tmp/q.sh"`: `temp` flag each (B3; F6). Hooks `"/bin/bash" /tmp/x.sh` and `'/bin/bash' /tmp/y.sh`: program `?`, `temp` flag, and MA-DEVELOPER-003 HIGH each (CR5).
- A4. A hook `echo done >> /tmp/hook.log`, and an MCP server `npx -y @modelcontextprotocol/server-filesystem@1.0.0 ~/Downloads`: no `temp` flag (DR2, TR7).
- A5. Settings: `defaultMode` `bypassPermissions`; an allow rule `Bash(*)`; an allow rule `Bash`: a setting row each, and MA-DEVELOPER-002 once for the source. `defaultMode` `auto` or `acceptEdits`, `skipDangerousModePermissionPrompt` true, and an allow rule `Bash(git status)`: rows only, no finding (DR15).
- A6. Unpinned: `npx -y @scope/pkg`, `npx -y pkg`, `npx pkg@latest`, `npx pkg@^1.2`, `uvx pkg`, `pnpm dlx pkg`. Pinned: `npx -y @scope/pkg@1.2.3`, `npx -y pkg@2`, `uvx pkg==1.0`, `uvx --python 3.12 pkg==1.0`, `uvx --from pkg==1 cmd`, `npx -p pkg@1 cmd`, `node /abs/server.js`. MA-DEVELOPER-004 fires once and names the six unpinned servers (DR10, TR7).
- A7. An MCP server with `env` `{"API_KEY":"SECRET2"}` and args holding `SECRET3`: neither secret appears.
- A8. Remote servers with `https://mcp.example.com/path?token=SECRET4` and `https://user:SECRET7@mcp2.example.com/`, each with a header: the rows hold `mcp.example.com` and `mcp2.example.com` only (DR9, TR7). A URL that `NSURL` cannot parse: program `-`, and the other rows of that file still print.
- A9. `~/.claude.json` with a top-level `mcpServers` and two `projects.<path>.mcpServers` entries: all servers are listed with source `claude-json`; no project path appears.
- A10. A server name and an event name holding a tab, a newline, a backtick, and `$(touch PWNED)`: one row each, the tab and newline replaced, no `PWNED` file afterward.
- A11. A file that exists but is not valid JSON: one `unreadable` row, and the shell records a skip. A missing file: no row. An empty object `{}`: no row (TR8). The report step runs inside `$E`, and no `PWNED` file exists afterward.
- A13. An MCP server name and a hook event name holding `\u0000`, each with a `/tmp` program: MA-DEVELOPER-003 for each, and each row intact with all its fields (PR2). The same two names holding a lone surrogate `\ud800`, run under `LC_ALL=en_US.UTF-8` through `agent_report`: the hooks block and the MCP block list every row, the findings name both rows, the output is valid UTF-8, and no `illegal byte sequence` text appears (task 9 review).
- A12. A hook of type `http` and one of type `prompt`: rows with that type and program `-`, and the row still has six fields when read with `IFS=$'\t' read` (DR8, TR6).
- A14. A hook `python3 /tmp/x.py` and an MCP server with command `perl5.34` and a `/tmp` script argument: `temp` flag each, because `INTERP_NAMES` holds base-name patterns such as `python*` and `perl*` (T7.1).

### Manual checks

Run in the user's terminal, because the agent's shell has no terminal and no Full Disk Access.

- M1. A full run on the development Mac: each new check prints its evidence; no unexpected finding. Review sections 3, 6, 7, 8, 10, 11, and 12 by eye, including the section 6 options block, the section 8 Apple-label wiring, and the listener tables (PR8).
- M2. Verify the design's assumptions on a real install: the user-scope `mcpServers` key in `~/.claude.json`; `~/.cursor/mcp.json` if Cursor is installed (if not, Cursor is dropped, decision B5); the `xprotect status` wording on a Mac with a scan off, if one is available, otherwise recorded as unverified.
- M3. On a Mac with Remote Login on, with the sudo rules installed: port 22 is owned by `launchd` in the listener table (the assumption under decision C3). Other accounts' `authorized_keys` give the key findings in section 8 (PR8).
- M4. Wi-Fi: a run on the MacBook on Wi-Fi shows the security type, and no network name or BSSID.
- M5. Remote mode: a run against the MacBook from the Mac mini shows the new sections, rendered on the Mac mini.
- M6. Release only: the two measured side-effect checks in `dev/SKELETON.md`.

## Sources

Claude Code documentation, fetched 2026-12-02 by a research subagent:
- https://code.claude.com/docs/en/settings.md
- https://code.claude.com/docs/en/managed-settings.md
- https://code.claude.com/docs/en/hooks.md
- https://code.claude.com/docs/en/permissions.md
- https://code.claude.com/docs/en/permission-modes.md
- https://code.claude.com/docs/en/settings-reference.md
- https://code.claude.com/docs/en/mcp.md
- https://modelcontextprotocol.io/docs/develop/connect-local-servers (Claude Desktop config)

Apple: https://support.apple.com/en-us/128072 (macOS Sonoma 14.8.8 security content).

## Review findings

### Design and test plan review (2026-12-02)

An independent reviewer (Opus, high effort) reviewed both docs against the code. Triage follows the development `AGENTS.md` (Review findings): fix a finding that breaks an `AGENTS.md` rule, or breaks another requirement and has a trigger; ask the user about a Critical one; drop the rest.

- DR1 (Critical; hook program word can copy a secret): fixed. Leading `NAME=VALUE` words are skipped, and the base name prints only when it matches a safe pattern. Requirement 4; trigger: a hook with an environment prefix. Case A2.
- DR2 (`temp` flag on any word contradicts B3): fixed. Only the program word, or a shell's script argument, counts. Decision B3; trigger: a hook that logs to `/tmp`. Case A4.
- DR3 (inline-code launch items escape check 10): fixed. An Apple-labelled item that runs a shell or interpreter fires in every case. Goal; trigger: an attacker who can write `~/Library/LaunchAgents`. Case L4.
- DR4 (signer-based rating fails for unknown and `launchd` listeners): fixed by decision C3, approved by the user 2026-12-02. Decision B2; trigger: a run without the sudo rules while NFS is on. Cases P5, P6; manual check M3.
- DR5 (weak `authorized_keys` keys get no finding): fixed by decision C1, approved by the user 2026-12-02. Decision A2; trigger: an old RSA 1024 key. Case K4.
- DR6 (seven new IDs, not eleven; F16 list): fixed. Count corrected; the F16 list is noted. Requirement 7; trigger: the build.
- DR7 (unreadable evidence prints a clean value): fixed for checks 5, 7, 8, 9, and 12, with `SKIP_IDS` rows. Requirement 8 (the `docs/CHECKS.md` rule); trigger: a format change or a permission error. Cases S6, W6, N3, H2, A11.
- DR8 (an empty tab field shifts the next): fixed. Every empty field prints `-`. Requirement 1 (rows must parse); trigger: an `http` hook. Case A12.
- DR9 (URL host method unspecified; JXA has no `URL`): fixed. `NSURL` host, which drops `user:password@`. Requirement 4; trigger: a remote MCP server. Case A8.
- DR10 (unpinned rule ambiguous): fixed. The package and an exact version are defined. Requirement 1; trigger: common MCP configs. Case A6.
- DR11 (password policy parsing): fixed. Minimum length matches `.{N,}` only, and lockout reads `policyParameters`. Requirement 1; trigger: an MDM-managed Mac. The MDM form is an assumption. Cases Y2, Y3.
- DR12 (`sshd_config.d` folder, symlinks, wheel): fixed. The folder is checked (I126, approved in A1), `stat -L` follows links, and group `wheel` write is allowed as elsewhere in the script. Trigger: a linked config. Cases S3 to S5.
- DR13 (LAN address undefined): fixed. The doc states the existing rule: any address that is not loopback. Decision B1; trigger: a VPN.
- DR14 (UDP 69 gets two findings): fixed. UDP 69 leaves the port table. Decision B1; trigger: a third-party TFTP server. Case P9.
- DR15 (`skipDangerousModePermissionPrompt` meaning): fixed. The docs (permission-modes page) say it only hides the bypass warning and Claude Code writes it when the user accepts that warning, so it is a setting row with no finding. Requirement: a finding must not fire for anyone who once accepted the warning; trigger: a user who once tried bypass mode. Case A5.
- DR16 (helper names with a space): fixed for check 9, which uses a glob. The existing `ls -l` block is unchanged. Requirement 1; trigger: a vendor helper name with a space. Case H3.
- DR17 (the design reinterprets a SKELETON invariant): fixed by decision C2, approved by the user 2026-12-02. Root `AGENTS.md` (state each rule in one place; edit its old statement in the same change).
- DR18 (mount parsing underspecified): fixed. The type comes from the last ` (`, everything up to the last `@` is removed, and the options are never printed. Requirement 4; trigger: a share named `X (old)`. Cases N1, N2.
- DR19 (port finding text ignores the firewall's block-all setting): dropped. No requirement; not Critical. Listed under Out of scope in the design.
- DR20 (option names cannot be matched to a key): fixed at no cost. Each line now names the key type. Requirement 1 (the evidence must be usable); trigger: several keys.
- Additions with no requirement: `webdav` removed; check 10's file-name match removed; test A11 (5 MB file) removed. Claude Code managed settings, Claude Desktop, and `/Library/PrivilegedHelperTools` stay: they were in the shortlist the user approved (A1), now stated in the A1 decision. Judging the interpreter's script in check 10 stays: DR3 needs it.
- TR1 (listener cases cannot be built): fixed. `listener_findings` takes all its inputs as arguments. Requirement 6.
- TR2 (no function for checks 4, 9, 10): fixed. `key_findings`, `helper_findings`, and `apple_label_judge`. Requirement 6.
- TR3 (seven IDs; F16): fixed with DR6.
- TR4 (S5 cannot pass with `%N`): fixed. One `stat` call per file, without the name. Case S5.
- TR5 (W5 wording): fixed. The design prints `no Wi-Fi device`.
- TR6 (A10 empty program): fixed with DR8. Case A12.
- TR7 (missing cases): fixed. Cases A2, A4, A6, A8, L4, P5, P6, P9, S3 to S5, Y2, Y3, O2, O3, O5, N1, N2, K4, and the BSSID in W4.
- TR8 (no unreadable cases): fixed with DR7.
- TR9 (watchdog): fixed in the plan. Keys are generated once and `AGENTS_JS` fixtures run in one call per group. A watchdog change would go to the user first. Requirement: development `AGENTS.md` (every test runs under a timeout).
- TR10 (P1 and K1 restate the tables): fixed. P1 tests a sample and the edges; K1 tests the A2 boundary. Development `AGENTS.md` (no tests that mirror the implementation).

### Plan review (2026-12-02)

An independent reviewer (Opus, high effort, requested by the user) applied the plan's code to a copy of the repo: `bash -n` passes, ShellCheck matches the baseline, and `dev/test.sh` passes 984 cases in 13.5 s. Same triage as above.

- PR1 (Critical; `ak_options` printed private-key lines through a `?` key-type branch): fixed. A line prints only when a key type follows the options, and the `?` key-type branch is removed. `AGENTS.md` (No secrets in the report); trigger: a private key pasted into `authorized_keys` by mistake. Cases O6, O7.
- PR2 (a NUL byte in a JSON name hides MA-DEVELOPER-003): fixed. The `AGENTS_JS` cleaner strips every control character, as `REPORT_JS` does. Decision C2; trigger: anyone who can write the agent config files. Case A13.
- PR3 (a renamed Apple shell, or `tcsh` or `env`, escapes check 10): fixed. An Apple-signed program counts only under the system folders, and the shared list adds `csh`, `tcsh`, `env`, and `arch`. The MA-PERSISTENCE-004 loop keeps its own list. Decisions C2, DR3; trigger: an attacker who can write `~/Library/LaunchAgents`. Cases L7, L8.
- PR4 (`authorized_keys (*)` skip lists no IDs): fixed. It lists MA-CREDENTIALS-005 and -010. The `SKIP_IDS` rule in `docs/CHECKS.md`; trigger: `--compare` across runs with and without the sudo rules.
- PR5 (the plan still carried the F1 to F6 alternatives; F3 incomplete): fixed in the plan. Decision F3; root `AGENTS.md` (one place per fact).
- PR6 (docs written before the pre-merge review): fixed in the plan. Development `AGENTS.md` (update docs after code review).
- PR7 (the PWNED check for the shell path ran in the wrong folder): fixed in the plan. Test plan A10.
- PR8 (section wiring has no fixture or quick-run coverage): fixed in manual checks M1 and M3. Development `AGENTS.md` (exercise the feature in its real environment).
- PR9 (no case pins the MA-NETWORK-001 and -009 texts): fixed in P8 and P9. The plan's constraint that existing texts stay unchanged, so `--accepted` entries still match.
- PR10 (real-run output and test logs in `.scratch/`): fixed in the plan; they go to the session temp folder. Project `AGENTS.md` (Workflow).
- PR11 ("flag" as a verb in commit subjects): fixed in the plan. Project `AGENTS.md` (Terminology).
- PR12 (small inaccuracies: an expected-failure list, the case count, a hardcoded hash): dropped as such; the count and hash are corrected under PR5. No requirement; not Critical.
- Additions with no requirement: the `?` key-type fallback removed (PR1); "(TCP)" and "(UDP)" removed from the MA-NETWORK-010 text; the MA-PERSISTENCE-004 rewrite removed (PR3). The script name in the MA-PERSISTENCE-025 text stays (case L3 asks for it), and so does the Wi-Fi heading in section 7.

### Build task reviews

- T0-1.1 (`dev/features/disk-usage.md:25` still quotes the old SKELETON rule): dropped. A shipped design doc may describe history, and no rule or trigger applies; not Critical.
- T2.1 (one missing `xprotect status` line is dropped without a skip): dropped. No trigger: both lines print on macOS 27, and the design asks for a skip only when neither prints; not Critical.
- T2.2 (U2's no-PWNED assertion cannot fail, because the argument is never evaluated): dropped. The case's main assertion, `unknown` for hostile input, is valid; no rule broken; not Critical.
- T3.1 (`docs/CHECKS.md` says MA-CREDENTIALS-005 detects DSA in `~/.ssh/*.pub`, which OpenSSH 10.5 cannot read): fixed in Task 11: the `docs/CHECKS.md` rows for SSH public keys and `authorized_keys` say that OpenSSH 10.5 cannot read DSA keys, and `README.md` (Limits) says so. Development `AGENTS.md` (describe only current behavior).
- T3.2 (F16 does not see MA-CREDENTIALS-005 and -010 shared through `"$id"`): dropped. Decision A2 mandates one ID for every source; no rule broken; not Critical.
- T3.3 (O6's fence assertion cannot fail; K4 has no RSA line with options): dropped. A focused check by the reviewer showed RSA lines with options are counted; no rule broken; not Critical.
- T3.4 (`awk -v` interprets backslashes in an account name): dropped. The text stays data through `finding`, and no severity changes; not Critical.
- T4.1 (a file named like a host key inside `sshd_config.d` is judged by the host-key rule, which ignores write bits): dropped. No trigger: creating it needs root or a folder that others can write, and that folder already gives MA-SHARING-027 HIGH, so no finding is hidden (decision C2); not Critical.
- T4.2 (a host key that group or others can write but not read gives no finding): dropped. The design names read access only, and no trigger is known; not Critical.
- T5.1 (the `listener_findings` comment claims a process name cannot pose as launchd, but `ps` reports argv[0], which any process sets): fixed, comment corrected in fix round 1. The pre-existing gap is recorded in `docs/ISSUES.md` (Bugs), per development `AGENTS.md` (Linters: report historical findings in changed code); not Critical.
- T5.2 (two bullets labelled P6 in this file): fixed by the controller; the second is P6b.
- T5.3 (commit bodies of `4ffca8a` and `7026794` exceed 72 columns): dropped by the user's decision (Q2, 2026-12-03): the messages stay, because rewording means rewriting branch history; was open until the merge. Development `AGENTS.md` (Commit messages: wrap at 72). Rewording needs a history rewrite on the branch, which the user decides at the merge; later implementers are told the wrap rule.
- T6.1 (`net_shares` splits at the first ` on `, so an NFS export path with ` on ` leaks a path fragment, and an SMB source would leak `user:password@` unless macOS percent-encodes spaces, which is unverified): fix, by decision I1 (split at the last ` on ` before the last ` (`), approved by the user 2026-12-03. Requirement 4; trigger: an NFS export whose path holds ` on `.
- T6.2 (a failed `networksetup` reads as `no Wi-Fi device`, not `unreadable`): dropped. No known trigger, since it runs without root; not Critical.
- T7.1 (an Apple-labelled item running an unlisted or versioned Apple interpreter, such as `/usr/bin/perl5.34`, `tclsh`, or `expect`, gives no finding): fix in round 1; `INTERP_NAMES` becomes base-name patterns. Design Check 10 ("runs a shell or interpreter at all"); trigger: an attacker who can write `~/Library/LaunchAgents`.
- T7.2 (an Apple-signed copy under `/usr/local` counts as a system folder): fix in round 1; `/usr/local/` is excluded. Decision PR3; trigger: a writable `/usr/local/bin`, as on an Intel Homebrew Mac.
- T7.3 (the tcsh and env cases are named L7 in `dev/test.sh`, L8 in this file): fix in round 1. The test plan's case IDs.
- T7.4 (the MA-PERSISTENCE-024 guidance says "unsigned" though the finding also fires for ad hoc helpers): dropped. No requirement; not Critical.
- T8.1 (a policy length above the 64-bit range makes `[ -gt ]` print an error and keep the value): dropped. Only an administrator or an MDM sets the global policy, which is outside the Security Context's attacker; not Critical.
- T9.1 (a lone UTF-16 surrogate in a hook or server name made `block`'s `sed` drop the evidence blocks under a UTF-8 locale): fixed in round 1; `c()` replaces surrogate code units. Requirement 8, decision C2; trigger: anyone who can write the agent config files. Cases A13.
- T9.2 (duplicate A3 and A11 bullets in this file): fixed in round 1.
- T9.3 (`defaultMode` and the handler type print any cleaned string): dropped. Claude Code accepts only fixed values for both, and neither is in requirement 4's list; not Critical.

## Pre-merge review

An independent reviewer (Opus, high effort) reviewed the whole branch, `ee79914..b9bf073`. It ran `dev/test.sh` (all pass, 13.6 s) and the T2 size check (102,616 of 200,000), and agreed with every drop in the build task reviews. Triage per the development `AGENTS.md`.

- CR1 (Critical; a hook's environment prefix with a quoted value of three or more words, or an escaped space, printed part of the value as the program): fix. Requirement 4, decisions F1 and DR1; trigger: the user writes such a hook.
- CR2 (Critical; an unquoted `authorized_keys` option value with a comma printed text after the comma as an option name): fix. `AGENTS.md` (No secrets in the report), design check 3; trigger: a hand-edited, malformed line.
- CR3 (path tricks such as `/System/Volumes/Data/`, `/../`, and `//` defeated check 10's system-folder test): fixed by decision J1, which removes that test. Decision C2; trigger: an attacker who can write `~/Library/LaunchAgents`.
- CR4 (Apple launchers such as `nohup`, `nice`, and `xargs` escaped check 10): fixed by decision J1 for check 10. For the `AGENTS_JS` `temp` flag, dropped: a user can avoid that flag by choosing any folder outside the temp list, and no requirement names launchers; not Critical.
- CR5 (a quoted interpreter path, `"/bin/bash" /tmp/x.sh`, skipped the `temp` test): fix. Decisions F6 and B3; trigger: a hook with a quoted interpreter.
- CR6 (open merge gates: Cursor under F5, M1 to M5, T5.3, T3.1 and the docs): tracked. Cursor and M1 to M5 wait on the user's manual checks; T5.3 is the user's call at the merge; T3.1 and the docs are Task 11, written 2026-12-03.
- CR1-R (Critical; re-review of the fix wave: seven more prefix shapes, such as `${...}`, `$'...'`, escaped quotes, and a non-breaking space, still printed part of a value as the program, and two hid MA-DEVELOPER-003): fix by decision K1, approved by the user. Requirement 4, decision C2; trigger: a hook with such a prefix.
- CR2-R (Critical by definition, weak trigger; `\"` in an option-name position of a malformed `authorized_keys` line let a quoted region's text print as names): fix by decision K1, approved by the user. `AGENTS.md` (No secrets in the report).
- CR-K1.1 (raised by the fix-wave implementer: a chained hook such as `cd x && /tmp/evil.sh` gets no `temp` flag): dropped. DR2 limited the flag to the program word to avoid false HIGHs from words such as `>> /tmp/log`, and an attacker who can write the settings can avoid the temp folders altogether (as for CR4); not Critical.
- CR-A (Critical by definition; final re-review: `ak_options` tested the key type by prefix, so a pasted `OPENAI_API_KEY: sk-proj-...` line printed the key as the type): fix; the key type must be in OpenSSH's closed list. `AGENTS.md` (No secrets in the report); trigger: a free-text or malformed line in `authorized_keys`.
- CR-B (final re-review: `A+=x`, `A[0]=x`, redirection prefixes, and `env A=x` before a `/tmp` program hid MA-DEVELOPER-003): fix; any-word `temp` test whenever the program prints `?`, and `env` skips `NAME=VALUE` arguments. Decision C2; trigger: a user hook in one of those forms.
- CR-B.1 (raised by the fix-wave implementer: `env A=x node /tmp/x.js` and `env -u NAME /tmp/x` choose the wrong script argument, so no `temp` flag): dropped. Same class as CR4 and CR-K1.1: a chained interpreter, which an attacker who can write the settings can avoid with any folder outside the temp list; not Critical.
- NEW-1 (Critical; fix-wave-3 re-review: a token of letters, digits, and dashes before a key type, such as a pasted `sk-proj-...` key, printed as an option name; the exact leading-word test widened it): fix; option names come from sshd's closed list. `AGENTS.md` (No secrets in the report); trigger: an API key pasted ahead of a public key.
- NEW-2 (a valid line with options and an `ssh-mldsa44-ed25519@openssh.com` key printed nothing): fix; the type list adds the ML-DSA hybrid and its cert form. Check 3; trigger: the user adds such a key on OpenSSH 10.5.
- NEW-3 (`env A="x y" /tmp/evil.sh` hid MA-DEVELOPER-003): fix; a program of `env` gets the any-word `temp` test, which also closes CR-B.1. Decision C2; trigger: a hook that sets a quoted variable through `env`.
- NEW-4 (O9's leading-word case passes without the leading-word test; design item 2 still said prefix): fix with the wave. Development `AGENTS.md` (tests must not pass for the wrong reason; docs describe current behavior).
- NEW-5 (`(/tmp/evil.sh)` and `exec`/`nohup` forms skip the `temp` test): dropped. Same class as CR-K1.1 and CR-B.1, avoidable by any folder outside the temp list; not Critical.
- W4.a (the O9 line quoted the old output without the leading-word test): fixed by the controller; it now reads `ssh-rsa: ?`. Development `AGENTS.md` (docs describe current behavior).
- W4.b (`touch-required` and `no-verify-required`, undocumented forms sshd likely accepts, print `?`): dropped; design item 5's reason reworded. No requirement, nothing leaks; not Critical.
- CR7 (a share name holding `@` can show a fragment as the server): dropped. Stripping to the last `@` keeps a password out, which outweighs a cosmetic server name; not Critical.
- Additions with no requirement: `policyCategoryPasswordChange` in `pw_policy` and one blank line in section 3, both harmless; kept.

### Docs review (2026-12-03)

An independent reviewer (Opus, medium effort) checked the docs commit `35668f5` against the code and for readability. No Critical finding.

- I-1 (README says the report never shows arguments, but MA-PERSISTENCE-025 shows a script path): fix; scoped to AI agent rows. Accuracy; skill paragraph limit.
- I-2 (CHANGELOG says Apple listeners are not rated, but `launchd` is, by C3): fix. Decision C3.
- I-3 (the ISSUES argv[0] entry understates the MA-NETWORK-010 gap): fix. Accuracy of the read-first file.
- M-1 to M-8 (DSA line with options shows; DSA wording by OpenSSH version; SKELETON any-word test is hooks only; CHANGELOG Changed section and re-accept note; undefined terms and missing severities; sentences over 25 words; README section 12 tie-in; Cursor drop list incomplete): fix. Accuracy, the `maintaining-dev-docs` skill, root Communication Style, development `AGENTS.md` (update every reference).
- M-9 (README Limits could mention the argv[0] gap): dropped. No requirement; the gap is in `docs/ISSUES.md`.
- N1 (approved by the user): define OCSF at first use in README, and list the 1.6 design doc.
- Fix round (2026-12-03): I-1 to I-3, M-1 to M-8, and N1 are applied. The one `macassay` edit is a comment above `AGENTS_JS`, which now says that the any-word `temp` test applies to hooks only. OpenSSH 10.0 removed DSA support (release notes, https://www.openssh.org/txt/release-10.0), so the docs say "OpenSSH 10 and later".

- Docs re-review (2026-12-03): I-1 to I-3, M-1 to M-8, and N1 addressed. Three new text points fixed by the controller: the ISSUES argv[0] entry now says a `/sbin/launchd` impostor still hides -001, -002, and -009 on every port (A); README and CHANGELOG list the hook type or transport and say "source" (B); the design DSA paragraph is split and qualified "on macOS 27" (C). A README design-doc list that reads as complete (D) dropped: no requirement.
## Results

- B1 (2026-12-02, `feature/checks-1.7` at `b5b5f8d`): `bash -n` passes; `dev/test.sh` passes 852 cases in 12 s; ShellCheck baseline 2 SC2010 and 3 SC2012.
- K4 assumption (2026-12-02): ssh-keygen -l in OpenSSH 10.5 skips a hand-built DSA line in authorized_keys and exits 0, so the check cannot see a DSA key there or in ~/.ssh/*.pub.
- T9 Claude path assumption (2026-12-03, `feature/checks-1.7`): `https://code.claude.com/docs/en/mcp.md` says user-scope servers are stored in `~/.claude.json` and shows local-scope servers at `projects.<project path>.mcpServers` in that file. It shows no JSON for user scope, so the top-level `mcpServers` key for user scope is not confirmed; M2 decides. `~/.claude.json` was not read.
- T9 Cursor path assumption (2026-12-03): not confirmed from Cursor's own documentation; M2 decides. `https://cursor.com/docs/context/mcp`, `https://cursor.com/docs/mcp`, `https://cursor.com/docs/mcp.md`, and `https://cursor.com/help/customization/mcp.md` each answer 308 and redirect to `docs.grok.com`; `https://docs.cursor.com/context/mcp` redirects to `https://cursor.com/docs`. The `docs.grok.com` page (`https://docs.grok.com/build/agents-window/mcp`) documents another product. It says to create `~/.cursor/mcp.json` in the home folder, shows a top-level `mcpServers` object, and says it also reads `.cursor/mcp.json` for compatibility. A web search summary also states `~/.cursor/mcp.json` with a project `.cursor/mcp.json`. The Cursor entry stays (decision F5).
- V1 (2026-12-03, `b9bf073`): `dev/test.sh` passes 1008 cases in 12.9 s, under the 55 s limit (TR9). ShellCheck matches the baseline, 2 SC2010 and 3 SC2012; the diff adds one inline suppression, the SC2254 line reviewed in T7.
- V2 (2026-12-03, quick run in the agent's shell, `--quick --offline --skip-du`): exit 0, no dashed UUID in the report, no error on stderr. Section 3 shows the support line (supported) and both XProtect scans enabled; section 6 lists the SSH server files with `crypto.conf`; section 7 shows the Wi-Fi type and no network shares, with no network name or BSSID; section 10 shows both password policy lines; section 12 lists hooks and MCP servers by source, event or name, transport, and program base name or host only, with no command text, argument, environment value, URL path, or project path. MA-CREDENTIALS-010 and MA-DEVELOPER-004 fired on this Mac; no MA-PERSISTENCE-025. MCP servers parsed from `~/.claude.json`; which of its two keys held them is left to M2. This run does not replace M1 (no terminal, no Full Disk Access).
- V3 (2026-12-03, `feature/checks-1.7` at `8d43e9c` with the Task 11 doc edits; `macassay` and `dev/test.sh` unchanged since the pre-merge fixes): `bash -n` passes; `dev/test.sh` passes 1035 cases (852 from before 1.7 and 183 `1.7` cases) in 13.3 s; ShellCheck matches the baseline, 2 SC2010 and 3 SC2012.
- D1 (2026-12-03, Task 11): `./macassay -h` equals the header of `master:macassay`, and `./macassay --print-sudoers` equals master's output apart from the version in its first line, so no option and no sudo rule changed. Each `docs/CHECKS.md` row and guidance line for the twelve checks was read against the code and corrected where a review fix had changed the behavior (checks 3, 4, 10, and 12).
- T3.1 re-check (2026-12-03): `ssh -Q key` on OpenSSH 10.5 lists no `ssh-dss`. `ssh-keygen -l -f` skips a hand-built DSA line among other keys and exits 0; on a file that holds only that key it prints `is not a public key file` and exits 255.
- V4 (2026-12-03, docs fix round after `35668f5`): `bash -n` passes; `dev/test.sh` passes 1035 cases in 12.2 s; ShellCheck matches the baseline, 2 SC2010 and 3 SC2012; `./macassay -h` equals master's header. The only `macassay` change is a comment above `AGENTS_JS` (no code line changed).
- M5 and M4 (2026-12-03, run by the user from the Mac mini against the MacBook, sudo rules installed on the MacBook, 14 privileged checks ran): pass. The report rendered on the Mac mini with 30 findings and one skip (the user TCC database, as before 1.7). All twelve 1.7 checks printed their evidence: macOS support supported; both XProtect scans enabled; the SSH server files block with seven files including `crypto.conf`, all `root:wheel` with safe modes; Wi-Fi `WPA3_SAE` with no `SSID` text and no BSSID-shaped value anywhere in the report (M4); one SMB share shown by server address and mount point with no user name (the first live check of `net_shares`); six privileged helpers, all signed by a team; the password policy lines; the AI agent settings rows with no hooks or MCP servers. Findings: MA-CREDENTIALS-010 for one RSA 4096 key in `~/.ssh`; no MA-NETWORK-010, MA-PERSISTENCE-024, MA-PERSISTENCE-025, MA-SHARING-027, or MA-DEVELOPER finding. No `authorized_keys` line has options, so the options block did not appear.
- M3, partly (same run; Remote Login is on on the MacBook): port 22 is owned by `/sbin/launchd` (signer Apple) in the TCP listener table, which verifies the assumption under decision C3. The other-accounts half is not testable here: the hidden admin account and `root` have no `authorized_keys`.
- M1 (2026-12-03, full run by the user on the Mac mini; m3.md is a second run on the same Mac): pass. Every 1.7 check printed its evidence; no `SSID` text, BSSID-shaped value, or dashed UUID in the report; skips are the user TCC database and, as designed, "Privileged helper signatures" (Docker's mode-0711 helper). Port 22 again shows `/sbin/launchd` (C3). New findings: MA-CREDENTIALS-010 (four RSA keys), MA-DEVELOPER-004 (one MCP server), and MA-PERSISTENCE-025 for `/Library/LaunchDaemons/tftp.plist`, label `com.apple.tftpd`, program `/usr/libexec/tftpd`. That plist is an edited copy of Apple's `/System/Library/LaunchDaemons/tftp.plist` (enabled, and arguments `-s /tftpboot` instead of `-i /private/tftpboot`), so the finding is the case decision J1 accepted; MA-SHARING-001 also reports the TFTP listener. The other-accounts half of M3 is again not testable: the hidden admin account and `root` have no `authorized_keys`.
- M2 (2026-12-03, run by the user on the Mac mini): `~/.claude.json` has a top-level `mcpServers` key (pass). Cursor is installed, but `~/.cursor/mcp.json` does not exist, so no live run read it. The controller confirmed the path and key from Cursor 3.32.25's app code: the user MCP file is the home folder joined with `.cursor` and `mcp.json`, read as `JSON.parse(...).mcpServers`. Decision B5 is met; Cursor stays. The `xprotect status` wording for a disabled scan stays unverified: no Mac with a scan off is available.
- P1 (2026-12-03): the user keeps MA-PERSISTENCE-025 as designed (J1). The Mac mini's `tftp.plist` finding is accurate, and the user accepts it with `--accepted` on that Mac.
- M6 (2026-12-03, release checks run by the user in iTerm, sudo rules installed): (1) Login records: `last` counted 181 rows before and 181 after `script -q /dev/null ./macassay --quick --offline --skip-du`: pass. (2) Network: `nettop -P -x -L 240 -s 1` logged a full `--offline` run (19:38:00 to 19:39:45). Pass on the written criterion: the audit's processes with traffic were the `curl` probes of the Mac's own listeners (at most about 5 KB in) and the `ssh` probe as `nobody` to 127.0.0.1 (about 3 KB each way, answered by `sshd-auth`); the `nc` probes, `ifconfig`, and `networksetup` showed 0 bytes; no `softwareupdate`, `brew`, or `syspolicyd` row. A new `trustd` process started 8 s into the run and exchanged about 15.8 KB in and 10 KB out in its first second, then small periodic packets. The audit does not start `trustd`; its `codesign` calls are the likely trigger (inferred; nettop shows no destination). Recorded as a second observation on the open `trustd` item in `docs/ISSUES.md`; the user released with it (T1).

