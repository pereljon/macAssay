# macAssay feature inventory

This draft maps features to prerequisites, user outcomes and evidence of completion. The [roadmap](ROADMAP.md) owns timing. [Issues](ISSUES.md) tracks status and decisions. Each approved design and test plan lives under [features](../dev/features/).

Use the F numbers to trace dependencies. They identify planned work independently of runtime check and finding IDs. A row describes one deliverable. The prerequisites apply to demonstrating that deliverable. Design, fictional examples and research can start earlier. “None” means no other feature is required. Normal review and test approvals still apply.

The [requirements](PRD.md) use R for read-only review, G for the graphical application and S for remote operation. Code references point into the [code map](../dev/CODEMAP.md) at `dcfaead`. A proposed component has no existing entry point unless listed.

## Independent corrections and test coverage

| ID and scope | Requires | Evidence of completion | Starting point |
| --- | --- | --- | --- |
| F01a SSH report privacy | None | No raw settings in evidence or transfer. Preserve checks and skips. | [Design](../dev/features/ssh-report-privacy.md) and [tests](../dev/features/ssh-report-privacy-tests.md) |
| F01b Report delivery | None | Reject directories and unsafe links. Preserve unrelated permissions. Identify failed streams and partial multi-file delivery. | `out_paths`, `render_all`, `rfix` |
| F01c Sudo report privacy | None | Preserve judgments while excluding source text in evidence, findings, comparisons and decoded bundles. | `sudo_file`, `sudoers_findings`, `REPORT_JS` |
| F02a Backup evidence | None | Separate missing access, failed queries and invalid dates from confirmed absence. Lost coverage cannot resolve an old finding. | Section 2, `SKIP_IDS`, `REPORT_JS` |
| F02b Other unavailable results | None | Check update dates, disk and account reads separately. Verify missing, invalid and valid outputs for each affected check. | Sections 1, 3 and 10 |
| F33 CSV retirement | None | Reject the retired option and retain equivalent shared formatting tests. | [Format decisions](ISSUES.md#decisions), `check_formats`, `render_one` |
| F08 Baseline fixtures | None | Compare deterministic outputs from fictional evidence. Exclude live reports. Decide hosted testing separately. | `mkfix`, `rfix`, `dev/test.sh` |
| F04 Collector tests | None | Exercise the affected production read and its failure path with controlled inputs. Show which regression fails before the fix. | `MACASSAY_LIB` and touched section |
| F09 Platform coverage | None | Identify tested releases, hardware, languages and access contexts. Verify sensitive hardware fields stay absent. | `macos_tested`, section 1, release plans |
| F10 Cost and cancellation | None | Measure time and resource use. Confirm an interrupted or incomplete run reports its limits. | `du_start`, `du_stop`, `remote_mode` |

Run relevant preservation tests when making changes. A full baseline fixture is useful before widespread moves. Neither hosted testing nor reorganizing every collector blocks a bounded correction.

## Assessment and personalization

| ID and scope | Requires | Evidence of completion | Starting point |
| --- | --- | --- | --- |
| F05 Check definitions | None | Identify a check even if it never produces a finding. Define units, allowed states, subject, possible findings and export eligibility. | `SKIP_IDS`, `GUIDANCE`, [checks](CHECKS.md) |
| F06a Password delay | F05 | Distinguish immediate, timed, off and unavailable states. Test the exact judgment boundaries. | Section 4, `screen_lock_sev`, R2 |
| F06b Backup deadline | F05, F02a | State the destination and compare an observed age with two different deadlines. Show unknown after access loss. | Section 2, R2 and R7 |
| F17 Light performance sample | None | Compare collection cost and repeat samples during a reported slowdown. Preserve the workload. | Section 1, disk scan setup |
| F06c Performance evidence | F05, F17 | Connect symptoms, sample times and workload context. An isolated reading warrants investigation only. | Section 1, R6 |
| F07 Assessment data | F05, F06a | Save and validate one typed observation, coverage and run context. A saved result can explain a decision. Only a fresh check verifies a change. | `write_meta`, `validate_all`, `REPORT_JS` |
| F18 Required primary AI report | F01a, F01b, F01c, F07 | Preview and save selected observations locally. Pass the [early report test](PRD.md#required-early-ai-report) with a known and an unavailable reading. Exclude secrets, raw prose from the Mac and unnecessary identifiers. | R8 report portion, R9, `REPORT_NOTICE` |
| F19 Early advisory instructions | F18 | Draft alongside F18. Compare the same cases with and without the separate, versioned instructions. Reject mismatches. Keep the text independent of report content. Verify a user-selected manual plan without execution. | [Draft](../dev/features/product-design.md#first-advisory-instructions), R8 |
| F12 Goals and constraints | F06a | Apply a goal without changing the standard judgment. Exclude suggestions that conflict with an essential service. | [Worked example](../dev/ARCHITECTURE-EVOLUTION.md#one-setting-through-the-proposed-system), R3 |
| F13 Personal review | F12, F06b, F06c, F19 | For all three Terminal cases, explain evidence, outcome, uncertainty, cost, next step and recheck. A person can identify what stays unchanged. | `render_md`, R5 to R7 |
| F03 Focused assessment | F05 | Select topics and record exclusions. Retain required shared inputs, including section 6 socket data for section 7. | [Assessment scope](PRD.md#product-requirements-across-milestones), `sect_end` |
| F11 Portable profiles | F12 | Copy a baseline for another person, workload or Mac. Preserve unanswered choices. Exclude local facts, exceptions and authority. | [Profile design](../dev/features/product-design.md#build-a-personal-profile), R4 |
| F14 Guided choices | F11 | Skip onboarding, confirm workloads and choose a preset or custom interview. Show the resulting level, differences and unresolved choices. | R3 and [onboarding](../dev/features/product-design.md#personalize-the-first-review) |
| F15 More observations | F05 | Add typed evidence one useful decision at a time. Keep uncertain and inapplicable results distinct. | [Check selection](PRODUCT-DNA.md#how-we-choose-a-check) |
| F21 Coverage research | None | Recommend a check only when its practical benefit justifies the cost, access and false positives. | [Prior art](../dev/prior-art-ideas.md), [coverage criteria](PRD.md#requirements-for-expanding-coverage) |
| F34 OCSF enhancement | F07 | Map selected evidence to the Open Cybersecurity Schema Framework in a later release. Keep personal differences separate from compliance judgments. | [Existing OCSF](FORMATS.md#ocsf), `REPORT_JS` |

**First personalized milestone.** Develop each example independently. Demonstrate all three together in Terminal locally (F13) and over SSH (F38) with a fresh recheck for each. See the [scope and outcomes](PRD.md#first-review-scope). Extend the required primary report (F18) to include confirmed goals, constraints and gaps for all three cases on both paths. Test with fictional evidence using the [report acceptance case](PRD.md#first-review-scope). Test the advisory instructions (F19) with all three cases. Profiles and the optional plain-language report can follow independently.

## Access, remote review and history

| ID and scope | Requires | Evidence of completion | Starting point |
| --- | --- | --- | --- |
| F22 Standard access | None | Offer zero elevation even with existing rules. Distinguish declined access, unavailable privileges and privacy restrictions. | `priv`, `remote_mode`, [access choices](../dev/features/administrator-access.md#proposed-access-choices) |
| F35 Operation preview | None | Show the target, cost, active probes and optional permissions. Identify what a reduced scope omits. | [Side effects](../dev/SKELETON.md#the-audit-changes-nothing-on-the-mac), S1 |
| F36 Target and subject | None | Verify host identity separately from its display name. Distinguish the connection account from the subject of each measurement. | `remote_mode`, `write_meta`, S2 |
| F37 Remote observations | F07, F36 | Validate the current bundle, reject incomplete input and explain local versus SSH differences on an authorized second Mac. | `write_bundle`, `read_bundle`, S1 and S2 |
| F38 Remote personal review | F13, F37 | Repeat the three cases for the verified subject using validated remote observations. Keep the connection available. Stop if the subject cannot be established. | R7, S1 and S2 |
| F23 Local records | F36 | Keep records for two similarly named Macs separate. Define retention and deletion before storing history. | [Operator responsibilities](../dev/ARCHITECTURE-EVOLUTION.md#remote-execution-boundary), S2 |
| F16 Comparison and trends | F07, F23 | Compare like subjects, instances and coverage. Explain gaps. Base trend claims on multiple comparable observations. | `REPORT_JS`, [comparison](FORMATS.md#comparison) |
| F39 Optional cleanup | None | Explain eligible temporary data and consequences. Preserve ordinary logs and caches unless the user chooses removal. | [Low-impact verification](PRD.md#low-impact-verification) |

F39 is a later option. Ordinary session cleanup and verification remain independent of it. Check the impact of local and remote work before claiming pilot readiness.

## AI assistance, graphical review and changes

| ID and scope | Requires | Evidence of completion | Starting point |
| --- | --- | --- | --- |
| F42 Optional plain-language report | F18 | Render the same selected evidence without a model or another scan. Preserve judgments and gaps. Explain impact and next steps. | [Example](../dev/features/product-design.md#optional-plain-language-report) |
| F20 Broader assistant evaluation | F19 | Test missing data, misleading text, limited context and incompatible versions. Compare a local model and a second tool without granting access to real systems. | [Export readiness](PRD.md#export-readiness) |
| F24 Interface walkthrough | None | Test guided and detailed views with fictional results and readers of different experience levels. Record misunderstandings. | [Review design](../dev/features/product-design.md#review-the-results) |
| F26 Application interface | F07 | Provide progress, errors and cancellation to another program without parsing report prose. | `sect_end`, `total_status`, `render_all` |
| F25 Graphical review | F11, F14, F19, F24, F26, F38 | Complete local and remote review, export and recheck without Terminal or a model. Test accessibility and distribution. | G1 and G2 |
| F27 Action research | None | Identify one reversible setting with known authority, recovery, dependencies and observable effects. Use a disposable test environment. | [Access investigation](../dev/features/administrator-access.md), G4 |
| F29 Recovery design | F27 | Define the minimum prior state, protection, interrupted outcomes and separate approval to restore. Demonstrate with a simulation. | G5 and S5 |
| F28 First local action | F13, F27, F29, F36 | Confirm one change on one Mac. Refuse stale or managed state. Independently verify and demonstrate recovery. | G3 to G5, [change boundary](../dev/ARCHITECTURE-EVOLUTION.md#boundaries-to-preserve) |
| F30 Graphical changes | F25, F28 | Start with nothing selected. Display scope and recovery. Report each outcome including skipped or unverified actions. | [Graphical changes](../dev/features/product-design.md#apply-a-selected-change-in-the-gui) |
| F31 Remote repair | F28, F38 | Recheck target authority and state. Preserve access. After a lost reply reconnect and verify without replay. | S3 to S6 |
| F40 Elevated remote operation | F31, F27 | Establish enforceable authority for each candidate. Offer manual guidance if safe remote execution is unavailable. | [Remote requirements](PRD.md#remote-acceptance-criteria) |
| F41 Profile comparison and inheritance | F11 | Compare and selectively merge independent copies first. Revisit linked updates only if users need them. Keep exceptions and approvals local. | [Baseline reuse](../dev/features/product-design.md#reuse-a-baseline) |
| F32 Managed agent | None | Deferred. Revisit only for a demonstrated need and a new owner decision. | [Remote design](../dev/features/product-design.md#manage-a-remote-mac) |

The first supported action also needs a reliable observation for that specific setting. F28 cannot rely on an unrelated pilot result. F31 needs a remote observation for the same action.

## Dependency graph

The diagram highlights the path through a personal decision. The tables include independent work and additional prerequisites. See the [pilot criteria](PRD.md#first-stage-acceptance-criteria) for pilot evidence.

```mermaid
flowchart TD
    F05[Check definitions] --> F06a[Password delay]
    F05 --> F06b[Backup age]
    F02a[Backup evidence] --> F06b
    F05 --> F06c[Performance]
    F17[Light sample] --> F06c
    F06a --> F12[Goals and constraints]
    F06a --> F07[Validated assessment]
    F12 --> F13[Local review of all three cases]
    F06b --> F13
    F06c --> F13
    F12 --> F11[Profiles]
    F11 --> F14[Guided choices]
    F07 --> F37[SSH observations]
    F36[Target and subject] --> F37
    F37 --> F38[Remote review]
    F13 --> F38
    F07 --> F18[Required primary AI report]
    F19 --> F13
    F18 --> F42[Optional plain-language report]
    F18 --> F19[Early advisory instructions]
    F19 --> F20[Assistant evaluation]
    F19 --> F25[Graphical review]
    F14 --> F25
    F38 --> F25
    F27[Action research] --> F29[Recovery design]
    F29 --> F28[Local change]
    F13 --> F28
    F28 --> F30[Graphical changes]
    F25 --> F30
    F28 --> F31[Remote repair]
    F38 --> F31
    F31 --> F40[Evaluate elevated actions]
```
