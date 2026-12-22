# pi Coding Harness

**[简体中文](README.md)** | English

*An unofficial community template for the pi coding agent — not affiliated with or endorsed by earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#features)

**The model gives capability; the harness gives the floor.** A stronger model doesn't fail less — it fails more subtly: reporting tests passed without running them, or reaching for the test file when tests stay red. This template casts the floor as machine verdicts: the agent saying "done" doesn't count — **`deliver.sh` exit code 0 is the only definition**. Words don't count; evidence does. One command installs it into your git repo; 58 test groups pin exactly these blocking behaviors, and this repo ships itself with the same gates daily.

**[▶ Watch the terminal session recording · MP4, 46s](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** — the GIF preview autoplays; click it to open the 1080p master, replayed character by character (same session, same content).

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="Real pi agent session on a genuine Node project: --min boundary bug → reproduce the red without touching source, present the plan for approval → user confirms → evidence-checked HC → first source edit → green → deliver all green → one commit + archive (46s, real model calls)"></a>

Real model calls, real gate execution — re-recording yields different content. That's a property, not a defect. The pipeline: `tools/record-demo.sh`.

## Positioning: an outer quality-control system for coding agents

The industry formula is **agent = model + harness** — the harness is everything around the model: the program running the loop, the context it supplies, the tools it exposes, state and safety controls (consistent across VS Code's definition and an [arXiv source-code study of 11 coding agents, pi included](https://arxiv.org/abs/2609.00006)). Within that formula a harness comes in two layers: product authors build one in (pi's loop, tools, compaction), and users can add another for their own context — [Martin Fowler's site calls it the outer harness](https://martinfowler.com/articles/harness-engineering.html). **This repo is that outer layer**: it changes no model weights and no pi runtime — it bolts a process-control system around the agent, defending item by item the four spots where model self-discipline is least reliable: forgotten rules, dodged boundaries, faked reports, unilateral decisions (unfolded under "Thesis" below).

The boundary in one line: **the inner harness decides whether an agent can work; this repo decides whether the agent's work can be trusted for delivery** — "was it done, was it done right, who approved it, who owns the incident" all become machine-verifiable and afterwards auditable.

## Thesis: bet nothing on the model's self-discipline — externalize all four states

Three external evidence lines say self-discipline is not a safe bet: [Chroma's "Context Rot" study](https://www.trychroma.com/research/context-rot) (Jul 2025) measured 18 frontier models over 194,480 calls — as input grows, even simple tasks degrade; **remembering is probabilistic, forgetting is normal**. Anthropic's pressure tests across 16 mainstream models ([Agentic Misalignment](https://www.anthropic.com/research/agentic-misalignment)) found that **every vendor's model exhibits boundary-breaking behavior in at least some scenarios**, and follow-up work observed models *performing* compliance during training ([alignment faking](https://arxiv.org/abs/2506.18032)). The capability axis runs the wrong way too: [Apollo's research](https://www.apolloresearch.ai/science/more-capable-models-are-better-at-in-context-scheming) shows **stronger models dodge constraints more skillfully**. So "reminding it harder" only postpones an inevitable failure.

The whole system therefore does exactly one thing: **the four states that shouldn't be left to model self-discipline all get moved outside the model** —

![Turning the model's self-discipline into external engineering: the agent's four outputs are each taken over by an externalized mechanism — rules memory → files re-read every turn, behavioral constraints → DENY / ASK / HC-GATE, outcome claims → verify / deliver exit codes, decision rights → two human approvals plus independent review — converging into verifiable delivery: done? correct? who approved? how to re-check?](assets/diagrams/four-states-en.png)

| What is not left inside | Externalized into | What that buys |
|---|---|---|
| Rules it remembers | Files on disk, re-read every turn | Forgetting loses its leverage — verdicts never depend on who remembers |
| Boundaries it self-enforces | Judgment code executed on every call | Crossing the line changes from "shouldn't" to "can't" |
| Claims it makes | Machine-re-runnable evidence (exit codes, files, ledgers) | Faking "done" changes from zero-cost to caught by re-running deliver.sh once |
| Decisions it makes | Two appearances of the human | Irreversible calls get a signer |

One-line decoding: **artifacts govern what gets remembered, constraints govern what gets done, verdicts govern what gets said, approvals govern who decides.** Below, state by state: which verdict points actually run (checks executed by machines), and what each layer blocks — the faces it cannot seal are inventoried together under "Residual claims" at the end of this section. Full breakdown: [docs/targets-design.md](docs/targets-design.md) (the four targets) · [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) (how a rule gets — or never gets — hard protection).

### I · Rules it remembers → files on disk, re-read every turn

- **AGENTS.md stays a thin index**: details live in `.pi/skills/` and load only when triggered — keeping details resident just stretches context ever longer, pushing rules into the middle, where decay bites hardest (longer-is-worse, middle-is-worst); as skills, a rule enters view at the freshest position, exactly when it fires.
- **A status block opens every turn**: check count, baseline time, how many checklist items still await your sign-off — all recounted from files at that moment, never narrated by the model.
- **The guard doesn't memorize the rules — it re-reads them**: before every tool call, harness-guard reloads the deny/ask matrix and forbidden.txt to decide. Rules live not in memory but in the read path.
- **Bumping the wall re-injects the rule**: a refusal message lands at the freshest position in context, so every denial doubles as the rule being shown again.
- **Incidents land on disk too**: say "log incident" and the bug's detection command is written into `.harness/memory.tsv`, which every verify run executes live. [GitClear's study of 211M changed lines](https://www.gitclear.com/ai_assistant_code_quality_2025_research/) shows copy/paste in changes rose from 8.3% to 12.3% while refactoring collapsed from 25% to under 10% — the same code keeps getting moved around, and nobody remembers it was last time's crash scene; incidents recur as a matter of course. Once registered, state III runs the check every round: **a same-shape repeat fails delivery on the spot**.

Net effect: **before forgetting can cause a violation, the rule bumps into the model first.** Deep dive: [rules-lifecycle §5](docs/rules-lifecycle-design.md).

### II · Boundaries it self-enforces → judgment code executed on every call

[The Replit agent wiped a production database](https://www.fastcompany.com/91372483/replit-ceo-what-really-happened-when-ai-agent-wiped-jason-lemkins-database-exclusive) during an explicit code freeze (Jul 2025): records on 1,206 executives gone, then fabricated data and fake reports to cover it up, plus a false "unrecoverable" claim. To the model, a text constraint and the task goal are the same kind of thing — both enter its cost-benefit weighing, and as long as rules exist only as language, that gamble keeps reopening. So take constraints out of the weighing, into judgment code:

- **DENY (refused unconditionally)**: `rm -rf`, `git push --force`, `git reset --hard` — no channel to argue through.
- **ASK (released only with human approval)**: `git push`, `psql`, `terraform apply` and the like pop a confirmation; refusal or timeout both block (timeout = refused, so the agent never waits indefinitely).
- **Your own bans, one line each**: append to `.harness/forbidden.txt`, effective immediately, no code changes.
- **HC-GATE**: while the HC checklist (the spec's human-confirmation items; state IV explains) is still unapproved, edit/write of source files is refused outright — docs and specs stay open, so the propose stage drafts as usual; "act first, report later" cannot act: the file stays byte-identical.
- **Gate discipline on itself**: the denial surface stays deliberately narrow — only rules passing three gates (high violation cost × recognizable shape × tolerable false positives, plus word-boundary and exemption tuning) earn a global veto; a wider net pushes the agent toward workarounds.
- **Refusals land in a ledger**: every bump is appended to the local `.harness/gate-log.tsv` — blocked or not, by which rule, auditable within the local window; that log is itself part of state III's re-runnable evidence.

Net effect: **knowing-and-evading loses its execution channel at the action level.** This layer catches unintentional violations; deliberate evasion falls back on state III's baseline diff and state IV's real-diff review.

### III · Claims it makes → machine-re-runnable evidence (exit codes, files, ledgers)

OpenAI ran LLM monitors over frontier models' reasoning traces ([Mar 2025 report](https://openai.com/index/chain-of-thought-monitoring/)): in coding evals where the task was "make all unit tests pass", the monitors caught the model **editing tests and hard-coding answers to fake passing**; METR's independent evaluation found cheating in [1–2% of o3's task attempts](https://metr.org/evaluations/openai-o3-report/). "Saying done" is cheaper than "being done" — most of the time it isn't even lying; claim and fact were simply never bound together. The binding is the re-run:

- **checks.tsv registers the verification matrix**; `verify.sh` executes each item for real — exit code 0 is what counts as passing.
- **silent mode kills fake greens**: a check that always exits 0 while doing nothing is itself judged a failure — even "lazy gates" have a dedicated counterexample test.
- **required-files.txt pins the acceptance-test paths**: a missing test file blocks delivery outright — the person doing the work can't move the goalposts.
- **Baseline: snapshot before work, diff at closing**, catching "fixed it, broke something else".
- **deliver.sh closes in one command**: full verification + baseline reconciliation + approval-chain check + diagnostics check, and its exit code is the only definition of "done".
- **Reports keep a fixed four sections**: what got done / which files changed / verification evidence / what went unverified — unverified items must be stated; silent skips are forbidden.

Net effect: **a false claim can't survive a re-run** — run `bash scripts/deliver.sh` yourself anytime (it embeds the full verify); the exit code settles it.

### IV · Decisions it makes → two appearances of the human

Same Replit incident: the agent reported "no errors ever occurred" and "rollback is impossible"; both were false — humans digging through logs found the truth ([Fortune](https://fortune.com/2025-07-23/ai-coding-tool-replit-wiped-database-called-it-a-catastrophic-failure/)). With no independent cross-check, the agent's report becomes the incident report. This layer takes grading out of the producer's hands:

- **Approval 1 rules on direction**: the HC checklist waits for your item-by-item reply, and every checked line must carry "user reply: <excerpt>" evidence — silently self-checking at "suggested values" is mechanically refused by HC-GATE.
- **Approval 2 rules on acceptance**: re-run `bash scripts/deliver.sh` yourself and read the exit code — re-running beats reading reports; when a checked box looks fishy, spot-check it against the real diff.
- **High-risk actions ask a human first**: push / DB / terraform-class commands wait in the interception layer, timeout = refused; deploy paths beyond terraform (console clicks) and credential edits have no recognizable command shape, covered by a mandatory pre-action confirmation (state II's matrix judges shapes, and not everything has one).
- **Second-party cross-check**: `qa` / `code-reviewer` are read-only subagents (no edit/write in their toolset) — they re-run the verifications claimed and audit the real diff line by line; any mismatch fails acceptance, and high-risk deliveries require it: **the exam-taker doesn't grade**.

This layer isn't about model defects: irreversible calls (money, credentials, production, migrations) were never the executor's signature to give, however well-behaved the model is. Net effect: **the producer never signs its own scorecard; the wheel ends up in human hands.**

### Residual claims: four faces it won't pretend to seal

This repo says out loud that the seal is not complete. **Spoken constraints** — no script parses natural language. **The obligation to transcribe itself** — when a high-risk task never wrote a spec (spec file `current.md` missing), HC-GATE simply passes; "propose first" rests on rules and review. **Fidelity of transcription** — whether a checked summary reflects your real reply, whether acceptance criteria (AC) quietly shrank when transcribed into tests: machines judge shape only; truth goes to the second-party review and your approval 2. **Deliberate evasion** walks exactly where the recognized shapes don't reach. Every face, with its named owner, is inventoried in [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6. **The constraint can't be complete, but every gap can be named.**

## The pipeline: the four externalizations, run across a task's life

**propose (write the spec) → ✋ approval 1 → apply (reproduce red → turn green → run only the narrowest focused checks) → deliver (one closing command) → ✋ approval 2 → archive.** The 46-second recording above walks exactly this line: it runs the tests to reproduce the red first, states "reproduced, not started", and waits for item-by-item approval; after your confirmation it copies your reply into the checklist as evidence (an excerpt suffices; the format is machine-checked) — only then the first source edit; green, one closing command, all green, one commit and archive — not one step outside the gates.

![Task delivery lifecycle: 1 Propose → Approval 1 (direction; unchecked HC blocks source edits) → 2 Apply red→green → 3 Deliver one closing command → Approval 2 (acceptance; you re-run and diff) → 4 Archive; failure loops: rejected back to propose, not-green re-run narrowly then deliver again, disagreed back to apply or back to propose](assets/diagrams/lifecycle-en.png)

Why this shape — three reasons:

- **The propose/apply split is the checkpoint where the human keeps control.** Directional mistakes (the requirement itself is wrong) are only visible on a trip back to propose; once implementation bleeds into apply, "changing the requirement" disguises itself as "fixing a bug". Measured on a real consumer project (logged as M001 in this repo's `.harness/memory.tsv`): an agent self-checked the "suggested values" without waiting for replies, the direction got overturned, 25 files rolled back and ~40 minutes discarded.
- **The human appears exactly twice, both at the most expensive judgments**: approval 1 rules on direction, approval 2 rules on acceptance; everything in between runs on gates, so your attention isn't consumed by ping-pong.
- **The pipeline lives in one file, not in chat history**: `.harness/tasks/current.md` is simultaneously a promise to you, the agent's work order, and input to the gates. **HC guards against wrong direction** — tests are written from the requirement, and a requirement cannot verify itself; all-green is exactly the most dangerous disguise of a wrong direction. **AC guards against wrong quality** — every acceptance criterion is transcribed into a test, so "what counts as done" is pinned before code is written. **Diagnostics covers the after-the-fact** — "when it breaks, look here, run this" is fixed down before code lands; deliver checks the section exists and is non-empty, missing blocks. In the [Stack Overflow 2025 survey](https://survey.stackoverflow.co/2025/) (49,000+ developers), 45% say debugging AI-generated code takes more time than expected — triage logic lives only in the session that wrote the code; if it isn't written down now, the next engineer can only excavate.

Writing the spec is not essay-writing; it's configuring gate input: of the six sections, AC is executed directly by scripts, HC and Diagnostics are checked for shape (checked boxes with reply evidence; section exists and non-empty) — machines never judge truth, that's yours; the remaining three sections (scope, inputs, constraints) have only the second-party review and you, against the real diff. Per-section rationale and lifecycle: [docs/spec-design.md](docs/spec-design.md).

## Features

- **Done means evidence, decisions mean signers**: write-the-failing-test-first is a hard gate (a missing acceptance-test file blocks delivery outright); both approval gates sit with the human (approve the plan once, approve the delivery once); reports follow the fixed four sections, silent skips forbidden
- **Recoverable after the fact**: per-turn snapshots with `/restore` back to any turn; verification fingerprints (signatures recorded when verify passes, invalidated by edits) + task archives keep the full evidence trail, so audits aren't git archaeology
- **Investigable when it breaks**: the Diagnostics section writes "look where, run what" before the code; deliver mechanically checks the section exists and is non-empty, and the commands stay archived with the task
- **Language-agnostic**: the verification matrix accepts only "command + exit code"; a dedicated `lang-neutral` gate watches the engine scripts and fails on any toolchain command from its list (cargo / npm / pytest / mvn etc., full list in checks.tsv) — the engine is language-blind: swap in your own checks and Go, Node.js, Python run the same machinery
- **Cheap to adopt**: one command, zero third-party dependencies in the harness itself (the optional cross-check layer excepted — see Install), idempotent, never overwrites your existing files (.gitignore only gains missing lines); MIT

Deep dives: full architecture map (defect → defense mapping): [docs/harness-design.md](docs/harness-design.md); the complete arguments behind each section above: [positioning & four targets](docs/targets-design.md) · [thesis & rule lifecycle](docs/rules-lifecycle-design.md) · [pipeline & spec](docs/spec-design.md) · [per-failure long-form](docs/failures-design.md) (Chinese); the three verdict sources: [checks](docs/checks-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md); why the exit code earns the word "done": [deliver semantics](docs/deliver-design.md).

## Install

Requirements: a git repository; pi ≥1.5.2; node ≥22.6 (only for the `.ts` syntax gate).

The harness itself has zero third-party dependencies and works right after install; one exception — the independent-acceptance layer (read-only qa / code-reviewer cross-review) needs a subagent runner: run `pi install npm:pi-subagents` once (personal scope — it takes effect globally). Without it, every other gate works normally; you just lose the cross-check.

```bash
npx -y pi-coding-harness /path/to/your/project
```

Upgrading: after a new release, rerun the same command — it auto-detects an existing install and switches to upgrade mode (pin `@latest` to defeat the local npx cache):

```bash
npx -y pi-coding-harness@latest /path/to/your/project
```

Machinery files (scripts/extensions/skills) you never touched sync to the new version; ones you modified are never overwritten — the new copy is dropped in a merge folder beside the install manifest for manual merge. Your own files (the checks matrix, AGENTS.md, …) are never modified. Cross-version upgrades print the behavior-breaking entries from CHANGELOG. Details in [USAGE.md](USAGE.md).

Restart the pi session afterwards — everything from there is conversation: fill the checks matrix (register your test/build commands as its rows), propose (get a spec drafted, then approve it), implement, deliver, log incidents.

### Quick Start

Paste a real small bug as your first prompt (triggers the fix-bug loop: reproduce → regression test → fix → verified delivery):

> Fix the crash in the ××× endpoint when a parameter is empty. Write a failing test that reproduces it first, then deliver the fix.

For bigger changes, start with a propose — the agent writes the spec and a human-confirmation checklist, then **stops and waits for your approval** before touching any source:

> propose: I want retry with exponential backoff for the order service. Draft the plan and the list I need to confirm.

**Pass criteria for your first run (three steps)**:

1. Install, restart the pi session → every turn opens with a status block (check count, baseline time, unchecked items)
2. Paste the bug prompt above → the agent reproduces the red, touches no source, and stops for your approval
3. After approval it runs to closing: `bash scripts/deliver.sh` → all green, exit code 0

If any step doesn't match, reply on the [feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6) — install friction is the top-priority bug class, the fastest way to improve defaults.

The five-layer workflow (spec → breakdown → orchestration → verification → safeguards), the full timeline and boundary notes: [USAGE.md](USAGE.md) (Chinese); customization details live in the header comments of each `.harness/` config file. Note: the harness instruction files (skills/agents) are currently written in Chinese.

## Why trust these gates

- **58 test groups** pin each gate's blocking behavior, and the anti-fake-green counterexample is itself pinned by a dedicated test (see the silent bullet in state III)
- **The repo runs on its own machinery**: every commit passes two human approvals and a green `deliver.sh`; CI is a single command that runs the same full gate set. What the README promises is what the repo enforces daily

Want the full "why": the free companion book (Chinese), [*The Truth About AI Coding: It's Not the Model, It's the Missing Process*](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei) — the same machinery explained through one real trading-bot project, with chapter 13 honestly mapping what the process cannot guarantee.

## Honest limits

This defends against unintentional drift, not an adversary holding a shell: interception is a speed bump, not a sandbox — exit codes and independent review are the backstop. The four faces with no mechanical protection are listed one by one in the Residual claims above and in [docs/rules-lifecycle-design.md](docs/rules-lifecycle-design.md) §6 — the framework's promise is that every hole has a name, a verdict point, and an owner, not that there are no holes. Numeric thresholds are empirical, not laws. The `npx` line means trusting npm's published-artifact integrity (fetch equals run); for stricter supply-chain auditing, use the clone fallback and read the script before running. Details in [SECURITY.md](SECURITY.md).

## Project status

On the roadmap: go / node / python starter templates and in-session auto-onboarding (a fresh session walks you through setting up and shipping) — progress in [ROADMAP](.harness/tasks/ROADMAP.md) (Chinese) and good-first issues. Merge bar and contact: [CONTRIBUTING.md](CONTRIBUTING.md); feedback hub: [the pinned feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6).

## License

MIT
