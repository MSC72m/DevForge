#!/usr/bin/env bash
# Apply DevForge canonical configs to the live harness homes.
# DevForge = source of truth; live files are generated. A timestamped backup
# of previous live files lands in ~/.omp-backups/<date>/ before anything changes.
#
# Usage: sync-configs.sh [--dry-run] [--no-skills] [--no-agy]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DRY_RUN=0; DO_SKILLS=1; DO_AGY=1
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --no-skills) DO_SKILLS=0 ;;
    --no-agy) DO_AGY=0 ;;
    *) echo "unknown flag: $arg" >&2; exit 2 ;;
  esac
done

LIVE_OMP="${HOME}/.omp/agent"
LIVE_OC="${HOME}/.config/opencode"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${HOME}/.omp-backups/${STAMP}"

run() {
  if [ "${DRY_RUN}" = "1" ]; then echo "[dry-run] $*"; else echo "+ $*"; "$@"; fi
}

# --- backup -----------------------------------------------------------------
run mkdir -p "${BACKUP_DIR}"
for f in "${LIVE_OMP}/config.yml" "${LIVE_OMP}/models.yml" "${LIVE_OMP}/settings.json" \
         "${LIVE_OMP}/mcp.json" "${LIVE_OC}/opencode.json"; do
  if [ -f "$f" ]; then
    run cp -a "$f" "${BACKUP_DIR}/$(echo "$f" | sed "s|${HOME}/||; s|/|__|g")"
  fi
done
if [ -d "${LIVE_OMP}/agents" ]; then
  run cp -a "${LIVE_OMP}/agents" "${BACKUP_DIR}/omp-agents"
fi
if [ -d "${LIVE_OMP}/extensions" ]; then
  run cp -a "${LIVE_OMP}/extensions" "${BACKUP_DIR}/omp-extensions"
fi

# --- 9Router key (untracked, 600) -------------------------------------------
ENV_LOCAL="${LIVE_OMP}/.env.local"
if [ -f "${ENV_LOCAL}" ]; then
  # shellcheck disable=SC1090
  set -a; . "${ENV_LOCAL}"; set +a
fi
KEY="${NINE_ROUTER_API_KEY:-}"
if [ -z "${KEY}" ] && [ -f "${LIVE_OMP}/models.yml" ]; then
  KEY="$(grep -o 'sk-[A-Za-z0-9-]*' "${LIVE_OMP}/models.yml" | head -1 || true)"
  if [ -n "${KEY}" ]; then
    run mkdir -p "${LIVE_OMP}"
    if [ "${DRY_RUN}" = "1" ]; then
      echo "[dry-run] extract existing 9Router key -> ${ENV_LOCAL}"
    else
      printf 'NINE_ROUTER_API_KEY=%s\n' "${KEY}" > "${ENV_LOCAL}"
      chmod 600 "${ENV_LOCAL}"
      echo "==> migrated 9Router key into ${ENV_LOCAL} (untracked)"
    fi
  fi
fi

# --- OMP live files ----------------------------------------------------------
run mkdir -p "${LIVE_OMP}/agents"
run cp "${ROOT_DIR}/configs/omp/config.yml" "${LIVE_OMP}/config.yml"
run cp "${ROOT_DIR}/configs/omp/settings.json" "${LIVE_OMP}/settings.json"
if [ -f "${ROOT_DIR}/configs/mcp/omp-mcp.json" ]; then
  run cp "${ROOT_DIR}/configs/mcp/omp-mcp.json" "${LIVE_OMP}/mcp.json"
fi
if [ -d "${ROOT_DIR}/configs/omp/agents" ]; then
  run cp -R "${ROOT_DIR}/configs/omp/agents/." "${LIVE_OMP}/agents/"
fi
if [ -d "${ROOT_DIR}/configs/omp/extensions" ]; then
  run mkdir -p "${LIVE_OMP}/extensions"
  run cp -R "${ROOT_DIR}/configs/omp/extensions/." "${LIVE_OMP}/extensions/"
fi
if [ -n "${KEY}" ]; then
  if [ "${DRY_RUN}" = "1" ]; then
    echo "[dry-run] render models.yml with key substitution"
  else
    sed "s/__NINE_ROUTER_API_KEY__/${KEY}/" "${ROOT_DIR}/configs/omp/models.yml" > "${LIVE_OMP}/models.yml"
    echo "==> rendered ${LIVE_OMP}/models.yml (template + env key)"
  fi
else
  echo "WARN: no 9Router key found (env, env.local, or live models.yml); keeping existing live models.yml" >&2
fi

# --- OpenCode live file -------------------------------------------------------
run mkdir -p "${LIVE_OC}"
run cp "${ROOT_DIR}/configs/opencode/opencode.json" "${LIVE_OC}/opencode.json"

# --- Antigravity profile settings (only seed new profiles) --------------------
# Offload profile only; sub-a is dormant (see install-agy-profiles.sh).
for profile in sub-b; do
  settings_dst="${HOME}/.agy-homes/${profile}/.gemini/antigravity-cli/settings.json"
  if [ ! -f "${settings_dst}" ] && [ -f "${ROOT_DIR}/configs/antigravity/${profile}/settings.json" ]; then
    run mkdir -p "$(dirname "${settings_dst}")"
    run cp "${ROOT_DIR}/configs/antigravity/${profile}/settings.json" "${settings_dst}"
  fi
done

# --- Skills + agy profiles -----------------------------------------------------
if [ "${DO_SKILLS}" = "1" ] && [ "${DRY_RUN}" = "0" ]; then
  "${ROOT_DIR}/scripts/sync-skills.sh"
fi
if [ "${DO_AGY}" = "1" ] && [ "${DRY_RUN}" = "0" ]; then
  "${ROOT_DIR}/scripts/install-agy-profiles.sh"
fi

echo "==> sync-configs complete (backup: ${BACKUP_DIR})"
echo "Next: ./scripts/verify.sh"
