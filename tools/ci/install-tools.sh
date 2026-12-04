#!/usr/bin/env bash
# Installs the pinned tools from rokit.toml (plus Lune for tests) for GitHub Actions.
# Works on GitHub's Linux machines (into ~/bin, kept by actions/cache) and on the self-hosted Windows
# runner (a folder named after this file's hash, so a version change here installs a fresh set).
set -euo pipefail
self_hash="$(sha256sum "${BASH_SOURCE[0]}" | cut -c1-12)"
if [ "${RUNNER_ENVIRONMENT:-}" = "self-hosted" ]; then
	bin="$HOME/legends-ci-tools/$self_hash"
else
	bin="$HOME/bin"
fi
exe=""
path_entry="$bin"
case "$(uname -s)" in
	MINGW* | MSYS*)
		exe=".exe"
		path_entry="$(cygpath -w "$bin")"
		rojo=windows-x86_64 selene=windows stylua=windows-x86_64 lune=windows-x86_64
		;;
	*) rojo=linux-x86_64 selene=linux stylua=linux-x86_64 lune=linux-x86_64 ;;
esac
echo "$path_entry" >> "${GITHUB_PATH:-/dev/null}"
# Already there (Actions cache, or an earlier run on the self-hosted runner)?
if [ -x "$bin/rojo$exe" ] && [ -x "$bin/selene$exe" ] && [ -x "$bin/stylua$exe" ] && [ -x "$bin/lune$exe" ]; then
	echo "tools already installed"
	exit 0
fi
work="$(mktemp -d)"
cd "$work"
get() { curl -sSfL --retry 5 --retry-delay 5 --retry-all-errors -o tool.zip "$1" && unzip -o -q tool.zip -d new && rm tool.zip; }
get "https://github.com/rojo-rbx/rojo/releases/download/v7.7.1/rojo-7.7.1-$rojo.zip"
get "https://github.com/Kampfkarren/selene/releases/download/0.32.0/selene-0.32.0-$selene.zip"
get "https://github.com/JohnnyMorganz/StyLua/releases/download/v2.6.0/stylua-$stylua.zip"
get "https://github.com/lune-org/lune/releases/download/v0.11.1/lune-0.11.1-$lune.zip"
chmod +x new/*
mkdir -p "$bin"
cp -f new/* "$bin/"
