# macAssay product roadmap

This draft sets the delivery sequence and review points. The [feature inventory](FEATURES.md) maps prerequisites and verification for each deliverable. [Issues](ISSUES.md) tracks progress and [architecture evolution](../dev/ARCHITECTURE-EVOLUTION.md) describes the proposed changes to the software.

**Start with the existing audit.** Deliver useful corrections independently. Test the first personalized review with [operators comfortable in Terminal](../dev/features/product-design.md#first-audience) before expanding coverage, building a graphical application or automating changes.

**Deliver the [primary AI report and separate advisory instructions](PRD.md#required-early-ai-report) together.** Design both alongside the privacy fixes. Test the report alone and with the instructions before finalizing the format. The plain-language report remains optional. Enable export only after the [privacy checks](PRD.md#export-readiness) pass.

## Planning and review handoff

The Codex session in the macAssay project folder handles planning and review. Codex defines the scope, acceptance criteria and test plans. Claude Code checks that the proposed tests reach the affected behavior, implements approved changes and runs the tests. It reports the revision, pre-fix failures, preservation checks and pending manual checks. It addresses review findings. Codex reviews the resulting revision against the agreed scope and test evidence.

**Ready for Claude Code.** On 2026-12-19 the user approved the [SSH report privacy change](../dev/features/ssh-report-privacy.md) and its [test plan](../dev/features/ssh-report-privacy-tests.md). Implementation and verification remain pending. The separate sudo disclosure needs its own plan.

## Independent reviews

**2026-12-19 decision.** The user approved an independent review after each phase of foundational work. Match its depth to the risk. A full repeat at each step would duplicate effort. Use a shorter review for bounded fixes.

| Phase | Work | Independent review before advancing |
| --- | --- | --- |
| 0. Criteria | Set requirements, evaluation criteria and constraints. Reserve unseen scenarios. | Check the criteria for bias, gaps, feasibility and clear pass conditions. |
| 1. Research | Gather independent perspectives on AI consumption, assessment architecture, privacy and safety, and the remediation conversation. | Check for missing perspectives, contradictions and unsupported assumptions. |
| 2. Synthesis | Compare alternatives. Draft the report, fictional example and advisory file. Identify decisions for the user. | Challenge scope, security, complexity, architecture and product fit before trials. |
| 3. Evaluation | Compare fresh sessions with and without instructions. Test uncertainty, conflicts and untrusted content. | Check the experimental controls, scoring, limitations and conclusions against the evidence. |
| 4. Refinement | Counter-review the design and simplify it. Correct verified gaps. | Recheck material corrections and their consequences. Preserve unresolved disagreements. |
| 5. Handoff | Prepare the feature specifications, dependencies and test plans. | Verify readiness and boundaries before the user approves implementation. |

Use a fresh reviewer who did not produce the work. Obtain their assessment before revealing known concerns or earlier findings. Then ask them to check unresolved issues. Record the evidence, disposition and reason in the feature test plan. Hold only work affected by an unresolved material issue.

Seek a different model for major design and implementation reviews when available. Name the actual reviewers and limitations. For the first application, see the [AI report evaluation](../dev/features/ai-report-tests.md).

## Two activities every week

- **Engineering** delivers the smallest independently testable improvement. Start a change once its behavior, affected interfaces and tests are agreed.
- **Product design** works one decision ahead. Use fictional reports and short walkthroughs to test how people understand the results. Keep long-term questions open until they affect the next change.

At each weekly review, demonstrate the result, record evidence in the feature test plan and update the [milestones](ISSUES.md#next-steps). Revisit estimates using actual time and remaining uncertainty. A blocked feature holds only work that depends on it.

## First four weeks

Product design can proceed immediately. Engineering week 1 starts with the approved SSH change. These are planning targets for one primary developer with artificial intelligence (AI) assistance. Allow extra time for real Mac access and user review.

| Target | Engineering result | Product work alongside it | Evidence for moving on |
| --- | --- | --- | --- |
| Week 1 | Remove raw Secure Shell (SSH) server configuration from shared audit evidence. Reproduce the separate sudo rule disclosure with fictional values. | Draft the minimum report fields, a fictional example and advisory instructions. Identify what to omit from a shared report. | The [SSH privacy cases](../dev/features/ssh-report-privacy-tests.md) pass. The sudo example identifies each affected output. |
| Week 2 | Test report destinations and failed writes. Address sudo rule text separately, including text from comparisons. | Compare fictional reports alone and with instructions for a known and an unreadable setting. | Failed writes report an error. Fictional sensitive arguments stay out of reports and decoded bundles. Valid judgments survive. |
| Week 3 | Exercise backup age with a failed destination query, an invalid date and lost access. Correct misleading results under a focused plan. | Compare a 30-hour gap against daily and two-day goals in the manual review and a sample AI report. Decide how to express uncertainty. | Unavailable evidence cannot imply a current backup or a resolved concern. A verified 48-hour age still triggers the existing finding. |
| Week 4 | Prototype password delay with synthetic data. Compare local and remote paths. Prepare backup and performance examples for the same review. | Test the generated report alone and with advisory instructions, varying the user goal. Record agent responses separately from field validation. | Immediate, five-minute and unreadable states stay distinguishable even when the audit raises no finding. |

**Existing release work runs independently.** Follow the [1.8 test plan](../dev/features/ssh-kex-1.8-tests.md#manual-checks) on the intended release revision. Access to the second Mac and measured release checks constrain release timing. They need not delay fixture work or design. Decide release contents explicitly before combining changes.

## Delivery milestones

These ranges estimate effort per milestone. The first four weeks above overlap the first two rows. Do not add those weeks twice. Later estimates carry more uncertainty. Replan after the first working journey and again after testing the exports.

| Milestone | Working estimate | Depends on | Result and exit test |
| --- | --- | --- | --- |
| Audit reliability | 1 to 3 weeks | Existing audit | Resolve the disclosure paths. Verify failed writes and missing evidence. Existing local and SSH checks still work. |
| Structured observations, AI report and advisory instructions | 2 to 3 weeks | Agreed observation states and safe report delivery | Pass the [standalone and paired tests](PRD.md#required-early-ai-report) with password delay first. Extend to backup age and memory pressure. Compare local and remote results and reject unsupported inputs under the [format decisions](ISSUES.md#decisions). |
| First personalized milestone | 2 to 4 weeks | Working report and advisory file, all three observations, verified target and user context | Complete the [three Terminal cases](PRD.md#first-review-scope) locally and over SSH. Save the primary report locally. Verify an agent can use the evidence to propose next steps and explain each recheck. |
| Profiles, diagnostics and guidance | 3 to 5 weeks | Comparable observations and agreed goals | Guide the user through choices, save a profile and copy it independently without transferring approvals. Complete the local journeys and remote assessment below. Include comprehensive and focused review with visible coverage limits. Recheck outcomes manually. |
| Broader assistant evaluation | 2 to 3 weeks | Validated report and advisory instructions | Test two tools, including one using a local model. Verify both respect user selections and stay advisory. |
| Graphical application | 4 to 6 weeks | Stable review behavior and an evaluated prototype | Complete the same review without a terminal or AI. Meet the [graphical review criteria](PRD.md#later-stage-acceptance-criteria) G1 and G2. |
| Selected local changes | 4 to 8 weeks | Trusted review, fresh observations and separate permission design | Demonstrate one reversible change with confirmation, interruption, recovery and independent verification. Meet change criteria G3 through G5 before expanding. |
| Further development | Reassess after pilot use | Observed user needs | Consider profile comparison, selective merging, linked inheritance, history and workload changes individually. |

**First personalized pilot.** Require the [ten read-only criteria](PRD.md#first-stage-acceptance-criteria) and [both remote pilot cases](PRD.md#remote-acceptance-criteria) before calling the pilot complete. Earlier fixes remain independently releasable. Production graphical work can proceed once review behavior stabilizes, even if a particular AI tool is unavailable.

## Remote assessment and remediation

**Prioritize agentless scans and repairs in every milestone.** Use existing SSH access. Defer a managed agent until a demonstrated need justifies revisiting it. A person managing client Macs needs a complete path from assessment to verified repair. Track this separately from the graphical interface.

| When | Remote deliverable | Pass condition |
| --- | --- | --- |
| Weeks 1 and 2 | Include the decoded remote bundle in privacy regression tests. Define standard and preauthorized coverage. | Remote collection excludes sensitive text before transfer. The operator can see which checks lack access. |
| Weeks 3 and 4 | Compare access and [system impact](PRD.md#low-impact-verification) on two test Macs. Include a dropped connection. | Check resource use and unintended persistent access. Missing evidence cannot resolve a prior concern. |
| First personalized milestone | Run all three cases on one authorized Mac locally and over SSH. | Verify the target and affected account, explain differences in coverage and recheck each case. |
| Personalized pilot | Review one authorized Mac over SSH with its own profile and fresh evidence. | Pass both [remote pilot cases](PRD.md#remote-acceptance-criteria) and the impact checks on a second Mac. Keep unrelated local work moving while access is unavailable. |
| Graphical review | Select the remote Mac, inspect its identity and permissions, review findings and preview intended actions. | No action crosses between two clients with similar computer names. |
| First remote repair | Start with a reversible user-level setting after local verification works. Require explicit selection on one connected Mac. | Test interrupted delivery, reconnection, independent verification and recovery. A remote operator can finish without changing settings on the controlling Mac. |
| Privileged remote repair | Evaluate only actions the target can authorize without a new installation or standing grant. | Reject expired, revoked or out-of-scope requests. Keep the remote audit operational without write privileges. |

Budget remote repair separately after choosing the first action and access model. The local estimate excludes remote changes. Defer automatic execution and multi-Mac changes. A person can operate remotely without anyone present at the target when authorization permits. Each change still needs explicit selection.

## Journeys that drive development

| Person | What must work | What would disprove success |
| --- | --- | --- |
| Consultant working remotely | Scan a client Mac, explain gaps, select a specific repair and reconnect to verify the result. | Using a different client's evidence or repeating an action after losing its response. |
| Traveler with two Macs | Carry an immediate password requirement to a second Mac and identify its five-minute delay. | Treating no standard finding as proof of a match, or changing the display timer. |
| Developer using a local language model | Compare memory use during an actual slowdown and preserve required services. | Diagnosing the cause from one swap reading or stopping a workload without consent. |
| Business user with daily backups | Recognize the 30-hour gap before the standard audit threshold and verify a subsequent backup. | Calling a gap resolved after losing access to backup settings. |

Use the [acceptance walkthroughs](PRD.md#acceptance-walkthroughs) to test these journeys. Compare useful missing checks from the [reference projects](../dev/features/product-design.md#decisions) as each journey needs them. Use the [product principles](PRODUCT-DNA.md#how-we-choose-a-check) to judge new ideas.

## Administrator access in parallel

During week 1, compare the [permission inventory](../dev/features/administrator-access.md#coverage-inventory-to-verify) with the pilot checks and remote client journey. During weeks 2 and 3, review which checks need broader access and what each extra read buys the user. Use existing authorized environments only. Record unavailable cases.

Review the [access options and validation plan](../dev/features/administrator-access.md) before changing defaults. Document which operations require manual completion under the agentless model. Helper research can wait.

## Later option

Consider user-selected removal of eligible logs, temporary files and cached data after the pilot. Keep it independent of the [low-impact checks](PRD.md#low-impact-verification) and ordinary remediation.

## Decisions by deadline

- **Before considering external execution**, define how a tool would enforce the approved scope. The first instruction file is advisory.
- **Before exposing new data**, agree on the minimum fields, missing values and validation of the current SSH bundle.
- **Before profile exchange**, settle what travels, how to handle conflicting requirements and how to keep different users' preferences separate.
- **Before automating a change**, agree on identity, privileges, interruption, verification and recovery for that exact action.

Keep the [product design](../dev/features/product-design.md) and [requirements](PRD.md) open for revisions throughout. Write task-level plans only for the work about to start.
