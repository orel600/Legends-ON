#!/usr/bin/env bash
# Cloud sessions only (Claude Code on the web): installs the pinned build tools so a thread can build and
# check code without Nir's PC. Runs from the SessionStart hook in .claude/settings.json. Safe to re-run.
# Does nothing on a local PC. No secrets. Set LEGENDS_BPY=1 to also `pip install bpy` (Blender, ~1 min).
set -uo pipefail
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0
BIN="$HOME/bin"
export PATH="$BIN:$PATH"
if ! command -v rojo >/dev/null || ! command -v stylua >/dev/null || ! command -v selene >/dev/null || ! command -v lune >/dev/null; then
  bash "$(dirname "$0")/install-tools.sh" >&2 || echo "cloud-setup: tool install failed (retry: bash tools/ci/install-tools.sh)" >&2
fi
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  echo "export PATH=\"$BIN:\$PATH\"" >> "$CLAUDE_ENV_FILE"
fi
if [ "${LEGENDS_BPY:-}" = "1" ]; then
  python3 -c "import bpy" 2>/dev/null || pip install -q bpy >&2 || echo "cloud-setup: bpy install failed" >&2
fi
echo "Legends ON cloud tools ready: rojo, stylua, selene, lune in $BIN. Gate: 'stylua --check src' + 'rojo build -o /tmp/p.rbxl'. selene cannot fetch the Roblox API dump here, so the CI 'checks' run is the lint gate. Blender: pip install bpy (LEGENDS_BPY=1 does it at start)."
