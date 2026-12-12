# pi Coding Harness

**English** | [简体中文](README.md)

*An unofficial community template for the pi coding agent — not affiliated with, or endorsed by, earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#how-it-differs)

When an agent reports "tests passed," it may never have run them. This template turns "is the task done" into a machine decision: exit codes, independent review, and two human approvals — not the agent's wording. Once installed, you just talk to pi.

![Real pi agent session: propose → write failing test first → delivery blocked → self-repair → all green → commit & archive → evidence-based report (31s, real model calls)](assets/demo.gif)

The GIF is a real recording, not a scripted demo: real model calls, real gate blocks. Re-record and the content changes — that's a feature, not a bug. Pipeline: `tools/record-demo.sh`.

## What you get

- **False "done" gets blocked**: closing a task runs one command through six gates in fail-fast order; any red blocks delivery (gate list and real output: walkthrough in [USAGE.md](USAGE.md) §2.3, Chinese). If the agent forgets, a pre-stop hook verifies anyway. Every command in the report is yours to re-run and audit.
- **Forgetting rules / taking shortcuts gets hard**: verification state is injected into every turn, 8 skills follow fixed steps, forbidden commands are rejected at `tool_call` time; source edits stay blocked until the confirmation checklist is fully answered (HC-GATE).
- **Pitfalls become gates**: say "记坑" (log the pit) and it's stored in five fields (definitions single-sourced in the `scripts/memory.sh` header); the Detection command auto-registers into the verification matrix — the same pit recurring is a process failure, not an overtime failure.
- **High-risk deliveries get independent acceptance**: read-only qa and code-reviewer subagents cross-check "self-report vs evidence" — the producer is never the acceptor.

Four defense layers against four structural defects (rule forgetting / constraint evasion / self-review failure / false completion). Full mechanics: [docs/harness-design.md](docs/harness-design.md) (Chinese); step-by-step walkthrough: [USAGE.md](USAGE.md) (Chinese).

## Running in three minutes

Prerequisites: your project is a git repo; pi ≥1.5.2; node ≥22.6 (only for the `.ts` syntax gate).

```bash
npx -y pi-coding-harness /path/to/your-project
```

One command fetches the full package from npm and installs it into your project — no clone needed (offline fallback: clone, then `bash pi-coding-harness/tools/install.sh /path/to/your-project`; same source, same semantics as the npx entry). The installer copies only the harness machinery and **never touches your existing files** (your own AGENTS.md gets the template rules placed alongside as AGENTS.harness.md for manual merge). Idempotent; refuses non-git targets. Don't `cp -r` everything — that overwrites your README and package.json.

The rest is conversation (restart the pi session):

1. **Set the exam** — "read my stack and test commands, fill in `.harness/checks.tsv`." The agent drafts; you approve each line.
2. **Propose** — "propose: \<your task\>". A six-section spec plus a to-confirm checklist; work starts only after you answer every item (**approval 1**).
3. **Execute** — "开工" (go). Baseline snapshot, failing test first, six gates at delivery, a fixed four-section report.
4. **Accept** — the report is trustworthy because you can re-run `bash scripts/deliver.sh` yourself and read the exit code. Say "通过，提交并归档" (**approval 2**).

Installer guarantees in detail, the full first-task walkthrough, troubleshooting: [USAGE.md](USAGE.md).

## Why trust these gates

- **32 test groups pin behavior, not vibes**: every gate's blocking and verdict logic has assertions, including anti-fake-green cases (a checker that always exits 0 without doing work must FAIL; HC checks without user-reply evidence must block). HC verdict lives in one place — `scripts/tasklist.sh --audit`, with deliver and harness-guard as callers; the contract is its header comment, and the equivalence matrix (grid-sampled from the old three implementations) is pinned by tests.
- **This repo runs on its own machinery**: every commit passes propose, two approvals, and a green deliver; the CI is three lines — it just runs the full gate suite. What the docs promise is what this repo does daily.

Actual delivery output: walkthrough in [USAGE.md](USAGE.md) §2.

## How it differs

| Common approach | Its gap | Here |
|---|---|---|
| A well-written AGENTS.md / prompt rules only | Fades as context grows; agents rationalize around it | Beyond rules: interception, exit-code hard judgment, independent acceptance |
| CI after commit | The problem already happened in-session; after-the-fact is expensive | Post-edit diagnostics, pre-stop verification, dangerous commands rejected on the spot |
| Telling the agent "remember to run tests" | Voluntarism equals nothing | deliver exit codes; false claims force continued repair |
| Full autonomy | Key decisions go unguarded | Two human approvals + HC-GATE mechanical blocking |
| Pitfalls logged in a wiki | Humans read it, agents don't; pits recur | Detection auto-registered into gates; recurrence blocks |

In one line: a language-agnostic, zero-third-party-dependency constraint layer for pi. No pi source changes — only its native mechanisms (skills, extensions, subagents), so the upgrade surface stays small.

## How it's shaped

```mermaid
flowchart TB
    P["propose"] -- "✋ Approval 1" --> A["apply"] -- "✋ Approval 2" --> R["archive"]
    subgraph defense["Four defense layers (everything stays inside the cage, each layer backs up the last)"]
        direction LR
        L1["Soft rules<br/>AGENTS.md + .pi/skills/ (8)<br/>spoken to human & model, forgettable"]
        L2["Temporal force<br/>.pi/extensions/ (5)<br/>tool_call blocking / pre-stop checks"]
        L3["Hard verdicts<br/>scripts/verify.sh exit codes<br/>facts decide, evidence chain holds"]
        L4["Independent review<br/>qa + code-reviewer (2)<br/>producer ≠ acceptor"]
    end
    A --- defense
```

This is the compact view. The full diagram (four layers mapped to four defects, with the backstop chain) and the "no single layer suffices" argument live canonically in [docs/harness-design.md](docs/harness-design.md) §2.

## FAQ

**Non-Go/Node projects?** Works. The matrix only knows "command + exit code" — any language, any toolchain.

**Will it slow me down?** Development runs the narrowest focused checks only; one deliver command at the end, with content-fingerprint caching. Measured: ~30s per delivery.

**Relation to `pi install npm:pi-coding-harness`?** That command only wires extensions and skills into your pi session (quick preview). The full loop — installing gates, approvals, and memory files into your project — is the single `npx` line above, from the same npm package, no clone. Also recommended: `pi install npm:pi-subagents`, otherwise the independent-acceptance layer is documentation only.

## Honest boundaries

This defends against unintentional violations, not adversarial behavior: interception is a speed bump, not a sandbox — deliberate bypasses fall back to exit codes and independent review. Numeric thresholds are empirical, not laws. The `npx` line means trusting the npm registry for published-artifact integrity (fetch equals run); for stricter supply-chain auditability, use the clone fallback and read the script before running. Rationale: [docs/harness-design.md](docs/harness-design.md); security wording: [SECURITY.md](SECURITY.md).

## Roadmap

- [x] Real-session demo GIF + reproducible recording pipeline (`tools/record-demo.sh`)
- [x] English README + npm publish + self-hosted CI
- [x] Whitelist installer (v0.1.2, replaces `cp -r`)
- [x] One-line npm installer (`npx` thin shell forwarding to the installer; install paths converged; live since v0.1.3)
- [ ] In-session onboarding: extension detects an un-installed project and suggests the one-line install
- [ ] Starter templates: checks.tsv baselines for go, node, python
- [x] Example repo: full propose → apply → archive walkthrough ([pi-harness-example](https://github.com/0xZeus1111/pi-harness-example): one npx install, one real ticket, audit trail throughout)
- [ ] USAGE.md English edition

## Contributing

1. Open an Issue (or use Discussions) with the scenario and expected behavior; for bugs, attach `bash scripts/verify.sh` output.
2. Fork, change, `bash tests/harness_test.sh` green — this repo's own discipline applies: behavior changes start with a red test.
3. PR with one line on what and why; user-visible behavior breaks get a [CHANGELOG.md](CHANGELOG.md) line.

Full merge bar and where to ask questions: [CONTRIBUTING.md](CONTRIBUTING.md).

Design lineage and invariants live in [AGENTS.md](AGENTS.md) — that file is for the agent, this one for humans.

## License

MIT
