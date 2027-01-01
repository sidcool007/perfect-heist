## Run one test suite: godot --headless --path . -s res://tools/run_suite.gd -- solver|save|schema
extends SceneTree
var passed := 0
var failed := 0
var inconclusive_n := 0
func inconclusive(name: String) -> void:
	inconclusive_n += 1
	print("  INCONCLUSIVE: ", name)
func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: ", name)
func _init() -> void:
	_run()
func _run() -> void:
	var which: String = OS.get_cmdline_user_args()[0]
	var path := "res://tests/suites/%s_suite.gd" % which
	var script: Variant = load(path)
	if script == null or not script.can_instantiate():
		print("suite failed to load: ", path)
		quit(2)
		return
	await script.new().run(self)
	print("\n%s: %d passed, %d failed, %d inconclusive" % [which, passed, failed, inconclusive_n])
	quit(1 if failed > 0 else 0)
