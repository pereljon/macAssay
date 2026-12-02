# Checks for a Mac on several networks: tests

This file holds the test plan for `multi-vlan.md` and its review findings. Results go under `## Results` after the build.

## Test plan

Fixture cases run in `dev/test.sh`, with no root and no network. Each parser takes its command output on stdin, so the cases feed fixture text and need no stub. The `1.6` prefix in case names assumes the next version; the release sets it.

### Change 1: IP forwarding

- V1. `fwd_judge` with both values `0`: no finding line.
- V2. IPv4 `1`, Internet Sharing off: one `MA-NETWORK-006` MEDIUM line that names IPv4.
- V3. IPv6 `1` only, Internet Sharing off: `MA-NETWORK-006` names IPv6.
- V4. IPv4 `1`, Internet Sharing on: no `MA-NETWORK-006` line.
- V5. Forwarding `1`, Internet Sharing off, and the only non-Thunderbolt bridge has `vmenet0` as its only member: `MA-NETWORK-006` is LOW and names VM networking.
- V6. A fixture `--compare` run: an earlier JSON report with `MA-NETWORK-006`, a current one without it: `changes.tsv` lists it as resolved.

### Change 2: bridge interfaces

- W1. Synthetic `ifconfig -a` text shaped like the development Mac's (DR7: no text copied from a real Mac, because the repo is public; addresses from the documentation ranges and made-up MACs such as `02:00:5e:00:00:01`): `bridge_members` prints `bridge0 en2`, `bridge0 en3`, and `bridge0 en4`.
- W2. `hw_ports` on fixture `networksetup` text prints `device port-name` lines, and its output holds no `Ethernet Address` text and no MAC-shaped string. MAC-shaped means matching `([0-9a-f]{1,2}:){5}[0-9a-f]{1,2}`, which also catches unpadded forms such as `2:0:5e:0:0:1` (DR8); every MAC check in this plan uses this pattern.
- W3. The Thunderbolt Bridge with Thunderbolt members only: no `MA-NETWORK-007`.
- W4. A bridge with members `en0` (Ethernet) and `en1` (Wi-Fi): one `MA-NETWORK-007` MEDIUM line that names both.
- W5. A bridge with a member that `networksetup` does not list (`vlan0`): `MA-NETWORK-007`.
- W6. `bridge100` with an Ethernet member, Internet Sharing on: no `MA-NETWORK-007`. The same with Internet Sharing off: `MA-NETWORK-007`.
- W8. `bridge100` with only `vmenet0`: `MA-NETWORK-007` LOW, naming VM networking. `bridge100` with `vmenet0` and `en0`: MEDIUM.
- W7. An interface name with shell text in a fixture `member:` line (`en0;touch PWNED`) prints as data, and no file `PWNED` exists afterward.

### Change 3: interfaces and subnets

- X1. Fixture `ifconfig -a` text with `en0` on `198.51.100.40/24`, `vlan0` (tag 22) on `203.0.113.40/24`, and `en1` on `192.0.2.40/24` and `10.20.30.40/20`: `iface_subnets` prints three lines with the right CIDR subnets, and the `vlan0` line carries tag 22.
- X2. Netmask in hex (`0xffffff00`) and IPv6 `prefixlen 64` both convert to CIDR.
- X3. Loopback, `169.254.x.x`, and `fe80::` addresses are left out, and an interface with no other address does not appear.
- X4. No output line contains an `ether` value, a bridge `id` value, or a MAC-shaped string.
- X9. IPv4 on one subnet plus an IPv6 global, a ULA, and a temporary address on the same interface, and one non-Apple wildcard listener: the table lists the IPv6 prefixes, and no `MA-NETWORK-008` (DR1).
- X10. A `utun` line `inet 100.64.0.5 --> 100.64.0.5 netmask 0xffffffff` prints as point-to-point and does not count as a subnet (DR9).
- X5. Two addresses on one subnet (the development Mac's `en0` and `en1`) count as one subnet: no `MA-NETWORK-008` even with a non-Apple wildcard listener.
- X6. Three subnets and one non-Apple TCP wildcard listener: one `MA-NETWORK-008` INFO line that names the three subnets.
- X7. Three subnets and only Apple listeners on all interfaces: no `MA-NETWORK-008`.
- X8. Three subnets and one non-Apple UDP wildcard listener, no TCP one: `MA-NETWORK-008`.

### Change 4: UDP listeners

- Y1. Fixture `netstat -anv -p udp` text: the parser keeps `*.5353` and `192.0.2.40.161`, and drops `127.0.0.1.*`, connected sockets (a foreign address other than `*.*`), a socket on port `*`, and a socket on port 49152 or above with `portrange.first` at 49152 (DR2).
- Y2. Fixture `lsof -nP -iUDP` text: the same rules, and `->` lines and `*:*` lines are dropped.
- Y3. A non-Apple process on `*.PORT`: one `MA-NETWORK-009` INFO line. An Apple process on `*.PORT`: none. The judgement runs in the main body, below the `MACASSAY_LIB` line, so M1 covers it instead of a fixture.
- Y4. Covered by M1, for the same reason as Y3. Without `netstat` sockets and without the sudo rules, the table note says that it shows only the user's own processes, and a skip is recorded.
- Y5. If B1 adds a rule: `gen_rules` writes `/usr/sbin/lsof -nP -iUDP`, and the rules pass `visudo -c` (fixture F1). S1 and S2 pass for `docs/SUDOERS.md`.

### Change 5: `sig`

- H1. A stub `codesign` prints `Authority=macOS Software Signing` and passes the anchor check only for the exact requirement `anchor apple`: `Apple`.
- H2. The same Authority line, and the anchor check fails: `Team not set`.
- H3. A path that holds the text `Authority=Software Signing` does not read as Apple.
- H4. On a Mac that has it, `remotepairingd` reads as Apple.
- H5. A stub prints `Platform identifier=1` and fails the anchor check: not Apple.
- H6. A file name that holds a newline and `Platform identifier=1`, with a stub that echoes the path as `codesign` does: not Apple.

### Shared

- Z1. `SKIP_IDS`, `GUIDANCE` (remediation text), and `docs/CHECKS.md` have a row for each new ID. The existing ID-coverage tests pass.
- Z2. `bash -n macassay`, `shellcheck macassay` (no new findings against `master`), and the full `dev/test.sh` pass.

### Manual tests

- M1. Quick local run on the development Mac (`--quick --offline --skip-du`): the four new blocks appear in section 7, `bridge0` shows as the Thunderbolt Bridge with no finding, the subnet table shows one IPv4 subnet, `MA-NETWORK-009` leaves out client sockets on `*:*` and ephemeral ports, and the report holds no MAC-shaped string (`grep -Ei '([0-9a-f]{1,2}:){5}[0-9a-f]{1,2}'`).
- M2. Remote run on a vendor-managed Mac with addresses on three VLANs, without the sudo rules: the subnet table shows the three VLAN subnets, forwarding and bridge lines print, and the JSON report holds the new findings. Record how `ifconfig` shows its VLANs, whether `netstat -anv -p udp` lists sockets over SSH, which listeners appear without the sudo rules, and whether `networksetup` port names are in English.
- M3. The two measured side-effect checks in `dev/SKELETON.md` before release: the network check shows no new traffic from the new checks.

## Review findings

Design review of 2026-12-01 (an independent Opus reviewer, on the first draft):

- DR1 IPv6 prefixes make an ordinary dual-stack Mac count as multi-subnet: fixed; `MA-NETWORK-008` counts IPv4 subnets only (X9).
- DR2 UDP client sockets (`*:*`, ephemeral ports) read as listeners; verified with `lsof` and `sysctl`: fixed; they are left out (Y1, Y2).
- DR3 `--compare` matches by ID only (`macassay:1223`, read): fixed by stating the limit in the design; changing compare is out of scope (V6).
- DR4 VM networking (vmnet `bridge100`, forwarding) trips 006 and 007; training knowledge: fixed; VM-only bridges give LOW (V5, W8).
- DR5 `MA-NETWORK-008` leaves out root-owned sharing services without the sudo rules: asked as C1.
- DR6 report `net.inet.ip.check_interface`; verified as 1 here, meaning from training knowledge: fixed; evidence line, no finding.
- DR7 a fixture copied from this Mac would publish EUI-64 and bridge ids in a public repo; Critical: fixed; fixtures are synthetic (W1).
- DR8 the MAC check regex misses unpadded forms; verified: fixed; one pattern for every MAC check.
- DR9 VPN point-to-point addresses: fixed; listed as point-to-point, not counted (X10).
- DR10 the `UP` filter removes almost nothing; verified: fixed; interfaces appear only with a non-link-local address.
- DR11 the report should state the limits (application relays, pf without sudo): fixed; note under the subnet table.
- DR untraced: the `unreadable` sysctl path had no trigger: dropped (old V5). The `UP` filter: replaced (DR10). Prior-art search: asked as C2.
- DR B1 to B3: the reviewer agrees with each recommendation. B3 adds that a probe to the Mac's own address never crosses the switch.

Pre-merge code review of 2026-12-01 (an independent Opus reviewer, on the code before Change 5): no Critical finding; read-only rule, network promise, and least privilege hold.

- CR1 W7's grep ran outside `check`, so its failure did not count: fixed; two checks (testing rules: a failure must fail).
- CR2 X8 repeated X6, and the MA-NETWORK-008 inputs in the main body had no fixture: fixed; `multi_judge` takes the TCP and UDP counts apart, X8 tests UDP alone and both, and two grep checks pin the call and the kdc exclusion. End to end waits for M2.
- CR3 an IPv6 link-local address that may derive from a MAC can reach the UDP or TCP table: dropped; no trigger seen (such sockets were ephemeral or connected), the TCP table already does this, and Requirement 6 covers MAC addresses, which the report never holds.
- CR4 a port named "Thunderbolt Ethernet" counted as a Thunderbolt port: fixed; only `Thunderbolt N` counts (W9). Requirement 2 and a real adapter reach it.
- CR5 README and help text did not say to reinstall the rules after an upgrade that adds a rule: fixed (Change Checklist).
- CR6 the skip label `lsof UDP listeners` names no IDs, so `--compare` can show a not-checked MA-NETWORK-009 as resolved: dropped; the TCP label works the same way, and no requirement names it.
- CR7 a service on TCP and UDP counted twice in MA-NETWORK-008: fixed with CR2; the counts print apart.
- CR8 the CHECKS.md row for MA-NETWORK-007 omits the bridge100 exemption: dropped; no requirement.
- CR untraced: `VERSION 1.5.6+dev` is required by P16; the empty `portrange.first` branch in `udp_keep` stays, because an empty value compared as 0 would drop every socket; the numeric guards in `multi_judge` were removed; the misnamed W1 case is now X11.

## Results

- Fixture suite, 2026-12-01: all cases pass, including the 1.6 V, W, X, and Y cases (Y3 and Y4 by M1). `bash -n` passes. `shellcheck macassay` shows only the three historical findings. The new `dev/test.sh` lines have no finding left after three inline suppressions of verified false positives (SC2034, SC2016, SC1003).
- M1, 2026-12-01, quick run in the agent's shell (no Full Disk Access; the installed sudo rules predate the UDP rule), 23 s, exit 0:
  - Forwarding 0 and 0; `check_interface` 1; `bridge0` listed as the Thunderbolt Bridge with members `en2` to `en4`, no `MA-NETWORK-007`.
  - Subnet table: `en0` and `en1` on one IPv4 subnet; no `MA-NETWORK-008`.
  - UDP table: `netstat` lists no sockets here, and sudo refused the new rule because the installed file predates it, so the table used unprivileged `lsof`, printed the partial note, and recorded the skip `lsof UDP listeners` (Y4). Client sockets were left out.
  - `MA-NETWORK-009` fired 4 times, in Markdown and JSON: Dropbox LAN sync (`*.17500`), a Chrome helper on mDNS (`*.5353`), DDPM (`*.5567`), and `remotepairingd` (`*.3722`). The first three are real non-Apple listeners. `remotepairingd` is Apple's: `sig` reads it as `Team not set` (see `docs/ISSUES.md`, Bugs). `rapportd` read as Apple, with no finding (Y3).
  - The report holds no MAC-shaped string.
- Change 5, 2026-12-01: H1 to H4 pass. A second quick run (exit 0) shows `remotepairingd` in the UDP table as Apple with no finding; `MA-NETWORK-009` now fires for Dropbox, the Chrome helper, and DDPM only.
- E1 fix, 2026-12-01: H5 and H6 pass, and both fail when the old Platform branch is restored in a copy. On a copied Developer ID program named with a newline and `Platform identifier=1`, `sig` from `master` printed `Apple` and the branch printed the Team ID. A quick run took 22.9 s (23 s before) and listed the same 38 Apple programs.
- G1 and G2, 2026-12-01: T1 and T2 pass.
- M2, 2026-12-01, run by this session against a vendor-managed Mac on three VLANs (macOS 10.14) after the user approved G1, with `--quick --offline --skip-du --format md,json`, no sudo rules: exit 0, 41 s, 80 findings, 23 checks skipped.
  - Section 1 prints "Tested macOS version: no", and Limitations lists the skip (G2).
  - Forwarding 0 and 0. `check_interface` is 0 on this host, so it accepts a packet for any of its addresses on any interface.
  - `bridge0` is the Thunderbolt Bridge (members `en2` to `en5`, named "Thunderbolt 1" to "Thunderbolt 4", so `networksetup` names are in English here). No `MA-NETWORK-007`.
  - The VLANs are `vlanN` interfaces: `en0` untagged on one IPv4 subnet (plus an IPv6 ULA /64), and `vlan0` and `vlan1`, each tagged, on two more. The VLAN column shows the tags.
  - `MA-NETWORK-008` fired once, naming the three IPv4 subnets, 46 TCP and 14 UDP listeners, and five sharing services. The JSON report holds it and 14 `MA-NETWORK-009`.
  - `netstat` lists sockets over SSH here, so the UDP table did not use `lsof` and printed no partial note.
  - Gap on 10.14: its `netstat -anv` has a `pid` column but no `process:pid` field, so every TCP and UDP listener shows no process and signer `missing`, and counts as non-Apple. The TCP table on `master` behaves the same. Covered by G2: the report names the version as untested.
  - The report holds no MAC-shaped string.
- M3 check 1 (login records), 2026-12-02, run by the user in their terminal with `script -q /dev/null ./macassay --quick --offline --skip-du -o /tmp/quickoffline`: `last | wc -l` gave 173 before and 173 after. Pass. Every privileged check ran (Limitations lists only the five skips from the options and the TCC location), so the sudo rules were in use. The UDP table took the `netstat` path, so the new `lsof -nP -iUDP` rule was not called.
- M3 check 2 (network), 2026-12-02, run by the user in their terminal: `nettop -P -x -L 240 -s 1` logged a full `./macassay --offline -o /tmp/m3-net.md` run, which started at 00:41 and finished inside the 4-minute log. Pass. The audit's processes with traffic were the `curl` probes (12 processes, at most about 5 KB in) and the one `ssh` probe as `nobody` to 127.0.0.1 (about 3 KB each way); the 13 `nc` probes and the new `ifconfig` and `networksetup` calls show sockets with 0 bytes. `sshd-auth`, `screensharingd`, `rpcsvchost`, and `digest-service` answered the probes. No `softwareupdate`, `brew`, or `syspolicyd` row. `trustd`, which the audit does not start, grew by about 3.4 KB in and 2.6 KB out over the log, as in earlier releases. This matches the earlier releases' result (`fixes-1.5.3-tests.md`, `remote-mode-guide-tests.md`).

Patch review of 2026-12-01 (an independent Sonnet reviewer, on Change 5 and the CR fixes; mutation-tested a copy):

- PR1 no test failed if `anchor apple` became `anchor apple generic`, which also accepts Developer ID: fixed; the H1 stub passes only the exact requirement (design Change 5).
- PR2 H1 to H3 do not assert `-dvv`; only H4 catches it, and only on a Mac with `remotepairingd`: dropped; no requirement.
- PR3 a file name with a newline followed by `Platform identifier=1` makes `sig` report Apple, because `codesign` echoes the path; verified by the reviewer on a copied Developer ID binary. Present before this branch (the Authority branch is not affected, because the anchor check rejects it). Breaks `dev/SKELETON.md` (Text from the audited Mac is data): fixed after E1; the anchor check also confirms `Platform identifier` (H5, H6).
- PR other: Apple's Code Signing Requirement Language guide says `anchor apple` means Apple's own code; real Apple, Developer ID, and Apple Configurator files judged as before.

Pre-merge patch review of 2026-12-01 (an independent Sonnet reviewer, on 07cc17b and 18dbb46): no regression; `sig` returned Apple for 200 Apple paths as before (two exceptions, `cupsd` unreadable in the agent's shell and an ad hoc Automator stub, match the parent commit); no path to a false Apple; base64 cannot break the quoted string; `macos_tested` and the section 1 note behave as designed.

- MR1 a failed remote decode runs an empty or partial script and exits 0, so `--print-sudoers` or `--install-sudoers` can look like success: dropped; no trigger (SSH delivers the argument intact; it needs corrupt data or a missing tool), present before 18dbb46, and the audit path rejects a partial result in `read_bundle`.
