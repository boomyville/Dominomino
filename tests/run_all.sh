#!/bin/bash
# Run every headless test and print one line each. Exit code 1 if any check failed or a test printed no result.
#   tests/run_all.sh                 (uses `godot` from the PATH)
#   GODOT=/path/to/godot tests/run_all.sh
# The first time (or after adding assets) run `godot --headless --editor --path . --quit` once to import them.
# Tests named in WARN_ONLY report failed checks as warnings and do not fail the run. A crash or a timeout in one still does.
# On GitHub Actions every problem also becomes an annotation and a line in the run's summary.
GODOT=${GODOT:-godot}
cd "$(dirname "$0")/.." || exit 1
bad=0
report=""
# A script error inside a test stops it before finish(), and Godot then waits forever, so each test gets a time limit.
# A script error that does not stop the test still skips the checks after it, so it also counts as a failure
# (a parse error is left out: test_schema feeds in broken text on purpose).
LIMIT=${TEST_TIMEOUT:-120}
WARN_ONLY=${WARN_ONLY:-"test_balance.gd"}

# annotate <error|warning> <test name> <message>
annotate() {
	local msg=${3//'%'/'%25'}
	msg=${msg//$'\r'/'%0D'}
	msg=${msg//$'\n'/'%0A'}
	[ -n "$GITHUB_ACTIONS" ] && echo "::$1 file=tests/$2,title=$2::$msg"
	local icon="❌"
	[ "$1" = warning ] && icon="⚠️"
	report+="### $icon $2"$'\n\n```\n'"$3"$'\n```\n\n'
}

for f in tests/test_*.gd; do
	name=$(basename "$f")
	out=$(timeout "$LIMIT" "$GODOT" --headless --path . -s "$f" 2>&1)
	code=$?
	line=$(echo "$out" | grep "^CHECKS" | tail -1)
	failed=$(echo "$out" | grep "^FAIL")
	errors=$(echo "$out" | grep "SCRIPT ERROR" | grep -v "Parse Error")
	if [ "$code" -eq 124 ]; then line="TIMED OUT after ${LIMIT}s"; fi
	printf "%-26s %s\n" "$name" "${line:-NO RESULT}"
	[ -n "$failed" ] && echo "$failed" | sed 's/^/    /'
	[ -n "$errors" ] && echo "$errors" | sed 's/^/    /'
	# broken: the test itself did not run properly (never just a warning)
	broken=""
	if [ -z "$line" ] || [ "$code" -eq 124 ] || [ -n "$errors" ]; then broken=1; fi
	[ -z "$broken" ] && [ -z "$failed" ] && continue
	detail=$(printf '%s\n%s\n%s' "${line:-NO RESULT (exit code $code)}" "$failed" "$errors" | sed '/^$/d')
	# no FAIL line and no script error: show the end of the output, it says why
	if [ -z "$failed" ] && [ -z "$errors" ]; then detail+=$'\n'$(echo "$out" | tail -15); fi
	if [ -z "$broken" ] && [[ " $WARN_ONLY " == *" $name "* ]]; then
		annotate warning "$name" "$detail"
	else
		annotate error "$name" "$detail"
		bad=1
	fi
done

if [ -n "$GITHUB_STEP_SUMMARY" ]; then
	{
		echo "## Tests $([ $bad -eq 0 ] && echo passed || echo failed)"
		echo
		printf '%s' "${report:-All checks passed.}"
	} >> "$GITHUB_STEP_SUMMARY"
fi
exit $bad
