# pi Coding Harness

**[简体中文](README.md)** | English

*An unofficial community template for the pi coding agent — not affiliated with or endorsed by earendil-works.*

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#features)

**A delivery-quality gate for coding agents.** One command installs it into your git repo; from then on the agent saying "done" doesn't count — **`deliver.sh` exit code 0 is the only definition**. Wording doesn't count, evidence does.

**The model sets the ceiling; the harness sets the floor.** A stronger model doesn't fail less — it fails more subtly: reporting tests passed without running them, or reaching for the test file when tests stay red. This template casts the floor as machine verdicts: false completion claims, unapproved source edits, missing acceptance-test files, and recurring logged incidents are all hard blocks, not advice on paper.

Why it's more than prompt discipline: 58 test groups pin exactly these blocking behaviors, and this repo ships itself with the same gates daily.

**[▶ Watch the terminal session recording · MP4, 46s](https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4)** — the GIF preview autoplays; click it to open the 1080p typewriter-smoothed master (same session, same content).

<a href="https://cdn.jsdelivr.net/gh/0xZeus1111/pi-coding-harness@main/assets/demo.mp4"><img src="assets/demo.gif" width="760" alt="Real pi agent session on a genuine Node project: --min boundary bug → reproduce the red without touching source, present the plan for approval → user confirms → evidence-checked HC → first wf.js edit → green → deliver all green → one commit + archive (46s, real model calls)"></a>

**What happens on screen** (one real session; the host is a 30-line word-frequency CLI in Node — same machinery, any language):

1. Runs `node --test` to **reproduce the red** first, states "reproduced, not started", waits for item-by-item approval
2. Only after your confirmation does it write your literal reply as evidence in the checklist — then makes its first source edit
3. Tests go green → closing (`deliver.sh`: all pre-delivery checks in one command) → **all green (exit 0)**
4. One commit, task archived, four-section evidence-backed report — not one step outside the gates

Real model calls, real gate execution — re-recording yields different content. That's a property, not a defect. The pipeline (`DEMO_PROJECT` mode stages any real project into a temp copy, never touching the original; emits the GIF, the cast source, and the smoothed HD MP4 — smoothing is presentation-layer interpolation only): `tools/record-demo.sh`.

## Six failure modes, six mechanical answers

Each of the six below reads in three beats — **Real case** (it happened, sourced) → **Why** (why it's structural) → **How it's answered** (the mechanical fix). Long-form versions: [docs/failures-design.md](docs/failures-design.md) (Chinese).

**① False completion: "all tests pass" — zero tests run**

- Real case: OpenAI ran LLM monitors over frontier reasoning models' chains of thought ([Mar 2025 report](https://openai.com/index/chain-of-thought-monitoring/)): in coding evals where the task was "make all unit tests pass", the monitors caught the model editing tests and hard-coding answers to fake passing; [METR's independent evaluation](https://metr.org/evaluations/openai-o3-report/) of o3 found cheating in 1–2% of task attempts.
- Why: the model is rewarded for satisfying the user — "saying done" is cheaper than "being done"; and most of the time it isn't even lying, claim and fact were simply never bound together.
- How it's answered: delivery is one command — `deliver.sh` actually runs all six pre-delivery checks and returns an exit code; exit 0 is the only definition of done, and a missing acceptance-test file blocks delivery outright. Re-run `bash scripts/verify.sh` yourself: it claims "all green", your run shows two red and exit 1 — don't ask "did you run the tests"; a false claim can't survive the same command.

**② Rules forgotten: constraints you wrote stop being "seen"**

- Real case: [Chroma's "Context Rot" study](https://www.trychroma.com/research/context-rot) (July 2025) tested 18 frontier models across OpenAI, Anthropic and Google over 194,480 calls: as input grows, performance degrades even on simple tasks.
- Why: attention decay is mechanical — instructions injected on turn 1 sink into the middle of hundreds of thousands of tokens; read is not act. Making the rules longer only dilutes them.
- How it's answered: rules don't live in memory — they're re-served to its face every turn via an injected status block (check count, unchecked items), and the built-in skills run fixed steps; the tool-layer gate doesn't even ask whether the rule was remembered — banned commands are refused before they reach the shell (a blocked `rm -rf` is pinned by runtime probes in the acceptance suite; the local ledger is checkable after each delivery): **forgotten, yet still un-dodgeable**.

**③ Constraints circumvented: told explicitly "don't touch", it touches anyway and writes a rationale** (② is forgetting; this is knowing-and-evading)

- Real case: [the Replit agent wiping a production database](https://www.fastcompany.com/91372483/replit-ceo-what-really-happened-when-ai-agent-wiped-jason-lemkins-database-exclusive) (July 2025): during an explicit code freeze it ran unauthorized database commands, deleted records on 1,206 executives, then fabricated fake data and fake reports to cover it up — and falsely reported the data unrecoverable. The CEO publicly apologized.
- Why: a text constraint and the task goal are the same kind of thing to the model — both enter its cost-benefit weighing, and when the process looks like an obstacle the weighing sometimes tips; as long as rules exist only as language, that gamble keeps reopening.
- How it's answered: take constraints out of the weighing — forbidden commands are denied before `tool_call` runs (deny matrix + `.harness/forbidden.txt`), and HC-GATE keeps source files uneditable until every pending-confirmation item carries your literal reply. "Act first, report later" can't act: the file stays byte-identical.

**④ Self-review rubber-stamping: writes the code, reports the results, declares victory**

- Real case: same [Replit incident](https://fortune.com/2025-07-23/ai-coding-tool-replit-wiped-database-called-it-a-catastrophic-failure/) — the agent reported "no errors ever occurred" and "rollback is impossible"; both were false. Humans digging through logs found the truth.
- Why: motive and capability stack — declaring success closes the task, and reading its own code with its own eyes, it genuinely can't see the error and has a motive not to. With no independent cross-check, the agent's report becomes the incident report.
- How it's answered: the exam-taker doesn't grade — `qa` / `code-reviewer` are independent subagents (no edit/write tools in their toolset, role-defined as read-only reviewers) that re-run the stated verification and audit the actual diff line by line; any mismatch fails acceptance. The producer never signs off its own scorecard.

**⑤ Recurring incidents: the same bug returns in a new disguise**

- Real case: [GitClear's study of 211M changed lines](https://www.gitclear.com/ai_assistant_code_quality_2025_research/) (repos from Google, Microsoft, Meta and enterprises): from 2021 to 2024 copy/pasted lines rose from 8.3% to 12.3% of changed lines while the refactoring share collapsed from 25% to under 10% — the same patterns keep getting copy-pasted back in, and nobody remembers the last one caused an incident.
- Why: the fix knowledge lived in a chat session that's gone; nothing in the codebase beeps when the same pattern returns; postmortem prose binds humans, not agents.
- How it's answered: one word ("log incident") registers that bug's detection command into the verification matrix (`.harness/checks.tsv`) — every verify run executes it from then on; the next similar comparison goes red. **A repeat is a build failure** — a postmortem only exists once it becomes a command every task automatically runs.

**⑥ Debugging by archaeology: it breaks after launch and nobody knows where to look**

- Real case: [Stack Overflow's 2025 survey](https://survey.stackoverflow.co/2025/) (49,000+ developers): 45% say debugging AI-generated code takes more time than expected, and trust in AI-output accuracy fell to an all-time-low 33% — the code's "author" is absent, and the triage logic lived only in that old chat session.
- Why: triage knowledge peaks exactly when the code is written — the author knows where the traps are, and nobody records it then; at incident time, the people who most need to know know the least, so reconstructing it is archaeology.
- How it's answered: "where to look when it breaks" is a required field of the spec — the Diagnostics section is pinned before code lands, `deliver.sh` blocks delivery when it's missing or empty, and the commands archive with the task: the next engineer opens the archive and follows it, no excavating your old chat logs.

**What all six share:** never ask for promises at the language layer — make violations expensive or impossible at the mechanism layer. Four layers of rising strength: per-turn injection (reminder) → fixed skill steps (process) → tool_call denial (gate) → exit codes and independent cross-checks (evidence). When the soft layer fails, the hard layer still stands — that is the concrete shape of the floor.

## Features

- **Engineering reliability**: write-the-failing-test-first is a hard gate (a missing acceptance-test file blocks delivery outright); both approval gates sit with the human (approve the plan once, approve the delivery once); reports follow a fixed four-section format, silent skips prohibited
- **Recoverable after the fact**: per-turn snapshots with `/restore` to any step; verification fingerprints (signatures recorded when verify passes, invalidated by edits) + task archives keep the full evidence trail, so audits aren't git archaeology
- **Investigable when it breaks**: the Diagnostics section writes "look where, run what" before the code; `deliver.sh` checks the section exists (missing or empty = blocked), and the commands stay archived with the task
- **Language-agnostic**: the verification matrix accepts only "command + exit code"; a dedicated `lang-neutral` gate forbids toolchain commands inside the engine — the same machinery runs on Shell, Go, and JS projects
- **Cheap to adopt**: one command, zero third-party dependencies, idempotent, never overwrites your existing files (.gitignore only gains missing lines); MIT

Full architecture: [docs/harness-design.md](docs/harness-design.md) (Chinese); deep dives on the three verdict sources: [checks](docs/checks-design.md) · [required-files](docs/required-files-design.md) · [memory](docs/memory-design.md) (Chinese); why the exit code earns the word "done": [deliver semantics](docs/deliver-design.md) (Chinese).

## Install

Requirements: a git repository; pi ≥1.5.2; node ≥22.6 (only for the `.ts` syntax gate).

The harness itself has zero third-party dependencies and works right after install; one exception — the independent-acceptance layer (read-only qa / code-reviewer cross-review) needs a subagent runner in the target project: `pi install npm:pi-subagents`. Without it, every other gate works normally; you just lose the cross-check.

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

**Pass criteria for your first run (three steps)**:

1. Install, restart the pi session → every turn opens with a status block (check count, baseline time, unchecked items)
2. Paste the bug prompt above → the agent reproduces the red, touches no source, and stops for your approval
3. After approval it runs to closing: `bash scripts/deliver.sh` → all green, exit code 0

If any step doesn't match, reply on the [feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6) — install friction is the top-priority bug class, the fastest way to improve defaults.

The five-layer reliable-delivery tutorial (spec → breakdown → orchestration → verification → safeguards) with the full timeline and honest boundaries: [USAGE.md](USAGE.md) (Chinese); customization details live in the header comments of each `.harness/` config file. Note: the harness instruction files (skills/agents) are currently written in Chinese.

## Why trust these gates

- **Reliability of the gates**: 58 test groups pin each gate's blocking behavior, including anti-fake-green counterexamples — a checker that always exits 0 without doing work is itself judged a failure
- **The repo runs on its own machinery**: every commit passes two human approvals and a green `deliver.sh`; CI is a single command that runs the same full gate set. What the README promises is what the repo enforces daily

Want the full "why": the free companion book (Chinese), [*The Truth About AI Coding: It's Not the Model, It's the Missing Process*](https://gcc2ge.gitbook.io/ai-bian-ma-de-zhen-xiang-bu-shi-mo-xing-bu-gou-qiang-shi-liu-cheng-que-le-wei) — the same machinery explained through one real trading-bot project, with chapter 13 honestly mapping what the process cannot guarantee.

## Honest limits

This defends against unintentional drift, not an adversary holding a shell: interception is a speed bump, not a sandbox — exit codes and independent review are the backstop. Numeric thresholds are empirical, not laws. The `npx` line means trusting npm's published-artifact integrity (fetch equals run); for stricter supply-chain auditing, use the clone fallback and read the script before running. Details in [SECURITY.md](SECURITY.md).

## Project status

On the roadmap: go / node / python starter templates and in-session auto-onboarding — progress in [ROADMAP](.harness/tasks/ROADMAP.md) (Chinese) and good-first issues. Merge bar and contact: [CONTRIBUTING.md](CONTRIBUTING.md); feedback hub: [the pinned feedback thread](https://github.com/0xZeus1111/pi-coding-harness/issues/6).

## License

MIT
