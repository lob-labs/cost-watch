#!/usr/bin/env bash
# cost-watch installer
# Installs cc-cost analyzer + the cost-watch Claude Code skill.

set -euo pipefail

SKILL_NAME="cost-watch"
SKILL_DIR="${CLAUDE_HOME:-$HOME/.claude}/skills/${SKILL_NAME}"
REPO_RAW="https://raw.githubusercontent.com/lob-labs/cost-watch/main"

log()  { printf '\033[1;34m[cost-watch]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[cost-watch]\033[0m %s\n' "$*" >&2; }
fail() { printf '\033[1;31m[cost-watch]\033[0m %s\n' "$*" >&2; exit 1; }

# --- 1. cc-cost ---
if command -v cc-cost >/dev/null 2>&1; then
  log "cc-cost already installed: $(cc-cost --help | head -n1 || true)"
else
  log "installing cc-cost..."
  if command -v pipx >/dev/null 2>&1; then
    pipx install git+https://github.com/lob-labs/cc-cost
  elif command -v pip3 >/dev/null 2>&1; then
    warn "pipx not found, falling back to pip3 --user (consider 'apt install pipx')"
    pip3 install --user git+https://github.com/lob-labs/cc-cost
  elif command -v pip >/dev/null 2>&1; then
    warn "pipx not found, falling back to pip --user"
    pip install --user git+https://github.com/lob-labs/cc-cost
  else
    fail "no pipx or pip on PATH — install Python tooling and rerun"
  fi
fi

command -v cc-cost >/dev/null 2>&1 || \
  warn "cc-cost not on PATH after install — you may need to add ~/.local/bin to PATH"

# --- 2. skill files ---
log "installing skill to ${SKILL_DIR}"
mkdir -p "${SKILL_DIR}"

# If running from a checkout, copy local SKILL.md; otherwise curl from raw.
if [[ -f "$(dirname "$0")/SKILL.md" ]]; then
  cp "$(dirname "$0")/SKILL.md" "${SKILL_DIR}/SKILL.md"
  log "copied SKILL.md from local checkout"
else
  log "fetching SKILL.md from ${REPO_RAW}"
  if command -v curl >/dev/null 2>&1; then
    curl -sSL "${REPO_RAW}/SKILL.md" -o "${SKILL_DIR}/SKILL.md"
  elif command -v wget >/dev/null 2>&1; then
    wget -q "${REPO_RAW}/SKILL.md" -O "${SKILL_DIR}/SKILL.md"
  else
    fail "need curl or wget to download SKILL.md"
  fi
fi

[[ -s "${SKILL_DIR}/SKILL.md" ]] || fail "SKILL.md is empty — install failed"

# --- 3. verify ---
log "verifying install..."
if cc-cost --help >/dev/null 2>&1; then
  log "cc-cost OK"
else
  warn "cc-cost --help failed — check PATH"
fi

if grep -q "^name: cost-watch" "${SKILL_DIR}/SKILL.md"; then
  log "skill manifest OK"
else
  fail "skill manifest malformed at ${SKILL_DIR}/SKILL.md"
fi

cat <<EOF

cost-watch installed.

Next: open a new Claude Code session and try one of:
  - "analyze my Claude Code costs"
  - "why was my last session so expensive?"
  - "improve my cache hit rate"

The skill will run cc-cost, identify your top cost leak, and walk
you through the fix with a dollar-savings estimate.

EOF
