## Workstream B regression tests: solver correctness (differential vs an independent exhaustive BFS).
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
const Ref = preload("res://tests/reference_bfs.gd")
const Gen = preload("res://tests/mission_gen.gd")

var t
const SEEDS := 24

func run(runner) -> void:
	t = runner
	print("solver correctness (workstream B)")
	_differential()
	_heuristic_properties()
	_pinned_regressions()
	_relaxation_cases()
	_noisemaker_candidates()
	_status_semantics()
	_handcrafted()
	_adversarial()

func _sample_missions(n: int) -> Array:
	var out := []
	for s in range(1, n + 1):
		var d := Gen.make(s)
		if not d.is_empty():
			out.append(Mission.from_dict(d))
	return out

## Reference search with ONE escalation: the normal cap (400k states) first, then 3M. A case still undecided after that is INCONCLUSIVE.
## (At 400k, generated missions gen_7 and gen_22-banned were undecided; at 3M both are decided and agree with the solver.)
func _ref(m, ban: Array = [], unseen := false) -> Dictionary:
	var r: Dictionary = Ref.solve(m, ban, unseen)
	if not r["complete"]:
		r = Ref.solve(m, ban, unseen, 3000000)
	return r

func _differential() -> void:
	var agree := 0
	var compared := 0
	var cover := {"door": 0, "camera": 0, "noise": 0, "guards": 0, "multi_guard": 0}
	var relax := 0
	var stale := 0
	var replay_ok := 0
	var replay_total := 0
	var plan_ok := 0
	var banned_cmp := 0
	var banned_agree := 0
	var unseen_cmp := 0
	var unseen_agree := 0
	for m in _sample_missions(SEEDS):
		if m.grid.key_cell != Vector2i(-1, -1):
			cover["door"] += 1
		if not m.data.get("cameras", []).is_empty():
			cover["camera"] += 1
		if m.noisemakers > 0:
			cover["noise"] += 1
		if not m.data.get("guards", []).is_empty():
			cover["guards"] += 1
		if m.data.get("guards", []).size() > 1:
			cover["multi_guard"] += 1
		var r: Dictionary = _ref(m)
		if not r["complete"]:
			t.inconclusive("solver vs reference on generated mission %s: the reference search hit its cap, so no comparison was possible" % m.id)
			continue
		compared += 1
		var s: Dictionary = Solver.solve(m)
		relax += s["relaxations"]
		stale += s["stale_skipped"]
		var same: bool = (s["solved"] == r["solved"]) and (not r["solved"] or s["ticks"] == r["ticks"]) and (r["solved"] or s["status"] == "exhausted")
		if same:
			agree += 1
		else:
			print("    DIFF %s ref=%s/%d solver=%s/%d" % [m.id, r["solved"], r["ticks"], s["status"], s["ticks"]])
		if s["solved"]:
			replay_total += 1
			var rep := Solver.replay(m, s["primitives"])
			if rep["outcome"] == "success" and rep["ticks"] == s["ticks"]:
				replay_ok += 1
			var pr := Executor.run(m, Plan.from_array(Solver.to_plan_actions(m, s["primitives"])))
			if pr["valid"] and pr["outcome"] == "success" and pr["ticks"] == s["ticks"]:
				plan_ok += 1
		# banned-cell variant: ban the first cell the reference/solver path walks through (if any)
		if s["solved"] and s["primitives"].size() > 2:
			var pos: Vector2i = m.grid.entry
			var ban: Array = []
			for p in s["primitives"]:
				if p["type"] == "move":
					pos += p["dir"]
					if pos != m.grid.target and pos != m.grid.exit_cell and pos != m.grid.key_cell and pos != m.grid.entry:
						ban = [pos]
						break
			if not ban.is_empty():
				var rb: Dictionary = _ref(m, ban)
				if rb["complete"]:
					banned_cmp += 1
					var sb: Dictionary = Solver.solve(m, ban)
					if sb["solved"] == rb["solved"] and (not rb["solved"] or sb["ticks"] == rb["ticks"]) and (rb["solved"] or sb["status"] == "exhausted"):
						banned_agree += 1
					else:
						print("    BAN DIFF %s ban=%s ref=%s/%d solver=%s/%d" % [m.id, ban, rb["solved"], rb["ticks"], sb["status"], sb["ticks"]])
				else:
					t.inconclusive("banned-cell variant of %s: reference search hit its cap" % m.id)
		# unseen variant
		if _sample_idx(m) % 3 == 0:
			var ru: Dictionary = _ref(m, [], true)
			if ru["complete"]:
				unseen_cmp += 1
				var su: Dictionary = Solver.solve(m, [], 400000, true)
				if su["solved"] == ru["solved"] and (not ru["solved"] or su["ticks"] == ru["ticks"]) and (ru["solved"] or su["status"] == "exhausted"):
					unseen_agree += 1
			else:
				t.inconclusive("unseen variant of %s: reference search hit its cap" % m.id)
	t.check(compared >= SEEDS - 4, "differential: %d of %d generated missions had a complete reference search" % [compared, SEEDS])
	t.check(agree == compared, "A* and reference BFS agree on solvability and OPTIMAL TICK COUNT for all %d compared missions (%d agree)" % [compared, agree])
	t.check(banned_cmp >= 6 and banned_agree == banned_cmp, "banned-cell variants agree (%d/%d)" % [banned_agree, banned_cmp])
	t.check(unseen_cmp >= 4 and unseen_agree == unseen_cmp, "unseen-only variants agree (%d/%d)" % [unseen_agree, unseen_cmp])
	t.check(replay_total > 0 and replay_ok == replay_total, "every solver result replays through the authoritative Simulation with the same tick count (%d/%d)" % [replay_ok, replay_total])
	t.check(plan_ok == replay_total, "every solver result also executes as a structured plan (%d/%d)" % [plan_ok, replay_total])
	t.check(cover["door"] >= 3 and cover["camera"] >= 3 and cover["noise"] >= 3 and cover["multi_guard"] >= 3, "generated sample exercises doors/keys, cameras, noisemakers, multiple guards: %s" % [cover])
	t.check(true, "(natural relaxations in the main sample: %d, stale skipped: %d; dedicated cases below)" % [relax, stale])

func _sample_idx(m) -> int:
	return int(str(m.id).get_slice("_", 1))

## Counterexamples found against the PREVIOUS solver (commit fc7550c) by differential testing; the fixed solver must be optimal.
func _pinned_regressions() -> void:
	var m360 = Mission.from_dict(Gen.make(360))
	var s360 := Solver.solve(m360)
	var r360: Dictionary = Ref.solve(m360)
	t.check(r360["complete"] and r360["ticks"] == 12 and s360["solved"] and s360["ticks"] == 12, "regression seed 360 (noise-free): old solver returned 13 ticks, optimum is 12; now %d" % s360["ticks"])
	var rep := Solver.replay(m360, s360["primitives"])
	t.check(rep["outcome"] == "success" and rep["ticks"] == 12, "seed 360 solution replays through the authoritative simulation")
	for sd in [5, 8, 19, 24]:   # old solver: suboptimal or falsely 'exhausted' on noisemaker missions without declared spots
		var m = Mission.from_dict(Gen.make(sd))
		var r: Dictionary = Ref.solve(m)
		var s := Solver.solve(m)
		t.check(r["complete"] and r["solved"] and s["solved"] and s["ticks"] == r["ticks"], "regression seed %d (noisemaker): optimal %d, solver %d" % [sd, r["ticks"], s["ticks"]])

## Seeds found by search to make the solver reach a known state by a CHEAPER path after it was already queued (so relaxation and
## stale-entry skipping really run). Each is compared against the independent reference. Two of them prove unsolvability.
func _relaxation_cases() -> void:
	var seeds := [28, 111, 138, 184, 222, 312, 208, 252]
	var exercised := 0
	var agree := 0
	var compared := 0
	for sd in seeds:
		var m = Mission.from_dict(Gen.make(sd))
		var s := Solver.solve(m)
		if s["relaxations"] > 0 or s["stale_skipped"] > 0:
			exercised += 1
		var r: Dictionary = Ref.solve(m)
		if not r["complete"]:
			continue
		compared += 1
		if s["solved"] == r["solved"] and (not r["solved"] or s["ticks"] == r["ticks"]) and (r["solved"] or s["status"] == "exhausted"):
			agree += 1
		else:
			print("    RELAX DIFF seed %d ref=%s/%d solver=%s/%d" % [sd, r["solved"], r["ticks"], s["status"], s["ticks"]])
	t.check(exercised == seeds.size(), "all %d pinned seeds exercise cheaper-path relaxation / stale-entry skipping (%d)" % [seeds.size(), exercised])
	t.check(compared >= 6 and agree == compared, "pinned relaxation cases match the reference on solvability and optimal ticks (%d/%d)" % [agree, compared])

func _heuristic_properties() -> void:
	var states_checked := 0
	var consistent_viol := 0
	var admissible_viol := 0
	var admissible_checked := 0
	for m in _sample_missions(10):
		var maps := Solver.build_maps(m, [])
		# explore reachable states to depth 7 and check h on every transition
		var start = Simulation.new(m, false)
		var frontier := [start]
		var seen := {start.state_key(): true}
		var samples := []
		for depth in 7:
			var next := []
			for sim in frontier:
				var h: int = Solver.heuristic(m, sim, maps)
				for prim in Solver.candidates(m, sim, []):
					var c = sim.clone()
					c.step(prim)
					if c.done:
						if c.outcome == "success":
							# goal transition: h(s) must be <= 1 (cost of the final primitive)
							if h > 1:
								consistent_viol += 1
						continue
					var h2: int = Solver.heuristic(m, c, maps)
					states_checked += 1
					if h < Solver.BIG and h2 < Solver.BIG and h > 1 + h2:
						consistent_viol += 1
					var k: String = c.state_key()
					if not seen.has(k):
						seen[k] = true
						next.append(c)
						if samples.size() < 8 and next.size() % 7 == 0:
							samples.append(c)
			frontier = next
		# admissibility: h(s) <= true remaining ticks from s (independent reference search from s)
		for sm in samples:
			var rr: Dictionary = Ref.solve(m, [], false, 150000, sm)
			if rr["solved"]:
				admissible_checked += 1
				var remaining: int = rr["ticks"] - sm.tick
				if Solver.heuristic(m, sm, maps) > remaining:
					admissible_viol += 1
	t.check(states_checked > 500 and consistent_viol == 0, "heuristic is CONSISTENT: h(s) <= 1 + h(s') on all %d explored transitions (%d violations)" % [states_checked, consistent_viol])
	t.check(admissible_checked >= 10 and admissible_viol == 0, "heuristic is ADMISSIBLE: h(s) <= true remaining ticks on %d sampled states (%d violations)" % [admissible_checked, admissible_viol])

func _noisemaker_candidates() -> void:
	var checked := 0
	var bad := 0
	for m in _sample_missions(40):
		if m.noisemakers <= 0:
			continue
		var sim = Simulation.new(m, false)
		var cands := Solver.candidates(m, sim, [])
		var thrown := {}
		for c in cands:
			if c["type"] == "throw":
				thrown[c["cell"]] = true
		# completeness: exactly the cells the simulation accepts (brute force over the whole map)
		var expected := {}
		for y in range(-2, m.grid.height + 2):
			for x in range(-2, m.grid.width + 2):
				if sim.throw_error(Vector2i(x, y)) == "":
					expected[Vector2i(x, y)] = true
		checked += 1
		if thrown.size() != expected.size():
			bad += 1
		for c in thrown:
			if not expected.has(c):
				bad += 1
			# validation: the authoritative step accepts it (no illegal_throw failure)
			var probe = sim.clone()
			probe.step({"type": "throw", "cell": c})
			if probe.done and probe.cause.get("reason", "") == "illegal_throw":
				bad += 1
		# bans restrict where the PLAYER walks, not where a noise lands
		var some_cell: Vector2i = thrown.keys()[0] if not thrown.is_empty() else Vector2i(-9, -9)
		var with_ban := Solver.candidates(m, sim, [some_cell])
		var still := false
		for c in with_ban:
			if c["type"] == "throw" and c["cell"] == some_cell:
				still = true
		if not thrown.is_empty() and not still:
			bad += 1
		# out-of-range / wall / no-stock are rejected by the shared rule
		t.check(sim.throw_error(Vector2i(sim.player.x + m.throw_range + 1, sim.player.y)) != "", "%s: out-of-range throw rejected" % m.id)
		var nsim = Simulation.new(m.without_equipment(), false)
		t.check(nsim.throw_error(sim.player) == "no_noisemaker" and Solver.candidates(m.without_equipment(), nsim, []).filter(func(c): return c["type"] == "throw").is_empty(), "%s: no stock -> no throw candidates" % m.id)
		if checked >= 4:
			break
	t.check(checked >= 3 and bad == 0, "noisemaker candidates are complete and each is validated by the simulation's own rule (%d missions, %d problems)" % [checked, bad])
	# the original defect: a mission with a noisemaker and NO declared noise_spots was declared unsolvable although solvable
	var d := Gen.make(5)
	var m5 = Mission.from_dict(d)
	var s5 := Solver.solve(m5)
	var r5: Dictionary = Ref.solve(m5)
	t.check(not m5.data.has("noise_spots") and m5.noisemakers > 0 and r5["solved"] and s5["solved"] and s5["ticks"] == r5["ticks"], "regression (old seed 5): noisemaker mission without noise_spots is found solvable at the optimal tick count")

func _status_semantics() -> void:
	# state limit -> "limit", never a proof of unsolvability
	var m = Mission.load_file("res://missions/m3_vault.json")
	var lim := Solver.solve(m, [], 40)
	t.check(lim["status"] == "limit" and not lim["solved"] and not lim["exhausted"], "stopped by the state limit reports status=limit (UNKNOWN), exhausted=false")
	# statically impossible -> exhausted (proof)
	var m1 = Mission.load_file("res://missions/m1_gallery.json")
	var both := Solver.solve(m1, [Vector2i(7, 1), Vector2i(7, 4)])
	t.check(both["status"] == "exhausted" and both["exhausted"] and not both["solved"], "both doors banned -> exhausted: proven unsolvable")
	# dynamically impossible (a guard that can never be passed): the search space is exhausted and agrees with the reference
	var blocked = Mission.from_dict({"id": "blocked", "map": ["#########", "#S..T..X#", "#########"],
		"guards": [{"id": "g", "vision_range": 0, "patrol": [[3, 1], [3, 1]]}], "rules": {"max_ticks": 40}})
	var sb := Solver.solve(blocked)
	var rb: Dictionary = Ref.solve(blocked)
	t.check(sb["status"] == "exhausted" and rb["complete"] and not rb["solved"], "1-wide corridor blocked by a stationary guard: proven unsolvable by exhaustion, reference agrees")
	t.check(Solver.solve(m1)["status"] == "solved", "solvable mission reports status=solved")

func _handcrafted() -> void:
	# Same cell reachable through different costs: a long detour is generated before the short path matters.
	var m = Mission.from_dict({"id": "costs", "map": ["#######", "#S...X#", "#.###.#", "#T....#", "#######"], "rules": {"max_ticks": 40, "acquire_ticks": 2}})
	var s := Solver.solve(m)
	var r: Dictionary = Ref.solve(m)
	t.check(s["solved"] and r["solved"] and s["ticks"] == r["ticks"], "multi-route map: optimal ticks match reference (%d)" % s["ticks"])
	# waiting is sometimes the only way: a guard that must pass before the corridor is safe
	var w = Mission.from_dict({"id": "wait", "map": ["########", "#S....TX#", "########"],
		"guards": [{"id": "g", "vision_range": 4, "patrol": [[6, 1], [3, 1]]}], "rules": {"max_ticks": 60, "acquire_ticks": 1}})
	var sw := Solver.solve(w)
	var rw: Dictionary = Ref.solve(w)
	t.check(sw["solved"] == rw["solved"] and (not rw["solved"] or sw["ticks"] == rw["ticks"]), "waiting/patrol corridor: solver and reference agree (%s)" % [sw["status"]])

## Plan 5.3 adversarial classes not covered elsewhere: equal-cost alternatives + stable tie-breaking, tick budget, unreachable extraction,
## cycles, and agreement with the reference on each.
func _adversarial() -> void:
	# equal-cost alternatives: an open room has many shortest routes; the answer must be optimal AND identical on every run
	var open_room = Mission.from_dict({"id": "open", "map": ["#######", "#S...T#", "#.....#", "#....X#", "#######"], "rules": {"max_ticks": 60}})
	var a := Solver.solve(open_room)
	var b := Solver.solve(open_room)
	var ra: Dictionary = Ref.solve(open_room)   # cycles: an open room revisits states constantly
	t.check(a["solved"] and ra["complete"] and ra["solved"] and a["ticks"] == ra["ticks"] and str(a["primitives"]) == str(b["primitives"]),
		"equal-cost routes + cycles: optimal (%d ticks = reference %d) and the chosen plan is identical on repeat runs" % [a["ticks"], ra["ticks"]])
	var rp := Solver.replay(open_room, a["primitives"])
	t.check(rp["outcome"] == "success" and rp["ticks"] == a["ticks"], "parent reconstruction: the returned primitives replay to success in %d ticks" % rp["ticks"])
	# tick budget: for every budget the solver and the reference agree, and once a budget suffices every larger one does too
	var prev_solved := false
	var mono := true
	var agree := true
	var first_ok := -1
	for budget in range(1, a["ticks"] + 4):
		var mm = Mission.from_dict({"id": "b", "map": ["#######", "#S...T#", "#.....#", "#....X#", "#######"], "rules": {"max_ticks": budget}})
		var sb := Solver.solve(mm)
		var rb: Dictionary = Ref.solve(mm)
		if not rb["complete"] or sb["solved"] != rb["solved"] or (sb["solved"] and sb["ticks"] != rb["ticks"]) or (not sb["solved"] and sb["status"] != "exhausted"):
			agree = false
		if prev_solved and not sb["solved"]:
			mono = false
		if sb["solved"] and first_ok < 0:
			first_ok = budget
		prev_solved = sb["solved"]
	t.check(agree and mono and first_ok > 0 and first_ok <= a["ticks"] + 1, "tick budget: solver == reference at every budget 1..%d, monotone, first sufficient budget %d; too-small budgets are proven exhausted" % [a["ticks"] + 3, first_ok])
	# unreachable extraction: the exit is walled off
	var cut = Mission.from_dict({"id": "cut", "map": ["#########", "#S.T#..X#", "#########"], "rules": {"max_ticks": 40}})
	var sc := Solver.solve(cut)
	t.check(sc["status"] == "exhausted" and not sc["solved"] and sc["ticks"] == -1, "unreachable exit: exhausted (a proof), never 'limit' or a false solution")
