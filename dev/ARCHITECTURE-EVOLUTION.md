# macAssay architecture evolution

This draft maps proposed changes to the current code. The [skeleton](SKELETON.md) describes runtime behavior today. The [code map](CODEMAP.md) locates that behavior and the [roadmap](../docs/ROADMAP.md) sets delivery priorities.

**Keep the standalone audit usable at every step.** Start with one observation that a person can compare against a goal. Expand only after it works locally and over Secure Shell (SSH).

## Starting point

At revision `3aa8b13`, [`macassay`](../macassay) contains collection, judgment and presentation in a single Bash script. It records run facts, findings, skips and Markdown evidence separately. The remote path sends those four files in a fixed bundle. The calling Mac validates and renders the reports.

The current [JSON report](../docs/FORMATS.md) carries findings and skips but omits the evidence text. A five-minute password delay produces no finding under `screen_lock_sev`. A person who requires immediate protection still needs to see that difference.

This gap makes a measured value the first useful addition. Scraping prose would couple the product to wording changes. Inferring a value from a missing finding would hide uncertainty.

## Proposed flow

1. The audit reads the Mac and records observations and coverage. Existing checks still judge the standard findings.
2. A local review compares validated observations with the user's confirmed requirements. It keeps personal differences separate from the audit's severity judgments.
3. Render the primary report for the user's AI agent from selected, validated data. Derive the optional plain-language report and graphical view from the same assessment. Generate instructions separately from trusted project text.
4. The user chooses individual actions. Only a separate change component may request write access.
5. A fresh audit verifies state. The user confirms whether the original symptom improved.

These are responsibilities. The number of programs, language for the graphical application and storage format remain open.

## Migration sequence

These are engineering steps. The [first personalized milestone](../docs/PRD.md#first-review-scope) requires password delay, backup age and performance together. Repeat the transfer and review checks for each before calling that milestone complete.

| Step | Existing code to start from | Smallest proposed change | Verification and failure handling |
| --- | --- | --- | --- |
| Protect evidence | `block`, `sudo_file`, `sudoers_findings`, `render_all` | Remove unsafe source text before writing evidence or finding rows. Check final write failures separately. | Exercise synthetic secrets in reports and decoded bundles. Retain safe observations and findings. Never restore unsafe output as a fallback. |
| Measure one setting | Section 4, `screen_lock_sev`, `skip_row` | Capture password delay independently of the severity decision. Represent off, known delay and unavailable state distinctly. | Compare current thresholds at 300 and 3600 seconds. Preserve standard findings. Keep the ordinary audit usable when a goal lacks evidence. |
| Produce the AI report and advisory file | `render_one`, `out_paths`, `REPORT_NOTICE` | Render the first validated observation and its coverage. Supply separate, versioned advisory text independent of the evidence. | Pass the [standalone and paired tests](../docs/PRD.md#required-early-ai-report). Verify privacy and write errors. Keep manual inspection available. |
| Transfer evidence | `write_bundle`, `read_bundle`, `validate_all`, `render_all` | Test local observations first. Update both ends together when changing the bundle. The operator sends the collector on each run. | Validate the expected version and fields. Reject malformed or unsupported input. Never infer success from missing fields. |
| Compare goals | `accept_rows`, `REPORT_JS` and standard finding rows | Compare typed measurements with preferences outside the standard assessment. Leave accepted risks and historical comparisons independent. | A goal cannot change severity, accept a risk or authorize action. Lost coverage cannot prove resolution. |
| Extend coverage | Sections 1 and 2, `SKIP_IDS`, `limits_lines` | Add backup age, swap and memory pressure. Preserve sample time and context. Explain omissions in a focused assessment. | Test loss of access, invalid dates and single samples. Keep existing comprehensive runs available. |
| Extend the primary report | `render_one`, `out_paths`, `REPORT_NOTICE` | Include all three cases, goals and constraints for local and remote assessments. Compare the optional plain-language output against the same observations when available. | Test each supported format under the [format decisions](../docs/ISSUES.md#decisions). Report any failed export. Manual review remains available. |
| Add the graphical application | The same validated observations, decisions and coverage | Add guided and detailed views over the shared review. Keep independent copies of profiles initially. | Compare the same fixtures in each view. The command still runs without the application. |
| Add controlled changes | Read-only audit as independent verifier | Start with one reversible action behind a distinct permission boundary. Recheck the plan before execution. | Stop on drift or risk to access. Confirm recovery separately. Disable that action if verification is unreliable. Keep manual guidance. |

### One setting through the proposed system

| Observed password delay after display sleep | Standard audit | Personal goal of immediate protection | Allowed next step |
| --- | --- | --- | --- |
| Immediate | No delay finding | Meets goal | Keep the setting. |
| 300 seconds | No delay finding | Differs | Explain the tradeoff and offer guidance. |
| 301 seconds | Low severity | Differs | Show both the finding and personal difference once. |
| Off | Medium severity | Differs | Explain exposure and ask what the person wants. |
| Unreadable | Skip | Unknown | Explain the gap and how to verify it. |

### Proposed observation contract

This draft defines meaning for the [first assessment features](../docs/FEATURES.md#assessment-and-personalization). The first feature design will settle field names, storage and input syntax. A check can succeed without producing a finding.

| Concept | Proposed rule |
| --- | --- |
| Check | Use a descriptive reference independent of report ordering, such as `platform.screen-lock-delay`. Keep the finding ID separate. Define units, allowable values and export eligibility once per check. |
| Subject | Associate each observation with the selected Mac and a machine or account scope. Identify repeated instances when the check can return several. Verify the affected account independently of the connection account. |
| Evidence | Record time, source, transport, coverage and any evidence of management. Use an observed typed value or a reason for absence. Keep identifiers local to the operator. |
| Status | Distinguish observed, unavailable, excluded and inapplicable. Unknown output or an unverified subject produces unavailable. A focused run marks deliberately omitted checks as excluded. |
| Goal | Use a typed comparison such as a maximum delay in seconds. Treat off as a separate state. Store required capabilities such as continued remote access separately from preferences. |
| Result | Compare only reliable observations for the intended subject. Show unknown for unavailable or excluded evidence and does not apply for confirmed inapplicability. Without a goal, show the evidence and standard judgment alone. |

**A looser goal.** A 600-second delay meets a personal maximum of 600 seconds. It still produces a LOW finding under the current rule. A user can accept that risk separately on this Mac. Copying the goal never copies an acceptance.

**A required service.** If the user needs Remote Login, omit a suggestion to disable it. Explain the constraint and review access instead. A portable requirement contains no account name, host key or grant.

**A repeat check.** A saved assessment can support a different explanation. Verification requires a fresh observation from the same subject with adequate coverage. Treat lost or invalid evidence as unknown. Keep the operator's target association separate from self-reported host names and exported data.

Before selecting a file syntax, test immediate protection, 300 seconds, 301 seconds, off, malformed text, a managed setting and a different account. Compare local and remote results. Test a fresh match followed by denied access. Confirm no display timer changes and no implicit approvals.

## Boundaries to preserve

- **Collection.** Keep the [audit invariants](SKELETON.md#key-invariants), including stock macOS tools and Bash 3.2. Any new side effect requires user approval. Keep the script runnable over SSH without installing files on the target.
- **Transfer.** Treat all machine text and imported files as untrusted. Validate shapes and ranges before arithmetic or use in paths. Avoid including fields with no review purpose.
- **Profiles.** Keep reusable intent independent from local observations, account identifiers, exceptions and approvals. Copying a profile creates an independent set of choices. Reserve linked updates for a separate design.
- **Exports.** Existing guidance may contain example commands. Never treat it as authority. Report values cannot supply instructions. An external artificial intelligence (AI) tool controls its own execution behavior.
- **Changes.** Keep the audit's `priv` and `gen_rules` read-only. A future change component requires its own design and review. Neither a profile nor an exported report can authorize a write.

### Administrative access

Treat assessment scope and access level as independent choices. A comprehensive review can attempt every relevant check with the current account and identify blind spots. A focused review may need one extra permission.

The [permissions investigation](features/administrator-access.md) compares temporary, recurring and remote access. Preserve existing installations during evaluation. The first pilot can use current access paths without depending on a new authorization mechanism. Unavailable evidence must remain distinguishable across local and remote runs.

## Remote execution boundary

**Use agentless sessions for both assessment and approved changes.** Build on the current `remote_mode` assessment over SSH. Keep the operator interface, schedules, profiles, reports and recovery records on the operator's Mac. Defer managed agents.

Use an existing authorized connection and stock tools on the target. Do not install a helper, start a persistent service or grant access to enable an operation. When authority is insufficient, explain the missing coverage or provide manual guidance. Preserve existing authorized installations without requiring them.

The current audit creates temporary storage and registers an exit trap. Retain this behavior. Normal logs, temporary files and cache activity fall within the [impact criteria](../docs/PRD.md#low-impact-verification). Keep any future user-selected removal separate from session termination, verification and recovery.

| Responsibility | Proposed boundary |
| --- | --- |
| Operator's Mac | Select an authorized target, show the account and affected scope, evaluate the profile and collect consent. Keep client data separate. |
| Connection | Verify host identity independently of report fields. Reject unexpected identities. Keep credentials, private keys and trust material out of portable profiles and reports. |
| Target Mac | Enforce permissions for the selected operation and affected account. Reject stale state, unauthorized users and unsafe dependencies even if the operator's interface missed them. |
| Audit | Accept observations as untrusted data. Keep the existing transport read-only. A later repair request requires a distinct interface and authorization. |
| Outcome | Track the decision, execution response and latest verified state separately. Store only necessary status information with a defined retention policy. |

### Connection failure

Before dispatch, an unavailable target means nothing ran. After dispatch, a missing acknowledgement leaves an unknown outcome. Stop dependent actions. Reconnect to the same verified Mac and inspect state. Do not retry a write automatically. If a new action is needed, obtain fresh approval.

For the first remote trial, exclude changes to login, networking, permissions or anything needed for recovery. Evaluate a user-level operation before an elevated one. Only offer an elevated repair when the target can enforce the [remote acceptance criteria](../docs/PRD.md#remote-acceptance-criteria) without installing software or expanding standing access.

## Maintaining the documentation

| When a change lands | Update in the same change |
| --- | --- |
| Collection, judgment or rendering moves | Adjust [code map](CODEMAP.md) entries and search anchors. Revise the [skeleton](SKELETON.md) where execution order, data flow or invariants change. |
| A check or published interface changes | Update [checks](../docs/CHECKS.md) or [formats](../docs/FORMATS.md), affected help and fixtures. Verify local and remote consumers. |
| A separate application or component appears | Map its entry points, data ownership and tests. Describe the implemented boundary in the skeleton. Add an implementation reference when configuration outgrows the README. |
| A proposal changes or ships | Record the reason and test results in its feature documents. Update [issues](../docs/ISSUES.md) and retire obsolete roadmap assumptions. |

Keep projected functionality out of the current code map and skeleton. Use the [first privacy change](features/ssh-report-privacy.md) to practice these updates without reorganizing the script.
