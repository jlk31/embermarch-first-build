#!/usr/bin/env bash
# Registers this repository's plugin source (.claude-plugin/marketplace.json) with the Claude Code
# install on this machine, so the plugins that .claude/settings.json switches on can load.
# Run it from the cloud environment's setup script. Safe on every start: re-adding updates the entry,
# and it writes only to this machine's ~/.claude, never to the repository.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v claude >/dev/null || { echo "claude-cloud-setup: claude not on PATH, skipping" >&2; exit 0; }
claude plugin marketplace add "$PWD" --scope user >/dev/null
echo "claude-cloud-setup: registered plugin source at $PWD"
