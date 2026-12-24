#!/usr/bin/env bash
# Checks the code before a pull request: formatting, types, and that it builds.
# For the Claude specialists, who work on Linux. Tools are kept in .tools/.
#
#   scripts/check.sh         check everything
#   scripts/check.sh --fix   fix formatting first, then check
set -euo pipefail
cd "$(dirname "$0")/.."

ROJO_VERSION=7.8.1
STYLUA_VERSION=2.7.0
LUAU_LSP_VERSION=1.71.0

if [[ "$(uname -s)-$(uname -m)" != "Linux-x86_64" ]]; then
	echo "This script only runs on 64-bit Intel Linux." >&2
	exit 1
fi

# fetch <program> <version> <zip url>: prints where the program is
fetch() {
	local dir=".tools/$1-$2"
	if [[ ! -x "$dir/$1" ]]; then
		mkdir -p "$dir"
		curl -sSfL -o "$dir/download.zip" "$3"
		unzip -qo "$dir/download.zip" -d "$dir"
		rm "$dir/download.zip"
		chmod +x "$dir/$1"
	fi
	echo "$dir/$1"
}

github=https://github.com
rojo=$(fetch rojo $ROJO_VERSION "$github/rojo-rbx/rojo/releases/download/v$ROJO_VERSION/rojo-$ROJO_VERSION-linux-x86_64.zip")
stylua=$(fetch stylua $STYLUA_VERSION "$github/JohnnyMorganz/StyLua/releases/download/v$STYLUA_VERSION/stylua-linux-x86_64.zip")
luau_lsp=$(fetch luau-lsp $LUAU_LSP_VERSION "$github/JohnnyMorganz/luau-lsp/releases/download/$LUAU_LSP_VERSION/luau-lsp-linux-x86_64.zip")

# Describes Roblox's own functions and classes to the type checker.
types=".tools/roblox-types-$LUAU_LSP_VERSION.d.luau"
if [[ ! -f "$types" ]]; then
	curl -sSfL -o "$types.part" "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$LUAU_LSP_VERSION/scripts/globalTypes.d.luau"
	mv "$types.part" "$types"
fi

if [[ "${1:-}" == "--fix" ]]; then
	"$stylua" src
fi

echo "== Formatting"
"$stylua" --check src
echo "== Types"
"$rojo" sourcemap --include-non-scripts -o .tools/sourcemap.json
"$luau_lsp" analyze --definitions="$types" --sourcemap=.tools/sourcemap.json src
echo "== Build"
"$rojo" build -o .tools/build.rbxl
echo "All checks passed."
