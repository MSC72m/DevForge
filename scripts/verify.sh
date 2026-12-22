#!/usr/bin/env bash
# Verify the agentic setup. Prints PASS / PENDING-USER / FAIL per subsystem.
# PENDING-USER = needs a one-time interactive browser login only a human can do.
# Exit code is non-zero only on FAIL.
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAILURES=0

pass()    { echo "PASS         $*"; }
pending() { echo "PENDING-USER $*"; }
fail()    { echo "FAIL         $*"; FAILURES=$((FAILURES+1)); }

# Run a command with a wall-clock timeout (macOS has no `timeout` by default).
run_timeout() {
  local secs="$1"; shift
  "$@" &
  local pid=$!
  ( sleep "${secs}"; kill "${pid}" 2>/dev/null ) &
  local watchdog=$!
  wait "${pid}" 2>/dev/null
  local rc=$?
  kill "${watchdog}" 2>/dev/null
  return "${rc}"
}

# 1. agy binary
if command -v agy >/dev/null 2>&1; then
  pass "agy binary: $(agy --version 2>/dev/null | head -1)"
else
  fail "agy binary missing from PATH (restore from ~/.local/bin/agy.agybak)"
fi

# 2. Isolated-HOME offload profile: usage reachable? (sub-b via agy1; agy2 is
# its alias. sub-a is dormant — it duplicated the OMP/main account, 2026-12-22.)
for profile in sub-b; do
  if [ ! -d "${HOME}/.agy-homes/${profile}" ]; then
    fail "profile ${profile} missing (run scripts/install-agy-profiles.sh)"
    continue
  fi
  out="$(run_timeout 90 "${ROOT_DIR}/scripts/agy-profile.sh" "${profile}" usage 2>&1 || true)"
  case "${profile}" in
    sub-b) hint="agy1"; sub_label="Subscription B (offload; agy2 alias)" ;;
  esac
  if echo "${out}" | grep -qi "Limit Remaining"; then
    pass "profile ${profile} signed in; quota lines present"
  else
    pending "profile ${profile} not signed in yet — run \`${hint}\` once and sign in (${sub_label})"
  fi
done

# 3. OMP health
omp_ver="$(run_timeout 30 omp --version 2>&1 | head -1 || true)"
if echo "${omp_ver}" | grep -q "omp/"; then
  pass "omp responds: ${omp_ver}"
else
  fail "omp --version did not answer cleanly"
fi
if run_timeout 60 omp update --check >/dev/null 2>&1; then
  pass "omp update --check answers (extensions load)"
else
  fail "omp update --check timed out/failed — check extensions in ~/.omp/agent/settings.json"
fi

# 4. OMP native antigravity-cli roster
acp_out="$(run_timeout 60 omp models antigravity-cli 2>&1 || true)"
if echo "${acp_out}" | grep -qi "helium"; then
  pass "omp antigravity-cli provider lists Helium models (native ACP login present)"
else
  pending "omp antigravity-cli login missing — in omp run /login antigravity-cli and sign in (Sub-B)"
fi

# 5. 9Router free tier (localhost only)
http_code="$(curl -s --max-time 10 -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${NINE_ROUTER_API_KEY}" http://127.0.0.1:20128/v1/models || echo 000)"
if [ "${http_code}" = "200" ]; then
  pass "9router serving on 127.0.0.1:20128"
else
  fail "9router not answering (HTTP ${http_code}) — restart: 9router -t -n -H 127.0.0.1 --skip-update"
fi
chat_out="$(curl -s --max-time 90 -H "Authorization: Bearer ${NINE_ROUTER_API_KEY}" -H "Content-Type: application/json" \
  -d '{"model":"oc/muse-ember-1.1-free","messages":[{"role":"user","content":"Reply with exactly: OK"}],"max_tokens":512}' \
  http://127.0.0.1:20128/v1/chat/completions 2>/dev/null || true)"
if echo "${chat_out}" | grep -q "OK"; then
  pass "free-tier smoke: oc/muse-ember-1.1-free answered"
else
  fail "free-tier smoke failed (9router oc/* endpoints unreachable?)"
fi

# 6. Proxy models purged from live configs
if grep -q '"ag/' "${HOME}/.config/opencode/opencode.json" 2>/dev/null; then
  fail "OpenCode live config still contains ag/* proxy models"
else
  pass "OpenCode live config free of ag/* proxy models"
fi
if grep -qE '9router/(ag|kc)/' "${HOME}/.omp/agent/config.yml" 2>/dev/null; then
  fail "OMP live config still routes via 9router ag/* or kc/* models"
else
  pass "OMP live config has no ag/* or kc/* routes"
fi

# 7. DevForge secret scan (template placeholder is allowed)
if grep -RInE 'sk-[A-Za-z0-9-]{12,}' "${ROOT_DIR}/configs" "${ROOT_DIR}/docs" "${ROOT_DIR}/scripts" 2>/dev/null | grep -vq '__NINE_ROUTER_API_KEY__'; then
  fail "possible plaintext API key in DevForge configs/docs/scripts (see grep above)"
else
  pass "no plaintext keys in DevForge tracked files"
fi

# 8. Skills vault parity
vault_count="$(find "${ROOT_DIR}/skills" -maxdepth 1 -mindepth 1 -type d | wc -l | tr -d ' ')"
live_count="$(find "${HOME}/.agents/skills" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')"
echo "INFO         skills: DevForge=${vault_count} live=${live_count} archive=$(find "${ROOT_DIR}/skills-archive" -maxdepth 2 -mindepth 2 -type d 2>/dev/null | wc -l | tr -d ' ')"
if [ "${vault_count}" = "${live_count}" ]; then
  pass "skills vault parity (DevForge == ~/.agents/skills)"
else
  pending "skills parity differs — run scripts/sync-skills.sh"
fi

echo
if [ "${FAILURES}" -gt 0 ]; then
  echo "verify: ${FAILURES} FAIL(s)"
  exit 1
fi
echo "verify: no failures (PENDING-USER items are one-time interactive logins)"
