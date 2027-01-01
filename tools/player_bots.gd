## Simulated players. Measures how hard each mission is for players who do NOT know the solution, using the real rules (Executor).
##  rusher  : straight line key -> target -> exit, one attempt (the first thing a brand-new player tries)
##  tweaker : keeps the same route but, after each failure, tries inserting short waits at every point and keeps whichever survives longest
##            (a patient human adjusting timing). Uses no camera panels, noisemakers or intel: it cannot "discover" tools.
## Run: godot --headless --path . -s res://tools/player_bots.gd
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
const IDS := ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]

func _route(m) -> Array:
	var a: Array = []
	var g = m.grid
	var key := Vector2i(-1, -1)
	var tgt := Vector2i(-1, -1)
	for y in g.height:
		for x in g.width:
			match g.tile(Vector2i(x, y)):
				"K": key = Vector2i(x, y)
				"T": tgt = Vector2i(x, y)
	if key.x >= 0:
		a.append({"type": "move_to", "cell": [key.x, key.y]})
		a.append({"type": "pickup"})
	a.append({"type": "move_to", "cell": [tgt.x, tgt.y]})
	a.append({"type": "acquire"})
	a.append({"type": "move_to", "cell": [g.exit_cell.x, g.exit_cell.y]})
	a.append({"type": "exit"})
	return a

func _score(r: Dictionary) -> int:
	return 100000 if r["outcome"] == "success" else int(r["ticks"])

func _init() -> void:
	print("| mission | rusher | tweaker attempts to clear | tweaker stars | tweaker ticks | rusher failure cause |")
	print("|---|---|---|---|---|---|")
	for id in IDS:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var base := _route(m)
		var r0: Dictionary = Executor.run(m, Plan.from_array(base))
		var cur: Array = base.duplicate(true)
		var best: Dictionary = r0
		var attempts := 1
		var cleared: bool = r0["outcome"] == "success"
		while not cleared and attempts < 400:
			var improved := false
			var cand_best: Array = []
			var cand_res: Dictionary = best
			for i in range(0, cur.size() + 1):
				for w in [1, 2, 3, 5]:
					var c: Array = cur.duplicate(true)
					c.insert(i, {"type": "wait", "ticks": w})
					var r: Dictionary = Executor.run(m, Plan.from_array(c))
					attempts += 1
					if not r["valid"]:
						continue
					if _score(r) > _score(cand_res):
						cand_res = r
						cand_best = c
						improved = true
			if not improved:
				break
			cur = cand_best
			best = cand_res
			cleared = best["outcome"] == "success"
		var cause: String = str(r0.get("cause", {}).get("reason", "-"))
		print("| %s | %s (%d ticks) | %s | %s | %s | %s |" % [id, "CLEARED" if r0["outcome"] == "success" else "fails", r0["ticks"], str(attempts) if cleared else "not cleared (%d tried)" % attempts, str(best["rating"]["stars"]) if cleared else "-", str(best["ticks"]) if cleared else "-", cause])
	quit()
