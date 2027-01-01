## Authoring aid: for each door/panel/key candidate cell, does banning it still leave a solvable mission, and does the fastest plan change?
## Run: godot --headless --path . -s res://tools/ban_probe.gd -- missions/<file>.json
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
func _init() -> void:
	var m = Mission.load_file(OS.get_cmdline_user_args()[0])
	var base = Solver.solve(m)
	var bp := str(Solver.to_plan_actions(m, base.primitives))
	var cands: Array = []
	for y in m.grid.height:
		for x in m.grid.width:
			var ch: String = m.data["map"][y][x]
			if ch == "D":
				cands.append([Vector2i(x, y)])
	for c in m.data.get("cameras", []):
		for p in c.get("panels", []):
			cands.append([Vector2i(int(p[0]), int(p[1]))])
	for cells in cands:
		var r = Solver.solve(m, cells, 400000, false)
		var u = Solver.solve(m, cells, 400000, true)
		var differs: bool = r.solved and str(Solver.to_plan_actions(m, r.primitives)) != bp
		print("ban ", cells, " fast=", r.status, "/", r.ticks, " unseen=", u.status, "/", u.ticks, " differs=", differs)
	quit()
