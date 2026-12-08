# pi Coding Harness

**English** | [简体中文](README.md)

> ⚠️ Unofficial community harness template for the [pi coding agent](https://pi.dev) — not affiliated with or endorsed by earendil-works.

[![npm version](https://img.shields.io/npm/v/pi-coding-harness)](https://www.npmjs.com/package/pi-coding-harness)
[![CI](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml/badge.svg)](https://github.com/0xZeus1111/pi-coding-harness/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)
[![pi ≥1.5.2](https://img.shields.io/badge/pi--ver-%E2%89%A51.5.2-blue)](https://pi.dev)
[![3rd-party deps: 0](https://img.shields.io/badge/deps-0-brightgreen)](#what-makes-it-different-from-adjacent-approaches)

**Copy it into any coding project: from then on, whether pi's code counts as "done" is decided by a machine, not by the agent itself.** The quality floor is held up by process, not by model self-discipline — delivery is only valid when `bash scripts/verify.sh` exits 0.

> 🧭 The full newcomer manual (first-task walkthrough, troubleshooting) lives in [`USAGE.md`](USAGE.md); the design rationale — why it is built this way — in [`docs/design.md`](docs/design.md) (currently Chinese-only). This document gets you running and explains why it can be trusted.

![Real pi agent session: user request → agent reproduces red → HC evidence trail → fix → deliver gate catches a miss and self-heals → all green → commit + archive → evidence-backed report (measured 31s, live model calls)](assets/demo.gif)

> The GIF is recorded by `tools/record-demo.sh` (real model calls, real gate blocks; re-recording yields different content — honesty rules in the script header).

## What it defends against

You've probably seen this: the agent reads 8 files, runs the tests, confidently declares "issue fixed" — but `git diff` shows the bug is still there, it loosened the lint rule, and it "polished" the README on the side. This isn't bad luck; it's four **structural defects**:

| Defect | Symptom | Backstop layer | Carrier |
|---|---|---|---|
| Rule forgetting | Context grows, mid-conversation rules stop applying | Soft rules | `AGENTS.md` + `.pi/skills/` (8) |
| Constraint evasion | Path B looks faster than mandated path A | Temporal interception | `harness-guard` extension (deny matrix + forbidden.txt) |
| Self-review failure | Author grades its own work | Independent acceptance | `qa` / `code-reviewer` subagents |
| False completion claims | "Tests pass" — without running tests | Hard exit-code verdict | `verify.sh` + `harness-stop` extension |

## See it in 10 seconds

When the agent wraps up, it runs one command; six stages pass the gate in sequence (all green or delivery is blocked; you can re-run and audit any time):

```console
$ bash scripts/deliver.sh
== 1/6 Approval & compliance pre-check (seconds; fail fast — no build/test time wasted) ==
  ✅ No current.md (Direct mode or no approval needed)
  ✅ No append-only declarations (.harness/append-only.txt empty or comment-only)

== 2/6 Build surface (optional: fill .harness/build-step.sh to enable; failure = block) ==
  (No build surface declared: skipped)

== 3/6 Verification gate (single full run; state file reused by stage 4) ==
  ✅ verify: 4 passed / 0 failed (incl. required-file check)

== 4/6 Regression check (baseline check, reuses stage-3 state) ==
Current failures:
==> No new regressions — delivery released (exit 0)

== 5/6 Change summary & verification fingerprint cache ==
  ✅ Verification fingerprint cached (.harness/verify-cache; harness-stop dedupes against it)

== 6/6 Conclusion ==
==> deliver passed: ready to ship (exit 0)
```

Above: the agent's real wrap-up output in a demo project (translated for readability — the script's actual labels are currently Chinese; the commands are re-runnable and byte-verifiable). The order itself is an optimization: approval/compliance checks are pure text verdicts, so they run in seconds **before** any expensive build or test (measured in a consumer project 2026-12-04, backported to the template 2026-12-08). Stage 1 shows this harness's character: the agent ticked `[x]` in the task spec but can't produce a "User reply: …" trail → **flagged as self-approval, delivery blocked**. The interception is mechanical, not advisory.

## Install (3 steps, clone and run)

> Quick preview (extensions + skills only, not the full template): `pi install npm:pi-coding-harness`. The complete gate/approval/memory loop requires the copy-in install below — the template's value is the whole process layer, not just the extensions.

```bash
git clone https://github.com/0xZeus1111/pi-coding-harness.git
bash pi-coding-harness/tools/install.sh /path/to/your-project
```

The installer copies only the harness machinery, with four guarantees:

- **Never overwrites existing files**: your README/package.json stay untouched; an existing AGENTS.md gets the template rules placed alongside as AGENTS.harness.md for manual merge
- **Template-internal artifacts stay out**: CHANGELOG, assets, CI config, this repo's pit memories; you get a starter verification matrix and empty memory — day-one gates run green
- **`.gitignore` is appended, not replaced** (three runtime lines; your existing content untouched)
- **Idempotent** — safe to re-run; non-git targets are refused

> ⚠️ Don't `cp -r pi-coding-harness/. .` — it overwrites your README, LICENSE, package.json, .gitignore. To hand-pick, mirror the whitelist in `tools/install.sh`.

1. **Set the verification matrix** — tell pi: "read my project's stack and test commands, fill in `.harness/checks.tsv`" (the agent drafts, you approve each line — exam-paper changes to `.harness/` config require your sign-off by design). Typical lines:
   ```
   go-test	go test ./...
   lint	npm run lint
   ```
2. **Optionally fine-tune** — tell pi: "add the acceptance-test directory to the must-have list" / "add `terraform apply` to the forbidden zone" (the agent writes `.harness/required-files.txt` / `.harness/forbidden.txt`; you approve).
3. **Restart the pi session** (requires pi ≥1.5.2 `tool_call` / `agent_before_settle` event contracts) — extensions load automatically; harness status (check count / baseline / unticked items) is injected every turn.

Recommended step 4 (run in your terminal — it lives outside the pi session): `pi install npm:pi-subagents` — without it the qa / code-reviewer independent-acceptance layer is documentation only (rationale in docs/design.md).

Want proof it's wired up — tell pi: "run the harness self-test" (the agent executes `bash tests/harness_test.sh` and reports back) → green means live; to audit yourself, run the same command.

## The first closed loop (daily life is just these three moves)

```text
1. State the ask: "propose" drafts the spec → reply to each Human Confirmation item (approval #1)
2. Let pi work: it snapshots, writes failing tests first, runs gates, self-heals when blocked
3. Read the report: four-section structure + real execution evidence (approval #2);
   in doubt? run bash scripts/deliver.sh yourself and audit against it
```

Every gate command in the report can be re-run independently — "done" is decided by exit codes, not by the agent's word, and you can verify at any time. Full workflow walkthrough: [`USAGE.md`](USAGE.md) section 2; the checklist is section 7.

## What makes it different from adjacent approaches

| Adjacent approach | Its gap | Here |
|---|---|---|
| AGENTS.md / prompt rules only | Rules are soft: forgotten as context grows; agents "find reasons" to route around them | Three-layer distrust: soft rules + byte-level hard verdicts (exit codes) + temporal interception (tool_call events) — no single layer suffices |
| CI after commit | The mistake already happened inside the session; post-hoc discovery is expensive | Gates at the moment of delivery: post-edit diagnostics (harness-diag), auto-verify before settling (harness-stop), dangerous commands refused on the spot (harness-guard) |
| Telling the agent to "remember to test first" | Relying on self-discipline = not relying on anything | deliver.sh exit-code verdict + agent_before_settle interrupts false claims and forces continued fixing |
| Full autonomy | Nobody guards the consequential decisions | Three-phase flow (propose → apply → archive) with **two human approvals**; HC-GATE mechanically blocks unapproved source edits — the human keeps the veto |
| Pitfalls logged in a wiki | Humans read wikis; agents don't — same pit, repeatedly | memory.sh five-part entries; the Detection command **auto-registers into verify** — the pit becomes a hard gate; a recurrence is a process incident, not an overtime incident |
| Production debugging by tribal memory | Encoding-site knowledge is gone at ship time; logs full of "success" can't localize silent drift | **Diagnostics-first**: every behavioral change requires a Diagnostics section in the task spec (single-source fields in `.harness/tasks/task-template.md`; missing/empty section blocks deliver) — the input for bug-fixing is on disk the moment code is written |
| No safety net when undoing | A bad edit means manual `git checkout` file by file; new files are gone forever | Every turn auto-snapshots the worktree (new files included, zero-intrusion via git refs); `/restore N` returns to turn N |
| Architecture conventions "documented and done" | Enforcement relies on prompt self-discipline, forgotten like everything else | Criteria in `.harness/architecture.md` upgrade to lint gates with one click (uncomment into checks.tsv, one per completed layer) — verdicts become hard blocks; violations stop being possible |
| One process fits all | Small edits drown in ceremony; big changes slip through lightweight process | Four workflow tiers scale with complexity: Direct → Planned → Parallel → High-risk (money/permissions/migrations force dual approval + independent acceptance); file count is a signal, not the rule — a one-file auth change is still High-risk |

One-line positioning: **a language-neutral, zero third-party-dependency constraint layer for pi (the project itself must be a git repo)** — it doesn't touch pi's source, only its native mechanisms (skills / extensions / subagents), so the upgrade surface is small (event contracts anchored at pi ≥1.5.2; run the self-test after version bumps).

Worth knowing: `checks.tsv` supports `silent` mode (exit 0 with no output = pass; a no-op that always returns 0 is caught — anti-fake-green) and `cache` mode (deterministic checks reuse PASS by content fingerprint; FAIL is never cached); `VERIFY_TIMING=1` measures per check before you optimize; append-only compliance rejects sneaky full-file rewrites; and strict single-source discipline throughout (process in skills, roles in agents, criteria in templates — one fact, one home; tests pin cross-file semantic equality).

## One chain, all capabilities: fixing a bug

Not a feature catalog — during a bug fix these interlock (user says "fix the bug"; the `fix-bug` skill fires):

1. **Enter the scene** — historical specs' Diagnostics sections carry reproduction commands and comparison points; no guessing through thousands of printlns about "which layer drifted".
2. **Red before fix** — a failing regression test is mandatory first (touch production code only after true reproduction); numeric assertions are probed empirically before pinning — no reasoning-first values.
3. **No endless guessing loops** — on black-box failures (empty response/timeout), after ≥2 guess-rounds the skill pivots to instrumented evidence-gathering.
4. **Rollback has an exit** — mid-way breakage? `/restore` lists turns, confirm, rewind. No manual triage.
5. **One wrap-up command** — `deliver.sh`: verify + regression diff + approval check + this task's Diagnostics declaration; any one missing = blocked.
6. **Pit → gate** — you say "log the pit"; the agent files a five-part memory.sh entry and its Detection auto-registers into verify: **stepping on the same pit twice is a process incident**, not an overtime incident.

## Principles: four defensive layers, one picture

```
Human (approval points)   propose ──✋ approval#1──▶ apply ──✋ approval#2──▶ archive
                                                    │
Soft-constraint layer     AGENTS.md + .pi/skills/ (8)     spoken to humans and models (forgettable)
Temporal-enforcement      .pi/extensions/ (5)             tool_call interception / pre-settle checks (catches unintentional violations)
Byte-level verdicts       scripts/verify.sh exit codes    fact arbitration (can't alter the evidence chain, can't pass)
Independent acceptance    qa + code-reviewer subagents    author ≠ inspector (mandatory for high-risk delivery)
```

The five extensions each hold one temporal checkpoint (status injection / forbidden-command guard / post-edit diagnostics / per-turn snapshot + `/restore` rollback / pre-stop verification) — the why behind every layer: [`docs/design.md`](docs/design.md); the 8 skills and their triggers: [`USAGE.md`](USAGE.md) section 3. The format authority for the six-section task spec (including Diagnostics) is [`.harness/tasks/task-template.md`](.harness/tasks/task-template.md). Design lineage and all invariants: [`AGENTS.md`](AGENTS.md) — note that file is **for the agent**; README is for humans; each serves its audience without duplicating the other.

## FAQ

- **I don't use Go/Node — does it work?** Yes. checks.tsv only knows "command + exit code" — any language, any toolchain.
- **Will it slow me down?** During development only the narrowest focused check runs; wrap-up is one deliver.sh; deterministic checks are fingerprint-cached so PASS never re-runs.
- **Will extensions block false positives?** Only on hits: a built-in deny matrix (`rm -rf` / `git push --force` / `reset --hard`, unremovable at code level) plus your own forbidden.txt additions; separate ask-class commands (e.g. `git push`) surface pi's native confirmation and you decide. More in [`USAGE.md`](USAGE.md) sections 4 and 5.

## Roadmap

- [x] First-run demo GIF (`assets/demo.gif`: real agent session, recorded by `tools/record-demo.sh`)
- [x] English README (this file; `USAGE.md` remains Chinese for now)
- [ ] Batteries-included starter sets: checks.tsv templates for go / node / python
- [ ] Example repo: end-to-end propose → apply → archive walkthrough
- [ ] USAGE.md English edition

## Contributing (3 steps)

1. Open an Issue describing the scenario and expected behavior (for defects, attach `bash scripts/verify.sh` output).
2. Fork, change code, keep `bash tests/harness_test.sh` green (this repo holds itself to its own rules: behavioral changes start with a test that goes red first).
3. Open a PR — one sentence on what and why; consumer-visible behavioral breaks get one line in [`CHANGELOG.md`](CHANGELOG.md) (append-only). Merge bar: no fake green (always-0 passes / silent skips = REJECT). Our own bar: 26 test groups (T1–T26) pin each gate's real behavior, including anti-fake-green counterexamples; the HC verdict semantics live in tasklist.sh (shared single implementation by status/stop) / guard / deliver across three places with **equal semantics** — tests forbid implementation drift.

MIT licensed.
