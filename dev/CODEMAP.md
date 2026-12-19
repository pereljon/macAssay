# macAssay code map

This index locates current behavior in [`macassay`](../macassay) and its [fixture suite](test.sh). The [skeleton](SKELETON.md) explains the execution order and invariants. The [architecture plan](ARCHITECTURE-EVOLUTION.md) covers proposed changes.

Search the script for a function name followed by `()` or for the exact section heading. The tables group functions by responsibility. Embedded programs appear under their shell variable names. The [check inventory](../docs/CHECKS.md) maps report entries to finding identifiers.

## Entry points and inline code

| Search for | Responsibility |
| --- | --- |
| `VERSION=` | The header supplies help text and the reported build. |
| `MACASSAY_LIB` | The fixture suite stops here after loading the library functions. |
| `options and mode` | The parser checks flags, validates combinations, creates temporary storage and dispatches modes. |
| `HOST=$(scutil` | Audit setup collects shared facts, launches disk scans and reads listener and SSH server data. |
| `1. System health` | The section measures memory, storage, battery and system health. |
| `2. Backups` | Inline logic reads Time Machine destinations and calculates age from the first destination. |
| `3. Updates and installs` | The section checks update settings, installation history, Homebrew and XProtect. |
| `4. Platform security` | The section reads platform protections, firewall state and screen lock status. |
| `5. Device management and security software` | The section reports management and installed security software. |
| `6. Sharing and remote access` | The section tests services, reads server configuration and checks remote tools. |
| `7. Network exposure` | The section combines interface, listener, forwarding and connection evidence. |
| `8. Startup and persistence` | The section inspects startup jobs, shell startup files, background items and privileged helpers. |
| `9. Apps and browsers` | The section examines applications, browser integrations and debug ports. |
| `10. Accounts and privileges` | The section checks account access, password rules, home folders and sudo configuration. |
| `11. Credentials and keys` | The section inspects credentials and Secure Shell (SSH) files and settings. |
| `12. Shell, developer and AI tools` | The section inspects developer settings and artificial intelligence (AI) agent configuration. |
| `13. Trust and privacy` | The section examines certificate trust and privacy grants. |
| `14. Security events from the logs` | The section checks selected recent events or records limited coverage. |
| `assemble report` | The script counts checks, writes run facts and selects bundle output or local rendering. |

For a change to a check, trace its section, helpers, `SKIP_IDS`, `GUIDANCE` and fixture cases. Some sections judge data inline. Section 6 also prepares socket data for section 7.

## Embedded programs and data

| Symbol | Responsibility |
| --- | --- |
| `REPORT_JS` | Embedded JavaScript validates prior reports, compares runs and renders both structured JSON formats. |
| `MD_LIB`, `HTML_LIB`, `HTML_CSS` | Embedded formatting rules and styles support Markdown and browser output. |
| `REPORT_NOTICE` | The notice identifies machine text as data for the reader. |
| `BREW_RECEIPTS_JS` | Embedded JavaScript extracts local Homebrew receipt details. |
| `AGENTS_JS` | Embedded JavaScript reads agent configurations and selects fields for review. |
| `CRED_FILES`, `RC_FILES`, `RC_PATTERNS` | These lists define credential and shell startup searches. |
| `WRITABLE_SH` | The shell fragment tests directory write access. |
| `TCC_SQL` | The database query selects privacy permission grants. |
| `REMOTE_TOOLS`, `INTERP_NAMES` | These tables list remote tools and interpreter names. |

## Fixture entry points

[`dev/test.sh`](test.sh) sources the script with `MACASSAY_LIB=1`. Search by case label and version together. The [feature documents](features/) explain the expected results.

| Search for | Responsibility |
| --- | --- |
| `check()` | Record fixture outcomes and tally failures. |
| `mkfix()`, `rfix()` | Build synthetic reports and run the real renderers. |
| `1.5 P12` | Check bundle handling and validation. |
| `1.5 P16` | Check version consistency against release tags. |
| `1.7 S5` | Exercise SSH server file metadata. |
| `1.7.1 L` | Test partial network visibility and comparisons. |
| `1.8 S4` | Check server key exchange skip coverage. |

## Shell functions

Each row names one definition in [the script](../macassay). Search by name to follow a function across edits.

### Modes, privileges and transport

| Function | Purpose |
| --- | --- |
| `die` | Print an error and exit. |
| `need` | Require a value after a flag. |
| `setmode` | Reject conflicting sudo modes. |
| `optuser` | Parse the optional account for sudo rules. |
| `valid_name` | Check account name syntax. |
| `alias_name` | Detect names sudoers could interpret as aliases. |
| `valid_sudoersd` | Check sudoers file names. |
| `valid_home` | Check account home paths. |
| `collect_accounts` | Gather account and sudoers inputs for rule generation. |
| `other_accounts` | Select eligible accounts other than the caller. |
| `gen_rules` | Build exact read-only sudo rules. |
| `print_sudoers_mode` | Print the proposed rule file. |
| `sudoers_ok` | Check the installed sudo configuration. |
| `rollback_rules` | Recover from a failed installation. |
| `install_mode` | Validate and install rules on explicit request. |
| `classify_refusal` | Recognize sudo refusal diagnostics. |
| `priv` | Run a privileged check or record a skip. |
| `privblk` | Format a privileged result or its skip reason. |
| `drop_enoent` | Suppress a lone missing-file diagnostic. |
| `remote_mode` | Run the selected mode over SSH and handle its response. |
| `write_bundle` | Encode the four audit files for transport. |
| `read_bundle` | Validate and decode the fixed bundle. |

### Run state, evidence and coverage

| Function | Purpose |
| --- | --- |
| `say` | Append a line to the evidence body. |
| `h2` | Start a numbered section and finish the previous one. |
| `h3` | Add a subsection heading. |
| `nlines` | Count lines in a file. |
| `dur` | Format elapsed seconds. |
| `count_sev` | Count findings by severity since a line offset. |
| `skips_since` | Summarize skips since a line offset. |
| `sect_end` | Finish a section and print its progress. |
| `total_status` | Print aggregate progress and elapsed time. |
| `write_meta` | Store facts about the run. |
| `run` | Record a command and its output. |
| `shown_cmd` | Quote command arguments for display. |
| `block` | Format an evidence block or its empty state. |
| `clean` | Protect code fences inside evidence. |
| `trunc` | Limit evidence lines and mark truncation. |
| `clean_field` | Remove characters that can break a single field. |
| `md_esc` | Escape Markdown punctuation. |
| `mdesc` | Clean a value for Markdown prose. |
| `mdcode` | Clean a value for a code span. |
| `default_line` | Describe a setting or its default. |
| `finding` | Append a finding to the tabular data. |
| `skip_row` | Look up affected finding identifiers in SKIP_IDS. |
| `skip` | Record an unavailable check. |
| `skip_reason` | Find the reason for a named skip. |
| `readable` | Attempt a read and record access failures. |
| `guidance` | Look up advice in GUIDANCE. |
| `known_id` | Check membership in the guidance list. |
| `du_start` | Start background disk usage scans. |
| `du_stop` | Stop outstanding disk scans. |
| `body_insert` | Insert evidence at a saved body line. |
| `du_finish` | Wait for disk scans and insert their results. |

### Validation, comparison and rendering

| Function | Purpose |
| --- | --- |
| `drop_ids` | Discard lines matching identifier patterns. |
| `redact_ids` | Replace dashed universal identifiers. |
| `mask_hex` | Mask long hexadecimal values. |
| `strict_utf8` | Remove invalid text sequences and propagate pipeline failures. |
| `normalize_file` | Normalize and redact one input file. |
| `norm_all` | Normalize the four rendering inputs. |
| `clean_tsv` | Clean tabular data before validation. |
| `valid_meta` | Select valid metadata entries. |
| `valid_findings` | Select finding rows with valid fields and identifiers. |
| `valid_skipped` | Check the shape of skip rows. |
| `validate_all` | Validate the three tables and record dropped rows. |
| `load_meta` | Load validated run facts with defaults. |
| `load_accepted` | Validate accepted risk entries. |
| `accept_rows` | Sort findings and attach acceptance reasons and guidance. |
| `limits_lines` | Build coverage and limitation text. |
| `sev_header` | Summarize open and accepted findings. |
| `compare_load` | Check the previous report for comparison. |
| `md_changes` | Format comparison results for Markdown. |
| `html_changes` | Format comparison results for the browser. |
| `render_md` | Build the Markdown report. |
| `render_csv` | Build the comma-separated findings table. |
| `md_html` | Convert the supported Markdown subset to browser markup. |
| `render_html` | Build the browser report. |
| `check_formats` | Validate the requested format list. |
| `fmt_ext` | Map a format to a file extension. |
| `out_paths` | Calculate report destinations. |
| `render_one` | Dispatch a single format. |
| `fail_hit` | Test open findings against the requested severity threshold. |
| `render_all` | Coordinate validation, comparison, rendering, delivery and exit status. |

### Health, updates and platform

| Function | Purpose |
| --- | --- |
| `top_mem` | Format process memory and processor use. |
| `crash_kinds` | Group crash reports by program. |
| `macos_tested` | Test the operating system against the tested version floor. |
| `macos_supported` | Compare the system version with the security support list. |
| `macos_support_text` | Explain a version outside that list. |
| `recent_installs` | Filter installation history by time and source. |
| `supd` | Read a software update preference. |
| `xprotect_versions` | Extract installed XProtect component versions. |
| `xprotect_scans` | Parse XProtect scan settings. |
| `xprotect_report` | Report XProtect scan state. |
| `brew_settings` | Report which Homebrew settings exist and where. |
| `brew_receipts` | Read local package receipts. |
| `brew_repo` | Resolve the package manager repository. |
| `brew_taps` | List third-party package sources. |
| `tap_packages` | Associate sources with installed packages. |
| `tap_findings` | Judge third-party sources and package use. |
| `cask_unquarantined` | Find installed cask applications without quarantine. |
| `greedy_only` | Identify additional results from the broader update query. |
| `filter_bputil` | Keep relevant boot policy lines. |
| `bputil_mode` | Extract the boot security mode. |
| `boot_policy_sev` | Rate the selected boot mode. |
| `boot_args_sev` | Rate configured boot arguments. |
| `screen_lock_sev` | Rate password delay after the display sleeps. |
| `findmy_finding` | Rate disabled Find My using battery presence. |
| `filter_profiles` | Select configuration profile details. |
| `enroll_state` | Parse device enrollment status. |
| `read_enrollment` | Record enrollment state or a skip. |
| `managed_val` | Read a managed preference value. |
| `pref` | Select the managed or local preference and source. |
| `pref_line` | Describe the selected preference. |
| `src_if` | Mark a triggering managed value. |

### Sharing and network

| Function | Purpose |
| --- | --- |
| `listening` | Probe a local service port. |
| `ssh_accepts_password` | Recognize password methods in an SSH offer. |
| `sshdv` | Read one effective SSH server setting. |
| `ssh_mode_judge` | Judge SSH server file ownership and permissions. |
| `ssh_file_modes` | Inspect SSH server files and follow their targets. |
| `ssh_modes_report` | Report unsafe access or failed file checks. |
| `sshd_kex_report` | Assess the server key exchange list. |
| `cups_shared` | Check whether printing listens beyond the local computer. |
| `remote_support_names` | Recognize running remote support tools. |
| `remote_places` | Enumerate possible remote tool installations. |
| `remote_installed` | Match known tools to installation locations. |
| `remote_installed_findings` | Judge installed tools against running ones. |
| `tcp_listed` | Detect stream sockets in network statistics. |
| `netstat_gap` | Record missing listener coverage. |
| `outbound_conns` | Associate established connections with programs. |
| `bridge_members` | Extract network bridge membership. |
| `hw_ports` | Associate hardware port names with devices. |
| `bridge_judge` | Classify bridges using membership and sharing state. |
| `fwd_judge` | Assess packet forwarding in context. |
| `iface_subnets` | Derive networks from interface addresses. |
| `subnets_v4` | List distinct IPv4 subnets. |
| `multi_judge` | Explain exposure across multiple networks. |
| `udp_from_netstat` | Extract datagram endpoints from network statistics. |
| `udp_from_lsof` | Extract datagram endpoints from open files. |
| `udp_keep` | Filter datagram endpoints for review. |
| `txtpath` | Look up executable paths from the process map. |
| `port_risk` | Classify a listening port. |
| `listener_findings` | Judge a listener using port and program evidence. |
| `wifi_device` | Locate the wireless network interface. |
| `wifi_sec` | Extract the wireless security type. |
| `wifi_sev` | Rate the wireless security type. |
| `wifi_report` | Report wireless security or missing coverage. |
| `net_shares` | Parse mounted shares without credentials. |
| `shares_report` | Report network mounts and related findings. |

### Startup, applications and browsers

| Function | Purpose |
| --- | --- |
| `sig` | Summarize a program signature. |
| `plistprog` | Extract the configured launch program. |
| `chain_writable` | Check whether a non-root user can change a path or its parents. |
| `startup_unusual` | Identify unusual startup locations. |
| `unusual_path` | Detect temporary, shared and hidden paths. |
| `app_login_items` | Find login items and launch files inside applications. |
| `login_item_app` | Identify the containing application. |
| `unusual_login_items` | Combine suspicious login and background paths. |
| `btm_items` | Parse background item registrations across accounts. |
| `btm_report` | Select visible background items and record unusual paths. |
| `crontab_summary` | Summarize schedules without arguments or variable values. |
| `ents` | List directory entry names for startup checks. |
| `pam_modules` | Follow authentication configuration references to external modules. |
| `auth_plugin_finding` | Rate an authorization plugin by signer and writability. |
| `interp_prog` | Recognize an interpreter by program name. |
| `helper_findings` | Rate privileged helpers. |
| `helpers_report` | Report privileged helper checks. |
| `apple_label_judge` | Detect third-party launch items using an Apple label. |
| `temp_program` | Recognize temporary program paths with a translocation exception. |
| `ios_app` | Verify an Apple mobile application signature. |
| `nmh_label` | Identify a native messaging host's browser. |
| `nmh_risk` | Rate the host program location. |
| `forced_ext_ids` | Extract forced browser extension identifiers. |
| `forced_ext_finding` | Judge forced extensions using enrollment state. |
| `forced_ext_note` | Explain the enrollment context. |
| `debug_pids` | Identify processes with debug options outside the audit. |
| `launch_debug_class` | Classify debug addresses in launch arguments. |
| `bind_class` | Classify observed listening addresses. |
| `debug_findings` | Group debug exposure by program. |

### Accounts, credentials, developer tools and trust

| Function | Purpose |
| --- | --- |
| `group_has_others` | Check whether a group includes another non-root account. |
| `home_write_risk` | Explain unsafe home directory write permissions. |
| `hidden_findings` | Rate hidden accounts by administrator status. |
| `pw_policy` | Parse password length and lockout requirements. |
| `pw_report` | Report password policy or a skip. |
| `noncomment` | Select nonblank sudo configuration lines with directive exceptions. |
| `sudo_file` | Read a sudo file and produce evidence and findings. |
| `classify_sudoers` | Classify sudo rules and defaults. |
| `sudoers_findings` | Combine sudo rule judgments with path writability. |
| `sudo_owner_risk` | Check sudo file ownership and permissions. |
| `rc_file_risks` | Identify writable shell startup files. |
| `rc_hits` | Report matched startup pattern names and locations. |
| `rc_pattern_sevs` | Rate matched startup patterns. |
| `has_key` | Search a credential file for a configured pattern. |
| `cred_scan` | Report credential file metadata and pattern matches. |
| `ssh_key_state` | Classify private key passphrase state from header data. |
| `ssh_pub_summary` | Summarize public key size and type. |
| `ssh_cfg` | Parse selected SSH client settings without executing configuration. |
| `kex_general` | Select the first general key exchange setting. |
| `kex_list` | Expand the client list using an isolated configuration. |
| `kex_first` | Classify the client's first key exchange method. |
| `kex_client_report` | Report client key exchange evidence and coverage. |
| `ak_options` | Extract recognized authorized key option names. |
| `keygen_rows` | Parse key summaries into tabular rows. |
| `key_findings` | Judge key type and size. |
| `git_hooks_path` | Extract the Git hooks directory setting. |
| `agent_rows` | Read agent files through the embedded parser. |
| `agent_findings` | Judge agent permissions and command locations. |
| `agent_report` | Produce agent evidence, findings and skips. |
| `trusted_certs` | Extract explicitly trusted certificates. |
| `tcc_report` | Query system and user privacy grants independently. |
