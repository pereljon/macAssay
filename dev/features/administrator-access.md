---
kind: investigation
status: 2026-12-19 agentless direction selected. Elevated actions remain under review. No privilege change implemented.
---

# Administrator access for macAssay

This investigation proposes permission requirements for local, client and remote use. The [sudo rules reference](../../docs/SUDOERS.md) describes the existing mechanism. This document authorizes no installation or change.

**Use agentless access for the current roadmap.** Start with ordinary permissions. Let people review what additional evidence would change their decisions. Defer managed agents and installed helpers.

The first design question is how long access should last. A client may allow a deeper check today without granting continuing access. An unattended audit needs a permission arrangement that already exists on the target.

## What macAssay does today

Reviewed at `3aa8b13` against [the script](../../macassay), [privilege design](sudo-rules.md), [check inventory](../../docs/CHECKS.md) and [current limitations](../../README.md#limits).

- The ordinary audit refuses to run as root. An explicit installer is a separate mode.
- `gen_rules` generates a passwordless list of specific read commands and arguments for one account. The installer writes `/etc/sudoers.d/macassay`. It leaves the main sudoers file alone.
- `priv` checks for that file. If present, it tries the covered commands automatically using `sudo -n -k`. If absent, it records skips. Today a user cannot select a strictly unprivileged run through a dedicated flag.
- A matching rule stays available to programs running under the designated account outside the audit. The list can become stale after account or policy changes.
- `remote_mode` sends the audit over Secure Shell (SSH) without installing the script. An explicit remote rules installation does leave the policy file on that Mac.
- A read permission can expose sensitive text. The current policy permits reading sudo files. The [command table](../../docs/SUDOERS.md#commands) describes those reads. Rule arguments can contain sensitive values. Filtering the report alone cannot narrow what that command returns.

The [November 28 evaluation and later client requirement](../../docs/ISSUES.md#planned) describe a local password-once fallback. It remains a proposal. The project protects against mistakes in its own code and assumes an uncompromised Mac. The recommendations below preserve that scope.

## What other tools do

Published behavior reviewed on 2026-12-19. These are documentation findings. We did not inspect installed helpers, test removal or assess the implementations' security.

| Tool | Published approach | Lesson for macAssay |
| --- | --- | --- |
| [Lynis](https://cisofy.com/faq/does-lynis-need-root-permissions/) | Many tests run as a regular user. Elevated runs broaden coverage. | Demonstrate value before asking for access. Show exactly which results remain unavailable. |
| [Objective-See KnockKnock](https://objective-see.org/products/knockknock.html) | The interface requests Full Disk Access for wider scanning. Its command line supports elevation for additional checks such as other users' scheduled jobs. | Distinguish account boundaries from operating system privacy permissions. |
| [Mac Advanced Compliance Editor (MACE)](https://getmace.com/docs/audit/overview/) | Its full audit uses an administrator-approved helper. Users can choose removal after the audit or continued installation. The helper runs check commands supplied by rules. | Borrow the duration choice. Restrict elevated operations to built-in reads. Never accept executable profile content. |
| [macOS Security Compliance Project (mSCP)](https://pages.nist.gov/macos_security/welcome/quick-guide/) | Its guide shows running generated scripts with sudo for checks and optional fixes. | Adopt the idea of a fresh check after a change. Elevating the entire script conflicts with our current audit boundary. |

[MACE settings](https://getmace.com/docs/reference/settings/) also provides removal controls. A visible way to inspect and revoke access matters as much as the initial prompt.

### Remote management precedents

[Apple Remote Desktop](https://support.apple.com/guide/remote-desktop/set-access-privileges-apdfab787da/3.10/mac/13.6) allows administrators to assign privileges on each client. [Fleet](https://fleetdm.com/guides/scripts) documents remote script capability through enrolled devices and records execution results. Adopt the separation of target permissions and visible activity. Keep general script execution outside the proposed macAssay interface.

The [remote product requirements](../../docs/PRD.md#remote-acceptance-criteria) cover two distinct authorizations. An operator needs permission to manage the target and must select the specific changes. For elevated repairs, the target also needs an approved means to carry them out. An SSH connection or a standing read grant alone cannot satisfy these requirements.

For an attended client visit, a local administrator could authorize a supported action. When nobody is at the target, evaluate prior delegation of specific operations with expiry and revocation. In either case, the remote operator must approve the individual changes. Leave requests pending manual review when the target cannot establish authority.

## Model access per operation

Keep four decisions separate. A security preset or selected workload cannot answer any of them for the user.

| Decision | What the user needs to know | Default on denial |
| --- | --- | --- |
| Audit scope | Which checks apply to this purpose, account and computer? | Continue with selected scope. Mark omitted checks separately from failed ones. |
| Privacy access | Which protected data is unreadable and which app or remote service needs access? | Preserve unknown state. Offer narrower access where feasible or manual verification. |
| Administrator access | Which specific additional reads need approval, for how long and on which Mac? | Continue with available evidence. Disclose partial visibility. |
| Action approval | Which exact change, risk, permission and recovery steps apply now? | Make no change. Continue review. |

Apple distinguishes [administrator privileges and mandatory access controls](https://developer.apple.com/forums/thread/708765). Running as root cannot guarantee access to protected data. [Apple's privacy guidance](https://support.apple.com/en-us/149699) describes the breadth of Full Disk Access and narrower choices where available. [Remote Login](https://support.apple.com/guide/mac-help/allow-a-remote-computer-to-access-your-mac-mchlp1066/mac) has its own remote-user disk access setting.

### Coverage inventory to verify

These groups describe current code paths. A privileged call in the script does not establish the minimum privilege on every supported system. Measure the difference before retaining each grant.

| Evidence | Current path | Proposed minimum |
| --- | --- | --- |
| Screen lock delay, swap, memory pressure | Sections 4 and 1 use ordinary commands. | Standard review. No request for administrator access to personalize these checks. |
| Time Machine dates and privacy database rows | Section 2 and `tcc_report` depend on readable protected data. | Attempt ordinary reads first. Explain inaccessible data. Never promise that elevation resolves it. |
| Listening services, executable paths and debug ports | `lsof` rules supplement ordinary process and socket data. | Show user-visible results with partial coverage. Request wider visibility only for a relevant question. |
| Boot policy, packet filter, device profiles and background tasks | `bputil`, `pfctl`, `profiles` and `sfltool` use specific grants. | Verify each command separately. Return only the facts needed to judge the check. |
| Other accounts' login items, scheduled jobs, shell metadata and key summaries | Extra rules depend on account paths or system folders. | Treat cross-account inspection as a separate choice. Keep it out of a personal review by default. |
| Sudo policy contents | `sudo_file` receives raw policy. | Prefer a narrow assessed result. Omit the check if sensitive input cannot be handled safely. |
| Remediation | The audit provides guidance. | Use ordinary user permissions when sufficient. Require separate authorization for any elevated action. |

## Proposed access choices

| Setting | Proposed behavior | What may persist |
| --- | --- | --- |
| Standard review | Allow a genuine no-elevation run even on a Mac with existing rules. Explain any missing evidence. | No new privilege grant. Pre-existing grants remain in effect outside the audit. |
| One-time local or client review | Default to standard access. Offer specific extra reads with local administrator participation if a safe method proves practical. | No continuing macAssay authorization. Report any unrevoked access explicitly. Normal logs, temporary files and cache activity are acceptable. |
| Recurring assessment | Initiate each session from the operator's Mac. Use existing authorized access. Record an unavailable target as unchecked. | Any schedule and history stay on the operator's Mac. No new grant on the target. |
| Remote review over existing SSH | Use available SSH account permissions. Never forward an administrator password or install access silently. Offer local completion for missing checks. | No new target grant. |
| Selected repair | Confirm individual actions, verify the target, recheck prerequisites and request only the authority each needs. | User-approved configuration changes and an explicit recovery record where appropriate. No reusable approval. |

A recurring grant can support scheduled reads. It cannot authorize repairs. Administrative access on the operator's Mac grants no corresponding authority on a client Mac.

### Example permission request

> **Review services owned by other accounts?**
>
> This scan can see only your processes. Checking other accounts could reveal a service that accepts connections to this Mac. The additional check needs administrator approval.
>
> **Continue with current coverage** · **Review access details**

The details should name the requested reads, duration, data returned and removal method before authorization. Only offer this request when the product can establish limited visibility. Never infer complete visibility merely because the command succeeded.

## Options to investigate

**Keep the portable command.** Preserve existing rules for people who deliberately use them. Do not expand the grant list for convenience. Before changing defaults, design how existing remote jobs retain their intended coverage and how users can opt out explicitly.

### Deferred helper research

A signed Mac application helper remains a future option outside the agentless plan. Apple documents [service registration](https://developer.apple.com/documentation/servicemanagement/smappservice/register%28%29) and [unregistration](https://developer.apple.com/documentation/servicemanagement/smappservice/unregister%28%29). A registered launch daemon can persist across boots after administrator approval. Starting only when needed does not make its authorization temporary.

For continuing access, assess `SMAppService` and a narrow interprocess interface using Apple's XPC framework. Verify the [calling application's code identity](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements) and the user's authority for the operation separately. A signed caller alone does not establish consent. Limit requests to named operations with validated inputs and bounded results. Reject arbitrary command strings, scripts, paths, imported instructions and direct model requests. Include update, revocation and removal behavior in the design.

**Keep one-time access an open engineering question.** MACE establishes a useful experience to evaluate. Its documentation does not establish that automatic cleanup survives a crash. Require an expired session to reject further requests even if a component remains registered. Verify normal completion, cancellation, failure, application termination and reboot before promising removal. Until verified, offer standard access and manual guidance on one-off visits.

### Credential handling

**Avoid general credential caching as the product default.** The [sudo manual](https://manpages.debian.org/bookworm/sudo/sudo.8.en.html) and the reviewed Mac's `sudo(8)` document credential validation and cache bypass. `sudo -v` refreshes credentials subject to local policy. It cannot bind them to macAssay's approved argument list. A mistaken privileged call could succeed under broader account rights. Do not assume a fixed timeout. Evaluate the earlier fallback separately against those risks.

Avoid running the complete audit as root or editing policy automatically for each visit. A failed cleanup could leave standing access. Keep password entry under operating system control. The app, profiles, reports and artificial intelligence (AI) tools must never collect or retain administrator credentials.

## Research before changing privileges

1. Map each existing rule to an affected decision. Identify the minimum evidence that would answer it.
2. Compare standard and authorized coverage on supported Macs with existing arrangements. Include a standard user, an administrator, a second account and SSH.
3. Record the permission context, denial behavior, partial results and side effects. Use synthetic summaries without account names or real reports.
4. Test cancellation, revocation, caller rejection, expired requests and cleanup failures in a separately approved experiment. Verify a later audit cannot reuse a one-time approval.
5. Compare maintenance cost, deployment burden and added coverage. Keep manual guidance where extra access adds little value.

The three pilot checks can progress using ordinary access and explicit unknown states. No helper choice blocks export safety or evidence reliability work. The current [project rules](../../AGENTS.md) restrict privileged checks to exact sudo rules. A different mechanism needs an explicit design decision and updated invariants before implementation. Confirm installation separately with the user, including the impact, duration and undo procedure.

## Decision for client visits

On 2026-12-19 the user prioritized agentless operation. Exclude temporary and persistent helper installation from the initial client workflow. Retain the earlier research for future review. Require a separate decision before considering a managed agent.
