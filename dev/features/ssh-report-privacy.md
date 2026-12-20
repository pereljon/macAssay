---
kind: feature
lifecycle: ready
status: scope and test plan approved by the user on 2026-12-19 for Claude Code, implementation pending
---

# Keep raw SSH server settings out of audit reports

This design covers the raw Secure Shell (SSH) server configuration block in section 6. The [test plan](ssh-report-privacy-tests.md) defines verification. Sudo rule disclosure needs its own change.

**Remove the raw configuration block at its source.** Keep the existing effective settings, owner and permission checks, and every finding.

## Evidence and impact

At the reviewed revision `dcfaead`, [`macassay`](../../macassay) reads `/etc/ssh/sshd_config.d/*` directly when port 22 listens. The pipeline at line 2338 removes blank and comment lines. It still copies values such as an environment assignment in a `SetEnv` directive.

The evidence enters `body.md` before rendering. It travels in the remote bundle and appears in Markdown and HTML. A shared report can expose a value to its recipient. This violates the [report privacy rule](../SKELETON.md#no-secrets-in-the-report). The risk exists even on an uncompromised Mac.

The [check inventory](../../docs/CHECKS.md) lists no finding for the raw block. Separate paths already inspect selected effective settings and SSH file permissions. Users lose the full text of local overrides. They can review those files locally when needed.

## Scope

- Remove the raw read and its evidence block from section 6. A list of secret-looking directives would miss arbitrary arguments and new directives.
- Preserve the selected `sshd -G` fields, unavailable-state message, authentication checks, `sshd_kex_report` and `ssh_modes_report`. Keep the port condition intact.
- Preserve command options, exit statuses, report schemas, bundle shape, check identifiers, comparisons, acceptance rules and sudo permissions. Add no file, process or network side effect to the audit.
- Remove the raw check row from [the inventory](../../docs/CHECKS.md). Document the exclusion under [report privacy](../SKELETON.md#no-secrets-in-the-report). Update the [sharing warning](../../README.md#what-the-report-contains) while retaining the separate sudo warning.
- Record the outcome in [Issues](../../docs/ISSUES.md#bugs). Under Unreleased in the [changelog](../../CHANGELOG.md), explain that older reports may still contain raw settings.

## Implementation boundary

Start an independent fix branch from the intended integration revision. Recheck the affected paths there. Add the regression case to [the fixture suite](../test.sh) before removing the raw read. Follow the [verification order](ssh-report-privacy-tests.md#verification-order).

Keep the SSH configuration on the Mac, installer, transport, profile design and format implementations untouched. This fix neither edits existing reports nor removes other sensitive text from unrelated checks. It has no dependency on the graphical interface or profile decisions.
