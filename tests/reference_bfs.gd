## Independent reference search for differential testing. Deliberately shares NO logic with src/sim/solver.gd:
##  - exhaustive breadth-first search over (tick, full state), so it is optimal by construction and ignores heuristics;
##  - it tries EVERY primitive at every state (all moves, wait, acquire, pickup, disable, exit, and a throw at EVERY cell) and
##    lets the authoritative Simulation accept or reject them, so it cannot inherit the solver's candidate-filtering mistakes.
extends RefCounted

const Simulation = preload("res://src/sim/simulation.gd")
const MapGrid = preload("res://src/sim/map_grid.gd")

static func full_key(sim) -> String:
	var parts: Array = [sim.tick, sim.player, sim.has_key, sim.noise_left, sim.acquire_progress, sim.target_acquired]
	for g in sim.guards:
		parts.append([g.idx, g.pos, g.facing, g.suspicion, g.sees_player, g.last_seen, g.detour_i, g.detour])
	for c in sim.cameras:
		parts.append([c.phase, c.suspicion, c.disabled, c.sees_player])
	return str(parts)

static func all_primitives(mission) -> Array:
	var out: Array = []
	for d in MapGrid.DIRS:
		out.append({"type": "move", "dir": d})
	out.append({"type": "wait"})
	out.append({"type": "acquire"})
	out.append({"type": "pickup"})
	out.append({"type": "exit"})
	for c in mission.data.get("cameras", []):
		out.append({"type": "disable", "camera": c["id"]})
	for y in mission.grid.height:
		for x in mission.grid.width:
			out.append({"type": "throw", "cell": Vector2i(x, y)})
	return out

## Returns {"solved": bool, "ticks": int, "complete": bool, "primitives": Array}. `complete` is true when the whole space
## up to mission.max_ticks was searched (always, unless `cap` states were exceeded).
static func solve(mission, banned: Array = [], unseen := false, cap := 400000, from_state = null) -> Dictionary:
	var start = from_state if from_state != null else Simulation.new(mission, false)
	var frontier: Array = [[start, []]]
	var seen := {full_key(start): true}
	var prims := all_primitives(mission)
	var count := 0
	while not frontier.is_empty():
		var next: Array = []
		for item in frontier:
			var sim = item[0]
			for p in prims:
				if p["type"] == "move" and banned.has(sim.player + p["dir"]):
					continue
				var c = sim.clone()
				c.step(p)
				count += 1
				if count > cap:
					return {"solved": false, "ticks": -1, "complete": false, "primitives": []}
				if unseen and c.ever_sighted:
					continue
				if c.done:
					if c.outcome == "success":
						return {"solved": true, "ticks": c.tick, "complete": true, "primitives": item[1] + [p]}
					continue
				var k := full_key(c)
				if not seen.has(k):
					seen[k] = true
					next.append([c, item[1] + [p]])
		frontier = next
	return {"solved": false, "ticks": -1, "complete": true, "primitives": []}
