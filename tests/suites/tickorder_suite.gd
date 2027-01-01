## Phase 2 (plan 5.1): order-sensitive rules of one simulation tick, pinned one by one (see docs/SIM_TICK_CONTRACT.md).
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Executor = preload("res://src/sim/executor.gd")
const Plan = preload("res://src/sim/plan.gd")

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
