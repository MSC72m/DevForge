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

# OMP spawns --login with the real HOME: agy finds the unified session there
# ("unified Google session is active; run 'agy login' to sign in again") and
# prints no auth URL, so OMP aborts. Isolate HOME under the OMP login dir
# (parent of --app-data-dir) for --login invocations only.
_prev=""
for _arg in "$@"; do
  case "${_arg}" in
    --login) _LOGIN=1 ;;
    --app-data-dir=*|--app_data_dir=*) _APPDATA="${_arg#*=}" ;;
  esac
  if [ "${_prev}" = "--app-data-dir" ] || [ "${_prev}" = "--app_data_dir" ]; then
    _APPDATA="${_arg}"
  fi
  _prev="${_arg}"
done
if [ "${_LOGIN:-0}" = "1" ] && [ -n "${_APPDATA:-}" ]; then
  case "${_APPDATA}" in
    */*) export HOME="$(dirname "${_APPDATA}")" ;;
  esac
fi
unset _prev _arg _LOGIN _APPDATA

if [ -n "${PI_AGY_SHIM_TRACE:-}" ]; then
  printf '%s pid=%s home=%s args=%s\n' "$(date +%H:%M:%S)" "$$" "${HOME}" "$*" >> "${PI_AGY_SHIM_TRACE}"
fi

: "${HTTPS_PROXY:=http://127.0.0.1:10808}"
: "${HTTP_PROXY:=http://127.0.0.1:10808}"
: "${http_proxy:=http://127.0.0.1:10808}"
: "${https_proxy:=http://127.0.0.1:10808}"
: "${NO_PROXY:=localhost,127.0.0.1,::1}"
: "${no_proxy:=localhost,127.0.0.1,::1}"
export HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy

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
  touch -t 203601010000 "${d}/antigravity-keyring-unavailable" 2>/dev/null || true
done

# Keychain isolation (same stub as scripts/agy-profile.sh): without it, agy's
# SaveToken writes to the REAL login keychain — overwriting the main agy
# account — and OMP harvests no credential from its temp profile. The stub
# makes `security add/find-generic-password` fail fast for this process so
# agy uses its file token store inside the OMP app-data dir (harvestable),
# and the real keychain is never touched. Non-keychain calls pass through.
SHIM_BIN="${REAL_HOME}/.omp/antigravity-cli/shim-bin"
mkdir -p "${SHIM_BIN}" 2>/dev/null || true
cat > "${SHIM_BIN}/security" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *generic-password*) exit 154 ;;
esac
exec /usr/bin/security "$@"
STUB
chmod +x "${SHIM_BIN}/security" 2>/dev/null || true
export PATH="${SHIM_BIN}:${PATH}"

# --- Login harvest bridge ----------------------------------------------------
# OMP spawns `agy acp --login --gemini-dir <tmp> --app-data-dir <tmp>/antigravity-cli`
# and afterwards reads <appDataDir>/antigravity-oauth-token, parsing it as JSON
# ({token:{access_token,refresh_token,expiry}, auth_method:"consumer", ...}) —
# the unified format under the legacy filename. agy 1.6.1's ACP login instead
# writes only to the macOS keychain (framework SecItem, HOME-independent), so
# OMP finds no file and reports no account. For --login invocations only: run
# the real agy (stdio inherited, OMP still parses the auth URL), then export
# the just-written credential to the file OMP expects — preferring an existing
# unified file, else the keychain entry. Secret values are never printed.
IS_LOGIN=0
APPDATA=""
prev=""
for arg in "$@"; do
  case "${arg}" in
    --login) IS_LOGIN=1 ;;
    --app-data-dir=*|--app_data_dir=*) APPDATA="${arg#*=}" ;;
  esac
  if [ "${prev}" = "--app-data-dir" ] || [ "${prev}" = "--app_data_dir" ]; then
    APPDATA="${arg}"
  fi
  prev="${arg}"
done

if [ "${IS_LOGIN}" = "1" ] && [ -n "${APPDATA}" ]; then
  # agy prints the auth URL to stdout only; OMP scans stderr for it
  # ("did not produce an authorization URL" otherwise). Duplicate, don't move.
  "${REAL_AGY}" "$@" | tee /dev/stderr
  RC=$?
  LEGACY="${APPDATA}/antigravity-oauth-token"
  if [ ${RC} -eq 0 ] && [ ! -f "${LEGACY}" ]; then
    if [ -f "${APPDATA}/antigravity-oauth-token-unified" ]; then
      cp "${APPDATA}/antigravity-oauth-token-unified" "${LEGACY}" && chmod 600 "${LEGACY}"
    elif [ -f "${HOME}${APPDATA}/antigravity-oauth-token-unified" ]; then
      cp "${HOME}${APPDATA}/antigravity-oauth-token-unified" "${LEGACY}" && chmod 600 "${LEGACY}"
    elif [ -f "${HOME}/.gemini/antigravity-cli/antigravity-oauth-token-unified" ]; then
      cp "${HOME}/.gemini/antigravity-cli/antigravity-oauth-token-unified" "${LEGACY}" && chmod 600 "${LEGACY}"
    elif [ -f "${HOME}/.gemini/antigravity-cli/cache/antigravity-oauth-token-unified" ]; then
      cp "${HOME}/.gemini/antigravity-cli/cache/antigravity-oauth-token-unified" "${LEGACY}" && chmod 600 "${LEGACY}"
    elif [ -f "${HOME}/.gemini/antigravity-cli/antigravity-oauth-token" ]; then
      cp "${HOME}/.gemini/antigravity-cli/antigravity-oauth-token" "${LEGACY}" && chmod 600 "${LEGACY}"
    else
      # agy stored via framework keychain. The entry value is
      # "go-keyring-base64:<b64-encoded JSON>" — decode it to the JSON OMP
      # parses ({token:{access_token,refresh_token,expiry},auth_method,...}).
      # Secret flows pipe->python->file only; never printed.
      umask 077
      /usr/bin/security find-generic-password -s gemini -a antigravity -w 2>/dev/null | python3 -c '
import sys, base64
raw = sys.stdin.read().strip()
if raw.startswith("go-keyring-base64:"):
    raw = base64.b64decode(raw.split(":", 1)[1]).decode("utf-8", "replace")
sys.stdout.write(raw)
' > "${LEGACY}" || rm -f "${LEGACY}"
      # Guard: keep only if it looks like the expected JSON credential.
      case "$(head -c 1 "${LEGACY}" 2>/dev/null)" in
        "{") ;;
        *) rm -f "${LEGACY}" ;;
      esac
      chmod 600 "${LEGACY}" 2>/dev/null || true
    fi
  fi
  exit ${RC}
fi

exec "${REAL_AGY}" "$@"
