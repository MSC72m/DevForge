# Decisions

## 2026-12-22 — agy account isolation: OMP keeps main account, offload gets the other

1. **Identity audit (hash-only; no token values read or printed).** Two accounts
   exist. Bare `agy`/main ≡ profile `sub-a` (identical quota) ≡ OMP's *active*
   harvested login (refreshed 2026-12-22 13:47) — weekly 60% remaining that day.
   Profile `sub-b` is the second account (weekly 23%). A stale OMP harvested
   login for the sub-b account (last refreshed 10:09) is dormant.
2. **Remap.** OMP native `antigravity-cli` keeps the main (higher-weekly)
   account — already the case, no re-login needed. Offload wrappers `agy1` and
   `agy2` both route to profile `sub-b` (`agy2` kept as an alias; the shared
   per-profile lock serializes them, so the account stays single-instance).
   Profile `sub-a` is dormant: nothing routes to it, because it duplicated
   OMP's account across three token stores sharing one rotating refresh
   family — the conflict behind parallel-use 429 bursts (manual `agy1` CLI
   vs OMP Helium turns drawing on one quota stream).
3. **Bare `agy`** remains the main/OMP account (real HOME + Keychain). Fine
   alone; avoid running it in parallel with OMP Helium work. The
   shim/`PI_AGY_PATH` login path is unaffected.

## 2026-12-20 — Agentic setup rebuild (OMP + Antigravity + OpenCode)

1. **Dual-subscription topology: isolated HOMEs (`agy1`/`agy2`).**
   Two proper Antigravity instances, one per owned subscription, at
   `~/.agy-homes/sub-a` and `~/.agy-homes/sub-b`. Each profile is a fake `HOME`
   (no `~/Library`, so macOS Keychain is unreachable and `agy` falls back to a
   file token inside the profile; a future-dated
   `cache/antigravity-keyring-unavailable` marker makes the fallback immediate).
   Wrappers: `scripts/agy-profile.sh` (installed to `~/.local/bin` by
   `sync-configs.sh`). Manual/preset switching only — no automated rotation
   (see guardrails in `ARCHITECTURE.md`).

2. **Quota-first default model.**
   OMP `default` and OpenCode `model` = `oc/muse-ember-1.1-free:high`.
   Helium (native `agy`) is reserved for low-frequency, high-leverage roles
   (`plan`, `slow`/reviewer, `advisor`, `task` in the `swarm` preset).
   Rationale: `default` is the highest-frequency role; the research (Anthropic
   routing pattern; RouteLLM/cascade-routing) says easy/frequent work should go
   to the cheap tier and escalate only on need.

3. **Assisted-by-default fan-out, max 4 autonomous subagents.**
   Startup preset is `assisted`: the main agent may spawn up to 4 subagents
   without asking. Inside `assisted`, spawned workers run free-tier models
   (`@smol`, `@task` = Ember-free); a single step-capped `reviewer` may use
   Helium. Anything beyond 4 subagents, advisor-on, or best-of-n requires the
   `swarm` preset / explicit request. Rationale: 2025–26 multi-agent scaling
   studies show fan-out costs 1.4–3.3× tokens and often *reduces* coding
   accuracy; gains are concentrated in wide search and clean-context review.
   Per-agent `steps` caps are the hard brake.

4. **9Router demoted to free-tier fallback only.**
   All `ag/*` (Antigravity-proxy) and `kc/*` models removed from OMP and
   OpenCode configs (`enabledModels` allowlist in OMP). Every
   `retry.fallbackChains` entry terminates in `oc/*-free` models. This removes
   the Antigravity-ToS exposure that previously risked account suspension.
   9Router itself is bound to `127.0.0.1` only.

5. **Skills: prune duplicates, archive (never delete).**
   Duplicate clusters collapsed to one canonical skill; superseded skills move
   to `skills-archive/2026-12-20/` (outside the loaded vault, reversible).
   Progressive-disclosure discipline (Anthropic Agent Skills spec): metadata
   always loaded (~100 tokens), body <5k tokens on activation. Skill-selection
   research (2026) shows oversized libraries degrade agents via *selection
   failure*, so pruning is also a per-subagent cost reduction — every spawned
   subagent re-pays the vault metadata cost.
   Exception: `graphify` (1,210-line SKILL.md) is kept whole — it is a
   single-tool skill loaded only on activation, so its size never taxes
   unrelated sessions.

6. **DevForge is the source of truth; live homes are generated.**
   Canonical configs live in `configs/`; `scripts/sync-configs.sh` applies them
   to `~/.omp/agent/` and `~/.config/opencode/` (timestamped backup first,
   `--dry-run` supported). Secrets never enter git: the 9Router key lives only
   in the untracked `~/.omp/agent/.env.local` (600 perms) and is substituted
   into the live `models.yml` at sync time from the template in
   `configs/omp/models.yml`.

7. **OMP extensions sanitized.**
   Legacy Pi extensions `pi-usage` and `pi-caveman` were removed from
   `settings.json` — they import `@earendil-works/pi-tui`, which OMP 19.x no
   longer provides, and their load failures wedged `omp update`/`config`.
   `ponytail` and `impeccable` extensions kept (load cleanly).

8. **OpenAI integration documented as optional, unassigned (2026-12-20).**
   Routes: native `openai-codex` OAuth (preferred), direct `openai` API key,
   or 9Router `kc/openai/*` **only** when backed by the owner's own API key in
   the 9Router dashboard. The `kc/openai/*` models stay excluded from
   `enabledModels` until that backing is verified — pooled-subscription proxy
   tokens are the same risk class as Antigravity `ag/*`. No OpenAI model holds
   a role until benched and recorded in `MODEL-ROLES.md`.

9. **Ember pinned as main; Collab remote work enabled (2026-12-20).**
   `modelPreset: assisted` pinned in config so new sessions always start on
   the quota-first Ember-main shape. `collab.autoStart: control` enabled:
   new sessions host an E2E-encrypted Collab room guests can join by browser
   link or `omp join`; control links are treated as passwords (view-only for
   observers). See RUNBOOK "Remote work".

10. **OpenCode Go/Zen via direct gateway providers, not ACP (2026-12-20).**
    OMP's built-in `opencode-go` / `opencode-zen` providers (one
    `OPENCODE_API_KEY`) are the supported way to get OpenCode models + prompt
    cache inside OMP. OpenCode's `acp` server is for editors hosting OpenCode
    as the agent; nesting it inside OMP stacks two agent loops — avoided.
    No key is configured yet; routes stay dormant until added + benched.
    Free-only amendment (same day): the owner has no Go/Zen plan, only the
    free OpenCode instance — so the active route remains 9Router `oc/*-free`,
    which was verified to carry prompt-cache reads (2,676/2,697 tokens on a
    repeated prefix). No ACP nesting needed for cache either.

11. **Two-model setup: Gemini Helium + Muse Ember only (2026-12-20, supersedes
    the Ember-main assignment in #2/#9).** Native `antigravity-cli` login fixed
    via shim bridge, so the original shape is restored: `default`/`plan`/`slow`
    = Helium xhigh (max reasoning), `task`/`advisor` = Helium high, and Ember
    free for `smol`/`tiny`/`commit`/`memory`/`widget`/`vision` plus **all**
    fallback chains. DeepSeek/HY4 flash fallbacks removed as unnecessary
    (owner decision). `enabledModels` allowlist = exactly
    `antigravity-cli/gemini-helium` + `9router/oc/muse-ember-1.1-free`;
    `ultra` preset and other-model entries removed. OpenCode mirror trimmed
    the same way (Ember only; Helium via the `gemini` wrapper/`agy1`).
    Note: Helium has its own per-model quota — observed a 429
    RESOURCE_EXHAUSTED on Sub-B at 20:16 on 2026-12-20, handled by the
    Ember fallback chain.

## Standing guardrails (apply to all future changes)

- Unmodified official `agy` binary only; tokens never copied into OMP/OpenCode/9Router.
- `antigravity-cli` models: agent-loop roles only, never plumbing (`tiny`/`commit`/titles).
- Fallback chains always terminate in free-tier models.
- No automated account rotation; switching between own subs is manual/preset-driven.
- New subagent shapes must beat solo on the Phase-5 benchmark (quality per quota-%)
  before becoming default anywhere. See `MODEL-ROLES.md`.
