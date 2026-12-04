#!/usr/bin/env bash
# Installs the pinned tools from rokit.toml (plus Lune for tests) into $HOME/bin for GitHub Actions.
set -euo pipefail
mkdir -p "$HOME/bin"
echo "$HOME/bin" >> "${GITHUB_PATH:-/dev/null}"
# Restored from the Actions cache (keyed on this file, so a version change here downloads again)?
if [ -x "$HOME/bin/rojo" ] && [ -x "$HOME/bin/selene" ] && [ -x "$HOME/bin/stylua" ] && [ -x "$HOME/bin/lune" ]; then
	echo "tools restored from cache"
	exit 0
fi
cd "$(mktemp -d)"
get() { curl -sSfL --retry 5 --retry-delay 5 --retry-all-errors -o tool.zip "$1" && unzip -o -q tool.zip -d "$HOME/bin" && rm tool.zip; }
get https://github.com/rojo-rbx/rojo/releases/download/v7.7.1/rojo-7.7.1-linux-x86_64.zip
get https://github.com/Kampfkarren/selene/releases/download/0.32.0/selene-0.32.0-linux.zip
get https://github.com/JohnnyMorganz/StyLua/releases/download/v2.6.0/stylua-linux-x86_64.zip
get https://github.com/lune-org/lune/releases/download/v0.11.1/lune-0.11.1-linux-x86_64.zip
chmod +x "$HOME/bin/"*
