# pi Coding Harness

**[简体中文](README.md)** | English

*An unofficial community template for the pi coding agent — not affiliated with or endorsed by earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#features)

**The model sets the ceiling; the harness sets the floor.** You don't control the former, but you can build the latter — a stronger model doesn't stop failing, it just fails more subtly, and the trust your deliveries are actually worth lives on the floor side. This template casts that floor as a machine verdict: `deliver.sh` exit code 0 is the only definition of "done" — wording doesn't count, evidence does.

**[▶ Watch the terminal session recording · MP4, 46s](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** — the GIF preview autoplays; click it to open the 1080p typewriter-smoothed master (same session, same content).

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="Real pi agent session on a genuine Node project: --min boundary bug → reproduce the red without touching source, present the plan for approval → user confirms → evidence-checked HC → first wf.js edit → green → deliver all green → one commit + archive (46s, real model calls)"></a>

**What happens on screen** (one real session; the host is a genuine 30-line word-frequency CLI in Node — same machinery, any language):

1. The agent runs `node --test` to **reproduce the red**, then explicitly says "reproduced, not started" — it lists the one-line fix and asks for item-by-item approval
2. You confirm → it writes your literal reply as HC evidence, and **only then** makes its first `wf.js` edit
3. Tests go green (10/10) → `deliver.sh` runs the gates → **all green (exit 0, verify 14/0)** on the first attempt
4. One commit (code + checklist + archive, nothing dangling) → task archived → four-section evidence-backed report (what got done / files changed / verification evidence / unfinished); the approval-2 turn re-verifies a clean working tree

Real model calls, real gate execution — re-recording yields different content. That's a property, not a defect. The pipeline (`DEMO_PROJECT` mode stages any real project into a temp copy, never touching the original; emits the GIF, the cast source, and the smoothed HD MP4 — smoothing is presentation-layer interpolation only): `tools/record-demo.sh`.

## Six failure modes, six mechanical answers

| How agents fail | How the harness answers |
|---|---|
| **False completion**: "all tests pass" — zero tests run | Closing a task runs one command that performs six pre-delivery checks (`deliver.sh`); try to settle without it and a hook force-verifies first; you can always re-run the same command yourself and diff the exit code |
| **Rules forgotten**: mid-context, AGENTS.md constraints evaporate | Verification status injected at every turn; 8 built-in skills (fixed workflows like propose, fix-bug, review, in `.pi/skills/`) run fixed steps instead of relying on memory |
| **Constraints circumvented**: path B is faster, so the agent takes B and writes a rationale | Forbidden commands are denied at `tool_call` time; source files stay uneditable until every Human-Confirmation item carries your literal reply (HC-GATE) |
| **Self-review rubber-stamping**: writes the code, grades its own homework | Read-only `qa` / `code-reviewer` subagents cross-check "claims vs evidence" — producer ≠ acceptor |
| **Recurring incidents**: last month's fix reappears in a new disguise | One word logs an incident; its detection command auto-registers into the verification matrix (the project's acceptance-command list, `.harness/checks.tsv`) — a repeat becomes a build failure |
| **Debugging by archaeology**: something breaks after launch and nobody knows where to look — the repro steps lived only in some old agent session | Specs must carry a Diagnostics section: "when it breaks, run what, look where" is pinned before code lands; `deliver.sh` blocks delivery when the section is missing or empty, and the investigation commands are archived with the task for the next debugger to follow |

## Features

- **Engineering reliability**: write-the-failing-test-first is a hard gate (a missing acceptance-test file blocks delivery outright); both approval gates sit with the human (approve the plan once, approve the delivery once); reports follow a fixed four-section format, silent skips prohibited
- **Recoverable after the fact**: per-turn snapshots with `/restore` to any step; verification fingerprints (content signatures recorded when a full verify passes, invalidated by later edits) and task archives keep the full evidence trail, so delivery audits aren't git archaeology
- **Investigable when it breaks**: every spec must ship a Diagnostics section — "when this breaks, which command, look where" is written before the code; `deliver.sh` mechanically checks the section exists (missing or empty = blocked), and the commands stay archived with the task so the next debugger follows them instead of digging
- **Language-agnostic**: the verification matrix accepts only "command + exit code", and a `lang-neutral` gate forbids toolchain commands inside the engine itself — the same machinery runs on Shell, Go, and JS projects
- **Cheap to adopt**: one command, zero third-party dependencies, idempotent, never touches your existing files; MIT

Full architecture: [docs/harness-design.md](docs/harness-design.md) (Chinese); deep dives on the three verdict sources: [checks](docs/checks-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md) (Chinese).

**Want the "why" in depth — companion online book** (Chinese): [*The Truth About AI Coding: It's Not the Model, It's the Missing Process*](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei). The theoretical counterpart of this harness, told through one running example: chapters 1–2 cover the four structural flaws and why a stronger model isn't the cure (the failure table above); chapters 3–9 walk the six-step pipeline (knowledge base, grill-me, task decomposition, propose/apply/archive, contract-first, feedback loop); Part 3 traces three arcs — compounding, control, exit; chapter 13 honestly maps what the process cannot guarantee. Free to read online.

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

Restart the pi session afterwards — everything from there is conversation: fill the checks matrix (register your test/build commands as its rows), propose (get a spec drafted, then approve it), implement, deliver, log incidents.

### Quick Start

Paste a real small bug as your first prompt (triggers the fix-bug loop: reproduce → regression test → fix → verified delivery):

> Fix the crash in the ××× endpoint when a parameter is empty. Write a failing test that reproduces it first, then deliver the fix.

For bigger changes, start with a propose — the agent writes the spec and a human-confirmation checklist, then **stops and waits for your approval** before touching any source:

> propose: I want retry with exponential backoff for the order service. Draft the plan and the list I need to confirm.

The five-layer reliable-delivery tutorial (spec → breakdown → orchestration → verification → safeguards) with the full timeline and honest boundaries: [USAGE.md](USAGE.md) (Chinese); customization details live in the header comments of each `.harness/` config file. Note: the harness instruction files (skills/agents) are currently written in Chinese.

## Why trust these gates

- **Reliability of the gates**: 55 test groups pin each gate's blocking behavior, including anti-fake-green counterexamples — a checker that always exits 0 without doing work is itself judged a failure
- **The repo runs on its own machinery**: every commit passes two human approvals and a green `deliver.sh`; CI is three lines that run the same full gate set. What the README promises is what the repo enforces daily

## Honest limits

This defends against unintentional drift, not an adversary holding a shell: interception is a speed bump, not a sandbox — exit codes and independent review are the backstop. Numeric thresholds are empirical, not laws. The `npx` line means trusting npm's published-artifact integrity (fetch equals run); for stricter supply-chain auditing, use the clone fallback and read the script before running. Details in [SECURITY.md](SECURITY.md).

## Project status

On the roadmap: go / node / python starter templates and in-session auto-onboarding — progress in [ROADMAP](.harness/tasks/ROADMAP.md) (Chinese) and good-first issues. Merge bar and contact: [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT
