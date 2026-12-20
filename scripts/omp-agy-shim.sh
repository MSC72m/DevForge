#!/usr/bin/env bash
# Shim used as PI_AGY_PATH for OMP's antigravity-cli provider.
#
# Why: on macOS, `agy acp --login` (as spawned by OMP into a temp HOME)
# completes OAuth but stores the token in the real login Keychain. OMP then
# looks for a harvested credential in its temp profile, finds none
# ("No OAuth accounts found"), and the login appears to fail — while the
# main `agy` keychain token gets overwritten with the OMP-login account.
#
# Fix: pre-create the future-dated `antigravity-keyring-unavailable` marker
# in every candidate data dir so agy falls back to its file token store
# (<appDataDir>/antigravity-oauth-token), which OMP can harvest. Also
# pre-creates the data subdirs agy expects (its summary store otherwise
# fails with "unable to open database file: no such file or directory"
# due to a HOME/appDataDir path-join quirk).
#
# Usage: PI_AGY_PATH=/path/to/omp-agy-shim.sh omp   (or export it beforehand)
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REAL_HOME="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
REAL_AGY="${REAL_AGY:-${REAL_HOME}/.local/bin/agy}"
[ -x "${REAL_AGY}" ] || REAL_AGY="$(command -v agy || true)"
if [ -z "${REAL_AGY:-}" ] || [ ! -x "${REAL_AGY}" ]; then
  echo "omp-agy-shim: real agy binary not found" >&2
  exit 1
fi

# Candidate data dirs: explicit --app-data-dir value + HOME-join quirk path
# + the conventional $HOME/.gemini/antigravity-cli.
CANDIDATES=("${HOME}/.gemini/antigravity-cli")
prev=""
for arg in "$@"; do
  if [ "${prev}" = "--app-data-dir" ] || [ "${prev}" = "--app_data_dir" ] || [ "${prev}" = "--gemini-dir" ] || [ "${prev}" = "--gemini_dir" ]; then
    CANDIDATES+=("${arg}")
    # OMP case only: absolute path under the real home while HOME is a temp
    # login dir — agy joins them, so pre-create that joined location too.
    case "${arg}" in
      "${REAL_HOME}"/*) CANDIDATES+=("${HOME}${arg}") ;;
    esac
  fi
  prev="${arg}"
done

for d in "${CANDIDATES[@]}"; do
  for sub in cache log brain conversations implicit presence knowledge; do
    mkdir -p "${d}/${sub}" 2>/dev/null || true
  done
  if [ ! -e "${d}/cache/antigravity-keyring-unavailable" ]; then
    touch -t 203601010000 "${d}/cache/antigravity-keyring-unavailable" 2>/dev/null || true
  fi
done

exec "${REAL_AGY}" "$@"
