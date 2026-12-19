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
3. The report and graphical application present the same review. A separate export offers selected data and a compatible instruction file.
4. The user chooses individual actions. Only a separate change component may request write access.
5. A fresh audit verifies state. The user confirms whether the original symptom improved.

These are responsibilities. The number of programs, language for the graphical application and storage format remain open.

## Migration sequence

| Step | Existing code to start from | Smallest proposed change | Compatibility proof and fallback |
| --- | --- | --- | --- |
| Protect evidence | `block`, `sudo_file`, `sudoers_findings`, `render_all` | Remove unsafe source text before writing evidence or finding rows. Check final write failures separately. | Exercise synthetic secrets in reports and decoded bundles. Retain safe observations and findings. Never restore unsafe output as a fallback. |
| Measure one setting | Section 4, `screen_lock_sev`, `skip_row` | Capture password delay independently of the severity decision. Represent off, known delay and unavailable state distinctly. | Compare current thresholds at 300 and 3600 seconds. Preserve standard findings. Keep legacy reports available if personalization lacks evidence. |
| Transfer evidence | `write_bundle`, `read_bundle`, `validate_all`, `render_all` | First test a local representation. Specify and validate a separate version before transferring additional fields over SSH. | Keep the original bundle intact. Reject malformed input. Mark unavailable evidence explicitly for older input. Never infer success from missing fields. |
| Compare goals | `accept_rows`, `REPORT_JS` and standard finding rows | Compare typed measurements with preferences outside the standard assessment. Leave accepted risks and historical comparisons independent. | An older report still compares by finding identifier. A new personal goal changes neither the original finding nor its severity. |
| Extend coverage | Sections 1 and 2, `SKIP_IDS`, `limits_lines` | Add backup age, swap and memory pressure. Preserve sample time and context. Explain omissions in a focused assessment. | Test loss of access, invalid dates and single samples. Keep existing comprehensive runs available. |
| Present and export | `render_one`, `out_paths`, `REPORT_NOTICE` | Offer a local review and a preview of selected data. Generate instructions from trusted project text separately. | Preserve all five formats and existing exit statuses. A failed optional export cannot count as success. Manual review remains available. |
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

The observation needs a stable check reference, a scope, a time, a source and either a value with units or a reason for absence. A finding identifier alone cannot identify a successful observation. Settle field names and serialization in the first observation design.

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
