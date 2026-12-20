#!/usr/bin/env bash
set -euo pipefail

# DevForge Global Agent Environment Setup & Sync
# Links ~/.agents/skills to pi, omp, claude, opencode, and codex

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AGENTS_DIR="${HOME}/.agents/skills"

echo "==> Ensuring ~/.agents/skills directory exists..."
mkdir -p "${AGENTS_DIR}"

echo "==> Syncing tracked skills to ~/.agents/skills (canonical; pruned skills are removed)..."
mkdir -p "${AGENTS_DIR}"
rsync -a --delete --exclude '.DS_Store' "${ROOT_DIR}/skills/" "${AGENTS_DIR}/"

echo "==> Symlinking skills into harness directories..."

# 1. Pi
mkdir -p "${HOME}/.pi/agent"
rm -rf "${HOME}/.pi/agent/skills"
ln -sfn "${AGENTS_DIR}" "${HOME}/.pi/agent/skills"

# 2. OMP (OhMyPi)
mkdir -p "${HOME}/.omp/agent"
rm -rf "${HOME}/.omp/agent/skills"
ln -sfn "${AGENTS_DIR}" "${HOME}/.omp/agent/skills"

# 3. Claude Code
mkdir -p "${HOME}/.claude"
rm -rf "${HOME}/.claude/skills"
ln -sfn "${AGENTS_DIR}" "${HOME}/.claude/skills"

# 4. OpenCode
mkdir -p "${HOME}/.config/opencode"
rm -rf "${HOME}/.config/opencode/skills"
ln -sfn "${AGENTS_DIR}" "${HOME}/.config/opencode/skills"

# 5. Codex
mkdir -p "${HOME}/.codex/skills"
for skill_dir in "${AGENTS_DIR}"/*; do
  skill_name=$(basename "${skill_dir}")
  if [ ! -e "${HOME}/.codex/skills/${skill_name}" ]; then
    ln -sfn "${skill_dir}" "${HOME}/.codex/skills/${skill_name}"
  fi
done

echo "==> Linking Antigravity priority skill paths (main home)..."
# Per Antigravity customization discovery: personal ~/.gemini/config/skills/
# (highest personal priority), CLI ~/.gemini/skills/ and
# ~/.gemini/antigravity-cli/skills/ (CLI priority). Point all at the vault.
mkdir -p "${HOME}/.gemini/config" "${HOME}/.gemini/antigravity-cli"
ln -sfn "${AGENTS_DIR}" "${HOME}/.gemini/config/skills"
ln -sfn "${AGENTS_DIR}" "${HOME}/.gemini/skills"
ln -sfn "${AGENTS_DIR}" "${HOME}/.gemini/antigravity-cli/skills"
for profile_home in "${HOME}/.agy-homes"/sub-*; do
  if [ -d "${profile_home}" ]; then
    mkdir -p "${profile_home}/.gemini/config" "${profile_home}/.gemini/antigravity-cli"
    ln -sfn "${HOME}/.agents" "${profile_home}/.agents"
    ln -sfn "${AGENTS_DIR}" "${profile_home}/.gemini/skills"
    ln -sfn "${AGENTS_DIR}" "${profile_home}/.gemini/config/skills"
    ln -sfn "${AGENTS_DIR}" "${profile_home}/.gemini/antigravity-cli/skills"
  fi
done

echo "==> Syncing MCP server definitions..."
mkdir -p "${HOME}/.omp/agent"
if [ -f "${ROOT_DIR}/configs/mcp/omp-mcp.json" ]; then
  cp -n "${ROOT_DIR}/configs/mcp/omp-mcp.json" "${HOME}/.omp/agent/mcp.json" 2>/dev/null || true
fi
if [ -f "${ROOT_DIR}/configs/mcp/pi-mcp.json" ]; then
  cp -n "${ROOT_DIR}/configs/mcp/pi-mcp.json" "${HOME}/.pi/agent/mcp.json" 2>/dev/null || true
fi

echo "==> Environment ready and synchronized!"
