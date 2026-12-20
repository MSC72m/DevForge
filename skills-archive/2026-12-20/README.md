# Archived skills — 2026-12-20

Moved out of the loaded vault (`DevForge/skills/`) during the duplicate-cluster
prune (see `../../docs/DECISIONS.md` #5). Reversible: move a directory back into
`../../skills/` and run `../../scripts/sync-skills.sh`.

| Archived | Canonical replacement | Reason |
|---|---|---|
| `code-review-and-quality` | `code-review` + OMP `reviewer` agent | Overlapping review workflows |
| `debugging-and-error-recovery` | `diagnosing-bugs` | Duplicate debugging loops |
| `tdd` | `test-driven-development` | Near-duplicate TDD references |
| `grill-me` | `grilling` | 8-line stub that only delegates to `grilling` |
| `grill-with-docs` | `grilling` (+ `documentation-and-adrs` when docs are wanted) | Grill variant; docs step separable |
| `interview-me` | `grilling` | Overlapping relentless-interview workflow |
| `loop-me` | `grilling` + `spec-driven-development` | Spec-grill variant |
| `claude-handoff` | `handoff` | Duplicate handoff; Claude-specific launcher |
| `implement` | `spec-driven-development` / `wayfinder` flow | 16-line stub |
| `implement-spec` | `spec-driven-development` | 36-line stub |
| `writing-beats` | `writing-for-agents` + `unslop` | Niche essay-assembly workflow |
| `writing-fragments` | `writing-for-agents` + `unslop` | Niche essay-assembly workflow |
| `writing-shape` | `writing-for-agents` + `unslop` | Niche essay-assembly workflow |
| `to-spec` | `spec-driven-development` (+ `to-tickets` kept) | Overlapping spec publishing |
