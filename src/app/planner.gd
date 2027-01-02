## Planner: UI-independent plan-building controller. UI events call this; it validates before accepting anything,
## so the UI can never put an illegal action into the plan (GDD §21: no unvalidated UI mutation).
extends RefCounted
const Strings = preload("res://src/app/strings.gd")

const Plan = preload("res://src/sim/plan.gd")
const PlanValidator = preload("res://src/sim/plan_validator.gd")
const Executor = preload("res://src/sim/executor.gd")
const MissionSchema = preload("res://src/sim/mission_schema.gd")
const Pathfinding = preload("res://src/sim/pathfinding.gd")
const Simulation = preload("res://src/sim/simulation.gd")

var mission
var actions: Array = []
var intel_left := 0
var revealed := {}   # item id -> true
var redo_stack: Array = []   # actions removed by undo(), newest last; any new edit clears it


func _init(m) -> void:
	mission = m
	intel_left = int(m.data.get("intel", {}).get("points", 0))

## Try to append; returns "" on success, otherwise a human-readable reason (plan unchanged).
func try_append(action: Dictionary) -> String:
	var candidate := actions.duplicate(true)
	candidate.append(action)
	var errs := PlanValidator.hard_errors(mission, Plan.from_variant(candidate))
	if not errs.is_empty():
		return errs[0]["message"]
	actions.append(action)
	redo_stack.clear()   # a new edit forks history: the undone future is gone
	return ""

func try_move_to(cell: Vector2i) -> String:
	return try_append({"type": "move_to", "cell": [cell.x, cell.y]})

## What a tap on `cell` WOULD do, without changing the plan: {"path": [cells the player would walk], "error": "" or why not}.
func preview_move(cell: Vector2i) -> Dictionary:
	var candidate := actions.duplicate(true)
	candidate.append({"type": "move_to", "cell": [cell.x, cell.y]})
	var errs := PlanValidator.hard_errors(mission, Plan.from_variant(candidate))
	if not errs.is_empty():
		return {"path": [], "error": errs[0]["message"]}
	var path = Pathfinding.path(mission.grid, virtual_pos(), cell, has_key())
	return {"path": path if path != null else [], "error": "" if path != null else Strings.t("plan.no_route_there")}

func undo() -> void:
	if not actions.is_empty():
		redo_stack.append(actions.pop_back())

func can_undo() -> bool:
	return not actions.is_empty()

func can_redo() -> bool:
	return not redo_stack.is_empty()

## Re-apply the most recently undone action. It is validated like any new action; returns "" on success, else the reason.
func redo() -> String:
	if redo_stack.is_empty():
		return Strings.t("plan.nothing_to_redo")
	var a: Dictionary = redo_stack[redo_stack.size() - 1]
	var candidate := actions.duplicate(true)
	candidate.append(a)
	var errs := PlanValidator.hard_errors(mission, Plan.from_variant(candidate))
	if not errs.is_empty():
		return errs[0]["message"]
	actions.append(a)
	redo_stack.pop_back()
	return ""

func clear() -> void:
	actions.clear()
	redo_stack.clear()

## Actions that make sense at the cell the player will be standing on after the plan so far, for the contextual dock row.
## [{id, label, icon, action}]. Only legal, useful actions are offered (the validator still has the final say).
func available_actions() -> Array:
	var out: Array = []
	var pos := virtual_pos()
	var tile: String = mission.grid.tile(pos)
	var has_acq := false
	var has_exit := false
	var disabled_cams := {}
	for a in actions:
		match str(a.get("type", "")):
			"acquire": has_acq = true
			"exit": has_exit = true
			"disable": disabled_cams[str(a.get("camera", ""))] = true
	if tile == "K" and not has_key():
		out.append({"id": "pickup", "label": Strings.t("plan.keycard"), "icon": "key", "action": {"type": "pickup"}})
	if tile == "T" and not has_acq:
		out.append({"id": "acquire", "label": Strings.t("plan.take_target"), "icon": "gem", "action": {"type": "acquire"}})
	for cd in mission.data.get("cameras", []):
		if MissionSchema.panel_cells(cd).has(pos) and not disabled_cams.has(str(cd["id"])):
			out.append({"id": "disable_" + str(cd["id"]), "label": Strings.t("plan.disable_s") % str(cd["id"]).to_upper(), "icon": "camera", "action": {"type": "disable", "camera": str(cd["id"])}})
	if tile == "X" and not has_exit:
		out.append({"id": "exit", "label": Strings.t("plan.exit"), "icon": "exit", "action": {"type": "exit"}})
	return out

## Ticks the plan so far will take (one per primitive step), and the tick at which each action starts.
func estimate_ticks() -> int:
	if actions.is_empty():
		return 0
	return Plan.from_variant(actions).compile(mission).size()

func action_start_ticks() -> Array:
	var out: Array = []
	for i in actions.size():
		out.append(Plan.from_variant(actions.slice(0, i)).compile(mission).size() if i > 0 else 0)
	return out

## Remove one step. Later steps may depend on it (position, key), so the shortened plan is re-validated and the removal is
## refused (plan unchanged) if it would leave an illegal step. Returns "" on success.
func try_remove(index: int) -> String:
	if index < 0 or index >= actions.size():
		return Strings.t("plan.no_such_step")
	var candidate := actions.duplicate(true)
	candidate.remove_at(index)
	if not PlanValidator.hard_errors(mission, Plan.from_variant(candidate)).is_empty():
		return Strings.t("plan.later_steps_depend_on")
	actions = candidate
	redo_stack.clear()
	return ""

## Draft persistence (a phone app can be killed in the background at any time).
func to_draft() -> Dictionary:
	return {"actions": actions.duplicate(true), "revealed": revealed.keys(), "intel_left": intel_left}

## Structured problems with a saved draft: [{code, path, message}] ([] = safe to restore). Total over malformed input: the
## draft is untrusted (it came from disk), so shape is checked BEFORE any field is indexed, then every step is validated
## against the current mission rules.
func draft_errors(d: Variant) -> Array:
	var errs: Array = []
	if not (d is Dictionary):
		return [{"code": "E_DRAFT_TYPE", "path": "", "message": Strings.t("plan.the_saved_plan_is")}]
	var acts: Variant = d.get("actions")
	if not (acts is Array):
		return [{"code": "E_DRAFT_TYPE", "path": "actions", "message": Strings.t("plan.the_saved_plan_has")}]
	if acts.size() > PlanValidator.MAX_ACTIONS:
		return [{"code": "E_PLAN_TOO_LONG", "path": "actions", "message": Strings.t("plan.the_saved_plan_is2")}]
	for i in acts.size():
		if not (acts[i] is Dictionary):
			return [{"code": "E_ACTION_TYPE", "path": "actions[%d]" % i, "message": Strings.t("plan.the_saved_plan_contains")}]
	var rev: Variant = d.get("revealed", [])
	if not (rev is Array):
		errs.append({"code": "E_DRAFT_TYPE", "path": "revealed", "message": Strings.t("plan.the_saved_intelligence_list")})
	else:
		for i in rev.size():
			if not (rev[i] is String) or _item(rev[i]) == null:
				errs.append({"code": "E_DRAFT_INTEL", "path": "revealed[%d]" % i, "message": Strings.t("plan.the_saved_plan_refers")})
	if d.has("intel_left") and MissionSchema.as_int(d["intel_left"]) == null:
		errs.append({"code": "E_DRAFT_TYPE", "path": "intel_left", "message": Strings.t("plan.the_saved_intelligence_budget")})
	errs.append_array(PlanValidator.hard_errors(mission, Plan.from_variant(acts)))
	return errs

## Restores a draft only if it is fully valid under the CURRENT mission data; otherwise leaves the planner untouched.
func restore_draft(d: Variant) -> bool:
	if not draft_errors(d).is_empty():
		return false
	actions = d["actions"].duplicate(true)
	revealed = {}
	for id in d.get("revealed", []):
		revealed[str(id)] = true
	var spent := 0
	for id in revealed:
		spent += int(_item(id)["cost"])
	intel_left = maxi(0, int(mission.data.get("intel", {}).get("points", 0)) - spent)
	return true

func is_complete() -> bool:
	return PlanValidator.validate_detailed(mission, Plan.from_variant(actions)).is_empty()

func completion_hint() -> String:
	var errs := PlanValidator.validate_detailed(mission, Plan.from_variant(actions))
	return "" if errs.is_empty() else errs[0]["message"]

## Where the player stands (and whether holding the key) after the plan so far.
func virtual_pos() -> Vector2i:
	var pos: Vector2i = mission.grid.entry
	for a in actions:
		if a is Dictionary and a.get("type") == "move_to":
			var c: Vector2i = Plan.cell_of(a)
			if c != Vector2i(-1, -1):
				pos = c
	return pos

func has_key() -> bool:
	for a in actions:
		if a is Dictionary and a.get("type") == "pickup":
			return true
	return false

## What the plan built SO FAR would do, using the authoritative engine (so it can never disagree with EXECUTE).
## status: "empty" | "invalid" | "clear" (unseen so far) | "seen" (spotted but not caught) | "caught" | "done" (complete and successful)
## Other keys: tick, who, cell (where it breaks), steps, stars, par. Never reveals anything the player could not learn by pressing EXECUTE.
func projection() -> Dictionary:
	if actions.is_empty():
		return {"status": "empty"}
	var plan = Plan.from_array(actions)
	if not PlanValidator.hard_errors(mission, plan).is_empty():
		return {"status": "invalid"}
	if is_complete():
		var r := run()
		if r["valid"]:
			if r["outcome"] == "success":
				return {"status": "done", "ticks": int(r["ticks"]), "steps": int(r["ticks"]), "stars": int(r["rating"]["stars"]), "par": int(r["rating"]["par"])}
			var cs: Dictionary = r["cause"]
			if cs.get("reason", "") in ["detected", "contact"]:
				return {"status": "caught", "tick": int(cs["tick"]), "who": str(cs.get("guard", "")), "cell": cs.get("player_pos", Vector2i(-1, -1)), "ticks": int(r["ticks"])}
			return {"status": "invalid"}
	var sim = Simulation.new(mission)
	for prim in plan.compile(mission):
		sim.step(prim)
		if sim.done:
			break
	var seen: Dictionary = {}
	for e in sim.events:
		if e["type"] in ["detected", "contact"]:
			var at: Variant = e.get("player_pos", sim.cause.get("player_pos", Vector2i(-1, -1)))
			return {"status": "caught", "tick": int(e["tick"]), "who": str(e.get("guard", "")), "cell": at, "ticks": sim.tick}
		if e["type"] == "sighted" and seen.is_empty():
			seen = {"status": "seen", "tick": int(e["tick"]), "who": str(e.get("guard", "")), "cell": e.get("player_pos", Vector2i(-1, -1)), "ticks": sim.tick}
	if not seen.is_empty():
		return seen
	return {"status": "clear", "steps": sim.tick, "ticks": sim.tick}

## The cells the player will actually walk (shortest paths the engine uses), starting at the entry: for drawing the route.
## Waypoints (the tapped cells) are returned separately so the board can mark them.
func route() -> Dictionary:
	var pos: Vector2i = mission.grid.entry
	var key := false
	var cells: Array = [pos]
	var nodes: Array = []
	for a in actions:
		match str(a.get("type", "")):
			"move_to":
				var to := Vector2i(int(a["cell"][0]), int(a["cell"][1]))
				var path = Pathfinding.path(mission.grid, pos, to, key)
				if path != null:
					cells.append_array(path)
					pos = to
					nodes.append(to)
			"pickup":
				key = true
	return {"cells": cells, "nodes": nodes}

func run() -> Dictionary:
	return Executor.run(mission, Plan.from_array(actions))

## Human-readable one-line description of an action, for the plan list.
static func describe(a: Dictionary) -> String:
	match a["type"]:
		"move_to": return Strings.t("plan.move_to_d_d") % [a["cell"][0], a["cell"][1]]
		"wait": return Strings.n("plan.wait", int(a["ticks"]))
		"acquire": return Strings.t("plan.take_the_target")
		"pickup": return Strings.t("plan.pick_up_keycard")
		"disable": return Strings.t("plan.disable_camera_s") % a["camera"]
		"throw": return Strings.t("plan.throw_noisemaker_at_d") % [a["cell"][0], a["cell"][1]]
		"exit": return Strings.t("plan.exit2")
	return str(a)

# ---------- intelligence (GDD §9) ----------
## Intel gates only what the PLANNER shows. The simulation always uses the true rules, and playback shows everything.
## Every hidden fact is discoverable (each item names a target and a cost); items the budget cannot afford stay "unknown".
func intel_items() -> Array:
	return mission.data.get("intel", {}).get("items", [])

func has_intel() -> bool:
	return not intel_items().is_empty()

func _item(id: String) -> Variant:
	for it in intel_items():
		if it["id"] == id:
			return it
	return null

## "" on success, otherwise why not (no points are spent on failure).
func try_reveal(item_id: String) -> String:
	var it: Variant = _item(item_id)
	if it == null:
		return Strings.t("plan.unknown_intelligence_item")
	if revealed.has(item_id):
		return Strings.t("plan.already_investigated")
	if int(it["cost"]) > intel_left:
		return Strings.t("plan.not_enough_intelligence_points") % [it["cost"], intel_left]
	intel_left -= int(it["cost"])
	revealed[item_id] = true
	return ""

## True if the planner may show this watcher's patrol / sweep. Watchers with no intel item are always known.
func is_known(watcher_id: String) -> bool:
	var governed := false
	for it in intel_items():
		if it["target"] == watcher_id:
			governed = true
			if revealed.has(it["id"]):
				return true
	return not governed

## Planning-phase view of a Preview snapshot: unknown watchers show only their tick-0 position, flagged unknown.
func filter_view(snap: Dictionary) -> Dictionary:
	var out := snap.duplicate(true)
	for key in ["guards", "cameras"]:
		var keep := []
		for w in out[key]:
			var known := is_known(w["id"])
			w["known"] = known
			if known or int(out["tick"]) == 0:
				keep.append(w)
		out[key] = keep
	return out
