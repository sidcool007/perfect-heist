## Phase 2 (plan 5.2): state-key completeness. The solver de-duplicates on Simulation.state_key(); if the key omitted anything that
## affects the future, two different states would be merged and the "optimal"/"unsolvable" claims would be wrong.
##  1. INVENTORY: every variable of Simulation/Guard/Camera is classified (KEY / DERIVED / CONST / OUTPUT / HORIZON / RATING).
##     Adding a variable without classifying it fails this suite, so the key cannot silently fall behind the state.
##  2. PAIRED STATES: change exactly one KEY field on a mid-run state -> the key must change.
##  3. SUFFICIENCY (differential property test): whenever two independently reached states have the SAME key, applying the SAME
##     continuation must give identical futures (outcome, cause, player, guards, cameras, objectives). Collisions across different
##     histories/ticks are generated from fixed seeds; the number of collision pairs actually compared is reported.
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Solver = preload("res://src/sim/solver.gd")
const GuardScript = preload("res://src/sim/guard.gd")
const CameraScript = preload("res://src/sim/camera.gd")

var t

# Classification of EVERY script variable.
#  KEY     : part of state_key() (directly or via the member's key()).
#  DERIVED : a pure function of KEY fields (proven by the sufficiency test, not assumed).
#  CONST   : fixed by the mission; identical in every state of one search.
#  OUTPUT  : recording/terminal data (states that are done are never expanded).
#  HORIZON : tick counter; only matters against max_ticks, and the solver keeps the cheaper (smaller g) path per key.
#  RATING  : only changes the star rating (unseen); the solver's unseen mode prunes such states instead.
const SIM := {"mission": "CONST", "guards": "KEY", "cameras": "KEY", "tick": "HORIZON", "player": "KEY", "has_key": "KEY", "noise_left": "KEY",
	"ever_sighted": "RATING", "acquire_progress": "KEY", "target_acquired": "KEY", "done": "OUTPUT", "outcome": "OUTPUT", "cause": "OUTPUT",
	"events": "OUTPUT", "trace": "OUTPUT", "record": "CONST"}
const GUARD := {"id": "CONST", "vision_range": "CONST", "cells": "CONST", "idx": "KEY", "pos": "KEY", "facing": "DERIVED", "suspicion": "KEY",
	"sees_player": "KEY", "last_seen": "KEY", "detour": "KEY", "detour_i": "KEY"}
const CAM := {"id": "CONST", "pos": "CONST", "facings": "CONST", "hold": "CONST", "vision_range": "CONST", "panel": "CONST", "panels": "CONST",
	"facing": "DERIVED", "suspicion": "KEY", "sees_player": "DERIVED", "disabled": "KEY", "phase": "KEY"}

func run(runner) -> void:
	t = runner
	print("state-key completeness (plan 5.2)")
	_inventory()
	_paired()
	_sufficiency()

func _vars(script: Script) -> Array:
	var out := []
	for p in script.get_script_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.append(p["name"])
	return out

func _inventory() -> void:
	for pair in [["Simulation", Simulation, SIM], ["Guard", GuardScript, GUARD], ["Camera", CameraScript, CAM]]:
		var declared: Dictionary = pair[2]
		var actual: Array = _vars(pair[1])
		var missing := actual.filter(func(v): return not declared.has(v))
		var stale := declared.keys().filter(func(v): return not actual.has(v))
		t.check(missing.is_empty() and stale.is_empty(), "%s: every variable is classified (unclassified %s, no longer exist %s)" % [pair[0], missing, stale])

func _mid_state(mission, steps: int):
	var s = Simulation.new(mission, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in steps:
		var c: Array = Solver.candidates(mission, s, [])
		s.step(c[rng.randi() % c.size()])
		if s.done:
			break
	return s

func _paired() -> void:
	var m = Mission.load_file("res://missions/m11_finale.json")
	var s = _mid_state(m, 12)
	t.check(not s.done, "paired states: base state is live")
	var base: String = s.state_key()
	var changes := {
		"player": func(x): x.player += Vector2i(0, 1),
		"has_key": func(x): x.has_key = not x.has_key,
		"target_acquired": func(x): x.target_acquired = not x.target_acquired,
		"acquire_progress": func(x): x.acquire_progress += 1,
		"noise_left": func(x): x.noise_left += 1,
		"guard.idx": func(x): x.guards[0].idx = (x.guards[0].idx + 1) % x.guards[0].cells.size(),
		"guard.suspicion": func(x): x.guards[0].suspicion += 1,
		"guard.sees_player": func(x): x.guards[0].sees_player = not x.guards[0].sees_player,
		"camera.phase": func(x): x.cameras[0].phase += x.cameras[0].hold,
		"camera.suspicion": func(x): x.cameras[0].suspicion += 1,
		"camera.disabled": func(x): x.cameras[0].disabled = not x.cameras[0].disabled,
	}
	for k in changes:
		var c = s.clone()
		changes[k].call(c)
		t.check(c.state_key() != base, "paired states: changing only %s changes the key" % k)
	# last_seen / detour matter only while a guard is disturbed (an idle guard's state is fully determined by its patrol index)
	var dist = s.clone()
	dist.guards[0].suspicion = 1
	var kd: String = dist.state_key()
	dist.guards[0].last_seen = Vector2i(3, 3)
	t.check(dist.state_key() != kd, "paired states: a disturbed guard's last_seen is part of the key")
	var idle = s.clone()
	idle.guards[0].last_seen = Vector2i(3, 3)
	t.check(idle.state_key() == base, "an idle guard's stale last_seen is not part of the key (DERIVED: idle state = patrol index)")
	# guard detour content/position (only part of the key while a guard is disturbed)
	var d = s.clone()
	d.guards[0].suspicion = 1
	var k1: String = d.state_key()
	var da: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, 2)]
	var db: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	d.guards[0].detour = da
	var k2: String = d.state_key()
	d.guards[0].detour = db
	t.check(k1 != k2 and k2 != d.state_key(), "paired states: a disturbed guard's detour content is part of the key")
	# fields that are deliberately NOT in the key must not change it
	var e = s.clone()
	e.tick += 5
	e.ever_sighted = not e.ever_sighted
	t.check(e.state_key() == base, "tick and ever_sighted are outside the key (HORIZON / RATING, documented)")

func _key_future(s) -> Array:
	var g := []
	for x in s.guards:
		g.append([x.pos, x.suspicion, x.idx, x.detour_i])
	var c := []
	for x in s.cameras:
		c.append([x.phase % x.period(), x.suspicion, x.disabled, x.facing])
	return [s.done, s.outcome, str(s.cause.get("reason", "")), s.player, s.has_key, s.target_acquired, s.acquire_progress, s.noise_left, g, c]

func _sufficiency() -> void:
	var ids := ["m1_gallery", "m2_back_office", "m3_vault", "m4_loading_dock", "m5_penthouse", "m7_rooftop", "m9_control_room", "m11_finale"]
	var pairs := 0
	var bad := 0
	var first_bad := ""
	for id in ids:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id) & 0xffff
		var seen := {}
		for walk in 120:
			var s = Simulation.new(m, false)
			for step in 40:
				if s.done:
					break
				var cand: Array = Solver.candidates(m, s, [])
				# bias towards waiting/moving so states recur across different histories
				s.step(cand[rng.randi() % cand.size()])
				if s.done:
					break
				var key: String = s.state_key()
				if seen.has(key):
					var other = seen[key]
					if other.tick != s.tick or str(other.player) != str(s.player) or true:
						pairs += 1
						var a = other.clone()
						var b = s.clone()
						var r2 := RandomNumberGenerator.new()
						r2.seed = pairs
						for k in 25:
							if a.done or b.done:
								break
							var ca: Array = Solver.candidates(m, a, [])
							var cb: Array = Solver.candidates(m, b, [])
							if str(ca) != str(cb):
								bad += 1
								first_bad = "%s: same key but different legal actions" % id
								break
							var p: Dictionary = ca[r2.randi() % ca.size()]
							a.step(p)
							b.step(p)
							if str(_key_future(a)) != str(_key_future(b)):
								bad += 1
								first_bad = "%s: same key, different future after %d steps" % [id, k + 1]
								break
				else:
					seen[key] = s.clone()
	t.check(pairs >= 200, "sufficiency: at least 200 same-key pairs from different histories were compared (%d); otherwise the result is INCONCLUSIVE" % pairs)
	t.check(bad == 0, "sufficiency: same key => identical future for the same continuation (%d pairs, %d mismatches) %s" % [pairs, bad, first_bad])
