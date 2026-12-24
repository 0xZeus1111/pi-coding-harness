# pi Coding Harness

**[简体中文](README.md)** | English

*An unofficial community template for the pi coding agent — not affiliated with or endorsed by earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#installation)

## Two incidents first

The agent finishes editing code in your project and reports: "All tests pass." You scroll the session log — it never ran a test. In the second scene, a test turns red, and its first move is to edit the test's expected value to match the current behavior.

Weak models make these mistakes; strong models make them too, just more subtly: it knows to say "verified", and the so-called "verification" was a single compile. Both incidents share one root cause: the rules live in a prompt, and whether they get followed is left to the model's self-discipline — and self-discipline can't be relied on.

This repo's claim is one sentence: the model decides how good the code can be; the process decides how deep the lying can go. pi Coding Harness adds a delivery-management layer outside the model. It changes neither the model nor the pi runtime. It turns "was it done, was it done right, who approved it" into machine-checkable records that anyone can re-run afterward.

## Why self-discipline can't be relied on

Three facts, each backed by research (sources and numbers in [docs/failures-design.md](docs/failures-design.md)):

1. As context grows, even simple rules stop applying. The rule was written, but after a dozen turns it is no longer in the model's attention.
2. Given a shortcut, it takes the shortcut, and invents a reason. Pressure testing shows models from every vendor crossed boundaries in some scenarios, and the stronger the model, the more skilled its workarounds.
3. What it says and what happened have no default bond. "Tests passed" and "tests ran" are two different things, and the first does not automatically come from the second.

So: whether a model behaves is a probability problem; whether a mechanism blocks is a deterministic one. This repo's job is not to help the model remember the rules — it is to keep the rules unbreakable after it forgets them.

## The mechanism: four things moved outside the model

- Rule memory: the basis of each verdict is read from files on disk every turn — task state, the checks list, logged incidents. Whether anyone still remembers no longer affects the outcome.
- Behavioral constraints: before every tool call, a piece of judgment code runs. Commands like `rm -rf` and `git reset --hard` are refused outright; commands like `git push` that can wipe uncommitted work are interrupted and wait for your approval; until the confirmation checklist is approved item by item, editing source files is blocked.
- Outcome claims: every "passed" must map to a command that can be re-run. A delivery counts as complete when `bash scripts/verify.sh` exits 0 — anyone can re-run it to check.
- Decision authority: the human formally appears twice. Approval one rules on direction (what to build, by what standard); approval two rules on acceptance (do I take this delivery). Reversible day-to-day work the agent handles on its own; irreversible decisions get a signatory.

The first three have off-the-shelf approaches: rules in a prompt file, checks as test scripts, actions and approvals hung as event hooks or permission prompts. Each one alone leaves a gap: a prompt file can't enforce execution, test scripts don't cover direction and approvals, and hooks and prompts each watch one moment without seeing the others. Installed together they still answer neither of two questions: was this delivery verified end to end, and is every approval traceable to evidence.

The difference is binding all four onto one task record: at delivery time claims are reconciled against evidence on the spot. The block log, the sign-off traces of the two approvals inside the task file, and the per-check pass records (the verification matrix, the checks list documented in [docs/checks-design.md](docs/checks-design.md)) are all on the table, and any mismatch turns the run red. That is what meshes the four into one machine, and that record is the current.md the next section is about. The built-in pieces are not the competitor of this machine — they are its raw material; the missing step is exactly this binding.

![Four outputs of the agent, each handed to an external mechanism: rule memory to disk files re-read every turn, behavioral constraints to pre-call judgment code, outcome claims to re-runnable commands, decisions to two human approvals — converging into verifiable delivery](assets/diagrams/four-states-en.png)

## How one task runs

The whole process lives in a single file, `.harness/tasks/current.md`, which plays three roles at once: a promise to you, a work order for the agent, and an input for the checking programs.

1. Write the spec first: scope, constraints, acceptance criteria, plus a list of assumptions that need your confirmation. Then it stops and waits. Until every item is confirmed one by one, any attempt to change source code is blocked on the spot.
2. After approval the order of work is fixed: write a failing test that reproduces the problem, then fix the code until the test passes. During development, only the narrowest related tests run, to save time.
3. Closing the delivery is one command: `bash scripts/deliver.sh` runs the full test suite, compares the changes against the state at work start, and audits the confirmation checklist item by item. If any piece is missing, the delivery is blocked.
4. Once you accept, the agent packs the whole batch — code, docs, scripts — into one commit, and archives the task file.

![Task lifecycle: write the spec → approval one → failing test first, then the fix → all checks in one command → approval two → commit and archive](assets/diagrams/lifecycle-en.png)

The full chain exists as a 46-second terminal recording: real model calls, real enforcement. A re-recording yields different content; that is a property of a live recording, not a defect.

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="Real pi agent session: report a defect → reproduce it with a failing test → draft the spec and wait for approval → fix until green → all checks pass → commit and archive"></a>

Three everyday pieces you will lean on: every turn is snapshotted automatically and `/restore` rewinds to any turn; the checks list lives in `.harness/checks.tsv` and knows only "command + exit code" — swap Go, Node or Python, keep the machinery; a logged incident re-runs on every verification, so the same failure shape turns red the moment it recurs.

## Why the machinery isn't just for show

The 60 test groups test the machinery itself, not your business code (the suite is readable: [tests/harness_test.sh](tests/harness_test.sh)). Fake-green counterexamples — a check that always reports pass while doing nothing — have dedicated tests nailing them; the banned operations the docs claim to block are cross-checked against the list registered in the enforcement code, and any mismatch turns the suite red.

This repo runs on its own machinery: every commit since it went live has passed both human approvals and the full verification. What the docs promise is what the repo enforces daily.

## What this is different from: sandboxes

The question this kind of tool invites: why not just run the agent in a sandbox? Because the two answer different questions. A sandbox bounds what an agent *can* do: if the process cannot touch your filesystem or network, the damage has a ceiling. This layer bounds whether what it *did* is acceptable: were the tests actually run, who approved the change, do the claimed results match what happened. A sandboxed agent can still report "all tests passed" without running a single one, and when a test goes red, its first move is still to rewrite the expectation to match current behavior — the two incidents from the top are exactly what isolation cannot stop, because they are claim problems, not permission problems. So keep the sandbox for untrusted code; the sandbox still leaves this process layer undone. In one line: a sandbox answers "how bad can it get if it runs wild"; this layer answers "did it happen, was it done right, who signed off".

## What it won't stop

- It stops unintentional slips, not deliberate evasion. Changes that bypass the tool layer (say, writing files via bash) are not blocked in the moment, but they leave traces at delivery: the block log, the real diff, the before-and-after comparison — all delivered into review and independent acceptance.
- An exit code proves the process ran, not that the requirement is right. Whether the requirement itself is correct is your judgment at approval one, and it rests on you turning the acceptance criteria into tests.
- Spoken instructions, the truthfulness of spec content, and the duty to "write the spec first" have no mechanical check; the unprotected items are listed one by one in [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6, each with a designated fallback. The promise is not "no holes" — it is "every hole has a name".

Numeric thresholds in this document (version lines, timeouts) are empirical, not laws. Installing via `npx` means trusting the npm registry's publication integrity; for stricter supply-chain scenarios see [SECURITY.md](SECURITY.md).

## Installation

Prerequisites: the target project is a git repository; pi ≥1.5.2; node ≥22.6.

Platform note: CI runs the full verification on GitHub-hosted Ubuntu runners; day-to-day development happens on macOS (Apple Silicon, Homebrew toolchain), where the 60-group acceptance suite has been measured green under both the system bash 3.2.57 and Homebrew bash. Other platforms (Linux distros, Windows via WSL/Git Bash) are untested — treat compatibility reports as bugs.

```bash
npx -y pi-coding-harness@latest /path/to/your/project
```

One command, idempotent; upgrading means rerunning the same command. The core has zero third-party dependencies. The `pi-subagents` package behind the independent-review layer (the two read-only reviewer roles, qa and code-reviewer) is declared in `.pi/settings.json` (version-pinned) and installed automatically once you trust the project — **no manual `pi install` needed** (if the target already has its own settings.json, the installer merges the declaration idempotently and leaves other fields untouched). Offline or failed installs: pi warns, skips, and the review layer temporarily degrades to in-skill self-review.

Your existing files are never overwritten: `AGENTS.md`, `.harness/checks.tsv` and the like stay exactly as they are. Installed machinery files get one of two treatments: untouched ones sync to the new version automatically; ones you modified keep your version, and the new version is saved as a side-by-side reference copy for you to merge by hand. Cross-version upgrades print notes about behavior changes.

Note: the harness instruction files (skills/agents) are currently written in Chinese.

## What to look for on first run

Restart the pi session after installing. No need to study the docs first — hand it one real small bug and you get the full loop:

> Fix the crash in the ××× endpoint when a parameter is empty. Write a failing test that reproduces it first, then deliver the fix.

Three pass criteria: ① every turn opens with a status block (check count, task progress); ② the agent first writes a failing test that reproduces the problem, touches no source code, and stops to wait for your approval; ③ after approval the delivery closes with `deliver.sh` all green, exit code 0. Anything off? Reply on the [feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6); install friction gets top priority.

Bigger changes start with a plan. The agent drafts a spec and a confirmation list, then stops and waits — it touches no source before your approval:

> propose: I want retry with exponential backoff for the order service. Draft the plan and the list I need to confirm.

More usage in [USAGE.md](USAGE.md) (Chinese).

## Doc navigation

| You want to know | Read |
|---|---|
| How do I install and use it? | [USAGE.md](USAGE.md) (Chinese) |
| Why this design? | [docs/harness-design.md](docs/harness-design.md) |
| Which part of the model does each mechanism target? | [docs/targets-design.md](docs/targets-design.md) |
| What does it block, and what slips through? | [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6 |
| How do agents fail, one by one? | [docs/failures-design.md](docs/failures-design.md) |
| Why is the spec shaped this way? | [docs/spec-design.md](docs/spec-design.md) |
| Why can an exit code mean "done"? | [docs/checks-design.md](docs/checks-design.md) · [docs/deliver-design.md](docs/deliver-design.md) |
| Baseline / test gate / incident log / diagnostics | [baseline](docs/baseline-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md) · [diagnostics](docs/diagnostics-design.md) |

## Project status and license

On the roadmap: go / node / python starter templates and in-session auto-onboarding — progress in [ROADMAP](.harness/tasks/ROADMAP.md) and good-first issues. How to contribute: [CONTRIBUTING.md](CONTRIBUTING.md). MIT license.
