#!/usr/bin/env bash
# Runs the test suites, all or in part.
#
#   tools/run_tests.sh                    everything: ai, smoke, gallery and arena
#   tools/run_tests.sh ai                 one whole suite
#   tools/run_tests.sh ai bat ghost       some of a suite's sections
#   tools/run_tests.sh smoke core sewer
#   tools/run_tests.sh ai --list          a suite's section names
#
# Suites: ai (enemy behaviours in the AI arena, a section per enemy type,
# plus "controls"), smoke (the cat's moves and each zone's mechanics) and
# gallery (every creature in the house test room loads, animates and dies).
# A full run (and any smoke run) first checks the world with
# `python3 tools/world.py check`: no problems in tools/world/world.json, and
# data/world.json up to date with it and the room maps; and the quests with
# `python3 tools/quests.py check`, for the story and the test world
# (`--world test`), and the story's ability gates with `python3 tools/gates.py`
# (needs numpy).
#
# For a small change (one enemy type, one mechanic), run just its section;
# run everything when a change reaches into shared code or several files.
# The tests run unthrottled (--fixed-fps 60): every frame is exactly 1/60 s
# of game time, and frames run as fast as the CPU allows rather than at
# wall-clock speed (the full suites take well under a minute this way).
# Set TEST_REALTIME=1 to run at wall-clock speed instead, now and then, to
# catch anything timed by the real clock rather than game time
# (GameState.game_time()).
#
# Set GODOT to the Godot binary if it isn't `godot` on your PATH. A test
# script that fails to load (a parse error) leaves Godot idling, so a run is
# stopped as soon as Godot reports one, and in any case after TEST_TIMEOUT
# seconds (default 900).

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
	local args=()
	if [ $# -gt 0 ]; then args=(-- "$@"); fi
	local log; log="$(mktemp)"
	local speed=(--fixed-fps 60)
	if [ "${TEST_REALTIME:-0}" = "1" ]; then speed=(); fi
	"${LIMIT[@]}" "$GODOT" --headless "${speed[@]}" "res://tests/${suite}_test.tscn" "${args[@]}" >"$log" 2>&1 &
	local pid=$! shown=0 broken=0
	# Pass the output on as it comes, watching for a script that won't load.
	while kill -0 "$pid" 2>/dev/null; do
		sleep 1
		local lines; lines=$(wc -l <"$log")
		if [ "$lines" -gt "$shown" ]; then
			sed -n "$((shown + 1)),${lines}p" "$log"
			shown=$lines
		fi
		if grep -qE "Parse Error|Failed to load script" "$log"; then
			broken=1
			kill "$pid" 2>/dev/null
			break
		fi
	done
	wait "$pid"
	local status=$?
	sed -n "$((shown + 1)),\$p" "$log"
	# A script error part way through stops a section dead (its remaining
	# checks never run), so it fails the run even if every check so far passed.
	local errors=0
	if grep -q "SCRIPT ERROR" "$log"; then errors=1; fi
	rm -f "$log"
	if [ "$broken" -eq 1 ]; then
		echo "  FAIL: a test script failed to load (see the error above)"
		return 1
	fi
	if [ "$errors" -eq 1 ]; then
		echo "  FAIL: a script error stopped the tests part way (see the error above)"
		return 1
	fi
	return $status
}

world() {
	echo "== world"
	if ! command -v python3 >/dev/null 2>&1; then
		echo "  (python3 not found: world not checked)"
		return 0
	fi
	local w=0 which
	for which in story test; do
		python3 tools/world.py check --world "$which" || w=1
		python3 tools/quests.py check --world "$which" || w=1
	done
	if python3 -c "import numpy" 2>/dev/null; then
		python3 tools/gates.py || w=1
	else
		echo "  (numpy not found: the story's gates not checked)"
	fi
	return $w
}

if [ $# -eq 0 ]; then
	status=0
	world || status=1
	for suite in ai smoke gallery arena; do
		run "$suite" || status=1
	done
	exit $status
fi

suite="$1"; shift
case "$suite" in
	ai|gallery|arena) run "$suite" "$@" ;;
	smoke) world; w=$?; run "$suite" "$@"; s=$?; [ $w -eq 0 ] && exit $s; exit 1 ;;
	*) echo "unknown suite '$suite' (ai, smoke, gallery or arena)"; exit 2 ;;
esac
