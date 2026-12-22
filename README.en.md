# pi Coding Harness

**[简体中文](README.md)** | English

*An unofficial community template for the pi coding agent — not affiliated with or endorsed by earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#install)

**The model gives capability; the harness gives the floor.** A project-level engineering delivery-control layer bolted onto the Pi Coding Agent.

The agent understands requirements and writes the code; the harness constrains execution, verifies the delivery, and keeps the critical calls with the human.

The agent saying "done" doesn't make it done — reporting "tests passed" without running them, eyeing the test file when tests stay red, is exactly where it trips; a stronger model isn't immune, it just fails more subtly. Only after delivery verification passes does the work go to human acceptance.

One command installs it into your git repo ([jump to Install](#install)) · 58 test groups pin exactly the blocking behaviors · this repo ships itself with these same gates daily · zero third-party runtime dependencies (the optional independent-acceptance layer excepted)

**[▶ Watch the terminal session recording · MP4, 46s](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** — the GIF preview autoplays; click it to open the 1080p master.

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="Real pi agent session on a genuine Node project: --min boundary bug → reproduce the red without touching source, present the plan for approval → user confirms → evidence-checked HC → first source edit → green → deliver all green → one commit + archive (46s, real model calls)"></a>

Real model calls, real gate execution — re-recording yields different content. That's a property, not a defect. The pipeline: `tools/record-demo.sh`.

## What it is — and what it isn't

The emerging abstraction (not a strict definition) is **agent = model + harness** — everything outside the model: the loop, the context, the tools, the controls (the definition used by [an arXiv source study of 11 coding agents](https://arxiv.org/abs/2609.00006)). By this equation there are two layers: the **inner harness** ships with the product and decides whether the agent can work; the **outer harness** is the extra layer users add on top for their own scenarios — the term [Martin Fowler's site](https://martinfowler.com/articles/harness-engineering.html) uses for it. **This repo is that outer layer** — it changes neither the model nor the pi runtime, and decides whether the agent's work can be trusted as a delivery: done-or-not, done-right-or-not, approved-by-whom, all machine-checkable and auditable after the fact.

In plain terms: **Pi runs the agent; pi Coding Harness manages how that agent works and delivers inside your specific project.**

Three clarifications:

- **Not a sandbox**: it stops unintentional drift and makes willful evasion costly, but it can't seal off an adversary — a speed bump, not a wall.
- **The exit code certifies process, not premise**: it proves the gates passed; whether the requirement itself is right is still yours to rule on at approval.
- **A perfect model still waits for approvals**: decision authority isn't a reliability question — sign-off was never the executor's to hold.

Why not assemble your own? A rules file alone can't enforce execution; test scripts alone can't cover direction and approvals. The value isn't one more check command — it's putting scattered rules, blocks, checks, and approvals into one complete loop:

| Approach | Solves | Missing |
|---|---|---|
| AGENTS.md only | Tells the agent what to follow | Whether it follows stays the model's call |
| Test scripts only | Whether code passes existing checks | No direction control, no interception, no approvals |
| Event hooks only | Run an action at a given moment | Point fixes — rules, blocks, and verdicts never see each other |
| pi Coding Harness | The three bound onto one task state (`.harness/tasks/current.md`) — traceable end to end | Channels outside coverage still aren't guaranteed (see Honest limits) |

## Mechanism overview: four self-disciplines, all externalized, run across the task lifecycle

Whether a model behaves is a probability problem; whether a mechanism blocks is a deterministic one — three research lines all reject betting on self-discipline: once context grows, even simple tasks degrade; under the pressure-testing setup, models from every vendor crossed boundaries in some scenarios, and the more capable ones schemed more deftly; claims have no natural bond to facts. Citations and numbers, split by research line: [docs/failures-design.md](docs/failures-design.md) (the forgetting and false-claim lines) · [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) (the pressure-tested overreach line). The system does one thing: move four things out of the model's head, summarized in the four-state table below.

![Four agent outputs, each taken over by an external mechanism — rule memory → disk artifacts re-read every turn; behavioral constraints → DENY/ASK/HC-GATE; outcome claims → verify/deliver exit codes; decisions → two human approvals plus independent review — converging into verifiable delivery: done? correct? approved by whom? how to re-check?](assets/diagrams/four-states-en.png)

| No longer left to the model | Externalized as | What you gain |
|---|---|---|
| Rules it remembers | Files on disk, re-read every turn | Forgetting loses its grip — verdicts don't depend on who still remembers |
| Boundaries it self-enforces | Judgment code executed before every tool call | Overreach within coverage goes from "shouldn't" to "blocked at execution" |
| Claims it makes | Machine-re-runnable evidence (exit codes, files, a ledger of every block) | Faking goes from free to: within coverage, anyone can check it by rerunning deliver.sh |
| Decisions it makes | Two formal appearances of the human | Irreversible decisions get a signatory |

One-line decode: **artifacts govern remembering, constraints govern acting, verdicts govern claiming, approvals govern deciding.** Six failure classes, one by one (what → why it happens → how the harness catches it): [docs/failures-design.md](docs/failures-design.md); the four targets' rationale and the residual faces no mechanism seals: [docs/targets-design.md](docs/targets-design.md) · [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md).

Then run the four externalizations across the task lifecycle — the human signs off exactly twice, at the two most expensive judgment points: the first decides what to build, the second whether to accept the delivery. Routine discussion, clarifications, and one-off confirmations of risky commands still involve you as needed; the formal signatures are these two:

![Delivery lifecycle: 1 Propose → Approval 1 rules on direction (HC-GATE blocks source until checked off) → 2 Apply: reproduce red, turn green → 3 Deliver: one command closes → Approval 2 rules on acceptance → 4 Archive; fallbacks: rejected direction returns to propose, a red deliver reruns narrow checks, a rejected acceptance returns to implementation or requirements](assets/diagrams/lifecycle-en.png)

**propose (spec) → ✋ approval 1 → apply (reproduce red → turn green, narrowest focused checks only) → deliver (one command closes) → ✋ approval 2 → archive.** The carrier is a single file, `.harness/tasks/current.md` — simultaneously your commitment, the agent's work order, and the gates' input. Until its human-confirmation (HC) checklist is approved item by item, source-file edits the agent issues through edit/write tools are blocked mechanically (the HC-GATE in the diagram); writes made outside that tool surface, e.g. via bash, still land in the observation plane at delivery — the gate-log ledger, the real diff, and the baseline check put them in front of review and independent acceptance (see Honest limits). The 46-second recording above walks exactly this line. Why this shape, and which gate each spec section feeds: [docs/spec-design.md](docs/spec-design.md).

Three things you'll actually lean on daily: every turn auto-checkpoints, `/restore` rewinds to any checkpointed turn; the checks matrix knows only "command + exit code" — swap Go / Node / Python, keep the machinery; logged incidents get re-run by verify every round, so the same failure shape is caught red the moment it recurs.

## Install

Requirements: a git repository; pi ≥1.5.2; node ≥22.6 (only for the `.ts` syntax gate).

```bash
npx -y pi-coding-harness@latest /path/to/your/project
```

- One command, idempotent; upgrading = rerunning the same command.
- Zero third-party dependencies in the core; the optional independent-acceptance layer (read-only qa / code-reviewer cross-review) needs `pi install npm:pi-subagents` (global scope) — skip it and every other gate works normally, minus the cross-check.
- User files are never overwritten: your checks matrix `.harness/checks.tsv` (the registered command list), AGENTS.md, etc. stay untouched (.gitignore gets only missing lines appended); machinery files upgrade by ownership — untouched ones sync automatically, ones you modified keep your version with the new copy dropped in a merge folder; cross-version upgrades print the behavior-breaking entries from the template CHANGELOG; one exception: the acceptance suite `tests/harness_test.sh` is engine-owned and force-syncs on upgrade (local edits recover via git history). More usage in [USAGE.md](USAGE.md).

### Quick Start

Restart the pi session after install — no need to study every mechanism first. Hand it one real small bug and you run the full loop:

> Fix the crash in the ××× endpoint when a parameter is empty. Write a failing test that reproduces it first, then deliver the fix.

Bigger changes start with a propose — the agent drafts the spec and a human-confirmation checklist, then **stops and waits for your approval** before touching any source:

> propose: I want retry with exponential backoff for the order service. Draft the plan and the list I need to confirm.

**First-run pass criteria (three steps)**: ① every turn opens with a status block (check count, baseline time, unchecked items) → ② the agent reproduces the red, touches no source, stops for approval → ③ after approval, `bash scripts/deliver.sh` closes all green with exit code 0. Anything off? Reply on the [feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6) — install friction is the top-priority bug class.

Note: the harness instruction files (skills/agents) are currently written in Chinese.

## Why trust these gates

- **58 test groups** pin each gate's blocking behavior (the suite is readable: [tests/harness_test.sh](tests/harness_test.sh)): a dedicated counterexample test nails even "always-green fake passes", and one group cross-checks the registered command shapes in both directions — every shape the rules doc claims is blocked must exist in the interception matrix, and every shape the matrix lists must appear in the doc; a registered promise that disagrees with a gate turns the suite red. Gates passing doesn't certify your business logic (that's AC-as-tests and your approval 2).
- **The repo runs on its own machinery**: every commit passes two human approvals and a green `deliver.sh` — what the README promises is what the repo enforces daily.
- For the full "why": the free companion book (Chinese), [*The Truth About AI Coding: It's Not the Model, It's the Missing Process*](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei) — the same machinery through one real trading-bot project; chapter 13 maps what it cannot guarantee.

## Honest limits

Three-way split: **machines guarantee** gate execution and re-runs within coverage; **humans guarantee** requirement direction, the real diff, acceptance sign-off; **nothing guarantees** adversarial evasion and uncovered channels. The four faces with no mechanical protection (spoken constraints, the transcription duty itself, transcription fidelity, deliberate circumvention) are listed one by one in [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6, each with an owner — the promise is every hole has a name, not that there are none. Numeric thresholds are empirical, not laws. The `npx` line means trusting npm's published-artifact integrity (fetch equals run); for stricter supply chains, use the clone fallback and read the script first — [SECURITY.md](SECURITY.md).

## Doc navigation

| You want to know | Read |
|---|---|
| How do I install and use it? | [USAGE.md](USAGE.md) (Chinese) |
| Why this design? defects → defenses map | [docs/harness-design.md](docs/harness-design.md) |
| Which part of the model does each mechanism fix? | [docs/targets-design.md](docs/targets-design.md) |
| What does it block, and what slips through? | [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6 |
| How do agents fail, one by one? | [docs/failures-design.md](docs/failures-design.md) |
| Why these six spec sections? | [docs/spec-design.md](docs/spec-design.md) |
| Why can an exit code mean "done"? | [docs/checks-design.md](docs/checks-design.md) · [docs/deliver-design.md](docs/deliver-design.md) |
| How do I customize baseline / TDD gate / incident log / diagnostics? | [baseline](docs/baseline-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md) · [diagnostics](docs/diagnostics-design.md) |

## Project status / Contributing

On the roadmap: go / node / python starter templates and in-session auto-onboarding — progress in [ROADMAP](.harness/tasks/ROADMAP.md) (Chinese) and good-first issues. Merge bar and contact: [CONTRIBUTING.md](CONTRIBUTING.md); feedback hub: [the pinned feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6).

## License

MIT
