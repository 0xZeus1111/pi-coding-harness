# Contributing

Thanks for taking the time! (中文社区见 README「贡献」一节，规则等价。)

## How to contribute

1. **Issue first** for bugs and non-trivial features — describe the scenario and expected behavior.
   For defects, attach `bash scripts/verify.sh` output.
2. **Fork → branch → change → PR.** Keep each PR to one coherent batch; the commit(s) should include
   code, docs, and rule updates together (no dangling changes across PRs).
3. **Tests are not optional.** This repo holds itself to its own invariants: a behavioral change
   starts with a test that goes red first (the T-group tests live in `tests/harness_test.sh`). CI runs
   `bash scripts/verify.sh` — the same gate the harness ships.

## Merge bar (what gets a PR rejected)

- **No fake green**: a check that always exits 0, or a silent skip that passes — immediate REJECT.
- **No implementation drift**: facts (e.g. HC verdict semantics) live in exactly one place;
  where two consumers must agree, a test pins the equality. See `AGENTS.md` invariants (single-source rule).
- **No test deletion to go green**, and never edit a test to fit a broken implementation.
- Behavior breaks that consumers must know about when upgrading get one line in
  [`CHANGELOG.md`](CHANGELOG.md) (append-only).

## Practical notes

- Everything is plain bash + the extensions' TypeScript; the template itself must stay
  **language-neutral and dependency-free** (a lint gate enforces exactly that — `lang-neutral` in
  `.harness/checks.tsv`).
- Style: `feat:` / `fix:` / `docs:` / `chore:` subject ≤ 72 chars; detail in the body.
- Questions? Use [Discussions](https://github.com/0xZeus1111/pi-coding-harness/discussions) — the issue tracker is for bugs and proposals only (blank issues disabled).
