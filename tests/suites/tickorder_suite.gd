## Phase 2 (plan 5.1): order-sensitive rules of one simulation tick, pinned one by one (see docs/SIM_TICK_CONTRACT.md).
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Executor = preload("res://src/sim/executor.gd")
const Plan = preload("res://src/sim/plan.gd")
const Schema = preload("res://src/sim/mission_schema.gd")

var t

func run(runner) -> void:
	t = runner
	print("tick-order contract (plan 5.1)")
	_detection_beats_exit()
	_player_moves_before_guards()
	_guards_in_index_order()
	_disable_before_perception()
	_event_log_deterministic()
	_no_nondeterminism_sources()
	_prefix_replay()
	_transitions()

func _room(guards: Array, cameras: Array = []):
	return Mission.from_dict({"id": "t", "map": ["#######", "#.....#", "#.....#", "#######"], "guards": guards, "cameras": cameras,
		"rules": {"suspicion_threshold": 3, "close_range": 0, "max_ticks": 100}})

func _detection_beats_exit() -> void:
	var m = Mission.from_dict({"id": "e", "map": ["#########", "#G...SX.#", "#########"], "guards": [{"id": "g", "vision_range": 8, "patrol": [[1, 1], [1, 1]]}],
		"rules": {"suspicion_threshold": 3, "close_range": 0, "max_ticks": 100}})
	var s = Simulation.new(m)
	s.player = Vector2i(6, 1)
	s.target_acquired = true
	s.guards[0].suspicion = 2
	s.step({"type": "exit"})
	t.check(s.done and s.outcome == "failure" and s.cause["reason"] == "detected", "same-tick detection and exit: detection wins (%s/%s)" % [s.outcome, s.cause.get("reason")])
	var s2 = Simulation.new(m)
	s2.player = Vector2i(6, 1)
	s2.target_acquired = true
	s2.step({"type": "exit"})
	t.check(s2.done and s2.outcome == "success", "the same exit with a calm guard succeeds")

func _player_moves_before_guards() -> void:
	var m = Mission.from_dict({"id": "sw", "map": ["######", "#G...#", "######"], "guards": [{"id": "g", "vision_range": 1, "patrol": [[1, 1], [2, 1]]}],
		"rules": {"suspicion_threshold": 9, "close_range": 0, "max_ticks": 100}})
	var s = Simulation.new(m)
	s.player = Vector2i(2, 1)
	s.step({"type": "move", "dir": Vector2i(-1, 0)})   # player steps onto the guard's cell while the guard steps onto the player's: a swap
	t.check(s.done and s.cause["reason"] == "contact", "player moves first; a swap with a guard is contact (%s)" % s.cause.get("reason"))

func _guards_in_index_order() -> void:
	var m = _room([{"id": "g1", "vision_range": 8, "patrol": [[1, 1], [1, 1]]}, {"id": "g2", "vision_range": 8, "patrol": [[1, 2], [1, 2]]}])
	var s = Simulation.new(m)
	s.player = Vector2i(5, 1)
	s.guards[0].suspicion = 2
	s.guards[1].suspicion = 2
	s.step({"type": "wait"})
	var who := []
	for e in s.events:
		if e["type"] == "detected":
			who.append(str(e.get("guard", "")))
	t.check(s.done and str(s.cause.get("guard", "")) == "g1" and who == ["g1", "g2"], "two guards alert on the same tick: cause is the lower index, both events logged in index order %s" % [who])

func _disable_before_perception() -> void:
	var cam := [{"id": "c", "pos": [3, 0], "facings": [[0, 1]], "hold": 3, "range": 5, "panels": [[3, 2]]}]
	var m = _room([], cam)
	var a = Simulation.new(m)
	a.player = Vector2i(3, 2)
	a.cameras[0].suspicion = 2
	a.step({"type": "wait"})
	t.check(a.done and a.cause["reason"] == "detected", "control: a camera at suspicion 2 that sees the player detects on the next tick")
	var b = Simulation.new(m)
	b.player = Vector2i(3, 2)
	b.cameras[0].suspicion = 2
	b.step({"type": "disable", "camera": "c"})
	t.check(not b.done and b.cameras[0].disabled, "DISABLE resolves (step 1) before perception (step 4): the same tick does not detect")

func _event_log_deterministic() -> void:
	var same := 0
	for id in ["m3_vault", "m5_penthouse", "m11_finale"]:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var acts: Array = m.data["reference_solutions"][0]["actions"]
		var r1 := Executor.run(m, Plan.from_array(acts))
		var r2 := Executor.run(m, Plan.from_array(acts))
		if str(r1["events"]) == str(r2["events"]) and str(r1["trace"]) == str(r2["trace"]) and r1["ticks"] == r2["ticks"]:
			same += 1
	t.check(same == 3, "identical plan + mission: identical event log and per-tick trace on repeated runs (%d/3)" % same)

func _no_nondeterminism_sources() -> void:
	# The simulation must not use randomness, wall-clock time or Dictionary iteration order. Checked on source, and backed by the
	# repeat-run test above.
	var bad := []
	for f in DirAccess.get_files_at("res://src/sim"):
		if not f.ends_with(".gd"):
			continue
		var src := FileAccess.get_file_as_string("res://src/sim/" + f)
		for needle in ["randi", "randf", "RandomNumberGenerator", "Time.get_", "OS.get_ticks", ".keys()", ".values()"]:
			if src.contains(needle) and not (f == "mission_schema.gd" and needle == ".keys()"):   # schema: key-name validation only, no game state
				bad.append("%s:%s" % [f, needle])
	t.check(bad.is_empty(), "src/sim uses no randomness, clock or dictionary-order iteration %s" % [bad])

## Replay determinism (plan 5.4): a plan truncated after k actions must reproduce EXACTLY the first ticks of the full run, for every
## reference solution of every mission, and the full run must equal a second run tick by tick (canonical per-tick hash).
func _prefix_replay() -> void:
	var runs := 0
	var bad := 0
	for f in DirAccess.get_files_at("res://missions"):
		if not f.ends_with(".json") or f.begins_with("_"):
			continue
		var m = Mission.load_file("res://missions/" + f)
		for ref in m.data["reference_solutions"]:
			var acts: Array = ref["actions"]
			var full := Executor.run(m, Plan.from_array(acts))
			var again := Executor.run(m, Plan.from_array(acts))
			runs += 1
			var ok: bool = full["trace"].size() == again["trace"].size()
			for i in mini(full["trace"].size(), again["trace"].size()):
				if str(full["trace"][i]).hash() != str(again["trace"][i]).hash():
					ok = false
			for cut in [acts.size() / 3, acts.size() / 2, acts.size() - 1]:
				if cut < 1:
					continue
				var sim = Simulation.new(m)   # a truncated plan is not a legal plan (it never exits), so step its primitives directly
				for prim in Plan.from_array(acts.slice(0, cut)).compile(m):
					sim.step(prim)
					if sim.done:
						break
				for i in mini(sim.trace.size(), full["trace"].size()):
					if str(sim.trace[i]).hash() != str(full["trace"][i]).hash():
						ok = false
				runs += 1
			if not ok:
				bad += 1
	t.check(runs >= 100 and bad == 0, "replay: %d runs (every reference of every mission + 3 truncations each): repeat runs and prefixes agree at every tick, %d mismatches" % [runs, bad])

## Plan 5.5: exact expected results for guard/camera state transitions and perception boundaries.
func _transitions() -> void:
	var rules := {"suspicion_threshold": 3, "close_range": 0, "max_ticks": 200}
	# perception boundary: exactly vision_range cells away is seen, one further is not
	var corridor = Mission.from_dict({"id": "r", "map": ["#############", "#G..........#", "#############"], "guards": [{"id": "g", "vision_range": 5, "patrol": [[1, 1], [1, 1]]}], "rules": rules})
	var near = Simulation.new(corridor)
	near.player = Vector2i(6, 1)
	near.step({"type": "wait"})
	var far = Simulation.new(corridor)
	far.player = Vector2i(7, 1)
	far.step({"type": "wait"})
	t.check(near.guards[0].suspicion == 1 and far.guards[0].suspicion == 0, "perception boundary: seen at vision_range (5 cells), not at 6 (suspicion %d vs %d)" % [near.guards[0].suspicion, far.guards[0].suspicion])
	# escalation and decay: two sightings -> 2, then out of sight -> 1 -> 0 (floor), never negative
	var s = Simulation.new(corridor)
	s.player = Vector2i(3, 1)
	s.step({"type": "wait"}); s.step({"type": "wait"})
	var up: int = s.guards[0].suspicion
	s.player = Vector2i(11, 1)   # teleport out of range (test setup)
	s.step({"type": "wait"}); var d1: int = s.guards[0].suspicion
	s.step({"type": "wait"}); var d2: int = s.guards[0].suspicion
	s.step({"type": "wait"}); var d3: int = s.guards[0].suspicion
	t.check(up == 2 and d1 == 1 and d2 == 0 and d3 == 0 and not s.done, "suspicion escalates +1 per sighting, decays -1 per unseen tick, floors at 0 (%d,%d,%d,%d)" % [up, d1, d2, d3])
	# investigation completes and the guard resumes its patrol loop exactly
	var room = Mission.from_dict({"id": "n", "map": ["#########", "#.......#", "#.......#", "#########"], "guards": [{"id": "g", "vision_range": 3, "patrol": [[1, 1], [3, 1]]}],
		"equipment": {"noisemaker": 1}, "rules": {"suspicion_threshold": 3, "close_range": 0, "max_ticks": 200, "throw_range": 6, "noise_radius": 8}})
	var n = Simulation.new(room)
	n.player = Vector2i(7, 2)
	n.step({"type": "throw", "cell": Vector2i(2, 2)})
	var went: bool = n.guards[0].is_investigating()
	var guard_steps := 0
	while n.guards[0].is_investigating() and guard_steps < 60 and not n.done:
		n.step({"type": "wait"})
		guard_steps += 1
	t.check(went and not n.guards[0].is_investigating() and guard_steps < 60, "a noisemaker starts an investigation that ends by itself (%d ticks)" % guard_steps)
	var on_route := true
	for i in 30:
		n.step({"type": "wait"})
		if n.done:
			break
		var p: Vector2i = n.guards[0].pos
		on_route = on_route and p.y == 1 and p.x >= 1 and p.x <= 3
	t.check(on_route and not n.done, "after investigating, the guard is back on its patrol line (no drift, no freeze)")
	# guard and camera detect on the same tick: the guard (index order: guards first) is the reported cause, both logged
	var both = Mission.from_dict({"id": "gc", "map": ["#######", "#G....#", "#.....#", "#######"], "guards": [{"id": "g", "vision_range": 8, "patrol": [[1, 1], [1, 1]]}],
		"cameras": [{"id": "c", "pos": [4, 0], "facings": [[0, 1]], "hold": 3, "range": 5, "panels": [[1, 2]]}], "rules": rules})
	var gc = Simulation.new(both)
	gc.player = Vector2i(4, 1)
	gc.guards[0].suspicion = 2
	gc.cameras[0].suspicion = 2
	gc.step({"type": "wait"})
	var kinds := []
	for e in gc.events:
		if e["type"] == "detected":
			kinds.append(str(e.get("kind", "guard")))
	t.check(gc.done and str(gc.cause.get("guard", "")) == "g" and kinds == ["guard", "camera"], "guard and camera detecting on the same tick: guard is the cause, both logged %s" % [kinds])
	# disabling a camera mid-sighting stops accumulation and lets suspicion decay
	var cam = Mission.from_dict({"id": "cd", "map": ["#######", "#.....#", "#.....#", "#######"], "cameras": [{"id": "c", "pos": [3, 0], "facings": [[0, 1]], "hold": 3, "range": 5, "panels": [[3, 2]]}], "rules": rules})
	var cs = Simulation.new(cam)
	cs.player = Vector2i(3, 2)
	cs.step({"type": "wait"})
	var seen_up: int = cs.cameras[0].suspicion
	cs.step({"type": "disable", "camera": "c"})
	cs.step({"type": "wait"}); cs.step({"type": "wait"})
	t.check(seen_up == 1 and cs.cameras[0].disabled and not cs.done, "camera sighted the player once (suspicion %d), was disabled, and the run continues safely" % seen_up)
	# malformed but loadable content is rejected with structured errors, never a crash
	var bad_patrol := {"id": "x", "name": "x", "briefing": "x", "hint": "x", "learning_outcome": "x", "difficulty": 1, "map": ["####", "#SX#", "####"], "guards": [{"id": "g", "vision_range": 3, "patrol": []}],
		"rules": rules, "par_ticks": 5, "unseen_fastest": 5, "reference_solutions": [], "known_failures": [], "alt_bans": []}
	var errs: Array = Schema.validate(bad_patrol)
	t.check(not errs.is_empty() and errs.all(func(e): return e.has("code") and e.has("path") and e.has("message")), "an empty patrol route is rejected with a structured error (%d)" % errs.size())
	var bad_cam := bad_patrol.duplicate(true)
	bad_cam["guards"] = []
	bad_cam["cameras"] = [{"id": "c", "pos": [1, 0], "facings": [], "hold": 3, "range": 4}]
	var errs2: Array = Schema.validate(bad_cam)
	t.check(not errs2.is_empty(), "a camera with no facings is rejected (%d structured errors)" % errs2.size())
