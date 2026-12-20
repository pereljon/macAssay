# AGENTS.md

## Project

macAssay helps people assess security, performance and reliability in the context of how they use their Macs. The [product DNA](docs/PRODUCT-DNA.md) defines the goals. The [roadmap](docs/ROADMAP.md) covers proposed profiles, AI exports and user-approved repairs.

The current Bash script, `macassay`, runs a read-only audit locally or over SSH. It writes Markdown for people and AI assistants, with JSON, OCSF, HTML and CSV available on request. `dev/HANDOFF.md` records the script's origins in network-manager, requirements, history and verified facts.

## Design Principles

- **Read-only:** the script never changes the audited Mac. Every side effect is listed in `dev/SKELETON.md` (Key Invariants), and a new one needs the user's approval.
- **Stock macOS only:** the script runs under `/bin/bash` 3.2 and calls only tools that ship with macOS. Homebrew checks stay optional.
- **No secrets in the report:** omit serial numbers and UUIDs. Report key type and comment only from `authorized_keys`. Never copy shell startup file contents.
- **Least privilege:** privileged checks run only through sudo rules for read-only commands with exact arguments.

## Terminology

- Use the terms of security assessment standards (NIST OSCAL, SARIF, the AWS Security Finding Format).
- A check is a test that the script runs. A finding is a judged result of a check, with a severity, listed in the report's Findings section.
- A flag is a command-line option, such as `--quick`. Do not call a finding a flag.
- Write the project name as macAssay in prose. Write `macassay` only for the command, the script file, and file names, in backticks.

## Security Context

- Users: the user, auditing their own Macs and the Macs of the user's business clients, locally or over SSH. Outside users run it on their own Macs.
- Threat model: macAssay is a preventive audit, not endpoint protection. It assumes the audited Mac is not compromised. Its privilege design guards against bugs in macAssay's own code. It does not guard against other processes that use the macAssay sudo rules or a cached sudo credential.
- Untrusted input: everything read from the audited Mac (file contents, process names, listener responses, log lines). It must never be executed or used unquoted in a command.
- Report readers: a report can leave the audited Mac, for a client, an outside reviewer, or an LLM. A report without secrets still shows the Mac's security posture: its apps, listeners, accounts, and weak settings.
- Costliest mistakes: a sudoers rule that grants more than a read-only command; a root run that executes user-writable code; secrets copied into a report; a broken `/etc/sudoers.d` file that locks sudo; a macAssay file left on a client's Mac after the audit; a report read by someone it was not meant for.
- Before you install sudoers rules or a root-owned copy on any Mac, confirm with the user. State the impact and the undo command. On a client's Mac, also state that the file stays until someone removes it.
- The user's full name may appear in `LICENSE` as the copyright holder. Keep it out of every other project file.

## Read First

`docs/ISSUES.md`, then `dev/SKELETON.md`. Read `dev/HANDOFF.md` for history and verified facts.

## Workflow

- Check syntax with `bash -n macassay`.
- Lint with `shellcheck macassay`. ShellCheck comes from Homebrew and is a development tool only; the script still uses stock tools. Three historical findings remain (`ls` parsing, SC2010 and SC2012). ShellCheck 0.12.0 also flags 24 SC2337 warnings, which are false positives: `pipefail` is set only inside `strict_utf8`, as the comment there says. Compare against the base branch to find the findings a diff adds.
- Run the fixture tests with `dev/test.sh`; they need no root and no network.
- Test run: `./macassay -o <path in the session temp folder>`, then review the report. A full local run takes about 2 minutes; `--quick --offline --skip-du` is faster.
- Run release tests in the user's terminal. The agent's shell has no terminal and no Full Disk Access, so some checks cannot run there.
- Do not commit generated reports. They describe a real Mac.

## Change Checklist

Project rows, in addition to `../AGENTS.md`:

- Help text: the header comment block in `macassay` matches the options.
- Version: `VERSION` in `macassay`.
- Release: before each release, run the two measured side-effect checks in `dev/SKELETON.md` (The audit changes nothing on the Mac), and record the results in the release's test plan.
