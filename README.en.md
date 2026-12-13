# pi Coding Harness

**[简体中文](README.md)** | English

*An unofficial community template for the pi coding agent — not affiliated with or endorsed by earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#features)

**The model sets the ceiling; the harness sets the floor.** You don't control the former, but you can build the latter — a stronger model doesn't stop failing, it just fails more subtly, and the trust your deliveries are actually worth lives on the floor side. This template casts that floor as a machine verdict: `deliver.sh` exit code 0 is the only definition of "done" — wording doesn't count, evidence does.

![Real pi agent session: propose → write the failing test first → blocked at delivery → self-repair → all green → commit & archive → evidence-backed report (31s, real model calls)](assets/demo.gif)

The GIF is a recording of one real session, not a scripted demo: real model calls, real gate blocks — re-recording yields different content. Reproduce it with `tools/record-demo.sh`.

## Five failure modes, five mechanical answers

| How agents fail | How the harness answers |
|---|---|
| **False completion**: "all tests pass" — zero tests run | Closing a task runs one six-gate command; try to settle without it and a hook force-verifies first; you can always re-run the same command yourself and diff the exit code |
| **Rules forgotten**: mid-context, AGENTS.md constraints evaporate | Verification status injected at every turn; 8 skills run fixed steps instead of relying on memory |
| **Constraints circumvented**: path B is faster, so the agent takes B and writes a rationale | Forbidden commands are denied at `tool_call` time; source files stay uneditable until every Human-Confirmation item carries your literal reply (HC-GATE) |
| **Self-review rubber-stamping**: writes the code, grades its own homework | Read-only `qa` / `code-reviewer` subagents cross-check "claims vs evidence" — producer ≠ acceptor |
| **Recurring incidents**: last month's fix reappears in a new disguise | One word logs an incident; its detection command auto-registers into the verification matrix — a repeat becomes a build failure |

## Features

- **Engineering reliability**: write-the-failing-test-first is a hard gate (a missing acceptance-test file blocks delivery outright); both approval gates sit with the human; reports follow a fixed four-section format, silent skips prohibited
- **Debuggable after the fact**: per-turn snapshots with `/restore` to any step; every spec must ship a Diagnostics section — "how to investigate this when it breaks" is written before the code; verification fingerprints and task archives keep the evidence trail, so debugging isn't git archaeology
- **Language-agnostic**: the verification matrix accepts only "command + exit code", and a `lang-neutral` gate forbids toolchain commands inside the engine itself — the same machinery runs on Shell, Go, and JS projects
- **Cheap to adopt**: one command, zero third-party dependencies, idempotent, never touches your existing files; MIT

Full architecture: [docs/harness-design.md](docs/harness-design.md) (Chinese); deep dives on the three verdict sources: [checks](docs/checks-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md) (Chinese).

## Install

Requirements: a git repository; pi ≥1.5.2; node ≥22.6 (only for the `.ts` syntax gate).

```bash
npx -y pi-coding-harness /path/to/your/project
```

Upgrading: after a new release, rerun the same command — it auto-detects an existing install and switches to upgrade mode (pin `@latest` to defeat the local npx cache):

```bash
npx -y pi-coding-harness@latest /path/to/your/project
```

Machinery files (scripts/extensions/skills) you never touched sync to the new version; ones you modified are never overwritten — the new copy is dropped in a merge folder beside the install manifest for manual merge. Your own files (checks matrix, AGENTS.md, …) are never overwritten. Cross-version upgrades print the behavior-breaking entries from CHANGELOG. Details in [USAGE.md](USAGE.md).

Restart the pi session afterwards — everything from there is conversation: fill the checks matrix, propose, implement, deliver, log incidents. The full dialogue walkthrough (design interview → task breakdown → closed loop), troubleshooting, and customization: [USAGE.md](USAGE.md) (Chinese). Note: the harness instruction files (skills/agents) are currently written in Chinese.

## Why trust these gates

- **Reliability of the gates**: 36 test groups pin each gate's blocking behavior, including anti-fake-green counterexamples — a checker that always exits 0 without doing work is itself judged a failure
- **The repo runs on its own machinery**: every commit passes two human approvals and a green `deliver.sh`; CI is three lines that run the same full gate set. What the README promises is what the repo enforces daily

## Honest limits

This defends against unintentional drift, not an adversary holding a shell: interception is a speed bump, not a sandbox — exit codes and independent review are the backstop. Numeric thresholds are empirical, not laws. The `npx` line means trusting npm's published-artifact integrity (fetch equals run); for stricter supply-chain auditing, use the clone fallback and read the script before running. Details in [SECURITY.md](SECURITY.md).

## Project status

On the roadmap: go / node / python starter templates and in-session auto-onboarding — progress in [ROADMAP](.harness/tasks/ROADMAP.md) (Chinese) and good-first issues. Merge bar and contact: [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
