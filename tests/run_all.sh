#!/bin/bash
# Run every headless test and print one line each. Exit code 1 if any check failed or a test printed no result.
#   tests/run_all.sh                 (uses `godot` from the PATH)
#   GODOT=/path/to/godot tests/run_all.sh
# The first time (or after adding assets) run `godot --headless --editor --path . --quit` once to import them.
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.." || exit 1
bad=0
for f in tests/test_*.gd; do
	out=$("$GODOT" --headless --path . -s "$f" 2>&1)
	line=$(echo "$out" | grep "^CHECKS" | tail -1)
	fails=$(echo "$out" | grep -c "^FAIL")
	printf "%-26s %s\n" "$(basename "$f")" "${line:-NO RESULT}"
	echo "$out" | grep "^FAIL" | sed 's/^/    /'
	if [ -z "$line" ] || [ "$fails" -gt 0 ]; then bad=1; fi
done
exit $bad
