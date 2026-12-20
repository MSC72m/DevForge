#!/usr/bin/env bash
# Run the official (unmodified) agy binary under an isolated HOME profile.
# Each profile has its own Antigravity login (file-token fallback: a fake HOME
# has no ~/Library, so the macOS Keychain is unreachable and agy stores its
# token inside the profile). This script never reads, copies, or logs tokens.
#
# Usage: agy-profile.sh <sub-a|sub-b> [agy args...]
set -euo pipefail

PROFILE="${1:?usage: agy-profile.sh <sub-a|sub-b> [agy args...]}"
shift

case "$PROFILE" in
  sub-a|sub-b) ;;
  *) echo "unknown profile: $PROFILE (expected sub-a or sub-b)" >&2; exit 2 ;;
esac

REAL_HOME="${HOME:?}"
PROFILE_HOME="${REAL_HOME}/.agy-homes/${PROFILE}"
CACHE_DIR="${PROFILE_HOME}/.gemini/antigravity-cli/cache"
mkdir -p "${CACHE_DIR}"

# Future-dated marker → agy uses its file token store inside this profile
# instead of waiting on the (unreachable) Keychain.
MARKER="${CACHE_DIR}/antigravity-keyring-unavailable"
if [ ! -e "${MARKER}" ]; then
  touch -t 203601010000 "${MARKER}"
fi

AGY_BIN="${PI_AGY_PATH:-}"
if [ -z "${AGY_BIN}" ]; then
  AGY_BIN="$(command -v agy || true)"
fi
if [ -z "${AGY_BIN}" ] || [ ! -x "${AGY_BIN}" ]; then
  AGY_BIN="${REAL_HOME}/.local/bin/agy"
fi
if [ ! -x "${AGY_BIN}" ]; then
  echo "agy binary not found (looked in PATH and ${REAL_HOME}/.local/bin/agy)" >&2
  exit 1
fi

export HOME="${PROFILE_HOME}"
export AGY_PROFILE="${PROFILE}"
# Keep git working inside the fake HOME without symlinking credentials.
if [ -z "${GIT_CONFIG_GLOBAL:-}" ] && [ -f "${REAL_HOME}/.gitconfig" ]; then
  export GIT_CONFIG_GLOBAL="${REAL_HOME}/.gitconfig"
fi

exec "${AGY_BIN}" "$@"
