## PlanValidator: rejects plans that are illegal under the RULES, never because they differ from a reference solution.
## TOTAL over malformed input: any JSON-shaped garbage (wrong types, missing fields, huge numbers, nulls) yields structured
## errors, never a crash. validate_detailed() returns [{code, path, message}]; validate() returns the messages only.
extends RefCounted

const Pathfinding = preload("res://src/sim/pathfinding.gd")
const Plan = preload("res://src/sim/plan.gd")
const MissionSchema = preload("res://src/sim/mission_schema.gd")

const MAX_WAIT := 50
const MAX_ACTIONS := 500
const KNOWN := ["move_to", "wait", "acquire", "pickup", "disable", "throw", "exit"]
## Codes that only mean "the plan is not finished yet" (used by the planner while a plan is being built).
const UNFINISHED := ["E_PLAN_NO_EXIT", "E_PLAN_EMPTY"]

static func _e(code: String, path: String, msg: String) -> Dictionary:
	return {"code": code, "path": path, "message": msg}

static func validate(mission, plan) -> Array:
	return validate_detailed(mission, plan).map(func(e): return e["message"])

static func validate_detailed(mission, plan) -> Array:
	var errs: Array = []
	var acts: Variant = plan.actions if plan != null else null
	if not (acts is Array):
		return [_e("E_PLAN_TYPE", "actions", "The plan is malformed.")]
	if acts.is_empty():
		return [_e("E_PLAN_EMPTY", "actions", "Plan is empty.")]
	if acts.size() > MAX_ACTIONS:
		return [_e("E_PLAN_TOO_LONG", "actions", "A plan can have at most %d steps." % MAX_ACTIONS)]
	var pos: Vector2i = mission.grid.entry
	var acquired := false
	var key := false
	var noise := int(mission.noisemakers)
	var exited := false
	var cams: Array = mission.data.get("cameras", [])
	for i in acts.size():
		var n: int = i + 1
		var p := "actions[%d]" % i
		var a: Variant = acts[i]
		if not (a is Dictionary):
			errs.append(_e("E_ACTION_TYPE", p, "Step %d is not a valid action." % n))
			continue
		if exited:
			errs.append(_e("E_AFTER_EXIT", p, "Step %d: nothing can follow 'exit'." % n))
			break
		var t: Variant = a.get("type")
		if not (t is String) or not KNOWN.has(t):
			errs.append(_e("E_ACTION_UNKNOWN", p + ".type", "Step %d: unknown action '%s'." % [n, str(t).left(30)]))
			continue
		match t:
			"move_to":
				var c: Variant = MissionSchema.as_cell(a.get("cell"))
				if c == null:
					errs.append(_e("E_COORD_TYPE", p + ".cell", "Step %d: move_to needs a cell [x, y]." % n))
					continue
				if not mission.grid.is_walkable(c, key):
					errs.append(_e("E_CELL_BLOCKED", p + ".cell", "Step %d: (%d,%d) is a wall, a locked door you cannot open yet, or outside the map." % [n, c.x, c.y]))
					continue
				if Pathfinding.path(mission.grid, pos, c, key) == null:
					errs.append(_e("E_UNREACHABLE", p + ".cell", "Step %d: (%d,%d) cannot be reached from (%d,%d)." % [n, c.x, c.y, pos.x, pos.y]))
					continue
				pos = c
			"wait":
				var w: Variant = MissionSchema.as_int(a.get("ticks"))
				if w == null or w < 1 or w > MAX_WAIT:
					errs.append(_e("E_WAIT_RANGE", p + ".ticks", "Step %d: wait must be 1-%d ticks." % [n, MAX_WAIT]))
			"acquire":
				if pos != mission.grid.target:
					errs.append(_e("E_NOT_ON_TARGET", p, "Step %d: acquire requires standing on the target (%d,%d); you are at (%d,%d)." % [n, mission.grid.target.x, mission.grid.target.y, pos.x, pos.y]))
				else:
					acquired = true
			"pickup":
				if pos != mission.grid.key_cell:
					errs.append(_e("E_NOT_ON_KEY", p, "Step %d: pickup requires standing on the keycard (%d,%d); you are at (%d,%d)." % [n, mission.grid.key_cell.x, mission.grid.key_cell.y, pos.x, pos.y]))
				else:
					key = true
			"throw":
				var tc: Variant = MissionSchema.as_cell(a.get("cell"))
				if tc == null:
					errs.append(_e("E_COORD_TYPE", p + ".cell", "Step %d: throw needs a cell [x, y]." % n))
					continue
				if noise <= 0:
					errs.append(_e("E_NO_NOISEMAKER", p, "Step %d: no noisemakers left." % n))
				elif absi(tc.x - pos.x) + absi(tc.y - pos.y) > mission.throw_range:
					errs.append(_e("E_THROW_RANGE", p + ".cell", "Step %d: (%d,%d) is out of throwing range (%d) from (%d,%d)." % [n, tc.x, tc.y, mission.throw_range, pos.x, pos.y]))
				elif not mission.grid.is_walkable(tc, true):
					errs.append(_e("E_THROW_TARGET", p + ".cell", "Step %d: (%d,%d) is a wall; a noisemaker needs a floor cell." % [n, tc.x, tc.y]))
				else:
					noise -= 1
			"disable":
				var cam_id: Variant = a.get("camera")
				var found := false
				if cam_id is String:
					for cd in cams:
						if cd is Dictionary and cd.get("id") == cam_id:
							found = true
							var pn: Variant = MissionSchema.as_cell(cd.get("panel"))
							if pn == null or pn != pos:
								errs.append(_e("E_NOT_ON_PANEL", p, "Step %d: camera %s can only be disabled from its panel; you are at (%d,%d)." % [n, cam_id, pos.x, pos.y]))
				if not found:
					errs.append(_e("E_UNKNOWN_CAMERA", p + ".camera", "Step %d: unknown camera '%s'." % [n, str(cam_id).left(30)]))
			"exit":
				if pos != mission.grid.exit_cell:
					errs.append(_e("E_NOT_ON_EXIT", p, "Step %d: exit requires standing on the exit (%d,%d); you are at (%d,%d)." % [n, mission.grid.exit_cell.x, mission.grid.exit_cell.y, pos.x, pos.y]))
				elif not acquired:
					errs.append(_e("E_EXIT_NO_TARGET", p, "Step %d: exit before the target is acquired." % n))
				exited = true
	if not exited and errs.is_empty():
		errs.append(_e("E_PLAN_NO_EXIT", "actions", "Plan has no termination: it must end with 'exit'."))
	return errs

## Errors other than "not finished yet": the partial plan is legal so far.
static func hard_errors(mission, plan) -> Array:
	return validate_detailed(mission, plan).filter(func(e): return not UNFINISHED.has(e["code"]))
