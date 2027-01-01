## Optional mastery challenges. Evaluated from the PLAN and the authoritative result; they never change stars, ratings or
## progression and are recorded independently (spec 4.5). A challenge is only ever completed by a SUCCESSFUL extraction.
extends RefCounted

## Returns {challenge_id: bool} for every challenge the mission declares.
static func evaluate(mission, actions: Array, result: Dictionary) -> Dictionary:
	var out := {}
	var success: bool = result.get("outcome", "") == "success"
	for c in mission.data.get("challenges", []):
		out[str(c["id"])] = success and _met(c, actions, result)
	return out

static func _count(actions: Array, type: String) -> int:
	var n := 0
	for a in actions:
		if str(a.get("type", "")) == type:
			n += 1
	return n

static func _met(c: Dictionary, actions: Array, result: Dictionary) -> bool:
	match str(c["type"]):
		"no_camera_disabled": return _count(actions, "disable") == 0
		"no_noisemaker": return _count(actions, "throw") == 0
		"no_waiting": return _count(actions, "wait") == 0
		"max_actions": return actions.size() <= int(c["param"])
		"avoid_cells":
			var banned := {}
			for cell in c["param"]:
				banned[Vector2i(int(cell[0]), int(cell[1]))] = true
			for snap in result.get("trace", []):
				if banned.has(snap.get("player", Vector2i(-1, -1))):
					return false
			return true
	return false
