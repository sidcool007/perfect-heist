## Solver (the mission validator's engine): A* over tick states.
##
## Correctness properties (each covered by tests, including differential tests against an independent exhaustive BFS):
##  * Best-cost relaxation: every state keeps its best known g; a cheaper path to a known state REPLACES the old entry and
##    stale queue entries are skipped when popped. (The previous version marked states visited when generated, which could
##    discard the cheaper path.)
##  * Goals are queued and only returned when popped, so the first solution returned is optimal. (The previous version
##    returned at generation time, which could return a longer solution.)
##  * Heuristic = static distance to finish the remaining objectives. It is admissible and consistent (see `heuristic`).
##  * Candidate generation is COMPLETE for every mechanic (a throw is considered at every cell the simulation would accept),
##    so "unsolvable" is a real proof when - and only when - status == "exhausted".
##  * Every result can be replayed through the authoritative Simulation (`replay`).
extends RefCounted

const Simulation = preload("res://src/sim/simulation.gd")
const MapGrid = preload("res://src/sim/map_grid.gd")

const BIG := 9999

## Returns {status, solved, ticks, primitives, states, unique, expanded, relaxations, stale_skipped, exhausted}.
##   status "solved"    : primitives is a fastest solution (ticks = authoritative tick count).
##   status "exhausted" : the entire reachable space (under the bans / unseen constraint) was searched: PROVEN unsolvable.
##   status "limit"     : stopped at max_states: UNKNOWN. Callers must not treat this as unsolvable.
## `banned` = cells the player may not enter. `unseen` = prune any state in which a guard/camera has ever seen the player.
static func solve(mission, banned: Array = [], max_states := 400000, unseen := false) -> Dictionary:
	var maps := build_maps(mission, banned)
	var start = Simulation.new(mission, false)
	var stats := {"states": 0, "unique": 1, "expanded": 0, "relaxations": 0, "stale_skipped": 0}
	var h0 := heuristic(mission, start, maps)
	if h0 >= BIG:   # objectives statically unreachable under the bans: provably unsolvable
		return _result("exhausted", [], -1, stats)
	var nodes: Array = [{"sim": start, "g": 0, "parent": -1, "prim": {}, "key": start.state_key(), "goal": false}]
	var best := {nodes[0]["key"]: 0}   # state key -> node id holding the best known g
	var heap := _Heap.new()
	heap.push([h0, 0, 0])   # [f, -g (prefer deeper on ties), node id]
	var best_goal_g := BIG
	while not heap.is_empty():
		var top: Array = heap.pop()
		var nid: int = top[2]
		var node: Dictionary = nodes[nid]
		if node["goal"]:
			return _result("solved", _path(nodes, nid), int(node["g"]), stats)
		if best.get(node["key"], -1) != nid:   # a cheaper path to this state was found after this entry was queued
			stats["stale_skipped"] += 1
			continue
		stats["expanded"] += 1
		var sim = node["sim"]
		for prim in candidates(mission, sim, banned):
			if stats["states"] >= max_states:
				return _result("limit", [], -1, stats)
			var c = sim.clone()
			c.step(prim)
			stats["states"] += 1
			if unseen and c.ever_sighted:
				continue
			var g2: int = int(node["g"]) + 1
			if c.done:
				if c.outcome == "success" and g2 < best_goal_g:
					best_goal_g = g2
					nodes.append({"sim": null, "g": g2, "parent": nid, "prim": prim, "key": "GOAL", "goal": true})
					heap.push([g2, -g2, nodes.size() - 1])   # h(goal) = 0 so f = g; returned only when it is the cheapest entry
				continue
			var key: String = c.state_key()
			if best.has(key):
				if int(nodes[best[key]]["g"]) <= g2:
					continue
				stats["relaxations"] += 1   # found a cheaper way to an already-known state: replace it
			else:
				stats["unique"] += 1
			nodes.append({"sim": c, "g": g2, "parent": nid, "prim": prim, "key": key, "goal": false})
			best[key] = nodes.size() - 1
			var h := heuristic(mission, c, maps)
			if h >= BIG:
				continue   # cannot ever finish (e.g. banned cells cut the route): do not queue
			heap.push([g2 + h, -g2, nodes.size() - 1])
	return _result("exhausted", [], -1, stats)

static func _result(status: String, prims: Array, ticks: int, stats: Dictionary) -> Dictionary:
	var r := {"status": status, "solved": status == "solved", "exhausted": status == "exhausted", "ticks": ticks, "primitives": prims}
	r.merge(stats)
	return r

static func _path(nodes: Array, id: int) -> Array:
	var prims: Array = []
	var k := id
	while nodes[k]["parent"] != -1:
		prims.push_front(nodes[k]["prim"])
		k = nodes[k]["parent"]
	return prims

## Distance maps used by the heuristic (key assumed available, guards ignored, banned cells excluded).
static func build_maps(mission, banned: Array) -> Dictionary:
	return {"target": _dist_map(mission, mission.grid.target, banned), "exit": _dist_map(mission, mission.grid.exit_cell, banned)}

static func _dist_map(mission, goal: Vector2i, banned: Array) -> Dictionary:
	var dist := {goal: 0}
	var q: Array[Vector2i] = [goal]
	var head := 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		for d in MapGrid.DIRS:
			var n: Vector2i = cur + d
			if not dist.has(n) and mission.grid.is_walkable(n, true) and not banned.has(n):
				dist[n] = dist[cur] + 1
				q.append(n)
	return dist

## Lower bound on the ticks still needed. ADMISSIBLE: guards, locked doors and detours can only add time, never remove it,
## and the player moves at most one cell per tick. CONSISTENT: one primitive lowers it by at most 1 (a move lowers the
## distance by <= 1; an acquire tick lowers the remaining-acquire count by 1; the final acquire tick lowers it by exactly 1;
## moving off the target raises it). Both properties are verified over generated missions in the test-suite.
static func heuristic(mission, sim, maps: Dictionary) -> int:
	if sim.target_acquired:
		return int(maps["exit"].get(sim.player, BIG)) + 1
	var dt: int = int(maps["target"].get(sim.player, BIG))
	var de: int = int(maps["exit"].get(mission.grid.target, BIG))
	if dt >= BIG or de >= BIG:
		return BIG
	return dt + (mission.acquire_ticks - sim.acquire_progress) + de + 1

## Every primitive the simulation would accept from this state (complete for all mechanics; waiting is always legal).
static func candidates(mission, sim, banned: Array) -> Array:
	var out: Array = []
	for d in MapGrid.DIRS:
		var dest: Vector2i = sim.player + d
		if mission.grid.is_walkable(dest, sim.has_key) and not banned.has(dest):
			out.append({"type": "move", "dir": d})
	if sim.player == mission.grid.target and not sim.target_acquired:
		out.append({"type": "acquire"})
	if sim.noise_left > 0:
		# A noisemaker may be thrown at ANY legal cell (bans restrict where the PLAYER walks, not where a throw lands).
		# Legality comes from the simulation's own rule, so the solver cannot drift from it.
		for y in range(sim.player.y - mission.throw_range, sim.player.y + mission.throw_range + 1):
			for x in range(sim.player.x - mission.throw_range, sim.player.x + mission.throw_range + 1):
				var tc := Vector2i(x, y)
				if sim.throw_error(tc) == "":
					out.append({"type": "throw", "cell": tc})
	if sim.player == mission.grid.key_cell and not sim.has_key:
		out.append({"type": "pickup"})
	for c in sim.cameras:
		if c.has_panel_at(sim.player) and not c.disabled:
			out.append({"type": "disable", "camera": c.id})
	if sim.player == mission.grid.exit_cell and sim.target_acquired:
		out.append({"type": "exit"})
	out.append({"type": "wait"})   # last: ties prefer waiting to pacing, so plans read naturally
	return out

## Replays primitives through the authoritative simulation. Returns {outcome, ticks, cause}.
static func replay(mission, prims: Array) -> Dictionary:
	var sim = Simulation.new(mission, false)
	for p in prims:
		sim.step(p)
		if sim.done:
			break
	return {"outcome": sim.outcome if sim.done else "unfinished", "ticks": sim.tick, "cause": sim.cause}

## Convert solver primitives into a compact structured plan (straight runs merge into one move_to; exact because a
## straight run has a unique shortest path). Used to author reference solutions.
static func to_plan_actions(mission, prims: Array) -> Array:
	var acts: Array = []
	var pos: Vector2i = mission.grid.entry
	var last_dir := Vector2i.ZERO
	for p in prims:
		match p["type"]:
			"move":
				pos += p["dir"]
				if not acts.is_empty() and acts[-1]["type"] == "move_to" and last_dir == p["dir"]:
					acts[-1]["cell"] = [pos.x, pos.y]
				else:
					acts.append({"type": "move_to", "cell": [pos.x, pos.y]})
				last_dir = p["dir"]
			"wait":
				if not acts.is_empty() and acts[-1]["type"] == "wait":
					acts[-1]["ticks"] += 1
				else:
					acts.append({"type": "wait", "ticks": 1})
				last_dir = Vector2i.ZERO
			"acquire":
				if acts.is_empty() or acts[-1]["type"] != "acquire":
					acts.append({"type": "acquire"})
				last_dir = Vector2i.ZERO
			"throw":
				acts.append({"type": "throw", "cell": [p["cell"].x, p["cell"].y]})
				last_dir = Vector2i.ZERO
			_:
				var a: Dictionary = p.duplicate()
				acts.append(a)
				last_dir = Vector2i.ZERO
	return acts

## Minimal binary min-heap over arrays compared lexicographically ([f, -g, id]).
class _Heap:
	var a: Array = []
	func is_empty() -> bool:
		return a.is_empty()
	func _less(x: Array, y: Array) -> bool:
		for i in x.size():
			if x[i] != y[i]:
				return x[i] < y[i]
		return false
	func push(item: Array) -> void:
		a.append(item)
		var i := a.size() - 1
		while i > 0:
			var par := (i - 1) / 2
			if _less(a[i], a[par]):
				var tmp = a[i]
				a[i] = a[par]
				a[par] = tmp
				i = par
			else:
				break
	func pop() -> Array:
		var top: Array = a[0]
		var last: Array = a.pop_back()
		if not a.is_empty():
			a[0] = last
			var i := 0
			while true:
				var l := 2 * i + 1
				var r := l + 1
				var m := i
				if l < a.size() and _less(a[l], a[m]):
					m = l
				if r < a.size() and _less(a[r], a[m]):
					m = r
				if m == i:
					break
				var tmp2 = a[i]
				a[i] = a[m]
				a[m] = tmp2
				i = m
		return top
