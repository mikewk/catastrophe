class_name TestSections
extends RefCounted
## Picks which sections of a test suite to run, from the names after `--` on
## the command line. With none, it's all of them:
##   godot --headless res://tests/ai_test.tscn                 every section
##   godot --headless res://tests/ai_test.tscn -- bat ghost    just these
##   godot --headless res://tests/ai_test.tscn -- --list       their names
## (tools/run_tests.sh wraps this.) Run a section or two for a small change
## to one enemy or mechanic, and everything when a change reaches further.

## The sections to run, in the suite's order. Unknown names are reported and
## make `ok` false; "--list" prints the names and returns none.
static func pick(all: Array) -> Dictionary:
	var args := Array(OS.get_cmdline_user_args())
	if "--list" in args:
		print("sections: ", " ".join(all))
		return {"run": [], "ok": true, "listed": true}
	if args.is_empty():
		return {"run": all.duplicate(), "ok": true, "listed": false}
	var unknown := args.filter(func(a: String) -> bool: return a not in all)
	for name in unknown:
		print("  FAIL unknown section '%s' (sections: %s)" % [name, ", ".join(all)])
	var run := all.filter(func(s: String) -> bool: return s in args)
	return {"run": run, "ok": unknown.is_empty(), "listed": false}
