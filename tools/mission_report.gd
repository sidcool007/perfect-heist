## Evidence for the content audit: per-mission difficulty/diversity metrics and per-approach star outcomes.
## godot --headless --path . -s res://tools/mission_report.gd
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
const IDS := ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]

func _init() -> void:
	print("| mission | map | guards | cams | door/key | noise | intel pts/items | fastest | unseen fastest | par | seen-penalty | solver states (fastest/unseen) | approaches solvable |")
	print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	var details := []
	for id in IDS:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var f = Solver.solve(m)
		var u = Solver.solve(m, [], 400000, true)
		var alts := 0
		for b in m.data.get("alt_bans", []):
			if not b.get("expect_solvable", true):
				continue
			var cells: Array = []
			for c in b["cells"]:
				cells.append(Vector2i(int(c[0]), int(c[1])))
			if Solver.solve(m.without_equipment() if b.get("no_equipment", false) else m, cells)["solved"]:
				alts += 1
		var intel: Dictionary = m.data.get("intel", {})
		print("| %s | %dx%d | %d | %d | %s | %d | %d/%d | %d | %d | %d | +%d | %d / %d | %d |" % [id, m.grid.width, m.grid.height, m.data.get("guards", []).size(), m.data.get("cameras", []).size(),
			"yes" if m.grid.key_cell != Vector2i(-1, -1) else "no", m.noisemakers, int(intel.get("points", 0)), intel.get("items", []).size(),
			f["ticks"], u["ticks"], int(m.data["par_ticks"]), u["ticks"] - f["ticks"], f["states"], u["states"], alts + 1])
		for ref in m.data["reference_solutions"]:
			var r := Executor.run(m, Plan.from_array(ref["actions"]))
			details.append("| %s | %s | %d | %d | %s | %s |" % [id, ref["name"], r["ticks"], r["rating"]["stars"], "yes" if r["rating"]["unseen"] else "no", "yes" if r["rating"]["within_par"] else "no"])
	print("\n| mission | approach (constraint) | fastest | unseen fastest | 3-star reachable (unseen <= par) |")
	print("|---|---|---|---|---|")
	for id2 in IDS:
		var m2 = Mission.load_file("res://missions/%s.json" % id2)
		for b in m2.data.get("alt_bans", []):
			if not b.get("expect_solvable", true):
				continue
			var cells2: Array = []
			for c in b["cells"]:
				cells2.append(Vector2i(int(c[0]), int(c[1])))
			var mm = m2.without_equipment() if b.get("no_equipment", false) else m2
			var fa = Solver.solve(mm, cells2)
			var ua = Solver.solve(mm, cells2, 400000, true)
			print("| %s | %s | %d | %s | %s |" % [id2, b["name"], fa["ticks"], str(ua["ticks"]) if ua["solved"] else "none (every route is seen)", "YES" if ua["solved"] and ua["ticks"] <= int(m2.data["par_ticks"]) else "NO"])
	print("\n| mission | reference approach | ticks | stars | unseen | within par |")
	print("|---|---|---|---|---|---|")
	for d in details:
		print(d)
	quit()
