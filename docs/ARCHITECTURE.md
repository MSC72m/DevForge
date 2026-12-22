# Architecture — agentic setup (OMP · Antigravity · OpenCode)

## Topology

```
Interactive driver (choose one per session)
├── omp (primary)                      ~/.omp/agent/config.yml  ← configs/omp/config.yml
│   ├── default / task / smol … ──► 9router/oc/*-free          (free tier, no quota burn)
│   ├── plan / slow / advisor ──► antigravity-cli/gemini-helium-*  (native ACP, see below)
│   └── retry.fallbackChains ──► free tier only (muse-ember → deepseek/hy4 flash)
├── OpenCode (secondary)               ~/.config/opencode/opencode.json ← configs/opencode/
│   ├── model / small_model ──► 9router/oc/*-free
│   └── gemini subagent ──► shell ──► scripts/agy-profile.sh sub-b -p … --output-format json
└── agy CLI standalone (offload)       scripts/agy-profile.sh sub-b (isolated HOME; agy1/agy2 alias)
```

Skills are a single vault: `DevForge/skills/` → synced to `~/.agents/skills/` →
symlinked into OMP (`~/.omp/agent/skills`), OpenCode (`~/.config/opencode/skills`),
Pi, Claude Code, Codex. **DevForge is the source of truth**; live dirs are generated.

## Provider routes for Gemini (why there are three)

| Route | Provider ID | Billing/quota | Status in this setup |
|---|---|---|---|
| Antigravity native harness via ACP | `antigravity-cli` (OMP) / `agy` CLI | Antigravity subscription (5h + weekly pools, per Google account) | **Primary for strong roles** |
| Google AI Ultra plan (3rd-party allowance) | `google-ai-ultra` (OMP) | Separate monthly plan allowance | Optional, only if the account is eligible; never required |
| Direct API key | `google` / Vertex | Per-token | Not used by default |

## Integration types (how each provider class connects)

| Type | Examples in OMP | How it authenticates | Compliance posture |
|---|---|---|---|
| **Native harness (ACP)** | `antigravity-cli` | Official `agy acp` subprocess, its own OAuth login | Allowed — harness does the agent work (see boundary below) |
| **Subscription OAuth, direct** | `openai-codex`, `google-ai-ultra`, `github-copilot`, `cursor`, `kiro`, `qwen-portal` | Provider's own `/login <id>` browser/device OAuth, token stored by OMP | Supported provider route — token stays inside the designated client |
| **API key, direct** | `openai`, `google`, `anthropic`, `deepseek`, `xai`, … | `OPENAI_API_KEY` etc. or `/login` key paste | Pay-per-token; always allowed; key never needs a harness |
| **Gateway with your own keys** | `9router` (this setup), LiteLLM, OpenRouter, Bifrost, AvalAI (configured), `opencode-go/zen` | Gateway base URL + key you own (9Router dashboard can hold your provider API keys) | Allowed when the gateway serves *your* keys/accounts; models appear as `<gateway>/<model>` |
| **Local** | `ollama`, `lm-studio`, `llama.cpp`, `apple/on-device` | Local runtime, no account | No quota, no ToS surface; quality ceiling is hardware |

### OpenAI specifically (documented, not currently assigned)

Three viable routes, in preference order for this setup:

1. **Native `openai-codex`** — `omp login openai-codex` (ChatGPT/Codex
   subscription OAuth, OMP-managed). Currently **not logged in** on this
   machine (`omp models openai-codex` = no models). If added, natural slot:
   cross-family `reviewer`/`advisor` alternative to Helium.
2. **Direct `openai` API key** — `OPENAI_API_KEY` env or `/login openai`,
   pay-per-token. No subscription entanglement at all.
3. **Via 9Router** — the local 9Router catalog exposes
   `kc/openai/gpt-4.1` and `kc/openai/o3`. These are **intentionally absent**
   from `enabledModels` today (DECISIONS #4): re-add them only after verifying
   in the 9Router dashboard that they are backed by **your own OpenAI API
   key** connected there. If they were backed by a pooled ChatGPT/Codex OAuth
   token routed through the proxy, that is the same raw-proxy risk class as
   Antigravity `ag/*` models. If re-added, bench first and record in
   `MODEL-ROLES.md` — `o3` would be the `slow`/advisor-shaped candidate.

   Update 2026-12-22: `9router/cx/*` — backed by the owner's own active
   Codex OAuth connections in 9Router (no direct `openai` API-key connection
   exists) — is in `enabledModels` **enabled-only** (no role/preset/fallback
   assignment). `kc/openai/*` remains excluded (Kilocode-OAuth backed).

No OpenAI route is assigned to any role by default; the free tier + native
Antigravity cover current needs at zero marginal cost.

### OpenCode Go / Zen in OMP (direct gateway — the cache-benefit route)

OMP ships built-in `opencode-go` and `opencode-zen` providers (same
`OPENCODE_API_KEY` works for both; paste it via `/login opencode-go` or put it
in the untracked `~/.omp/agent/.env`):

- **Go** ($10/mo subscription, $40 Plus): curated open-weight catalog
  (DeepSeek V4.1 Flash, GLM-5.3, Kimi K3, MiMo, Qwen, Muse Ember 1.1…)
  drawing on a shared dollar allowance windowed 5h/weekly/monthly.
- **Zen/Console** (pay-per-use prepaid credits): full tested catalog incl.
  Claude, GPT, Gemini frontier models, billed per token.
- **Prompt-cache benefit is real on the paid routes:** Console price lists
  cached-read tokens at roughly 5–10% of the input price (e.g. Sonnet-class
  $0.10 vs $2.00 per 1M), and OMP already sends long cache-retention hints
  (`providers.cacheRetention: long`). On the current **free** route via
  9Router the same caching exists in the usage records (`cache_read`
  tokens observed) but is moot — free is already $0, benefit is latency only.

**Not ACP:** OpenCode exposes an `acp` server command, but that makes OpenCode
the *agent* inside an editor — nesting it inside OMP would stack two agent
loops (double system prompts, double tool layers, double cost). The direct
gateway providers above give OMP the same models + cache with one loop.
Status 2026-12-20: **free instance only — no Go/Zen plan** (user-confirmed;
no OpenCode key configured on this machine). The Go/Zen route above is
documented for completeness and stays dormant. The active free route is the
9Router `oc/*` bridge below, and it *does* carry prompt caching: verified
2026-12-20 with a repeated ~2.7k-token prefix — 2,676 tokens served as
`cache_read`, 21 uncached (cache writes report as 0 on the free pool).
Free-tier chat models officially require the OpenCode client; 9Router is
what bridges them into OMP. The binding constraint on this route is the
free pool's usage limit (observed 429 with ~1h reset), not cache.
OMP-side, the free models declare `promptCache: {short: 300, long: 3600}`
in `configs/omp/models.yml` — without declared lifetimes OMP assumes a
5-minute TTL for every tier (cache marker + idle compaction key off it),
which understates upstream retention on this route.

## The native-only boundary (Google Antigravity Terms §6, revised Dec 2026)

Permitted: running the **unmodified** `agy` harness through supported interfaces —
ACP (`agy acp`, what OMP's `antigravity-cli` provider uses), headless `agy -p`,
calling it as a tool/subagent from another harness, custom agents/skills/MCP/hooks.

Banned: using Antigravity OAuth tokens/entitlements directly in third-party
software outside the official runtime; turning the harness into a raw model
proxy for an external agent loop; sharing/pooling/reselling entitlements.
Violation ⇒ suspension of Antigravity access (with appeal path), not the whole
Google account.

Consequences for this setup:

1. **9Router `ag/*` and `kc/*` models are banned from all configs.** They route
   subscription OAuth tokens through a third-party proxy. (A Dec 2026 support
   case documents a suspension from exactly this.) They are purged from OMP
   (`enabledModels` allowlist) and OpenCode configs.
2. **OMP `antigravity-cli` provider is the compliant path**: OMP spawns the
   official `agy acp` subprocess; the agent loop runs inside Antigravity.
   OMP keeps its own `agy` login, separate from the standalone CLI profiles.
3. `antigravity-cli` models are assigned only to genuine agent-loop roles
   (`plan`, `slow`, `task` in the `swarm` preset, interactive `default` in
   `swarm`). Never to plumbing (`tiny`, `commit`, titles) — those stay on the
   free tier, which also saves quota.
4. The two subscription logins are the owner's own accounts on the owner's own
   machine via isolated HOMEs. Switching is manual/preset-driven; there is **no
   automated quota-evasion rotator**, no token copying into other tools.

## Free tier (fallback + everyday driver)

`9router/oc/*-free` models (OpenCode free pool served locally by 9Router at
`127.0.0.1:20128`, localhost-bound): `muse-ember-1.1-free` (default workhorse),
`deepseek-v4.1-flash-free`, `hy4-flash-free`, `mimo-v2.6-flash-free`,
`nemotron-3.5-super-vl-free` (vision). All retry fallback chains terminate here —
automatic degradation to a free model is always safe and never touches a
subscription.

## Quota pools

- Per Google account: 5-hour + weekly Gemini pools. Two instances only:
  (1) OMP native `antigravity-cli` + bare `agy` = the main account (the
  higher-weekly one at last check) via separate logins/stores — same pool;
  avoid bare `agy` in parallel with OMP Helium work. (2) Offload CLI
  `agy1`/`agy2` (aliases, one lock) = profile `sub-b`, the second account,
  fully isolated HOME/token. Profile `sub-a` is dormant (2026-12-22 identity
  audit: it duplicated the main account across three token stores).
  Check: `agy1 usage` (offload) / `agy usage` (main).
- Free tier: no subscription quota; bounded by 9Router/OpenCode rate limits only.
