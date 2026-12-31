## Candidate-mission probe: parse + solve a mission JSON (any path) and print fastest/unseen routes, effort (states) and each alt_ban.
## Run: godot --headless --path . -s res://tools/try_mission.gd -- missions/<id>.json
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
func _init() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var m = Mission.load_file(path)
	if m == null:
		print("PARSE FAIL: ", Mission.last_errors)
		quit(); return
	var t0 := Time.get_ticks_msec()
	var f = Solver.solve(m, [], 400000, false)
	print("fastest: ", f.status, " ticks=", f.ticks, " states=", f.states, " ms=", Time.get_ticks_msec() - t0)
	var u = Solver.solve(m, [], 400000, true)
	print("unseen:  ", u.status, " ticks=", u.ticks, " states=", u.states)
	for b in m.data.get("alt_bans", []):
		var cells: Array = []
		for c in b["cells"]:
			cells.append(Vector2i(int(c[0]), int(c[1])))
		var r = Solver.solve(m.without_equipment() if b.get("no_equipment", false) else m, cells, 400000, true)
		print("ban ", b["name"], " (unseen): ", r.status, " ticks=", r.ticks)
	quit()
