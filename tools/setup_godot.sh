#!/bin/bash
# Download Godot 4.1.4 (the version the project targets), import the project and print the path to use as GODOT.
#   tools/setup_godot.sh            then   GODOT=$(tools/setup_godot.sh) tests/run_all.sh
# Works in a sandbox with only github.com reachable. Needs curl and unzip. Put the editor in ~/godot (not in the repo).
set -e
VER=${GODOT_VERSION:-4.1.4-stable}
DIR=${GODOT_DIR:-$HOME/godot}
BIN="$DIR/Godot_v${VER}_linux.x86_64"
if [ ! -x "$BIN" ]; then
	mkdir -p "$DIR"
	curl -sSL -o "$DIR/godot.zip" "https://github.com/godotengine/godot/releases/download/$VER/Godot_v${VER}_linux.x86_64.zip"
	unzip -q -o "$DIR/godot.zip" -d "$DIR" && rm "$DIR/godot.zip"
	chmod +x "$BIN"
fi
cd "$(dirname "$0")/.."
# Import the pictures and fonts. The first pass can end with "Failed loading resource ... fontdata" errors: a second pass fixes them.
for pass in 1 2; do
	(ulimit -f 200000; timeout 250 "$BIN" --headless --editor --path . --quit-after 600 >/dev/null 2>&1) || true
done
echo "$BIN"
