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

# Keychain isolation: agy shells out to `security add/find-generic-password`.
# In a fake HOME that writes to the REAL login keychain (overwriting the main
# agy's token) or fails noisily (exit 154) before falling back to file storage.
# A PATH-scoped stub makes keychain access fail fast for this process only,
# so agy always uses the profile's file token. The marker above covers the
# load path; the stub covers SaveToken. Non-keychain `security` calls pass
# through to the real binary.
SHIM_BIN="${PROFILE_HOME}/.shim-bin"
mkdir -p "${SHIM_BIN}"
cat > "${SHIM_BIN}/security" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *generic-password*) exit 154 ;;
esac
exec /usr/bin/security "$@"
STUB
chmod +x "${SHIM_BIN}/security"
export PATH="${SHIM_BIN}:${PATH}"

# Self-heal skills visibility under the fake HOME (see install-agy-profiles.sh).
if [ ! -e "${PROFILE_HOME}/.agents" ]; then
  ln -s "${REAL_HOME}/.agents" "${PROFILE_HOME}/.agents" 2>/dev/null || true
fi

# Marker in alternate candidate locations as well (cache/ and data root).
touch -t 203601010000 "${PROFILE_HOME}/.gemini/antigravity-cli/cache/antigravity-keyring-unavailable" 2>/dev/null || true
touch -t 203601010000 "${PROFILE_HOME}/.gemini/antigravity-cli/antigravity-keyring-unavailable" 2>/dev/null || true

exec "${AGY_BIN}" "$@"
