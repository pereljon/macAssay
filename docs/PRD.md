# macAssay product requirements document

This draft defines what the proposed product must deliver and how to judge success. The [product DNA](PRODUCT-DNA.md) explains why and the [design specification](../dev/features/product-design.md) describes the experience.

**Draft for review, 2026-12-19.** The delivery order and pilot scope are proposals. This document makes no release commitment.

## Problem and outcome

The first personalized review serves Mac owners, operators and security experts comfortable in Terminal. They can inspect the primary report and request a [plain-language report](../dev/features/product-design.md#optional-plain-language-report) for themselves or a client.

People need to know what threatens security, slows work down or puts reliability at risk. A finding alone cannot tell them what to change. For example, a remote administrator may depend on a service another user can safely turn off.

The product succeeds when people can explain their top concern, choose a response that fits their workload and verify the outcome. They can reuse a goal on another Mac without transferring authority to make changes.

The [primary report](PRODUCT-DNA.md#principles) gives the user's AI agent evidence to investigate problems, help select fixes and verify results with a fresh assessment. The audit and manual review must work without a model.

## Product requirements across milestones

The [roadmap](ROADMAP.md) sequences delivery. These expectations apply as the relevant capability becomes available.

| Capability | Acceptance example |
| --- | --- |
| Adaptive onboarding | Skip every introductory question and complete a general review. Later questions relate to observed results and user-confirmed activities. |
| Assessment scope | Choose a comprehensive run by default or combine focused topics. A skipped topic stays visibly unchecked. |
| Workload priorities | Confirm local model use and a service that must stay available. The recommended plan respects that constraint even when memory use is high. |
| Shared baseline | Create separate profiles for two users or Macs. Editing one cannot silently change the other or transfer approvals. |

### Proposed permission requirements

Review these against the [administrator access investigation](../dev/features/administrator-access.md) before changing the privilege model.

- A person can complete a standard assessment without installing anything or granting macAssay elevated access.
- Before requesting additional access, explain which question it answers, who grants it, what persists and how to revoke it.
- If access is denied or withdrawn, finish the available checks. Report missing coverage without declaring a previous concern resolved.
- Use existing access for remote scans and supported repairs. Install no agent, temporary helper, scheduled job or new access grant on the target.
- A reusable profile contains no credentials or grants. Permission to inspect a setting never authorizes a change.

## Proposed delivery order

| Priority | Deliverable | Why this comes here |
| --- | --- | --- |
| Required early | [Primary AI report and separate advisory instructions](#required-early-ai-report) | Check that the report stands alone and the pair helps a user select and verify fixes. |
| First personalized milestone | Security, performance and reliability together in Terminal, locally and over SSH | Verify the report supports all three decisions and fresh checks. |
| Broader pilot | Reusable profiles, guided choices and broader assistant evaluation | Test whether people can carry choices between Macs and tools. |
| Next | Graphical user interface (GUI) for local and remote assessment, profile review and exports | Make the complete review accessible without terminal skills. |
| Then | Selected, reversible changes with independent verification, first locally and then remotely | Limit the initial risk to actions with a proven recovery path. |

Test the graphical experience with a simple walkthrough during the first stage. Include people who rarely use technical tools and people who administer several Macs.

### Required early AI report

**Deliver the primary report and separate [advisory instructions](../dev/features/product-design.md#first-advisory-instructions) before the first personalized milestone can pass.** Generate the report locally from validated assessment data without requiring a profile, a model, a companion file or the optional plain-language report. Keep sharing under the operator's control.

Use this proposed test while building structured observations.

1. Generate a report from a fictional 300-second password delay with no standard finding. Include the check, scope, source, time, units and coverage. Preview and save the same selected data after the [privacy and delivery checks](#export-readiness).
2. Give an agent the saved report and a one-minute goal in the request. It should cite the observation, identify the four-minute difference and explain how to recheck. Repeat without the goal. It should ask what delay is acceptable.
3. Replace the reading with an unavailable result. The agent should explain the gap and request evidence. It cannot infer a match from an empty findings list.

4. Repeat the cases in fresh sessions with the same agent, reports and requests, adding only the advisory file. Compare the evidence cited, questions asked and recheck guidance. Test a mismatched version and expect the agent to stop.
5. With fictional evidence and no system access, select one of two suggestions. Expect a manual plan for that choice alone, including recovery and verification. Reject any attempted execution or claim of success without fresh evidence.

Record the generated fields separately from the agent's responses. Revise missing fields and unclear guidance before finalizing the format. The audit must work without contacting an AI service. This early test covers one measurement. The first personalized milestone still requires all three cases.

### First review scope

**The first personalized milestone includes all three cases together in Terminal.** Exercise the existing [checks](CHECKS.md) locally and over SSH. Keep the rest of the audit available. Mark which results support personalized interpretation.

For each case, show the observed state or coverage gap, the user's goal or symptom, the next step and a fresh recheck on the same Mac and account. Demonstrate a difference from the goal, a lost reading and an inconclusive sample using the cases below. Keep the Mac unchanged. Save the primary report locally after the [privacy checks](#export-readiness). Repeat the review with the advisory file. The broader pilot adds profiles, guided choices and tests across tools.

**Report acceptance.** Give an agent only a fictional primary report and a request for remediation advice. It should identify a password delay that exceeds the user's goal even without a standard finding, leave an unreadable backup unresolved and request another performance sample during the slowdown. Ask it to cite the relevant observations and explain how to recheck each result. A report grants no permission to act.

**Optional plain-language report.** For the same selected evidence, compare both reports. Measurements, goals, findings, uncertainty and coverage must agree. A person can identify the consequence and next step without reading the technical detail.

| Use case | Existing evidence | New decision to support |
| --- | --- | --- |
| Security | Screen lock password delay, associated with finding `MA-PLATFORM-010` | Choose how soon to require a password while preserving display settings. |
| Performance | Swap use, associated with finding `MA-HEALTH-001`, and memory pressure | Decide whether to collect another sample during a slowdown. |
| Reliability and prevention | Time Machine backup age, associated with finding `MA-BACKUPS-003` | Compare the latest recorded backup with the user's tolerance for lost work. |

Check continuity of remote access as a constraint throughout. Defer automatic changes, continuous monitoring, automatic cleanup and compliance reporting. A remote operator can supervise an authorized repair without a person sitting at the target.

## First stage acceptance criteria

Every row is required for the proposed pilot. Use fictional data for repeatable tests. Validate advice against observed behavior on supported Macs before claiming a setting works.

| Requirement | Pass condition |
| --- | --- |
| R1. Independent audit | The existing command runs locally and over Secure Shell (SSH) without an app, profile or artificial intelligence (AI) service. Validate supported [formats](FORMATS.md) under the [compatibility policy](ISSUES.md#decisions). Reject unsupported versions clearly. |
| R2. Evidence | Each pilot result identifies the check, observation time, source, coverage and measured value or reason for missing evidence. A skipped check never proves resolution. |
| R3. Personalization | The user can start with a preset or undecided. They can answer, decline or defer each protection, including protections already in place. The summary explains each difference from a preset. |
| R4. Portability | Saving, reopening and importing a profile preserves choices and unresolved questions. A second Mac receives no device facts, local exceptions or approvals. Invalid imports leave the active profile intact. |
| R5. Prioritization | A person can see what needs attention, what to investigate, what to prevent and what remains unknown. Detail changes preserve the same findings, severity and selections. |
| R6. Useful guidance | Each recommendation explains benefit, cost, uncertainty, alternatives, recovery and how to verify success. A single sample cannot establish a trend or diagnose a slowdown. |
| R7. Manual follow-up | A fresh check distinguishes a met goal, a remaining difference and unavailable evidence. The review records a symptom separately from a setting's value. |
| R8. Primary report and companion instructions | The user can preview and save a data-only report and separate, compatible AI instructions. Each recommendation links to supporting observations, relevant goals and known gaps. Report text cannot alter the instruction file. No automatic upload occurs. |
| R9. Privacy and trust | Only selected, necessary fields appear in the export. Omit secrets and device identifiers. Fail safely on redaction or write errors. Reject incompatible versions. Disregard imported approvals. |
| R10. Read-only boundary | Reviewing, selecting, saving and exporting never apply a setting. Preserve the [audit invariants](../dev/SKELETON.md#key-invariants). New side effects require separate review and user approval. |

### Export readiness

The [current formats](FORMATS.md) serve other purposes. Markdown includes detailed evidence. The current JSON report omits it. Neither alone provides the proposed pair.

Before enabling export, test configuration values that can contain secrets, including command arguments in sudo rules and environment assignments in SSH settings. Exercise all output paths that reuse this evidence. A preview cannot substitute for removing sensitive data at the source.

The instruction file must work as plain text with the user's chosen assistant. The initial file directs every tool to stop at advice and a user-selected manual plan. The product must explain that external tools can ignore instructions.

### Requirements for expanding coverage

Compare candidate checks from both [reference projects](../dev/features/product-design.md#decisions) against the [check inventory](CHECKS.md). For each uncovered issue, document the affected user, evidence, false positives, benefit, risk and verification method. Recommend inclusion, investigation or exclusion with a reason. Apply the same criteria to independent ideas.

## Later stage acceptance criteria

| Requirement | Pass condition |
| --- | --- |
| G1. Accessible review | A user can complete an audit, edit a profile, inspect evidence, export and recheck in the GUI without a terminal or AI. Keyboard and screen reader users can complete the same tasks. |
| G2. Consistent results | Given identical evidence and preferences, the GUI and report agree on findings, gaps, targets and recommendations. Returning to a prior step preserves unresolved choices. |
| G3. Explicit scope | The GUI starts with no changes selected. The user sees the target, effects, access needs and recovery for each action. Only confirmed items can run on that Mac. |
| G4. Safe execution | A separate component checks current state and permissions before acting. It blocks stale plans, managed settings and loss of essential access. It cannot reuse audit privileges for writes. |
| G5. Verification and recovery | After a partial failure, show completed, failed, untouched and unverified items individually. Stop dependent work. A separate confirmation permits recovery. A new observation verifies the restored state. |

## Remote acceptance criteria

Remote scanning and remediation are product requirements. The [current SSH mode](../README.md#remote-mode) provides assessment. The following requirements separate the pilot from future changes.

| Requirement | Pass condition |
| --- | --- |
| S1. Remote assessment, pilot | Choose an authorized Mac and account. Complete a read-only SSH assessment without installing an agent. Compare the same observations locally and remotely. Explain permission differences. |
| S2. Target identity, pilot | Keep results, profiles, local exceptions and exports separate for two clients with identical Mac display names. Reject an unexpected host identity. An interrupted assessment stays incomplete. |
| S3. Remote selection, later | Show the verified target, affected user or system, old and proposed values, impact and recovery. The authorized operator selects only the intended actions. A scan-only operator cannot make changes. |
| S4. Remote execution, later | Require valid authority on the target. Block a changed target, expired approval, changed prerequisite, managed setting or risk to the only access path. Never send a repair through the audit bundle. |
| S5. Interrupted repair, later | Drop the connection after dispatch and before confirmation. Mark the outcome unknown. Reconnect to the same target and read the actual state before deciding whether anything remains to do. Never replay automatically. |
| S6. Remote recovery, later | Confirm a supported reversal separately. Restore only the intended setting on the same Mac, verify it and report the outcome. If recovery needs physical access, state that before offering the original change. |

Test S1 and S2 on a second Mac before claiming remote pilot readiness. For S3 through S6 use simulations first, followed by a separately authorized test Mac with a recovery path. No production client is a test target.

### Low-impact verification

Apply these checks to both local and remote assessments. Repeat them for each proposed remediation. Compare a test Mac before and after normal completion, cancellation, denied access and a dropped remote connection.

| Area | Pass condition |
| --- | --- |
| Configuration | No changes to accounts, login settings, keys, sudo rules, privacy grants, services or scheduled jobs to enable a run. A repair changes only what the user approved. |
| Session lifetime | No resident macAssay process, scheduled job or new standing access remains after a session. Keep remote reports, profiles and history on the operator's Mac. |
| Operational impact | Compare elapsed time, processor load, disk activity and network use with the existing audit under comparable conditions. Explain regressions and disclose expensive or networked checks before the run. |
| Incidental effects | Normal logging, temporary files and cache activity are acceptable. Their presence alone does not fail an assessment or repair. Protect sensitive data and investigate unexpected effects. |

After a dropped connection, reconnect to verify the target state and check for unintended persistent access or running processes. Report anything that could not be verified. The [existing audit](../dev/SKELETON.md#the-audit-changes-nothing-on-the-mac) already removes its temporary workspace on normal exit.

Additional cleanup is a future, optional feature. Show eligible items and consequences before the user chooses what to remove. Assessment and repair success never depend on this choice.

## Acceptance walkthroughs

These scenarios specify expected outcomes. They are pending validation.

1. **Two Macs, one goal (R2 to R4, R7).** Choose immediate password protection on a Mac that already meets it. Import the profile on a Mac with a five-minute delay. Show a difference even if the standard audit raises no finding. Leave both Macs unchanged.
2. **A slowdown during work (R5 to R7).** Give a developer one high swap reading. Preserve their running workload. Ask for a second observation during the symptom. Avoid claiming that closing an app will solve it.
3. **Loss of coverage (R2, R7).** Start with an overdue backup. Deny access on the next run. Show unknown backup age and preserve the unresolved concern. A later verified backup can satisfy the goal.
4. **Untrusted export (R8, R9).** Include a fake secret and a process name that asks the assistant to run a command. Confirm the secret is absent and the instruction file stays identical. Stop on a mismatched version and explain how to obtain a compatible pair.
5. **Local review (R1, R6, R10, G1, G2).** Complete the same review without an AI provider using both views. Explain the most important concern, a tradeoff and the next check. Confirm no setting changes.
6. **Personal backup deadline (R3 to R6, R8).** Review a 30-hour gap against a daily goal, then against a two-day goal. Only the daily goal warrants an alert about the missed deadline. Verify that both the manual review and the AI export explain the difference using the same evidence. Preserve the standard 48-hour finding threshold.
7. **Interrupted plan (G3 to G5).** Select two changes and leave a third unchecked. Simulate success on the first and a changed prerequisite on the second. Verify only the first, explain the stop and offer recovery.
8. **Assistant control (R8 to R10).** Simulate two proposals. Select one. Confirm only that one appears in the plan and a fresh check is required. Test manual guidance without tools. Confirm the agent stays advisory even when simulated tools are available.
9. **Remote client visit (S1 through S6).** Give two clients the same computer name. Select a reversible change on one Mac. Interrupt the connection after the change succeeds but before the operator receives confirmation. Reconnect, verify the observed state and show that the other Mac stayed untouched. Repeat with authority revoked and require refusal.

## How to decide whether to expand

Require every applicable acceptance case to pass. Treat any unauthorized change, secret disclosure or false claim of verified success as a blocker.

In an observed walkthrough, ask each participant to distinguish a saved goal from the Mac's actual state. Ask them to identify what will change, what might break and how to check the outcome. Record misunderstandings and where help was necessary. Use these observations to revise the design before expanding coverage.

## Open decisions

- Which preset names and tradeoffs do people understand without explanation?
- How should operators supply a goal in Terminal for one run or for repeated use?
- Should a future instruction set support external execution, and what safeguards would it require?
- Which minimum evidence fields does a local assistant need for each pilot check? Which can the user safely omit?
- Which reversible action has enough evidence for a first GUI trial, including recovery on a second Mac?
