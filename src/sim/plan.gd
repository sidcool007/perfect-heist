## Plan: a structured action list (not UI taps). Actions:
##   {"type":"move_to","cell":[x,y]}   walk the shortest path (fixed tie-break) to the cell
##   {"type":"wait","ticks":n}
##   {"type":"acquire"}                  must be standing on the target; takes mission.acquire_ticks
##   {"type":"pickup"}                   must be standing on the keycard cell
##   {"type":"disable","camera":"c1"}    must be standing on that camera's panel cell
##   {"type":"throw","cell":[x,y]}       throw a noisemaker (limited stock, range mission.throw_range)
##   {"type":"exit"}                     must be standing on the exit with the target
extends RefCounted

const Pathfinding = preload("res://src/sim/pathfinding.gd")
const MissionSchema = preload("res://src/sim/mission_schema.gd")

var actions: Array = []

static func from_array(arr: Array):
	var p = load("res://src/sim/plan.gd").new()
	p.actions = arr.duplicate(true)
	return p

## Safe: returns (-1,-1) for anything that is not an [x, y] pair of whole numbers (callers validate first; this never crashes).
static func cell_of(a: Dictionary) -> Vector2i:
	var c: Variant = MissionSchema.as_cell(a.get("cell"))
	return c if c != null else Vector2i(-1, -1)

## Builds a Plan from untrusted data: anything that is not a list of objects yields a plan the validator rejects.
static func from_variant(v: Variant):
	var p = load("res://src/sim/plan.gd").new()
	p.actions = v.duplicate(true) if v is Array else []
	return p

## Expand the plan into primitive per-tick actions, given the mission grid. Assumes a validated plan.
func compile(mission) -> Array:
	var prims: Array = []
	var pos: Vector2i = mission.grid.entry
	var key := false
	for a in actions:
		match a["type"]:
			"move_to":
				var c := cell_of(a)
				for step_cell in Pathfinding.path(mission.grid, pos, c, key):
					prims.append({"type": "move", "dir": step_cell - pos})
					pos = step_cell
			"wait":
				for i in int(a["ticks"]):
					prims.append({"type": "wait"})
			"acquire":
				for i in mission.acquire_ticks:
					prims.append({"type": "acquire"})
			"pickup":
				prims.append({"type": "pickup"})
				key = true
			"disable":
				prims.append({"type": "disable", "camera": a["camera"]})
			"throw":
				prims.append({"type": "throw", "cell": cell_of(a)})
			"exit":
				prims.append({"type": "exit"})
	return prims
