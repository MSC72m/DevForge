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

1. `agy1` once → sign in with **Subscription A**. `agy2` once → **Subscription B**.
   First run in a profile takes ~5s longer (Keychain unreachable in fake HOME →
   file-token fallback). Done once per profile thereafter.
2. In OMP: `/login antigravity-cli` → accept Google's guidance notice → sign in
   with Subscription B (OMP keeps this login separate from the CLI profiles).
3. `./scripts/verify.sh` → all rows PASS.

## Daily operations

| Task | Command |
|---|---|
| Quota check (both subs) | `agy1 usage` / `agy2 usage` (5h + weekly pools per account) |
| Models per sub | `agy1 models` / `agy2 models` |
| Headless one-shot | `scripts/agy-profile.sh sub-a -p "<prompt>" --mode plan --output-format json --print-timeout 10m` — always check `.status` (soft-denied actions exit 0) |
| Continue a headless thread | add `--conversation <id>` from the earlier JSON envelope |
| Start OMP on a preset | `omp --preset assisted\|swarm\|free` |
| Update everything | `./scripts/update-all.sh` (OMP, agy per profile, skills, re-sync, verify) |

## When a subscription hits its limit

1. OMP roles on `antigravity-cli/*` auto-fall back along `retry.fallbackChains`
   to the free tier — work continues, quality drops. No action needed mid-task.
2. To keep working at full strength: switch preset/profile manually —
   `omp --preset swarm` already routes through the other sub's login where
   applicable, or use `agy2` instead of `agy1` for CLI/headless work.
3. If both subs are low: `omp --preset free` (zero burn) until pools reset
   (`agy usage` shows reset timestamps).

## Secret rotation (one-time, outstanding)

The old 9Router key was committed in plaintext in git history before the
2026-12-20 de-secretion (working tree and live file are clean; history is
not). Rotate it in the 9Router dashboard, then update
`~/.omp/agent/.env.local` (`NINE_ROUTER_API_KEY=…`, 600 perms) and run
`./scripts/sync-configs.sh`. Optionally purge history (`git filter-repo`)
before pushing.

## Troubleshooting

- **`omp` hangs on startup / extension load errors:** check
  `~/.omp/agent/settings.json` extensions — legacy Pi extensions importing
  `@earendil-works/pi-tui` fail on OMP 19.x. Remove them (see DECISIONS #7).
  Quick check: `omp update --check` should answer in seconds.
- **`agy` binary missing (`command not found`):** a self-update once left only
  `~/.local/bin/agy.agybak` / `agy.*.old`. Restore: `cp ~/.local/bin/agy.agybak ~/.local/bin/agy`
  (or let OMP manage its own copy; `PI_AGY_PATH` overrides the binary OMP uses).
- **9Router not answering:** `lsof -nP -iTCP:20128 -sTCP:LISTEN`; restart with
  `9router -t -n -H 127.0.0.1 --skip-update`. Must stay localhost-bound.
- **Profile login lost / wrong account:** `scripts/agy-profile.sh sub-a usage`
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
