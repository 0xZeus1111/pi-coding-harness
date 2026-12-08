<!--
What: one paragraph max. Why: one paragraph max.
Keep it honest — this repo's gates reject fake green; reviewers read evidence, not adjectives.
-->

## Checklist

- [ ] `bash scripts/verify.sh` green locally (CI runs the same gate)
- [ ] Behavioral change → test written **red first** (`tests/harness_test.sh`)
- [ ] Docs updated in the same batch (README / README.en / USAGE — one fact, one home)
- [ ] Consumer-visible break → one line in `CHANGELOG.md` (append-only)
- [ ] No new language/toolchain coupling, no third-party deps in template code
