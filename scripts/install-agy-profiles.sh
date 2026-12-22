#!/usr/bin/env bash
# Create isolated-HOME Antigravity profiles and the agy1/agy2 wrappers.
# Topology (2026-12-22): OMP native + bare `agy` hold the main account;
# agy1/agy2 are aliases for the single OFFLOAD profile (sub-b, second account),
# so offload CLI work never shares OMP's quota stream or token stores.
# Profile sub-a is dormant (it duplicated the OMP/main account) — created
# here only so its skills links/seeds stay valid; no wrapper routes to it.
# Idempotent. Does NOT log in — first interactive `agy1` run does that.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN_DIR="${HOME}/.local/bin"

for profile in sub-a sub-b; do
  home_dir="${HOME}/.agy-homes/${profile}"
  cache_dir="${home_dir}/.gemini/antigravity-cli/cache"
  mkdir -p "${cache_dir}"
  marker="${cache_dir}/antigravity-keyring-unavailable"
  if [ ! -e "${marker}" ]; then
    touch -t 203601010000 "${marker}"
  fi
  # Skills visibility: Antigravity discovers skills under HOME
  # (~/.agents/skills, ~/.gemini/config/skills/, ~/.gemini/skills/, and for the
  # CLI ~/.gemini/antigravity-cli/skills/). A fake HOME has none of these, so
  # link the real vault in at every documented path.
  ln -sfn "${HOME}/.agents" "${home_dir}/.agents"
  mkdir -p "${home_dir}/.gemini/config" "${home_dir}/.gemini/antigravity-cli"
  ln -sfn "${HOME}/.agents/skills" "${home_dir}/.gemini/skills"
  ln -sfn "${HOME}/.agents/skills" "${home_dir}/.gemini/config/skills"
  ln -sfn "${HOME}/.agents/skills" "${home_dir}/.gemini/antigravity-cli/skills"
  # Seed settings from the DevForge template (never overwrite a live profile's edits).
  settings_dst="${home_dir}/.gemini/antigravity-cli/settings.json"
  settings_src="${ROOT_DIR}/configs/antigravity/${profile}/settings.json"
  if [ ! -f "${settings_dst}" ] && [ -f "${settings_src}" ]; then
    cp "${settings_src}" "${settings_dst}"
    echo "==> seeded ${settings_dst}"
  fi
  if [ "${profile}" = "sub-b" ]; then
    echo "==> profile ${profile} ready at ${home_dir} (offload account; wrappers: agy1, agy2 alias)"
  else
    echo "==> profile ${profile} dormant at ${home_dir} (duplicate of OMP main account; no wrapper routes here)"
  fi
done

mkdir -p "${BIN_DIR}"
# agy2 kept as an alias of agy1 (same offload profile/account). The shared
# per-profile lock in agy-profile.sh serializes both names, so the offload
# account stays single-instance no matter which wrapper is called.
for pair in "agy1:sub-b" "agy2:sub-b"; do
  wrapper="${pair%%:*}"
  profile="${pair##*:}"
  cat > "${BIN_DIR}/${wrapper}" <<EOF
#!/usr/bin/env bash
exec "${ROOT_DIR}/scripts/agy-profile.sh" ${profile} "\$@"
EOF
  chmod +x "${BIN_DIR}/${wrapper}"
  echo "==> installed ${BIN_DIR}/${wrapper} -> ${profile}"
done
