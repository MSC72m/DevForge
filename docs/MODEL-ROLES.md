# Model roles — canonical table

Source of truth for the table below: `configs/omp/config.yml` (`modelRoles`,
`modelPresets`, `retry.fallbackChains`). If this file and the YAML disagree, the
YAML wins — fix this file in the same commit.

## Role assignments (`assisted` preset)

| Role | Model (assisted) | Thinking | Fallback chain | Why |
|---|---|---|---|---|
| `default` | `antigravity-cli/gemini-helium` | xhigh | muse-ember-free:high | Main driver at max reasoning. Eligible provider errors can fall back to Ember. |
| `smol` | `9router/oc/muse-ember-1.1-free` | low | — | Frequent+narrow: scout/sonic/utility (two-model setup, see DECISIONS #11). |
| `tiny` | `9router/oc/muse-ember-1.1-free` | minimal | — | Titles/background glue. Never subscription quota. |
| `commit` | `9router/oc/muse-ember-1.1-free` | low | — | Commit messages. |
| `memory` | `9router/oc/muse-ember-1.1-free` | low | — | Memory helpers (backend currently off). |
| `widget` | `9router/oc/muse-ember-1.1-free` | minimal | — | Status widgets for background jobs. |
| `task` | `antigravity-cli/gemini-helium` | high | muse-ember-free:high | Spawned workers run Helium-high; `swarm` preset raises to xhigh. |
| `plan` | `antigravity-cli/gemini-helium` | xhigh | muse-ember:high | Rare, high-leverage. Native ACP only. |
| `slow` | `antigravity-cli/gemini-helium` | xhigh | muse-ember:high | Powers `reviewer`. (Formerly cross-family vs Ember main; now same-family max reasoning per owner choice.) |
| `advisor` | `antigravity-cli/gemini-helium` | high | muse-ember:high | **Off by default.** Enable per-session (`/advisor on`, `--advisor`) or in `swarm` work; `reviewMode: agent-end`, interval 3 — every-turn advising burns a second quota stream. |
| `vision` | `9router/oc/muse-ember-1.1-free` | medium | — (chain: ember:medium) | Image-capable free model; screenshots never burn Gemini quota. No Terra step (text-only). |
| `judge` | *(unset)* | — | — | OMP can fall back to chat models for judging; features requiring a native judge may not use them. |

Provider-wide fallback: `retry.fallbackChains["antigravity-cli/*"]` →
`9router/oc/muse-ember-1.1-free:high`. Eligible failures can fall back to Ember;
Terra requires an explicit user switch. Three anti-lag settings (2026-12-22,
pid 33219 log: Helium 429 every ~4–5m for hours): `retry.rateLimitWalksChain: true`
(429 walks the chain immediately instead of same-model retry),
`retry.maxDelayMs: 30000` (retry backoff cap; the 300s default produced the
3m+ “waiting for a response” hangs), and `retry.fallbackRevertPolicy: never`
(stay on the fallback until manually changed; `cooldown-expiry` oscillated
Helium↔Ember, re-hitting the exhausted stream each cycle). If Ember itself
rate-limits and the chain ends, the `base-switch` extension prompts (TUI) to
switch the default model to Terra.

## Presets

| Preset | What changes vs base | Use when |
|---|---|---|
| `balanced` (default) | Helium: default/task/advisor/vision high, plan xhigh. Sol: slow/judge high. Ember: smol high, tiny/commit/memory low, widget medium. | Helium-led work with independent Sol review and lightweight free-tier utilities. Advisor remains off unless enabled. Sol is a chat-model judge; features requiring a native judge may not use it. |
| `assisted` | = base table: Helium main/task, Ember utility. Max 4 autonomous subagents. | Everyday work. |
| `swarm` | `default`+`task` → Helium xhigh; fan-out >4 allowed; enable advisor manually (`/advisor on`). | Explicit opt-in: large audits, wide parallel exploration, multi-package edits. Never the startup default. |
| `free` | All roles → `oc/*-free` (plan/slow = muse-ember:xhigh). Zero subscription burn. | Both subs low, or long unattended runs. |
| `openai-base` | `default` = cx/gpt-6.2-sol:high; `plan`/`slow` = sol:high; `task`/`advisor` = Helium xhigh; `vision` = Helium high; `memory` = Helium medium; `smol` = Ember high; `tiny`/`commit` = Ember low; `widget` = Ember medium. | OpenAI-led work: Sol decides, Helium implements/reviews, Ember assists. All OpenAI efforts `high` (never max/xhigh — cost). |
| `google-base` | `default` = Helium xhigh; `task` = Helium high; `plan`/`slow` = sol:high; `advisor` = sol:high; `smol` = Ember high; rest = assisted. | Google-led work: Helium drives/implements, Sol plans/reviews, Ember assists. |

Switch: `omp --preset <name>` per run, or `/modelpreset switch <name>` in-session.
One-command in-session: `/openai-base` / `/google-base` (extension
`configs/omp/extensions/base-switch.js`, synced to `~/.omp/agent/extensions/`).
OMP cannot apply a whole preset to a live session (`ctx.reload()` re-reads
config but does not re-apply `modelPreset` — verified 2026-12-22), so the
extension switches the `default` model live via `pi.setModel()` (applies next
turn) and prefills `/modelpreset switch <name>` in the editor — press Enter
to apply the preset to all roles. The same extension prompts (TUI confirm) to
switch to Terra when a turn ends rate-limited on Ember, provided the prompt's
conditions are met. This is not guaranteed, especially without a TUI; switch
models manually if no prompt appears. Terra is not an automatic chain entry.

`agy1`/`agy2` invocation (`scripts/agy-profile.sh`): both wrappers alias the
one offload profile `sub-b` (second account; OMP native/bare `agy` hold the
separate main account — DECISIONS 2026-12-22). Single-instance per
profile — a mkdir pid-lock serializes runs (180s wait, exit 75 on timeout;
`AGY_PROFILE_LOCK_TIMEOUT=0` fails fast, `AGY_PROFILE_NOLOCK=1` bypasses), and
`-p/--print` runs get a bounded `--print-timeout` (default 3m,
`AGY_PRINT_TIMEOUT`) instead of agy's wait-forever default. Concurrent spawns
per profile raced the file token/cache and burned one quota stream in
parallel (429 storms).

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

- `model`: `9router/oc/muse-ember-1.1-free`; `small_model`: `9router/oc/muse-ember-1.1-free`.
- `explorer` subagent → `9router/oc/muse-ember-1.1-free` (two-model setup).
- `gemini` subagent: shell-wrapper only (edit-denied), delegates to
  `scripts/agy-profile.sh sub-b -p … --output-format json`, must check `.status == SUCCESS`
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

### 2026-12-22 — `9router/cx/*` enabled-only (no role assigned)

Added to `enabledModels` (canonical `configs/omp/config.yml`, synced live):
`cx/codex-auto-review`, `cx/gpt-6-luna`, `cx/gpt-6-luna[1m]`,
`cx/gpt-6.1-terra`, `cx/gpt-6.2-astra`, `cx/gpt-6.2-astra[1m]`,
`cx/gpt-6.2-sol`, `cx/gpt-6.2-sol[1m]`, `cx/gpt-6.3-astra`,
`cx/gpt-6.3-astra[1m]`, `cx/gpt-daybreak-blue-latest` — via the owner's own
active Codex OAuth connections in 9Router. Enabled-only: no role, preset, or
fallback assignment. Bench 2026-12-22 (`omp bench`, chat, 3 runs): luna
TTFT p50 13.7s / 49 tok/s, sol 19.3s / 45 tok/s, astra 55.2s / 27 tok/s —
all complete, no role assigned. Caveat: `cx/gpt-daybreak-blue-latest` is
listed by 9Router but chat/responses calls return `model_not_found`
("not supported when using Codex with a ChatGPT account"); other 10 ids
returned `OK` on a chat-completions smoke.
