# Runbook

## Fresh-machine setup (reproduce everything)

```bash
git clone https://github.com/MSC72m/DevForge.git ~/code/DevForge
cd ~/code/DevForge
./scripts/sync-skills.sh      # skills vault → ~/.agents/skills → harness symlinks
./scripts/sync-configs.sh     # configs → ~/.omp/agent + ~/.config/opencode (backs up first)
./scripts/install-agy-profiles.sh   # creates ~/.agy-homes/sub-a|sub-b + agy1/agy2 wrappers
./scripts/verify.sh           # reports PASS / PENDING-USER / FAIL per subsystem
```

Interactive steps only a human can do (browser OAuth):

1. `agy1` once → sign in with **Subscription B** (the offload account; `agy2`
   is an alias for the same profile — see DECISIONS 2026-12-22). First run
   takes ~5s longer (Keychain unreachable in fake HOME → file-token fallback).
   Never sign the OMP/main account into a profile (`sub-a` was retired for
   duplicating it).
2. In OMP: `/login antigravity-cli` → accept Google's guidance notice → sign in
   with the **main account** (the higher-weekly one; OMP already holds this
   login — its own store, separate from bare `agy`'s Keychain).
3. `./scripts/verify.sh` → all rows PASS.

## Daily operations

| Task | Command |
|---|---|
| Quota check | `agy1 usage` (offload/sub-b) and bare `agy usage` (OMP/main account) — 5h + weekly pools |
| Models per instance | `agy1 models` (offload) / `omp models antigravity-cli` (OMP) |
| Headless one-shot | `scripts/agy-profile.sh sub-b -p "<prompt>" --mode plan --output-format json --print-timeout 10m` — always check `.status` (soft-denied actions exit 0) |
| Continue a headless thread | add `--conversation <id>` from the earlier JSON envelope |
| Start OMP on a preset | `omp --preset assisted\|swarm\|free` |
| Update everything | `./scripts/update-all.sh` (OMP, agy per profile, skills, re-sync, verify) |

## When a subscription hits its limit

1. OMP roles on `antigravity-cli/*` auto-fall back along `retry.fallbackChains`
   to the free tier — work continues, quality drops. No action needed mid-task.
2. To keep working at full strength: switch preset/profile manually —
   offload CLI/headless work goes to `agy1`/`agy2` (profile `sub-b`); OMP
   Helium roles stay on the main account. When the main pool is exhausted,
   `omp --preset free` bridges until reset.
3. If both subs are low: `omp --preset free` (zero burn) until pools reset
   (`agy usage` shows reset timestamps).

## Interactive logins (step-by-step — the only manual steps)

### Antigravity profiles `agy1` / `agy2`

Both wrappers are aliases for the one offload profile: isolated HOME
`~/.agy-homes/sub-b`, second account, own file token + lock. The first run
signs in interactively and every later run reuses the stored file token.
Profile `sub-a` is dormant (it duplicated the OMP/main account — ignore it).

1. Run `agy1` — the first run takes ~5s longer than usual
   (fake HOME has no Keychain → file-token fallback; this is expected).
2. When the browser sign-in opens, sign in with **Subscription B's Google
   account** (not the main/OMP account), complete consent, return to the
   terminal. If it prints a code / URL instead of opening a browser, open it
   yourself and paste the code back.
3. At the `agy` prompt, type `/exit` (or Ctrl+C/D) to leave.
4. Verify: `agy1 usage` must print Gemini quota lines (5-hour + weekly,
   with percentages and reset times). If it errors with an auth message, you
   are not signed in — repeat from step 1.
5. `agy2` needs no separate login — it is the same profile/account as `agy1`,
   serialized by the same lock.

Wrong account in the profile? Inside it run `/logout`, exit, then `agy1`
again and sign in with Subscription B.

### OMP native provider (`antigravity-cli`)

OMP keeps its **own** `agy` login, separate from the profiles above.

1. Start `omp`, run `/login antigravity-cli`.
2. Read and accept Google's third-party-agent guidance notice.
3. Complete the browser sign-in with the **main account** (the
   higher-weekly-remaining one; this is the login the Helium roles in
   `MODEL-ROLES.md` draw from — verified active 2026-12-22, no re-login
   needed).
4. Verify from a shell: `omp models antigravity-cli` must list
   `gemini-helium-*` / `gemini-4-hydrogen-*` models. "No models matching" =
   login not completed.

### After all logins: verification checklist

```bash
cd ~/code/DevForge && ./scripts/verify.sh
# Expected: every row PASS (no PENDING-USER lines remain)
agy1 models                      # offload profile must offer gemini-helium-* (agy2 = alias)
omp models antigravity-cli          # Helium roster present
```

Then record the Helium bench in `docs/MODEL-ROLES.md` (Benchmark log):
`omp bench antigravity-cli/gemini-helium-high 9router/oc/muse-ember-1.1-free --runs 3 --profile chat`.

## Which preset / profile when (decision table)

| Situation | Do this |
|---|---|
| Everyday coding, single-file or sequential work | `omp --preset assisted` (default; ≤4 autonomous subagents, free-tier workers) |
| Wide exploration of a big repo, large-diff review, security audit | Stay `assisted` — scout fan-out + one `reviewer` are already allowed |
| Genuinely parallel multi-package work, or you want Helium doing implementation | `omp --preset swarm` (explicit opt-in; >4 subagents allowed) |
| Long-running / unattended run where quota must not move | `omp --preset free` |
| Inside `swarm`, want continuous second opinion | `/advisor on` in-session (advisor is off by default; it bills a second quota stream) |
| Headless one-shot needing a strong second opinion | `scripts/agy-profile.sh sub-b -p "…" --mode plan --output-format json --print-timeout 10m`, check `.status` |
| OMP/main account pool exhausted, offload healthy | Use `agy1` (sub-b) for CLI/headless work; OMP Helium roles draw on the main account via its own login; automatic fallback covers the gap meanwhile |
| Both subs low | `omp --preset free` until an `agy usage` reset time passes |
| Mechanical bulk edits / data collection | Ask for `sonic` subagents (free `smol` route, step-capped) |

## Remote work (Collab live sessions)

Every new `omp` session auto-hosts a Collab room (`collab.autoStart: control`
in `configs/omp/config.yml`); the host machine keeps running the agent, model
requests, and tools. Traffic goes over `wss://my.omp.sh`, end-to-end
AES-256-GCM encrypted — the room key lives only in the link fragment and never
reaches the relay.

**Host / get a link**

```bash
omp                      # in your project dir; banner shows the join link + QR
omp collab list          # hosts on this machine (instance id, pid, cwd, model)
omp collab link <pid>            # full-control link for a host
omp collab link <pid> --view     # view-only link (observe, cannot prompt)
```

**Join from anywhere**

- Browser/phone: open the link (or scan QR) — no install needed; full-control
  links get a composer, view-only links are read-only.
- Terminal on another machine: `omp join "<link>"` (quote it), or inside an
  omp session: `/join "<link>"`; `/leave` restores your previous session.

**Permissions:** guests (full link) can prompt, interrupt, answer host
questions, and steer subagents; **host-only**: slash commands, shell, Python,
skills, `/model`, `/compact`. View-only guests can only read the live
transcript/tool cards.

**Security:** possession of the link *is* the trust boundary — the control
link (room key + write token) is a password: don't post it publicly, prefer
`--view` for observers, and end sharing with `/collab stop` in the host TUI.
A self-hosted relay can be set with `collab.relayUrl` if ever needed.

**Stop / status:** `/collab status` (participants), `/collab stop` (end room),
`omp collab list` (what's live). To test without disturbing work, start
`omp --cwd /tmp` — a throwaway host in `/tmp`.

## Adding an OpenAI integration (optional — none assigned by default)

Pick one route (see `ARCHITECTURE.md` → "OpenAI specifically"):

**A. Native Codex subscription (preferred if you have ChatGPT/Codex):**
```bash
omp login openai-codex        # browser/device OAuth, OMP-managed token
omp models openai-codex       # verify the roster appears
```

**B. API key (pay-per-token):**
```bash
omp login openai              # paste an OpenAI API key
# or: export OPENAI_API_KEY=… in ~/.omp/agent/.env (never commit keys)
omp models openai             # verify
```

**C. Via 9Router (own API key connected in the dashboard):**
1. Open <http://127.0.0.1:20128>, connect your OpenAI provider **with your own
   API key** (not a pooled subscription token).
2. `curl -s http://127.0.0.1:20128/v1/models | grep -o 'kc/openai/[^"]*'` —
   confirm the model ids.
3. Add the exact ids to `enabledModels` + a role/preset in
   `configs/omp/config.yml`, run `./scripts/sync-configs.sh`, bench
   (`omp bench openai-codex/<model> …` as applicable), record in
   `docs/MODEL-ROLES.md`, commit.

In all cases: run `./scripts/verify.sh` afterwards; roles only change via
`configs/omp/config.yml` in this repo, never by editing live files.

## OpenCode Go/Zen in OMP (optional — needs a paid key; currently free-only, skip)

No Go/Zen plan on this machine (free OpenCode instance only, 2026-12-20) —
the steps below are dormant documentation. On the free route, prompt caching
already works through 9Router (`oc/*` usage shows `cache_read` tokens on
repeated prefixes); the constraint to watch is the free pool's periodic
429 usage limit (~1h reset when hit).

Direct API providers, **not** ACP (see ARCHITECTURE "OpenCode Go/Zen"):

1. Get a key: subscribe to Go ($10/mo) or top up Console credits at
   <https://opencode.ai/console>, then copy the API key.
2. In OMP: `/login opencode-go` (or `opencode-zen`) and paste the key —
   OMP stores it in its credential store. Alternative: put
   `OPENCODE_API_KEY=…` in the untracked `~/.omp/agent/.env`.
3. Verify: `omp models opencode-go` (or `opencode-zen`) lists models, and
   `omp usage` shows the account.
4. Bench + cache-check before assigning roles:
   `omp bench opencode-go/deepseek-v4.1-flash 9router/oc/deepseek-v4.1-flash-free --runs 3 --profile chat`,
   then run one `omp -p --preset free …` style session on the new provider
   and confirm `cache_read` tokens appear in usage (status line / `omp usage`).
5. Only then add exact model ids from step 3 to `enabledModels` + a preset in
   `configs/omp/config.yml`, `./scripts/sync-configs.sh`, record bench results
   in `docs/MODEL-ROLES.md`, commit.

## Secret rotation (one-time, outstanding)

Status: history was rewritten and force-pushed clean on 2026-12-20 (verified
from a fresh clone), but the old key had been on the public remote for ~3
months, so **rotation is still required** — assume it was copied.

1. **Login:** 9Router dashboard at <http://127.0.0.1:20128> in your browser
   (if closed, start it: `9router -t -n -H 127.0.0.1 --skip-update`).
2. In the dashboard's API Keys section, revoke the old key (`sk-93ce…fc`)
   and create a new one.
3. Update the untracked local copy: set
   `NINE_ROUTER_API_KEY=<new key>` in `~/.omp/agent/.env.local` (600 perms).
4. Re-apply and verify: `./scripts/sync-configs.sh && ./scripts/verify.sh`
   (the free-tier smoke row must PASS with the new key).

## Troubleshooting

- **OMP `/login antigravity-cli` "succeeds" in browser but OMP shows no
  models / "No OAuth accounts found" (macOS keychain harvest bug, diagnosed
  2026-12-20):** OMP spawns `agy acp --login` into a temp HOME; `agy`
  completes OAuth (see `~/.omp/antigravity-cli/gemini/logins/login-*/…/log/acp-login-*.log` —
  "authenticated successfully") but stores the token in the real login
  Keychain, so OMP's temp profile harvest finds nothing. Side effect: the
  **main `agy` keychain token is overwritten** with the OMP-login account.
  Fix: launch OMP with the DevForge shim as its agy binary —
  `PI_AGY_PATH=~/code/DevForge/scripts/omp-agy-shim.sh omp`, then
  `/login antigravity-cli` again. The shim pre-creates the
  `antigravity-keyring-unavailable` marker so `agy` uses its file token
  store inside the OMP profile (harvestable), and pre-creates the data
  subdirs whose absence caused "summary store open failed". Verify:
  `omp token antigravity-cli --list` shows an account and
  `omp models antigravity-cli` lists Helium.
  **Status 2026-12-20 (root cause confirmed):** OMP harvests
  `<login>/antigravity-cli/antigravity-oauth-token` and parses it as JSON
  (`{token:{access_token,refresh_token,expiry}, auth_method:"consumer"}`) —
  the unified format under the legacy filename. agy 1.6.1's ACP login writes
  no file at all (framework keychain only; PATH stubs don't intercept it),
  while its interactive flow writes `antigravity-oauth-token-unified`.
  Shim v3 therefore bridges `--login` runs: after the real agy exits, it
  exports the just-written credential (unified file if present, else the
  `gemini/antigravity` keychain entry, never printed) to the legacy filename
  OMP expects. Retry with `PI_AGY_PATH=~/code/DevForge/scripts/omp-agy-shim.sh omp`;
  if it still fails, fall back to the alternatives below. Afterwards restore the main
  CLI account if needed: run bare `agy`, `/logout`, exit, run `agy` again
  and sign in with the main subscription (isolated `agy1`/`agy2` profiles
  are unaffected — they use file tokens).
- **Keychain errors in `agy1`/`agy2` profiles** (e.g. sub-b log 2026-12-20
  `Failed keyring SaveToken … exit status 154`): `agy` shells out to
  `security add/find-generic-password`; in a fake HOME that either hits the
  real login keychain or fails before falling back to the file token
  (`antigravity-oauth-token-unified`). Both wrappers now install a
  PATH-scoped `security` stub (`~/.agy-homes/<profile>/.shim-bin/security`
  resp. `~/.omp/antigravity-cli/shim-bin/security`) that fails
  generic-password calls fast (exit 154) and passes everything else through,
  forcing file-token storage and guaranteeing the real keychain is never
  written by profiles or by OMP's spawned `agy`. The future-dated
  `antigravity-keyring-unavailable` marker covers the load path. Verified
  2026-12-20: both profiles answer `usage`/`-p` correctly and the keychain
  `mdat` is unchanged across profile runs. To see which account a profile
  holds, grep its log (`~/.agy-homes/<profile>/.gemini/antigravity-cli/log/`)
  for `authenticated successfully as …`.

- **Alternatives when `antigravity-cli` (ACP) login is unavailable:**
  1. **Google AI Ultra native route (recommended):** in OMP,
     `/login google-ai-ultra` with the subscription account that is eligible
     for the plan's third-party allowance, then verify
     `omp models google-ai-ultra` and start sessions with `--preset ultra`
     (`plan`/`slow` = `gemini-4-neon:xhigh`, `advisor` =
     `gemini-4-carbon:high`, everything else free-tier as in `assisted`).
     This is plain OMP-managed OAuth — no `agy` subprocess, no harvest step.
     Allowance is separate from Antigravity quotas and shared across plan
     models; bench before promoting beyond the preset.
  2. **Profiles-only (works today, no new login):** keep Helium access via
     `agy1`/`agy2` interactive + headless `-p` (and OpenCode's `gemini`
     wrapper subagent); OMP `plan`/`slow` degrade to Ember-free via fallback.
  3. **API key:** `/login google` with an AI Studio key (pay-per-token).
- **`omp` hangs on startup / extension load errors:** check
  `~/.omp/agent/settings.json` extensions — legacy Pi extensions importing
  `@earendil-works/pi-tui` fail on OMP 19.x. Remove them (see DECISIONS #7).
  Quick check: `omp update --check` should answer in seconds.
- **`agy` binary missing (`command not found`):** a self-update once left only
  `~/.local/bin/agy.agybak` / `agy.*.old`. Restore: `cp ~/.local/bin/agy.agybak ~/.local/bin/agy`
  (or let OMP manage its own copy; `PI_AGY_PATH` overrides the binary OMP uses).
- **9Router not answering:** `lsof -nP -iTCP:20128 -sTCP:LISTEN`; restart with
  `9router -t -n -H 127.0.0.1 --skip-update`. Must stay localhost-bound.
- **Profile login lost / wrong account:** `scripts/agy-profile.sh sub-b usage`
  shows which pool it draws from. Re-login: run `agy1` interactively and sign
  in again. Never copy token files between profiles or tools.
- **Config drift:** live files are generated — edit DevForge `configs/`, run
  `./scripts/sync-configs.sh`, commit. Direct edits in `~/.omp/agent/` will be
  overwritten on next sync (a timestamped backup is kept under
  `~/.omp-backups/`).

## Storage hygiene

- `omp gc` for OMP storage; sessions under `~/.omp/agent/sessions` archive by date.
- Backups accumulate in `~/.omp-backups/<date>/` — prune freely, they are
  snapshots, not live state. The 2026-12-20 rebuild snapshot:
  `~/.omp-backups/2026-12-20/pre-omp-rebuild.tar.gz`.
- Legacy `~/.pi` (627MB at rebuild time) is retained for the Pi harness only;
  OMP no longer loads Pi extensions from it.
