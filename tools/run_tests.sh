#!/usr/bin/env bash
# Runs the test suites, all or in part.
#
#   tools/run_tests.sh                    everything: ai, smoke and gallery
#   tools/run_tests.sh ai                 one whole suite
#   tools/run_tests.sh ai bat ghost       some of a suite's sections
#   tools/run_tests.sh smoke core sewer
#   tools/run_tests.sh ai --list          a suite's section names
#
# Suites: ai (enemy behaviours in the AI arena, a section per enemy type,
# plus "controls"), smoke (the cat's moves and each zone's mechanics) and
# gallery (every creature in the house test room loads, animates and dies).
#
# For a small change (one enemy type, one mechanic), run just its section;
# run everything when a change reaches into shared code or several files.
# Set GODOT to the Godot binary if it isn't `godot` on your PATH. Each run
# is stopped after TEST_TIMEOUT seconds (default 900), so a script error that
# leaves Godot hanging doesn't hang the run.

GODOT="${GODOT:-godot}"
TEST_TIMEOUT="${TEST_TIMEOUT:-900}"
# `timeout` where there is one (Linux, or coreutils on macOS as gtimeout).
LIMIT=()
if command -v timeout >/dev/null 2>&1; then LIMIT=(timeout "$TEST_TIMEOUT")
elif command -v gtimeout >/dev/null 2>&1; then LIMIT=(gtimeout "$TEST_TIMEOUT"); fi
cd "$(dirname "$0")/.." || exit 1

run() {  # suite [sections...]
	local suite="$1"; shift
	echo "== $suite $*"
	if [ $# -gt 0 ]; then
		"${LIMIT[@]}" "$GODOT" --headless "res://tests/${suite}_test.tscn" -- "$@"
	else
		"${LIMIT[@]}" "$GODOT" --headless "res://tests/${suite}_test.tscn"
	fi
}

if [ $# -eq 0 ]; then
	status=0
	for suite in ai smoke gallery; do
		run "$suite" || status=1
	done
	exit $status
fi

suite="$1"; shift
case "$suite" in
	ai|smoke|gallery) run "$suite" "$@" ;;
	*) echo "unknown suite '$suite' (ai, smoke or gallery)"; exit 2 ;;
esac
