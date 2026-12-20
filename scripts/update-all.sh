#!/usr/bin/env bash
# Update every layer, re-sync generated homes, then verify.
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> omp update"
omp update || echo "WARN: omp update failed (see output above)"

echo "==> agy update (per profile; binary is shared, profiles keep their logins)"
for profile in sub-a sub-b; do
  if [ -d "${HOME}/.agy-homes/${profile}" ]; then
    "${ROOT_DIR}/scripts/agy-profile.sh" "${profile}" update || echo "WARN: agy update failed for ${profile}"
  fi
done

echo "==> upstream skills update"
"${ROOT_DIR}/scripts/update-skills.sh" || echo "WARN: skills update had errors"

echo "==> sync generated homes from DevForge"
"${ROOT_DIR}/scripts/sync-configs.sh"

echo "==> verify"
"${ROOT_DIR}/scripts/verify.sh"
