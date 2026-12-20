# Secure Shell (SSH) report privacy test plan

This document defines acceptance tests for the [SSH privacy change](ssh-report-privacy.md). It excludes changes to server configuration and sudo rules.

**Status on 2026-12-19.** The user approved this plan and the linked scope for Claude Code. Implementation and verification are pending. A passing baseline fixture suite alone does not verify the proposed fix.

At `dcfaead` with planning edits only, `bash -n macassay` and `dev/test.sh` passed on 2026-12-19. ShellCheck reported one SC2010, two SC2012 and 24 SC2337 warnings. The [project instructions](../../AGENTS.md) describe these existing diagnostics. No live audit ran during planning.

## Fixture cases

Use [`dev/test.sh`](../test.sh) with temporary files and fictional values. Never read actual drop-in contents in a fixture. A drop-in is an additional server configuration file.

| Case | Setup | Pass condition |
| --- | --- | --- |
| P1. Regression | Check for the direct production read of `/etc/ssh/sshd_config.d/*` and the raw evidence heading. Exclude help and advice text from the source check. | The guard fails on the original source and passes after removing the read. Keep file metadata checks allowed. |
| P2. Metadata | Add a fictional `SetEnv EXAMPLE=PRIVATE_MARKER` and a second arbitrary directive with a different marker to a temporary server file. Use the existing SSH file fixture and `ssh_modes_report`. | The metadata block shows the file and permissions. Neither directive nor its values appear. Keep existing owner and mode tests. |
| P3. Transfer | Put the P2 output into a report fixture. Round-trip it with `write_bundle` and `read_bundle`. Inspect decoded data. | Four expected files survive. No file contains either marker. Preserve legitimate metadata and separate findings. |
| P4. Rendering | Use `mkfix` and `rfix` with that evidence for every supported format (five at `dcfaead`). Check that each output exists and contains its expected positive control. | No output includes markers or the old heading. Markdown and HTML retain the metadata. All formats preserve a known unrelated finding. |
| P5. Independent checks | Retain existing SSH permission, password offer, server key exchange and skip tests. Inspect the unchanged effective settings selection. | A missing effective configuration still records its skip. A reportable server finding keeps its identifier and severity. |

**Expected before the fix.** Only P1 should fail. Library mode returns at `macassay:1967`, before the production read at line 2338 in `dcfaead`. P2 through P5 should pass before and after the change. Record which cases actually failed on the original revision.

P1 detects the known expression and heading. A differently written raw read could escape this check. Inspect section 6 for equivalent copies. P2 through P4 prove that the retained metadata survives transfer and rendering. They do not execute the inline read.

## Review findings

- REV-B-023. Retain P1 and the preservation checks with their distinct purposes. A section-wide refactor is unnecessary for this removal.
- REV-C-001. Remove the raw block at collection. Its evidence reaches the bundle, Markdown and HTML. Sudo finding text follows a separate path.
- Review C, section 7.5. Include the README warning, issue status and earlier reports in the documentation scope. Defer any additional SSH settings to a separate assessment.

## Manual verification

On a test Mac where port 22 already listens, inspect a fresh local report in a private temporary folder. Check for effective settings or a skip message. Check the separate metadata block. Confirm the raw heading is absent. Review an SSH run when a suitable second Mac is available. Leave Remote Login and the configuration untouched. Record unavailable environments as pending.

## Verification order

1. Record the base revision, existing fixture result and ShellCheck findings.
2. Confirm P1 fails for the original raw read. Check P2 through P5 have working positive controls.
3. Remove the raw evidence path. Review the full section for any other direct copy.
4. Run `bash -n macassay`, `shellcheck macassay` and `dev/test.sh`. Compare diagnostics with the base revision.
5. Perform the available manual checks. Record results, limitations and any review findings here.
6. Review the changed check documentation and staged diff. Retain the separate [release checks](../SKELETON.md#the-audit-changes-nothing-on-the-mac).

The change introduces no flag, configuration conflict, schema migration or prompt. Existing comparison and accepted-risk behavior must remain unchanged. Stop if preserving an existing finding requires raw configuration text.
