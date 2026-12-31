## Mission analysis: solver result, each `alt_bans` entry (cells the player may not enter), and the known failures.
## Run: godot --headless --path . -s res://tools/analyze.gd -- <mission_id>
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
func _init() -> void:
	var m = Mission.load_file("res://missions/" + OS.get_cmdline_user_args()[0] + ".json")
	var t0 := Time.get_ticks_msec()
	var write_refs := OS.get_cmdline_user_args().has("--write-refs")
	var un = Solver.solve(m, [], 400000, true)
	print("unseen: ", un.status, " ticks=", un.ticks, " states=", un.states)
	if un.solved:
		print("  unseen plan: ", JSON.stringify(Solver.to_plan_actions(m, un.primitives)))
	var refs: Array = []
	var r = Solver.solve(m)
	if r.solved:
		refs.append({"name": "fastest approach", "ticks": r.ticks, "actions": Solver.to_plan_actions(m, r.primitives)})
	print("solve: ", r.status, " ticks=", r.ticks, " states=", r.states, " relaxed=", r.relaxations, " stale=", r.stale_skipped, " ms=", Time.get_ticks_msec() - t0)
	if r.solved:
		var rep = Solver.replay(m, r.primitives)
		print("  replay: ", rep.outcome, " ticks=", rep.ticks, " (must match solver)")
	print("  plan: ", JSON.stringify(Solver.to_plan_actions(m, r.primitives)))
	for b in m.data.get("alt_bans", []):
		var cells: Array = []
		for c in b["cells"]:
			cells.append(Vector2i(int(c[0]), int(c[1])))
		var r2 = Solver.solve(m.without_equipment() if b.get("no_equipment", false) else m, cells)
		print("ban ", b["name"], ": ", r2.status, " ticks=", r2.ticks)
		if r2.solved:
			print("  plan: ", JSON.stringify(Solver.to_plan_actions(m, r2.primitives)))
			if true:
				refs.append({"name": "without: " + b["name"], "ticks": r2.ticks, "actions": Solver.to_plan_actions(m, r2.primitives)})
	for k in m.data.get("known_failures", []):
		var e = Executor.run(m, Plan.from_array(k["actions"]))
		print("failure plan '", k["name"], "': ", e.outcome, " ", e.get("cause"), e.get("errors"))
	for ref in m.data.get("reference_solutions", []):
		var e = Executor.run(m, Plan.from_array(ref["actions"]))
		print("reference '", ref["name"], "': ", e.outcome, " ticks=", e.get("ticks"), " ", e.get("errors"), e.get("cause"))
	if OS.get_cmdline_user_args().has("--write-par") and un.solved:
		var dp: Dictionary = m.data.duplicate(true)
		dp["par_ticks"] = un.ticks + 4
		dp["unseen_fastest"] = un.ticks
		var fp := FileAccess.open("res://missions/" + OS.get_cmdline_user_args()[0] + ".json", FileAccess.WRITE)
		fp.store_string(JSON.stringify(dp, " "))
		fp.close()
		print("wrote par ", dp["par_ticks"])
	if write_refs:
		var d: Dictionary = m.data.duplicate(true)
		d["reference_solutions"] = refs
		var f := FileAccess.open("res://missions/" + OS.get_cmdline_user_args()[0] + ".json", FileAccess.WRITE)
		f.store_string(JSON.stringify(d, " "))
		f.close()
		print("wrote ", refs.size(), " reference solutions")
	quit()
