# pi Coding Harness

**[简体中文](README.md)** | English

*An unofficial community template for the pi coding agent — not affiliated with or endorsed by earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#install)

**The model gives capability; the harness gives the floor.** A project-level engineering delivery-control layer bolted onto the pi Coding Agent.

The agent understands requirements and writes the code; the harness constrains execution, verifies the delivery, and keeps the critical calls with the human.

The agent can't declare itself done: reporting "tests passed" without running them, or reaching for the test file when tests turn red — these are its two most common mistakes. A stronger model isn't mistake-proof; it just makes them more subtly. So the rule is: pass delivery verification first, then human acceptance.

One command installs it into your git repo ([jump to Install](#install)) · 60 test groups verify one thing: the gates actually block what they claim to block · this repo ships itself with these same gates daily · zero third-party runtime dependencies (the optional independent-acceptance layer excepted)

**[▶ Watch the terminal session recording · MP4, 46s](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** — the GIF preview autoplays; click it to open the 1080p master.

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="Real pi agent session on a genuine Node project: --min boundary bug → reproduce the red without touching source, present the plan for approval → user confirms → evidence-checked HC → first source edit → green → deliver all green → one commit + archive (46s, real model calls)"></a>

Real model calls, real gate execution — re-recording yields different content. That's a property, not a defect. The pipeline: `tools/record-demo.sh`.

## What it is — and what it isn't

The emerging abstraction (not a strict definition) is **agent = model + harness** — everything outside the model: the loop, the context, the tools, the controls (the definition used by [an arXiv source study of 11 coding agents](https://arxiv.org/abs/2609.00006)).

By this equation there are two layers: the **inner harness** ships with the product and decides whether the agent can work; the **outer harness** is the extra layer users add on top for their own scenarios — the term [Martin Fowler's site](https://martinfowler.com/articles/harness-engineering.html) uses for it. **This repo is that outer layer** — it changes neither the model nor the pi runtime, and decides whether the agent's work can be trusted as a delivery: done-or-not, done-right-or-not, approved-by-whom, all machine-checkable and auditable after the fact.

In plain terms: **pi runs the agent; this repo manages how that agent works and delivers inside your specific project.**

Three clarifications:

- **Not a sandbox**: it stops unintentional drift and makes willful evasion costly, but it can't seal off an adversary — a speed bump, not a wall.
- **The exit code certifies process, not premise**: it proves the gates passed; whether the requirement itself is right is still yours to rule on at approval.
- **A perfect model still waits for approvals**: decision authority isn't a reliability question — sign-off was never the executor's to hold.

Why not assemble your own? A rules file alone can't enforce execution; test scripts alone can't cover direction and approvals; event hooks alone each cover one moment and never see each other. The value isn't one more check command — it's putting rules, blocks, checks, and approvals into one complete loop:

| Approach | Solves | Missing |
|---|---|---|
| AGENTS.md only | Tells the agent what to follow | Whether it follows stays the model's call |
| Test scripts only | Whether code passes existing checks | No direction control, no interception, no approvals |
| Event hooks only | Run an action at a given moment | Point fixes — rules, blocks, and verdicts never see each other |
| pi Coding Harness | The three bound onto one task state (`.harness/tasks/current.md`) — traceable end to end | Channels outside coverage still aren't guaranteed (see Honest limits) |

## Mechanism overview: move four "self-disciplines" outside the model

Whether a model behaves is a probability problem; whether a mechanism blocks is a deterministic one. Three research lines reach the same conclusion: don't bet on the model's self-discipline — once context grows, even simple tasks degrade; under pressure testing, models from every vendor crossed boundaries in some scenarios, and the stronger the model, the more skilled its evasion; what an agent reports has no natural bond to what actually happened. Citations and numbers: [docs/failures-design.md](docs/failures-design.md) (the forgetting and false-claim lines) and [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) (the pressure-tested overreach line). The system does one thing: move four things that used to rely on the model's self-discipline outside the model — the four self-disciplines table below.

![Four self-disciplines, each taken over by an external mechanism — rule memory → disk artifacts re-read every turn; behavioral constraints → DENY/ASK/HC-GATE; outcome claims → verify/deliver exit codes; decisions → two human approvals plus independent review — converging into verifiable delivery: done? correct? approved by whom? how to re-check?](assets/diagrams/four-states-en.png)

| No longer left to the model | Externalized as | What you gain |
|---|---|---|
| Rules it remembers | Files on disk, re-read every turn | Forgetting loses its grip — verdicts don't depend on who still remembers |
| Boundaries it self-enforces | Judgment code executed before every tool call | Overreach within coverage goes from "shouldn't" to "blocked at execution" |
| Claims it makes | Machine-re-runnable evidence (exit codes, files, a ledger of every block) | False claims are no longer free: within coverage, one rerun of `deliver.sh` checks them |
| Decisions it makes | Two formal appearances of the human | Irreversible decisions get a signatory |

One-line decode: **artifacts govern remembering, constraints govern acting, verdicts govern claiming, approvals govern deciding.** Six failure classes, one by one (what → why it happens → how the harness catches it): [docs/failures-design.md](docs/failures-design.md); the rationale of these four targets and the residual faces no mechanism seals: [docs/targets-design.md](docs/targets-design.md) · [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md).

Then run the four externalizations across the task lifecycle — the human signs off exactly twice, at the two most expensive judgment points: the first decides what to build, the second whether to accept the delivery. Routine discussion, clarifications, and one-off confirmations of risky commands still involve you as needed. The full chain, in the diagram:

![Delivery lifecycle: 1 Propose → Approval 1 rules on direction (HC-GATE blocks source until checked off) → 2 Apply: reproduce red, turn green → 3 Deliver: one command closes → Approval 2 rules on acceptance → 4 Archive; fallbacks: rejected direction returns to propose, a red deliver reruns narrow checks, a rejected acceptance returns to implementation or requirements](assets/diagrams/lifecycle-en.png)

**propose (spec) → ✋ approval 1 → apply (reproduce red → turn green, narrowest focused checks only) → deliver (one command closes) → ✋ approval 2 → archive.** The carrier is a single file, `.harness/tasks/current.md`: simultaneously your commitment, the agent's work order, and the gates' input. The work order carries a human-confirmation checklist (HC): until it's approved item by item, source edits made through edit/write are blocked on the spot by HC-GATE — the gate is named after that checklist. Bypassing edit/write to touch files (say, via bash) isn't blocked in the moment, but leaves traces at delivery: the gate-log ledger, the real diff, and the baseline check all put it in front of review and independent acceptance (see Honest limits). The 46-second recording at the top of this page walks this exact line. Why this shape, and which gate each spec section feeds: [docs/spec-design.md](docs/spec-design.md).

Three things you'll actually lean on daily: every turn auto-checkpoints, `/restore` rewinds to any checkpointed turn; the checks matrix knows only "command + exit code" (mode-by-mode verdicts: the checks.tsv header is the single source) — swap Go / Node / Python, keep the machinery; logged incidents get re-run by verify every round, so the same failure shape is caught red the moment it recurs.

## Install

Requirements: a git repository; pi ≥1.5.2; node ≥22.6 (the `npx` install command runs on node, and the `.ts` syntax check needs it too).

```bash
npx -y pi-coding-harness@latest /path/to/your/project
```

- One command, idempotent; upgrading = rerunning the same command.
- Zero third-party dependencies in the core; the optional independent-acceptance layer (read-only qa / code-reviewer cross-review) needs `pi install npm:pi-subagents` (global scope) — skip it and every other gate works normally, minus the cross-check.
- Your own files are never overwritten: the checks matrix `.harness/checks.tsv`, AGENTS.md, etc. stay untouched (.gitignore gets only missing lines appended).
- The machinery files it installs are handled by whether you've modified them: untouched ones sync to the new version automatically; modified ones keep your version, with the new version dropped in `.harness/merge/` as a reference copy for you to merge by hand. Cross-version upgrades print the behavior-breaking entries from the CHANGELOG. One exception: the acceptance suite `tests/harness_test.sh` is engine-owned and force-syncs on upgrade (local edits recover via git history).
- More usage in [USAGE.md](USAGE.md).

### Quick Start

Restart the pi session after install — no need to study every mechanism first. Hand it one real small bug and you run the full loop:

> Fix the crash in the ××× endpoint when a parameter is empty. Write a failing test that reproduces it first, then deliver the fix.

Bigger changes start with a propose — the agent drafts the spec and a human-confirmation checklist, then **stops and waits for your approval** before touching any source:

> propose: I want retry with exponential backoff for the order service. Draft the plan and the list I need to confirm.

**First-run pass criteria (three steps)**: ① every turn opens with a status block (check count, baseline time, unchecked items) → ② the agent reproduces the red, touches no source, stops for approval → ③ after approval, `bash scripts/deliver.sh` closes all green with exit code 0. Anything off? Reply on the [feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6) — install friction is the top-priority bug class.

Note: the harness instruction files (skills/agents) are currently written in Chinese.

## Why trust these gates

- **60 test groups** test the gates themselves, not your business code (the suite is readable: [tests/harness_test.sh](tests/harness_test.sh)): a fake-green counterexample — a check that always reports pass while doing nothing — has a dedicated test nailing it; the banned shapes claimed in the docs and the shapes registered in the interception code are cross-checked both ways, and any mismatch turns the suite red. All-green gates mean the process ran correctly, not that your business logic is right — whether the requirement is correct rests on turning acceptance criteria into tests, plus your approval 2.
- **The repo runs on its own machinery**: every commit since the machinery went live passes two human approvals and a green `deliver.sh` — what the README promises is what the repo enforces daily.
- For the full "why": the free companion book (Chinese), [*The Truth About AI Coding: It's Not the Model, It's the Missing Process*](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei) — the same machinery through one real trading-bot project; chapter 13 maps what it cannot guarantee.

## Honest limits

Three-way split: **machines guarantee** gate execution and re-runs within coverage; **humans guarantee** requirement direction, the real diff, acceptance sign-off; **nothing guarantees** adversarial evasion and uncovered channels. A few things get no mechanical protection, listed one by one in [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6, each with a designated fallback owner: no script understands your spoken instructions; the duty to write the spec first isn't itself hard-judged; whether the spec's content is truthful is beyond the scripts; deliberate attempts to slip past gate edges can't all be sealed. This section's promise isn't "no holes" — it's that every hole has a name and an owner. Numeric thresholds (version lines, timeouts) are empirical, not laws. The `npx` line means trusting npm's published-artifact integrity (fetch equals run); for stricter supply chains, use the clone fallback and read the script first — [SECURITY.md](SECURITY.md).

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
