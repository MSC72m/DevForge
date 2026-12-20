# Research base (2026-12-20 rebuild)

Key sources behind `DECISIONS.md` / `MODEL-ROLES.md`, with the load-bearing finding each contributed.

## Agent workflow patterns

- **Anthropic, "Building Effective Agents" (2024) + Claude Cookbook patterns** —
  five canonical workflows: prompt chaining, routing, parallelization,
  orchestrator-workers, evaluator-optimizer. Routing (easy→cheap, hard→strong)
  and evaluator-optimizer (generator + independent evaluator) are the two this
  setup is built on: free-tier `default`, cross-family Helium `reviewer`.
- **RouteLLM (LMSYS, 2024); Cascade Routing (Dekoninck et al., 2025);**
  **SELECT-THEN-ROUTE (EMNLP-Industry 2025); BEST-Route (2025)** — a strong+weak
  model pair with confidence-based escalation matches/beats the strong model
  alone at a fraction of cost. The quality estimator/judge is the critical
  component; a bad judge destroys the cascade (hence: chat model in OMP's
  `judge` role doesn't count, `prewalk.auto` stays off).

## When swarms help (and when they cost)

- **Kim et al., "Towards a Science of Scaling Agent Systems" (2025, rev. 2026)** —
  260-configuration study: multi-agent setups were slightly *worse* than single
  agents on SWE-bench Verified; gains appear only below a capability-saturation
  threshold (~45% single-agent baseline) or in search/finance-style tasks.
- **Li et al. (Oct 2026), 2,124 coding runs** — enabling delegation/concurrency
  changed accuracy by −24 to +2.3 points per harness at 1.41–3.31× tokens:
  "enable selectively, not by default."
- **Fresh-task pilot (Oct–Dec 2026)** — reviewer team +2 tasks vs solo at 1.6×
  cost (not significant); best-of-3 at 2.7× cost, +1 task.
- **Multi-model code review study (2026)** — Claude/Gemini/Codex reviewers catch
  largely disjoint bug sets (6/140 found by all three); a *different-family*
  reviewer is worth more than a second same-family pass. Basis for pinning
  `reviewer`/`slow` to Helium while `default` is Ember.

## Routing split by frequency × cost-of-being-wrong

- **OMP docs (roles / best-practices / advisor / prewalk)** — roles exist so
  changing one model updates every consumer; `plan`/`slow` rare+strong,
  `smol`/`tiny`/`commit` frequent+cheap, `default` middle; effort by decision
  weight, not max everywhere; fallback chains are a separate layer from role
  assignment; advisor reviews are billed separately (hence off-by-default,
  `agent-end` mode, interval 3).

## Skills libraries

- **Anthropic Agent Skills spec (agentskills.io)** — progressive disclosure:
  metadata (~100 tokens) always loaded, body (<5k tokens / <500 lines) on
  activation, resources on demand.
- **Skill-shadowing study (2026)** — enlarging a skill library degrades agents
  mainly through *selection failure*, not context cost: prune duplicates,
  compress descriptions, one canonical skill per cluster.
- **SkillReducer (2026)** — description/body compression can improve functional
  quality ("less-is-more" effect).

## Antigravity usage terms (the compliance boundary)

- **Google Antigravity Additional Terms §6 (revised late Nov / 1 Dec 2026) and
  FAQ** — unmodified harness via ACP / headless / as-subagent is permitted;
  direct use of Antigravity OAuth tokens in third-party software and raw-model
  proxying are banned; violations suspend Antigravity access only, with appeal.
- **Google AI support forum (Dec 2026)** — documented suspension after
  unintentional 9Router token routing; reinforces removing `ag/*` proxy models.
- **OMP provider docs (`antigravity-cli`)** — runs official `agy` over ACP with
  its own separate login; OMP downloads `agy` from Google (`PI_AGY_PATH` override).
- **agy headless docs** — `agy -p` response on stdout, diagnostics on stderr;
  JSON envelope carries `status`, `response`, `usage`, `conversation_id`;
  soft-denied actions can still exit 0 — always check `.status`.
