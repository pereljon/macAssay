# Secure Shell (SSH) report privacy test plan

This document defines acceptance tests for the [SSH privacy change](ssh-report-privacy.md). It excludes changes to server configuration and sudo rules.

**Status on 2026-12-19.** Proposed for review. The cases below describe expected results. A passing baseline fixture suite alone does not verify the proposed fix.

On the unchanged baseline at `3aa8b13`, `bash -n macassay` and `dev/test.sh` passed on 2026-12-19. ShellCheck reported one SC2010, two SC2012 and 24 SC2337 warnings. The [project instructions](../../AGENTS.md) describe these existing diagnostics. No live audit ran during planning.

## Fixture cases

Use [`dev/test.sh`](../test.sh) with temporary files and fictional values. Never read actual drop-in contents in a fixture. A drop-in is an additional server configuration file.

| Case | Setup | Pass condition |
| --- | --- | --- |
| P1. Regression | Check for the direct production read of `/etc/ssh/sshd_config.d/*` and the raw evidence heading. Exclude help and advice text from the source check. | The guard fails on the original source and passes after removing the read. Keep file metadata checks allowed. |
| P2. Metadata | Add a fictional `SetEnv EXAMPLE=PRIVATE_MARKER` and a second arbitrary directive with a different marker to a temporary server file. Use the existing SSH file fixture and `ssh_modes_report`. | The metadata block shows the file and permissions. Neither directive nor its values appear. Keep existing owner and mode tests. |
| P3. Transfer | Put the P2 output into a report fixture. Round-trip it with `write_bundle` and `read_bundle`. Inspect decoded data. | Four expected files survive. No file contains either marker. Preserve legitimate metadata and separate findings. |
| P4. Rendering | Use `mkfix` and `rfix` with that evidence for all five formats. Check that each output exists and contains its expected positive control. | No output includes markers or the old heading. Markdown and HTML retain the metadata. All formats preserve a known unrelated finding. |
| P5. Independent checks | Retain existing SSH permission, password offer, server key exchange and skip tests. Inspect the unchanged effective settings selection. | A missing effective configuration still records its skip. A reportable server finding keeps its identifier and severity. |

P1 covers the inline read that the library test mode skips. P2 through P4 exercise the retained metadata path. They cannot prove the inline branch safe by themselves.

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
