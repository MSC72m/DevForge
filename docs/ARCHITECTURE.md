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
│   └── gemini subagent ──► shell ──► scripts/agy-profile.sh sub-a|b -p … --output-format json
└── agy CLI standalone                 scripts/agy-profile.sh sub-a|sub-b (isolated HOMEs)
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

- Per Google account (per isolated HOME profile): 5-hour + weekly Gemini pools.
  Check with `agy usage` under each profile (`scripts/agy-profile.sh sub-a usage`).
- OMP `antigravity-cli` login draws from the same account pool as whichever
  Google account it is signed into — it is a separate *login*, not a separate quota.
- Free tier: no subscription quota; bounded by 9Router/OpenCode rate limits only.
