## Workstream E regression tests: mission and campaign quality, expressed as checks over the authored data.
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")

var t
const IDS := ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m5_penthouse", "m6_server_farm"]

func run(runner) -> void:
	t = runner
	print("mission + campaign quality (workstream E)")
	for id in IDS:
		_mission(id)
	_campaign()

func _cells(b: Dictionary) -> Array:
	var out: Array = []
	for c in b["cells"]:
		out.append(Vector2i(int(c[0]), int(c[1])))
	return out

## Player cells visited by a plan's authoritative execution.
func _visited(m, actions: Array) -> Array:
	var r := Executor.run(m, Plan.from_array(actions))
	var out: Array = []
	for snap in r["trace"]:
		out.append(snap["player"])
	return out

func _mission(id: String) -> void:
	var m = Mission.load_file("res://missions/%s.json" % id)
	var d: Dictionary = m.data
	var par := int(d["par_ticks"])
	# --- purpose
	t.check(str(d.get("learning_outcome", "")).length() > 20 and str(d.get("hint", "")).length() > 20, "%s: has a learning outcome and a hint" % id)
	# --- reference solutions: reproducible, distinct, star-accurate
	var seen_plans := {}
	var has_three := false
	for ref in d["reference_solutions"]:
		var r := Executor.run(m, Plan.from_array(ref["actions"]))
		t.check(r["valid"] and r["outcome"] == "success" and r["ticks"] == int(ref["ticks"]), "%s: reference '%s' reproduces (%d ticks)" % [id, ref["name"], int(ref["ticks"])])
		t.check(r["rating"]["stars"] == int(ref.get("stars", -1)), "%s: reference '%s' documents its star outcome (%d)" % [id, ref["name"], int(ref.get("stars", -1))])
		has_three = has_three or r["rating"]["stars"] == 3
		var key := str(ref["actions"])
		t.check(not seen_plans.has(key), "%s: reference '%s' is not a duplicate of another reference" % [id, ref["name"]])
		seen_plans[key] = true
	t.check(has_three, "%s: at least one reference demonstrates the 3-star route" % id)
	# --- known failures reproduce with their expected cause
	for kf in d["known_failures"]:
		var r2 := Executor.run(m, Plan.from_array(kf["actions"]))
		t.check(r2["valid"] and r2["outcome"] == "failure" and r2["cause"]["reason"] == kf["expect_reason"], "%s: known failure '%s' -> %s" % [id, kf["name"], kf["expect_reason"]])
	# --- par policy: slowest INTENDED approach's fastest unseen route + 4
	var un: Dictionary = Solver.solve(m, [], 400000, true)
	var slowest: int = un["ticks"]
	var base_fast: Dictionary = Solver.solve(m)
	var distinct := {str(Solver.to_plan_actions(m, base_fast["primitives"])): true}
	var base_cells := _visited(m, Solver.to_plan_actions(m, base_fast["primitives"]))
	for b in d.get("alt_bans", []):
		if not b.get("expect_solvable", true):
			continue
		var mm = m.without_equipment() if b.get("no_equipment", false) else m
		var banned := _cells(b)
		var f: Dictionary = Solver.solve(mm, banned)
		var u: Dictionary = Solver.solve(mm, banned, 400000, true)
		t.check(f["solved"], "%s: approach '%s' is legal and solvable" % [id, b["name"]])
		if not f["solved"]:
			continue
		# legality: the route never enters a banned cell and is a real, replayable simulation result
		var acts: Array = Solver.to_plan_actions(mm, f["primitives"])
		var visited := _visited(mm, acts)
		var touched := false
		for c in banned:
			if visited.has(c):
				touched = true
		t.check(not touched and Solver.replay(mm, f["primitives"])["outcome"] == "success", "%s: approach '%s' really avoids its banned cells and replays" % [id, b["name"]])
		distinct[str(acts)] = true
		# reward accounting is derived from the solver, not asserted by hand
		var expected_stars := 1 if not u["solved"] else 3 if u["ticks"] <= par else 2
		t.check(int(b.get("max_stars", -1)) == expected_stars, "%s: approach '%s' documents max_stars=%d (solver says %d)" % [id, b["name"], int(b.get("max_stars", -1)), expected_stars])
		if b.get("intended", true):
			t.check(u["solved"] and u["ticks"] <= par, "%s: INTENDED approach '%s' can earn 3 stars (unseen %s <= par %d)" % [id, b["name"], str(u["ticks"]), par])
			slowest = maxi(slowest, u["ticks"])
	var slack := maxi(4, ceili(slowest * 0.1))
	t.check(par == slowest + slack, "%s: par (%d) = slowest intended approach's unseen route (%d) + slack max(4, 10%%) = %d" % [id, par, slowest, slack])
	t.check(int(d["unseen_fastest"]) == int(un["ticks"]), "%s: unseen_fastest matches the solver" % id)
	t.check(distinct.size() >= 2, "%s: at least two genuinely different fastest routes across approaches (%d)" % [id, distinct.size()])
	# --- no dominant exploit: a faster-but-seen shortcut must not out-earn the clean route (speed cannot buy stars)
	var fastest_ref := Executor.run(m, Plan.from_array(d["reference_solutions"][0]["actions"]))
	if not fastest_ref["rating"]["unseen"]:
		t.check(fastest_ref["rating"]["stars"] == 1, "%s: the fast-but-seen route earns only 1 star (speed cannot buy stars)" % id)

func _campaign() -> void:
	# declared difficulty never goes down along the campaign order
	var last := 0
	var ok := true
	for id in IDS:
		var dv := int(Mission.load_file("res://missions/%s.json" % id).data["difficulty"])
		if dv < last:
			ok = false
		last = dv
	t.check(ok, "declared difficulty is non-decreasing along the campaign order")
	# teaching order (GDD section 14): no mission introduces more than 2 mechanics that no earlier mission had
	var known := {}
	var worst := 0
	var intro_lines := []
	for id in IDS:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var feats := {}
		if not m.data.get("guards", []).is_empty():
			feats["patrol"] = true
		if m.data.get("guards", []).size() > 1:
			feats["second_guard"] = true
		if not m.data.get("cameras", []).is_empty():
			feats["camera"] = true
			for c in m.data["cameras"]:
				if c.has("panel") or c.has("panels"):
					feats["camera_panel"] = true
		if m.grid.key_cell != Vector2i(-1, -1):
			feats["keycard"] = true
		if str(m.data["map"]).contains("L"):
			feats["locked_door"] = true
		if m.noisemakers > 0:
			feats["noisemaker"] = true
		if not m.data.get("intel", {}).get("items", []).is_empty():
			feats["intel"] = true
		var fresh := []
		for f in feats:
			if not known.has(f):
				fresh.append(f)
				known[f] = true
		worst = maxi(worst, fresh.size())
		intro_lines.append("%s introduces %s" % [id, fresh])
		t.check(fresh.size() <= 2, "%s introduces at most 2 new mechanics (%s)" % [id, fresh])
	t.check(worst <= 2, "teaching order: %s" % [intro_lines])
	# measured search effort (a rough, objective difficulty proxy) never drops along the campaign
	var last_effort := 0
	var monotone := true
	var efforts := []
	for id in IDS:
		var mm = Mission.load_file("res://missions/%s.json" % id)
		var e: int = Solver.solve(mm)["states"]
		efforts.append(e)
		if e < last_effort:
			monotone = false
		last_effort = e
	t.check(monotone, "solver effort is non-decreasing along the campaign order %s" % [efforts])
	# every mission after the first is unlockable only by clearing the previous one (progression gate exists)
	var SaveManager = preload("res://src/app/save_manager.gd")
	var sm = SaveManager.new("user://content_gate_%d.json" % OS.get_process_id())
	var gated := true
	for i in range(1, IDS.size()):
		gated = gated and not sm.is_unlocked(IDS, IDS[i])
	t.check(gated and sm.is_unlocked(IDS, IDS[0]), "campaign gating: only mission 1 is open on a fresh save")
