## Planner: UI-independent plan-building controller. UI events call this; it validates before accepting anything,
## so the UI can never put an illegal action into the plan (GDD §21: no unvalidated UI mutation).
extends RefCounted

const Plan = preload("res://src/sim/plan.gd")
const PlanValidator = preload("res://src/sim/plan_validator.gd")
const Executor = preload("res://src/sim/executor.gd")

var mission
var actions: Array = []
var intel_left := 0
var revealed := {}   # item id -> true


func _init(m) -> void:
	mission = m
	intel_left = int(m.data.get("intel", {}).get("points", 0))

## Try to append; returns "" on success, otherwise a human-readable reason (plan unchanged).
func try_append(action: Dictionary) -> String:
	var candidate := actions.duplicate(true)
	candidate.append(action)
	var errs := PlanValidator.validate(mission, Plan.from_array(candidate))
	errs = errs.filter(func(e): return not e.contains("no termination"))
	if not errs.is_empty():
		return errs[0]
	actions.append(action)
	return ""

func try_move_to(cell: Vector2i) -> String:
	return try_append({"type": "move_to", "cell": [cell.x, cell.y]})

func undo() -> void:
	if not actions.is_empty():
		actions.pop_back()

func clear() -> void:
	actions.clear()

## Remove one step. Later steps may depend on it (position, key), so the shortened plan is re-validated and the removal is
## refused (plan unchanged) if it would leave an illegal step. Returns "" on success.
func try_remove(index: int) -> String:
	if index < 0 or index >= actions.size():
		return "No such step."
	var candidate := actions.duplicate(true)
	candidate.remove_at(index)
	var errs := PlanValidator.validate(mission, Plan.from_array(candidate)).filter(func(e): return not e.contains("no termination") and not e.contains("Plan is empty"))
	if not errs.is_empty():
		return "Later steps depend on this one. Undo from the end instead."
	actions = candidate
	return ""

## Draft persistence (a phone app can be killed in the background at any time).
func to_draft() -> Dictionary:
	return {"actions": actions.duplicate(true), "revealed": revealed.keys(), "intel_left": intel_left}

## Restores a draft only if it is still legal under the current mission data; returns true if restored.
func restore_draft(d: Dictionary) -> bool:
	if not (d.get("actions") is Array):
		return false
	var errs := PlanValidator.validate(mission, Plan.from_array(d["actions"])).filter(func(e): return not e.contains("no termination") and not e.contains("Plan is empty"))
	if not errs.is_empty():
		return false
	actions = d["actions"].duplicate(true)
	revealed = {}
	for id in d.get("revealed", []):
		if _item(str(id)) != null:
			revealed[str(id)] = true
	var spent := 0
	for id in revealed:
		spent += int(_item(id)["cost"])
	intel_left = maxi(0, int(mission.data.get("intel", {}).get("points", 0)) - spent)
	return true

func is_complete() -> bool:
	return PlanValidator.validate(mission, Plan.from_array(actions)).is_empty()

func completion_hint() -> String:
	var errs := PlanValidator.validate(mission, Plan.from_array(actions))
	return "" if errs.is_empty() else errs[0]

## Where the player stands (and whether holding the key) after the plan so far.
func virtual_pos() -> Vector2i:
	var pos: Vector2i = mission.grid.entry
	for a in actions:
		if a["type"] == "move_to":
			pos = Plan.cell_of(a)
	return pos

func has_key() -> bool:
	for a in actions:
		if a["type"] == "pickup":
			return true
	return false

func run() -> Dictionary:
	return Executor.run(mission, Plan.from_array(actions))

## Human-readable one-line description of an action, for the plan list.
static func describe(a: Dictionary) -> String:
	match a["type"]:
		"move_to": return "Move to (%d, %d)" % [a["cell"][0], a["cell"][1]]
		"wait": return "Wait %d tick%s" % [a["ticks"], "" if int(a["ticks"]) == 1 else "s"]
		"acquire": return "Take the target"
		"pickup": return "Pick up keycard"
		"disable": return "Disable camera %s" % a["camera"]
		"throw": return "Throw noisemaker at (%d, %d)" % [a["cell"][0], a["cell"][1]]
		"exit": return "Exit"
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
		return "Unknown intelligence item."
	if revealed.has(item_id):
		return "Already investigated."
	if int(it["cost"]) > intel_left:
		return "Not enough intelligence points (need %d, have %d)." % [it["cost"], intel_left]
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
