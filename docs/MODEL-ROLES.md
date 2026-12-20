# Model roles — canonical table

Source of truth for the table below: `configs/omp/config.yml` (`modelRoles`,
`modelPresets`, `retry.fallbackChains`). If this file and the YAML disagree, the
YAML wins — fix this file in the same commit.

## Role assignments (base = `assisted` preset, the startup default)

| Role | Model (assisted) | Thinking | Fallback chain | Why |
|---|---|---|---|---|
| `default` | `9router/oc/muse-ember-1.1-free` | high | hy4-flash-free → deepseek-flash-free | Highest frequency → free workhorse (quota-first). 1M ctx in catalog. |
| `smol` | `9router/oc/deepseek-v4.1-flash-free` | low | hy4-flash-free → mimo-v2.6-flash-free | Frequent+narrow: scout/sonic/utility. |
| `tiny` | `9router/oc/deepseek-v4.1-flash-free` | minimal | hy4-flash-free:low | Titles/background glue. Never subscription quota. |
| `commit` | `9router/oc/deepseek-v4.1-flash-free` | low | hy4-flash-free:low | Commit messages. |
| `memory` | `9router/oc/deepseek-v4.1-flash-free` | low | hy4-flash-free:low | Memory helpers (backend currently off). |
| `widget` | `9router/oc/deepseek-v4.1-flash-free` | minimal | — | Status widgets for background jobs. |
| `task` | `9router/oc/muse-ember-1.1-free` | high | deepseek-flash-free:high → hy4-flash-free:high | **Assisted:** spawned workers stay free. `swarm` preset upgrades this to Helium-high. |
| `plan` | `antigravity-cli/gemini-helium-xhigh` | xhigh | hydrogen-xhigh → muse-ember:xhigh | Rare, high-leverage. Native ACP only. |
| `slow` | `antigravity-cli/gemini-helium-xhigh` | xhigh | hydrogen-xhigh → muse-ember:xhigh | Powers `reviewer`. Cross-family vs the Ember implementer (evaluator-optimizer pattern). |
| `advisor` | `antigravity-cli/gemini-helium-high` | high | hydrogen-high → muse-ember:high | **Off by default.** Enable per-session (`/advisor on`, `--advisor`) or in `swarm` work; `reviewMode: agent-end`, interval 3 — every-turn advising burns a second quota stream. |
| `vision` | `9router/oc/muse-ember-1.1-free` | medium | nemotron-3.5-super-vl-free | Image-capable free model; screenshots never burn Gemini quota. |
| `judge` | *(unset)* | — | — | A chat model in this role does not count as a judge; `prewalk.auto` stays `off` until a real judge-class provider is assigned. |

Provider-wide safety net: `retry.fallbackChains["antigravity-cli/*"]` →
`9router/oc/muse-ember-1.1-free:high`, so any Helium failure degrades to free
instead of erroring, and quota exhaustion cascades automatically.

## Presets

| Preset | What changes vs base | Use when |
|---|---|---|
| `assisted` (default) | = base table. Max 4 autonomous subagents, free-tier workers, one step-capped Helium reviewer allowed. | Everyday work. |
| `swarm` | `default`+`task` → `antigravity-cli/gemini-helium-high`; fan-out >4 allowed; enable advisor manually (`/advisor on`). | Explicit opt-in: large audits, wide parallel exploration, multi-package edits. Never the startup default. |
| `free` | All roles → `oc/*-free` (plan/slow = muse-ember:xhigh). Zero subscription burn. | Both subs low, or long unattended runs. |

Switch: `omp --preset <name>` per run, or `/modelpreset switch <name>` in-session.

## Bundled agents (configs/omp/agents/)

| Agent | Role route | Access | Notes |
|---|---|---|---|
| `scout` | `@smol` (thinking medium) | read/search/web only | Broad pattern search → compressed handoff. Steps-capped. |
| `sonic` | `@smol` (thinking medium) | full | Strictly mechanical edits/data collection. |
| `task` | `@task` | full, may spawn | General worker. Directive: ≤4 subagents per assignment in `assisted`. |
| `reviewer` | `@slow` | read/search/shell/LSP, no edits | Structured verdict output (correctness enum + P0–P3 findings). |
| `security-reviewer` | `@slow` (pinned 2026-12-20; was session-inherit) | read/search/LSP only | Evidence-backed vuln discovery with CWE/severity schema. |

## Optional integrations — documented, not assigned

| Route | Status | If added, first candidate role |
|---|---|---|
| `openai-codex/*` (native OAuth) | Not logged in | `advisor` or `slow` (third-family reviewer; multi-model review research shows disjoint bug coverage beats same-family second passes) |
| `openai/*` (API key) | No key configured | `slow` (reasoning) — pay-per-token, bench against Helium first |
| `9router/kc/openai/*` (`gpt-4.1`, `o3`) | Catalog-visible, deliberately excluded by `enabledModels` | Only after verifying own-API-key backing in the 9Router dashboard (see ARCHITECTURE.md); then `o3` → `slow` candidate |

| `opencode-go/deepseek-v4.1-flash`, `opencode-go/glm-5.3` | No key configured | `smol`/`slow` candidates with real prompt-cache reads (see ARCHITECTURE Go/Zen) |
| `opencode-zen/claude-sonnet-5-5` (Console pay-per-use) | No key configured | `advisor` candidate (cross-family, cached-read pricing) |

Rule: any newly added route enters via bench + a Benchmark-log entry here and
a DECISIONS.md note — never silently into a default role.

## OpenCode mirror

- `model`: `9router/oc/muse-ember-1.1-free`; `small_model`: `9router/oc/deepseek-v4.1-flash-free`.
- `explorer` subagent → `9router/oc/deepseek-v4.1-flash-free` (was `ag/gemini-3.8-flash-low` — purged proxy model).
- `gemini` subagent: shell-wrapper only (edit-denied), delegates to
  `scripts/agy-profile.sh sub-a -p … --output-format json`, must check `.status == SUCCESS`
  (soft-denied permission actions still exit 0), `--mode plan` unless edits explicitly requested,
  set `--print-timeout` always.

## Benchmark log

### 2026-12-20 — free-tier latency bench (`omp bench`, chat profile, 3 runs/model)

| Model | TTFT p50 | TTFT p95 | Decode tok/s | Decision |
|---|---|---|---|---|
| `oc/deepseek-v4.1-flash-free` | 0.54s | 1.3s | 136 | **Keep as `smol`/`tiny`/`commit`** — fastest first-token, ideal for latency-sensitive small work |
| `oc/muse-ember-1.1-free` | 2.4s | 3.0s | 213 | **Keep as `default`/`task`** — slowest TTFT but fastest sustained decode; long sessions amortize TTFT |
| `oc/hy4-flash-free` | 1.5s | 2.5s | 86 | Fallback only — slowest decode of the three |

Smoke tests same day: OMP `--preset free` print run OK; `assisted` scout
delegation correct (14 archived dirs enumerated); OpenCode `run` on
`oc/muse-ember-1.1-free` OK.

Pending: Helium-role bench + task-suite comparison after the native
`antigravity-cli` login and `agy1`/`agy2` profile logins are completed by the
user (interactive OAuth). Acceptance rule stands: a costlier shape must beat
the free shape on the same tasks by a real margin per quota-% spent.
