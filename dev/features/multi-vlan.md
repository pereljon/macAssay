---
kind: feature
lifecycle: shipped
status: drafted 2026-12-01 from network-manager's suggestion, approved for design by the user (A1, 2026-12-01); design reviewed and decisions B1 to B4, C1, C2 made 2026-12-01; merged 2026-12-01 (a2cca42); M2 and M3 pass; shipped in v1.6.0 (2026-12-02)
---

# Checks for a Mac on several networks

This doc is the plan of record for four network checks that matter on a Mac with addresses on several subnets or VLANs: IP forwarding, bridge interfaces, the subnets that each listener on all interfaces is reachable from, and UDP listeners. Test cases and review findings live in `multi-vlan-tests.md`.

Investigated against macOS 27.2.1 (Darwin 27.2.0, arm64) and `macassay` 1.5.6 at commit `76ef8dd`, on the development Mac, in the agent's shell (no terminal, no Full Disk Access).

## Goal

A report on a Mac with interfaces on several VLANs says whether the Mac can pass traffic between those networks, and which services each network can reach. The findings are in the JSON report, so `--compare` shows the change after a lockdown. The first real use is a vendor-managed Mac with addresses on three VLANs, audited in remote mode without the sudo rules.

## Requirements

1. Report IP forwarding for IPv4 and IPv6, and give a finding when forwarding is on. Source: the user's approval (A1) of network-manager's suggestion, 2026-12-01; register idea I035 (`dev/prior-art-ideas.md`, from macharden).
2. Report each bridge interface and its members, and give a finding when a bridge joins interfaces other than the Thunderbolt ports. Source: A1.
3. List each interface that has an address with its IPv4 and IPv6 subnets and its VLAN tag, and give a finding when the Mac has addresses on more than one IPv4 subnet while a non-Apple listener is on all interfaces. Source: A1; design review DR1 (IPv6 prefixes).
4. List UDP listeners on non-loopback addresses, with the same signer and wildcard judgement as TCP. Source: A1.
5. Keep the read-only rule, the network promise, and the side effect list in `dev/SKELETON.md` unchanged, unless the user approves a change. Source: `AGENTS.md` (Read-only).
6. Never put a MAC address in the report. Source: `../AGENTS.md` (Security, real hardware identifiers); `AGENTS.md` (No secrets).
7. Stock tools under `/bin/bash` 3.2 only, and every check works in remote mode without the sudo rules. Source: `AGENTS.md` (Stock macOS only); the first planned run, on a vendor-managed Mac without the sudo rules (network-manager, 2026-12-01).

## Prior art

The project's prior-art register (`dev/prior-art.md`, `dev/prior-art-ideas.md`) lists IP forwarding (I035) and promiscuous interfaces (I061), both from macharden, with no code to reuse beyond the `sysctl` call. No tracked project checks bridges, subnets per listener, or UDP listeners on macOS. No new search was run for this design; the register counts as the search (decision C2).

## Facts checked on the development Mac

- `sysctl net.inet.ip.forwarding net.inet6.ip6.forwarding` runs without root and prints `name: 0` for each.
- `ifconfig -a` runs without root. Every Mac with Thunderbolt ports has `bridge0`, the Thunderbolt Bridge, with members such as `en2`, `en3`, and `en4`. Its `member:` lines name each member.
- `networksetup -listallhardwareports` runs without root and maps each device to its hardware port name: `Thunderbolt 1` for `en2`, `Thunderbolt Bridge` for `bridge0`, `Ethernet` and `Wi-Fi` for the others. Its output holds MAC addresses (`Ethernet Address:`), so the audit keeps only the `Hardware Port:` and `Device:` lines.
- `netstat -rn` runs in the agent's shell, unlike `netstat -an`. This Mac has two default routes, through `en0` (Ethernet) and `en1` (Wi-Fi), with the same gateway, which is normal.
- `netstat -anv -p udp` lists no sockets in the agent's shell, as the open bug in `docs/ISSUES.md` describes for TCP. The audit already collects it as `NET_U` (`macassay:1815`). Unprivileged `lsof -nP -iUDP` lists only the user's own processes.

- `ifconfig -a` marks nearly every interface `UP`, including ones with `status: inactive` (design review DR10).
- `sysctl net.inet.ip.portrange.first` is `49152`. `lsof -nP -iUDP` lists Chrome on `*:5353`, Dropbox on `*:17500`, many sockets on ports at or above 49152, and several `*:*` sockets. UDP has no listen state, so an unconnected client socket looks like a listener (DR2).
- `sysctl net.inet.ip.check_interface` is `1`.
- The repo is public, and `ifconfig -a` with the `ether` lines removed still holds EUI-64 link-local addresses and bridge `id` lines, which derive from MAC addresses (DR7).

Not checked: how `ifconfig` prints a VLAN interface. From training knowledge, a `vlanN` interface prints `vlan: TAG parent interface: DEV`. The first target Mac may use VLAN interfaces or one port per VLAN; its first run checks this.

## Change 1: IP forwarding

Section 7 (Network exposure) reads both forwarding values and `net.inet.ip.check_interface`, and prints one line for each. From training knowledge, `check_interface` 1 makes the Mac drop a packet that arrives on one interface for an address on another; 0 accepts it (DR6). It gives no finding.

- `MA-NETWORK-006` MEDIUM: IPv4 or IPv6 forwarding is on while Internet Sharing is off. The Mac routes traffic between its networks.
- When Internet Sharing is on, forwarding is expected, and `MA-SHARING-010` already reports it. The forwarding line still prints, with no new finding.
- When a VM network bridge is the only bridge with non-Thunderbolt members (see Change 2), forwarding is expected for the VM, and `MA-NETWORK-006` is LOW instead of MEDIUM, with the text naming VM networking (DR4).

## Change 2: bridge interfaces

`bridge_members` parses `ifconfig -a` into `bridge member` lines. `hw_ports` parses `networksetup -listallhardwareports` into `device port-name` lines and drops every other line.

- The report lists each bridge with its members and each member's hardware port name.
- `MA-NETWORK-007` MEDIUM: a bridge has a member whose hardware port name is not `Thunderbolt N` (a number). A Thunderbolt Ethernet adapter is a network port and counts as not Thunderbolt (code review CR4). The Mac joins two networks at layer 2.
- Internet Sharing creates `bridge100`. When Internet Sharing is on, `bridge100` gives no new finding, because `MA-SHARING-010` covers it.
- A member that `networksetup` does not list, such as a VLAN interface, counts as not Thunderbolt.
- A bridge whose members are all `vmenetN` interfaces is VM networking, which UTM, Docker Desktop, and Parallels create through Apple's vmnet framework (training knowledge, DR4). It gives `MA-NETWORK-007` LOW, with the text naming VM networking. A bridge that mixes `vmenetN` with a physical or VLAN member stays MEDIUM.
- Assumption, not verified: `networksetup` prints hardware port names in English on every system language. M2 and the review of a non-English Mac would show otherwise.

## Change 3: interfaces and subnets

`iface_subnets` parses `ifconfig -a` into one line per address: interface, family, subnet in CIDR form, and VLAN tag when present. It skips loopback and link-local (`169.254/16`, `fe80::/10`) addresses, so an interface without another address does not appear; the `UP` flag is not used (DR10). A point-to-point address (`inet A --> B`, as on a VPN `utun` interface) prints with the type `point-to-point` (DR9). It prints no `ether` line and no bridge `id` line.

- The report lists the lines as a table in section 7, before the listener table.
- `MA-NETWORK-008` INFO: the Mac has addresses on two or more IPv4 subnets, not counting point-to-point addresses, and at least one non-Apple listener is on all interfaces (the `MA-NETWORK-002` condition, for TCP or UDP). The finding names the subnets, and counts TCP and UDP listeners apart, so a service on both is not one number (CR7). A listener on all interfaces is reachable from each subnet unless the firewall blocks it. IPv6 subnets are listed but not counted, because one interface on an IPv6 network has several prefixes (DR1). The sharing services that section 6 reports as listening also count (decision C1).
- The HTTP probe stays as it is: one GET per listener, on the default-route address. The listener table gains no column. A wildcard address already means every subnet in the new table.
- A note under the table states two limits (DR11). Forwarding off does not rule out a relay at the application layer, such as a proxy or a vendor service. pf NAT and filter rules are read only with the sudo rules, and only the first 30 filter rules.

## Change 4: UDP listeners

The UDP table follows the TCP listener table, with the same columns except the HTTP column.

- The source is `NET_U` when `netstat` lists sockets, else `lsof -nP -iUDP` (through the sudo rule that decision B1 adds). Only unconnected sockets on non-loopback addresses count. A socket bound to `*:*` or to a port at or above `net.inet.ip.portrange.first` is a client socket and is left out (DR2).
- `MA-NETWORK-009` INFO: a non-Apple UDP listener is on all interfaces, as `MA-NETWORK-002` is for TCP.
- No probe is sent to a UDP listener.
- Without the sudo rules and without `netstat`, the table notes that it shows only the user's own processes, and records a skip.

## Change 5: `sig` and Apple code outside the platform

Approved by the user on 2026-12-01 (D1), after M1 showed a false `MA-NETWORK-009` for Apple's `remotepairingd`.

- Cause, verified: `sig` ran `codesign -dv`, which prints no `Authority=` line, so its `Authority=Software Signing` test never matched. Apple code under `/Library/Apple` has no `Platform identifier` and no Team ID, so it read as `Team not set`. `codesign -dvv` prints `Authority=macOS Software Signing` for it.
- Change: `sig` runs `codesign -dvv`. A whole line `Authority=Software Signing` or `Authority=macOS Software Signing` reads as Apple only when `codesign --verify --ignore-resources -R='anchor apple'` also passes. Anyone can make a self-signed certificate with that name; the anchor check verifies the chain to Apple's root. `--ignore-resources` is needed for the same reason as in `ios_app`: these bundles fail a plain verify.
- The same anchor check confirms a `Platform identifier=` line (decision E1, 2026-12-01, `ok`; found by patch review PR3). `codesign` echoes the path in its `Executable=` line, so a file name with a newline followed by `Platform identifier=1` used to read as Apple. Rejected: fixing it in a later branch.
- The anchor check runs only for code that has one of these two lines; other programs take no extra time. A quick run on the development Mac took 22.9 s before and after, and listed the same 38 Apple programs.
- The fix applies to every `sig` caller, including `MA-NETWORK-002` and the persistence checks.

## Change 6: remote mode sends the script compressed

Approved by the user on 2026-12-01 (G1, `ok`), after the first remote run against a macOS 10.14 Mac failed with "Connection reset by peer" and exit 255.

- Cause, verified: macOS 10.14 caps a command's arguments at 256 KiB (`kern.argmax` 262144 on the macOS 10.14 test Mac). Remote mode sends the script as one base64 string inside the SSH command. This branch's script made that string 265,681 bytes; `master` sends 249,656. Current macOS allows 1 MiB.
- Change: `remote_mode` sends `gzip -9` output as base64 (88,952 bytes), and the remote command decodes it with `base64 -D | gunzip`. Both tools ship with macOS 10.14 (checked on the test Mac). Nothing is copied to the remote disk.
- The 2026-11-27 decision in `remote-mode-guide.md` rejected compression for a password prompt. This change has a different reason and keeps key-only sign-in.

## Change 7: untested macOS versions are named

Approved by the user on 2026-12-01 (G2, `ok`). Rejected: supporting macOS 10.14, which needs replacements for `plutil -extract … raw` (missing on 10.14) and a review of every tool's output on old systems.

- `macos_tested` succeeds for macOS 26 or later, the versions the audit has run on. On an older Mac, section 1 prints "Tested macOS version: no", and Limitations lists the skip `macOS version` with the reason.

## Comparing reports

`--compare` matches findings by ID only (`macassay:1223`, DR3). `MA-NETWORK-006` and `MA-NETWORK-007` describe one state of the Mac, so a lockdown shows them as resolved. `MA-NETWORK-008` and `MA-NETWORK-009` show as resolved only when no instance remains; closing one of several listeners shows no change. The evidence tables show the difference. Changing how `--compare` matches is out of scope.

## Left out

- Routes: network-manager suggested a `netstat -rn` block. Two default routes are normal (see Facts), and a route by itself does not move traffic between networks; forwarding does. Decision B2 leaves them out.
- Application firewall state and stealth mode: already checked (`macassay:1721`).
- More HTTP probes, one per subnet: left out by decision B3. A probe from the Mac to its own address never crosses the switch or a VLAN filter (training knowledge, DR B3), so it cannot show what a VLAN reaches. That test runs from a device on each VLAN.
- Static routes through a gateway: considered under B2. Plain `netstat -rn` prints MAC addresses in its gateway column (verified), which Requirement 6 forbids.

## Side effects and privileges

The new checks read `sysctl`, `ifconfig`, and `networksetup`, which change nothing and send no traffic. Decision B1 adds one read-only sudo rule, so a Mac needs the rules installed again to use it. No side effect changes.

## Decisions

Decided by the user on 2026-12-01 ("approved", accepting each recommendation; conviction `ok`), after the design review:

- B1 (2026-12-01, `ok`): add the sudo rule `/usr/sbin/lsof -nP -iUDP`. UDP listeners come from `NET_U` when `netstat` lists sockets, else from this rule, else from unprivileged `lsof` with a note. Rejected: no new rule, which misses root-owned UDP services where `netstat` is restricted.
- B2 (2026-12-01, `ok`): no routes block. Rejected: a capped `netstat -rn` block, which prints MAC addresses in its gateway column.
- B3 (2026-12-01, `ok`): keep one HTTP GET per listener. Rejected: one GET per subnet, which adds traffic and cannot show what a VLAN reaches.
- B4 (2026-12-01, `ok`): the revised test plan is approved.
- C1 (2026-12-01, `ok`): the sharing services that section 6 reports as listening count toward `MA-NETWORK-008`. Rejected: non-Apple listeners only, which misses SSH and Screen Sharing without the sudo rules.
- C2 (2026-12-01, `ok`): the prior-art register counts as the search. Rejected: a new search.
