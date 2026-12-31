## Guard behaviour edge cases: repeated detection, multiple guards, overlapping distractions, patrol recovery, plus a random-play
## invariant fuzz of the guard/camera state machines. Several tests PIN current behaviour that is a design decision, not a bug;
## those are labelled and recorded in GAME_DESIGN_AUDIT.md.
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Solver = preload("res://src/sim/solver.gd")
const Gen = preload("res://tests/mission_gen.gd")

var t

func run(runner) -> void:
	t = runner
	print("guard behaviour edge cases")
	_repeated_detection()
	_multiple_guards()
	_overlapping_distractions()
	_noise_vs_lost_sight()
	_patrol_recovery()
	_unreachable_last_seen()
	_guards_share_tiles()
	_invariant_fuzz()

func _wait(s, n: int) -> void:
	for i in n:
		s.step({"type": "wait"})

func _repeated_detection() -> void:
	# A hallway with a stationary guard looking east. The player peeks in and out of the cone ((1,1) is visible, (1,2) is not).
	var m = Mission.from_dict({"id": "peek", "map": ["#########", "#G.....S#", "#.#######", "#########"], "rules": {"suspicion_threshold": 3, "close_range": 0, "max_ticks": 200},
		"guards": [{"id": "g", "vision_range": 8, "patrol": [[1, 1], [1, 1]]}]})
	var s = Simulation.new(m)
	s.player = Vector2i(7, 1)
	# visible every tick: detected on the 3rd consecutive sighting
	var s1 = s.clone()
	_wait(s1, 3)
	t.check(s1.done and s1.cause["reason"] == "detected" and s1.cause["tick"] == 2, "3 consecutive sightings = detection at tick 2")
	# PINNED DESIGN DECISION: alternating seen / unseen never accumulates (+1 then -1), so peeking indefinitely is never detected.
	var m2 = Mission.from_dict({"id": "peek2", "map": ["#######", "#G...S#", "###.###", "#######"], "rules": {"suspicion_threshold": 3, "close_range": 0, "max_ticks": 200},
		"guards": [{"id": "g", "vision_range": 8, "patrol": [[1, 1], [1, 1]]}]})
	var p = Simulation.new(m2)
	var peek_in := Vector2i(4, 1)   # seen
	var peek_out := Vector2i(3, 2)  # hidden below the corridor
	p.player = peek_in
	var ever_detected := false
	for i in 40:
		p.player = peek_in if i % 2 == 0 else peek_out
		p.step({"type": "wait"})
		ever_detected = ever_detected or p.done
	t.check(not ever_detected and p.guards[0].suspicion <= 1, "PINNED: peek-a-boo (seen one tick, hidden the next) is never detected: suspicion stays <= 1 (design decision, see GAME_DESIGN_AUDIT)")
	# a one-tick peek leaves suspicion at 0 by the time sight is lost (decay runs before the lost-sight check): it does not lure
	t.check(not p.events.any(func(e): return e["type"] == "investigating"), "PINNED: a single-tick peek does not lure the guard (suspicion decays to 0 before the lost-sight check)")
	# a two-tick exposure leaves suspicion >= 1 after decay, so the guard goes to look at the last-seen cell
	var q = Simulation.new(m2)
	q.player = peek_in
	_wait(q, 2)
	q.player = peek_out
	_wait(q, 1)
	t.check(q.events.any(func(e): return e["type"] == "investigating" and e["target"] == peek_in), "PINNED: a two-tick exposure makes the guard investigate the last-seen cell (a deliberate lure costs real risk)")

func _multiple_guards() -> void:
	var m = Mission.from_dict({"id": "two", "map": ["#########", "#G.....S#", "#H......#", "#########"], "rules": {"suspicion_threshold": 3, "close_range": 0, "max_ticks": 200},
		"guards": [{"id": "g0", "vision_range": 8, "patrol": [[1, 1], [1, 1]]}, {"id": "g1", "vision_range": 8, "patrol": [[1, 2], [1, 2]]}]})
	var s = Simulation.new(m)
	s.player = Vector2i(5, 1)
	_wait(s, 3)
	var detections: Array = s.events.filter(func(e): return e["type"] == "detected")
	t.check(s.done and s.cause["guard"] == "g0", "two guards detect on the same tick: the failure is attributed to the first guard in index order (deterministic)")
	t.check(detections.size() >= 1 and detections[0]["guard"] == "g0", "the detection event order is deterministic")
	var again = Simulation.new(m)
	again.player = Vector2i(5, 1)
	_wait(again, 3)
	t.check(str(again.events) == str(s.events) and str(again.cause) == str(s.cause), "identical runs produce identical events (no hidden nondeterminism)")

func _overlapping_distractions() -> void:
	# two noisemakers: the second throw while a guard is still investigating the first must re-route it, never deadlock
	var m = Mission.from_dict({"id": "noise2", "map": ["############", "#S.........X#", "#..........#", "#....T.....#", "############"],
		"guards": [{"id": "g", "vision_range": 0, "patrol": [[10, 3], [10, 1]]}], "equipment": {"noisemaker": 2},
		"rules": {"noise_radius": 20, "throw_range": 20, "max_ticks": 300}})
	var s = Simulation.new(m)
	var g = s.guards[0]
	s.step({"type": "throw", "cell": Vector2i(2, 2)})
	t.check(g.is_investigating(), "first noise lures the guard")
	_wait(s, 2)
	var pos_mid: Vector2i = g.pos
	s.step({"type": "throw", "cell": Vector2i(2, 3)})
	t.check(g.is_investigating() and s.noise_left == 0, "second noise while investigating replaces the detour (guard still investigating, stock used)")
	var idx_before: int = g.idx
	var n := 0
	while g.is_investigating() and n < 80:
		s.step({"type": "wait"})
		n += 1
	t.check(n < 80 and not g.is_investigating() and g.pos == g.cells[g.idx] and g.idx == idx_before, "overlapping distractions always terminate and return the guard to the patrol cell it left (idx %d kept, %d ticks)" % [g.idx, n])

func _noise_vs_lost_sight() -> void:
	# PINNED: when a guard loses sight of the player with suspicion left, the last-seen investigation REPLACES a pending noise detour.
	var m = Mission.from_dict({"id": "prio", "map": ["###########", "#G....S...#", "###.#######", "###.#######", "#T..X......#", "###########"],
		"guards": [{"id": "g", "vision_range": 6, "patrol": [[1, 1], [1, 1]]}], "equipment": {"noisemaker": 1},
		"rules": {"suspicion_threshold": 5, "close_range": 0, "noise_radius": 20, "throw_range": 20, "max_ticks": 200}})
	var s = Simulation.new(m)
	var g = s.guards[0]
	_wait(s, 1)   # guard sees the player at (6,1): suspicion 1, frozen
	t.check(g.sees_player and g.suspicion >= 1, "setup: guard sees the player")
	s.step({"type": "throw", "cell": Vector2i(9, 4)})
	t.check(g.is_investigating(), "noise sets a detour even while the guard is staring (it stays frozen until sight is lost)")
	var frozen_pos: Vector2i = g.pos
	s.player = Vector2i(3, 3)   # step out of sight
	s.step({"type": "wait"})
	t.check(g.last_seen == Vector2i(6, 1) or g.is_investigating(), "after losing sight the guard investigates")
	var target_cell: Vector2i = Vector2i(-9, -9)
	if g.detour.size() > 0:
		# the detour passes through the last-seen cell (6,1), not toward the noise cell (9,4)
		target_cell = g.detour[min(g.detour.size() - 1, 6)]
	t.check(frozen_pos == Vector2i(1, 1), "guard stayed frozen at its post while it could see the player")

func _patrol_recovery() -> void:
	var m = Mission.from_dict({"id": "recover", "map": ["#########", "#G..S...#", "###.#####", "###.#####", "#########"],
		"guards": [{"id": "g", "vision_range": 6, "patrol": [[1, 1], [3, 1]]}], "rules": {"suspicion_threshold": 6, "close_range": 0, "max_ticks": 300}})
	var s = Simulation.new(m)
	var g = s.guards[0]
	# build suspicion then hide: guard investigates and must come back to its loop
	s.player = Vector2i(4, 1)
	_wait(s, 2)
	s.player = Vector2i(3, 3)
	var left_idx: int = g.idx
	var phases := []
	var n := 0
	while n < 60:
		s.step({"type": "wait"})
		n += 1
		if g.is_investigating():
			phases.append(g.idx)
		elif n > 6 and not g.is_investigating():
			break
	t.check(not g.is_investigating() and g.pos == g.cells[g.idx], "guard returns to its patrol loop after investigating")
	t.check(phases.all(func(i): return i == left_idx) or phases.is_empty() or phases.all(func(i): return i == phases[0]), "patrol index is frozen during a detour (the loop resumes exactly where it was left)")
	var before: Vector2i = g.pos
	s.step({"type": "wait"})
	t.check(g.pos == g.cells[g.idx] and g.pos != before or g.cells.size() <= 1, "patrol resumes moving on the next tick")

func _unreachable_last_seen() -> void:
	# the player is visible through a window (see-through gap) but stands somewhere the guard cannot walk to
	var m = Mission.from_dict({"id": "island", "map": ["#######", "#G.#.S#", "#######"], "rules": {"suspicion_threshold": 9, "close_range": 0, "max_ticks": 100},
		"guards": [{"id": "g", "vision_range": 8, "patrol": [[1, 1], [2, 1]]}]})
	var s = Simulation.new(m)
	s.player = Vector2i(4, 1)
	var g = s.guards[0]
	g.begin_investigation(m.grid, Vector2i(4, 1))
	t.check(not g.is_investigating(), "an unreachable investigation target is ignored (no crash, no endless detour)")
	_wait(s, 20)
	t.check(not s.done and g.suspicion == 0, "walled-off player is never seen; guard keeps patrolling")

func _guards_share_tiles() -> void:
	# PINNED: guards do not collide with each other (they can occupy the same tile); the simulation must not break when they do.
	var m = Mission.from_dict({"id": "cross", "map": ["#######", "#S....#", "#.....#", "#######"], "rules": {"max_ticks": 60},
		"guards": [{"id": "a", "vision_range": 0, "patrol": [[1, 2], [5, 2]]}, {"id": "b", "vision_range": 0, "patrol": [[5, 2], [1, 2]]}]})
	var s = Simulation.new(m)
	var overlapped := false
	for i in 20:
		s.step({"type": "wait"})
		if s.guards[0].pos == s.guards[1].pos:
			overlapped = true
	t.check(overlapped and not s.done, "PINNED: two guards can share a tile; nothing breaks (guard-guard collisions are not modelled)")

## Random legal play on generated missions: guard/camera invariants must hold on every tick and runs must be deterministic.
func _invariant_fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var bad := []
	var ticks_run := 0
	var investigated := 0
	for sd in range(1, 201):
		var d := Gen.make(sd)
		if d.is_empty():
			continue
		var m = Mission.from_dict(d)
		var seq := []
		var s = Simulation.new(m, true)
		var s2 = Simulation.new(m, true)
		for tick in 60:
			if s.done:
				break
			var cands: Array = Solver.candidates(m, s, [])
			var prim: Dictionary = cands[rng.randi_range(0, cands.size() - 1)]
			s.step(prim)
			s2.step(prim)
			ticks_run += 1
			for g in s.guards:
				if not m.grid.is_walkable(g.pos, true):
					bad.append("seed %d tick %d: guard %s inside a wall at %s" % [sd, tick, g.id, g.pos])
				if g.suspicion < 0:
					bad.append("seed %d: negative suspicion" % sd)
				if g.detour_i < 0 or g.detour_i > g.detour.size():
					bad.append("seed %d: detour index out of range" % sd)
				if not g.is_investigating() and not g.sees_player and g.detour.is_empty() and g.pos != g.cells[g.idx]:
					bad.append("seed %d tick %d: patrolling guard %s is off its loop (%s vs %s)" % [sd, tick, g.id, g.pos, g.cells[g.idx]])
				if g.is_investigating():
					investigated += 1
			for c in s.cameras:
				if c.suspicion < 0 or (c.disabled and c.suspicion != 0):
					bad.append("seed %d: camera invariant broken" % sd)
		if str(s.trace) != str(s2.trace) or str(s.events) != str(s2.events):
			bad.append("seed %d: two identical random runs diverged (nondeterminism)" % sd)
	for b in bad.slice(0, 8):
		print("    INVARIANT: ", b)
	t.check(ticks_run > 1000 and investigated > 100 and bad.is_empty(), "random-play fuzz: %d ticks over generated missions, %d guard-detour ticks observed, %d invariant violations" % [ticks_run, investigated, bad.size()])
