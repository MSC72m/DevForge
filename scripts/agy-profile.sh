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

: "${HTTPS_PROXY:=http://127.0.0.1:10808}"
: "${HTTP_PROXY:=http://127.0.0.1:10808}"
: "${http_proxy:=http://127.0.0.1:10808}"
: "${https_proxy:=http://127.0.0.1:10808}"
: "${NO_PROXY:=localhost,127.0.0.1,::1}"
: "${no_proxy:=localhost,127.0.0.1,::1}"
export HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy

# Self-heal skills visibility under the fake HOME (see install-agy-profiles.sh).
if [ ! -e "${PROFILE_HOME}/.agents" ]; then
  ln -s "${REAL_HOME}/.agents" "${PROFILE_HOME}/.agents" 2>/dev/null || true
fi

# Marker in alternate candidate locations as well (cache/ and data root).
touch -t 203601010000 "${PROFILE_HOME}/.gemini/antigravity-cli/cache/antigravity-keyring-unavailable" 2>/dev/null || true
touch -t 203601010000 "${PROFILE_HOME}/.gemini/antigravity-cli/antigravity-keyring-unavailable" 2>/dev/null || true

# --- Single-instance lock (quota-safe invocation) -----------------------------
# One agy process per profile at a time. Concurrent agy1/agy2 spawns race on
# the profile's file token + cache DB and burn the same subscription quota
# stream in parallel (observed as 429 storms + multi-minute hangs).
# The lock is a mkdir pid-dir (macOS has no flock): atomic create, stale
# holders (dead pid) are stolen, live holders are waited on up to
# AGY_PROFILE_LOCK_TIMEOUT seconds (default 180; 0 = fail fast if busy).
# AGY_PROFILE_NOLOCK=1 disables (escape hatch). Exit 75 = lock timeout —
# callers/OMP fallback chains treat it as a capacity failure, not a hang.
LOCK_DIR="${PROFILE_HOME}/.agy.lock.d"
LOCK_PID="${LOCK_DIR}/pid"
cleanup_lock() { rm -rf "${LOCK_DIR}"; }
if [ "${AGY_PROFILE_NOLOCK:-0}" != "1" ]; then
  LOCK_TIMEOUT="${AGY_PROFILE_LOCK_TIMEOUT:-180}"
  _waited=0
  while ! mkdir "${LOCK_DIR}" 2>/dev/null; do
    _holder="$(cat "${LOCK_PID}" 2>/dev/null || true)"
    if [ -n "${_holder}" ] && ! kill -0 "${_holder}" 2>/dev/null; then
      rm -rf "${LOCK_DIR}"
      continue
    fi
    if [ "${_waited}" -ge "${LOCK_TIMEOUT}" ]; then
      echo "agy-profile: profile ${PROFILE} busy (pid ${_holder:-unknown}) after ${LOCK_TIMEOUT}s; refusing concurrent run (single-instance per profile). Raise AGY_PROFILE_LOCK_TIMEOUT to wait longer, or AGY_PROFILE_NOLOCK=1 to bypass." >&2
      exit 75
    fi
    sleep 1
    _waited=$((_waited + 1))
  done
  printf '%s\n' "$$" > "${LOCK_PID}"
  trap cleanup_lock EXIT INT TERM
fi

# --- Bounded print timeout -----------------------------------------------------
# agy --print-timeout defaults to 0 (wait forever). A hung print turn burns
# quota indefinitely, so inject a bounded default for -p/--print unless the
# caller already passed --print-timeout. Override with AGY_PRINT_TIMEOUT.
_has_pt=0; _has_print=0
for _a in "$@"; do
  case "${_a}" in
    --print-timeout|--print-timeout=*) _has_pt=1 ;;
    -p|--print|--prompt|--prompt=*) _has_print=1 ;;
  esac
done
if [ "${_has_print}" = "1" ] && [ "${_has_pt}" = "0" ]; then
  set -- "$@" --print-timeout "${AGY_PRINT_TIMEOUT:-3m}"
fi

"${AGY_BIN}" "$@"
_rc=$?
if [ "${AGY_PROFILE_NOLOCK:-0}" != "1" ]; then
  cleanup_lock
  trap - EXIT INT TERM
fi
exit "${_rc}"
