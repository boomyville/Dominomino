#!/bin/bash
# Run every headless test and print one line each. Exit code 1 if any check failed or a test printed no result.
#   tests/run_all.sh                 (uses `godot` from the PATH)
#   GODOT=/path/to/godot tests/run_all.sh
# The first time (or after adding assets) run `godot --headless --editor --path . --quit` once to import them.
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.." || exit 1
bad=0
# A script error inside a test stops it before finish(), and Godot then waits forever, so each test gets a time limit.
# A script error that does not stop the test still skips the checks after it, so it also counts as a failure
# (a parse error is left out: test_schema feeds in broken text on purpose).
LIMIT=${TEST_TIMEOUT:-120}
for f in tests/test_*.gd; do
	out=$(timeout "$LIMIT" "$GODOT" --headless --path . -s "$f" 2>&1)
	code=$?
	line=$(echo "$out" | grep "^CHECKS" | tail -1)
	fails=$(echo "$out" | grep -c "^FAIL")
	errors=$(echo "$out" | grep "SCRIPT ERROR" | grep -v "Parse Error")
	if [ "$code" -eq 124 ]; then line="TIMED OUT after ${LIMIT}s"; fi
	printf "%-26s %s\n" "$(basename "$f")" "${line:-NO RESULT}"
	echo "$out" | grep "^FAIL" | sed 's/^/    /'
	[ -n "$errors" ] && echo "$errors" | sed 's/^/    /'
	if [ -z "$line" ] || [ "$code" -eq 124 ] || [ "$fails" -gt 0 ] || [ -n "$errors" ]; then bad=1; fi
done
exit $bad
