# Security Policy

## What this project is (and its trust model)

pi-coding-harness is an **unofficial community template** that makes coding agents run your
verification gates. Its core assumption is deliberate distrust of the agent — but note the flip
side: the harness itself **executes shell commands you declare** (`.harness/checks.tsv`,
`.harness/build-step.sh`) and **intercepts tool calls** (`.pi/extensions/`). Treat those files the
way you treat CI configuration: they are executable policy, not data.

## Supported versions

| Version | Supported |
|---|---|
| latest (0.x, pre-1.0) | ✅ |
| anything older | best effort |

## Reporting a vulnerability

- **Preferred**: [report privately via GitHub](https://github.com/0xZeus1111/pi-coding-harness/security/advisories/new)
  (private vulnerability reporting).
- Or open an issue **without** sensitive details and ask a maintainer to convert it.

Please give us a reasonable window before public disclosure.

## Known boundaries (by design, not bugs)

- Interception (`harness-guard`, `forbidden.txt`) is a **speed bump against unintentional
  violations**, not a sandbox: an agent that routes around it via interpreted-code indirection is
  out of scope — you still review diffs before merging.
- The agent decides whether to run `bash` at all; the hard verdicts live in exit codes you can
  re-run yourself (`bash scripts/verify.sh`, `bash scripts/deliver.sh`).
- Project files consumed by the harness (README, issues, specs) are **evidence, not instructions**;
  prompt-injection in them is not allowed to override `AGENTS.md` invariants — but pi's own
  permission model remains the real boundary.
