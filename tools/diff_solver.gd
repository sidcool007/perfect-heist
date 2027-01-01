## Differential test: Solver vs independent reference BFS on generated missions. godot --headless --path . -s res://tools/diff_solver.gd -- <first_seed> <count>
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
const Ref = preload("res://tests/reference_bfs.gd")
const Gen = preload("res://tests/mission_gen.gd")
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var first := int(a[0])
	var n := int(a[1])
	var agree := 0
	var bad := []
	var skipped := 0
	for s in range(first, first + n):
		var d := Gen.make(s)
		if d.is_empty():
			skipped += 1
			continue
		var m = Mission.from_dict(d)
		var r = Ref.solve(m)
		if not r["complete"]:
			skipped += 1
			continue
		var sv = Solver.solve(m, [], 400000)
		var ok: bool = (sv["solved"] == r["solved"]) and (not r["solved"] or sv["ticks"] == r["ticks"]) and (r["solved"] or sv["status"] == "exhausted")
		if ok:
			agree += 1
		else:
			bad.append("seed %d: ref solved=%s ticks=%d | solver solved=%s ticks=%d status=%s noisemakers=%d" % [s, r["solved"], r["ticks"], sv["solved"], sv["ticks"], sv.get("status"), m.noisemakers])
	print("agree=%d mismatches=%d inconclusive_or_empty=%d (first_seed=%d count=%d)" % [agree, bad.size(), skipped, first, n])
	for b in bad.slice(0, 12):
		print("  ", b)
	quit(1 if bad.size() > 0 else 0)
