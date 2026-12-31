## Tutorial: first-mission coaching as a PURE function of the plan state (so it cannot drift out of sync with what the player did).
extends RefCounted

const MISSION_ID := "m1_gallery"
const TOTAL := 5

## Returns {"index": 0..4, "total": 5, "text": String} for the next thing to do, or {} when no coaching applies.
static func step(mission_id: String, actions: Array, scrubbed: bool, enabled: bool) -> Dictionary:
	if not enabled or mission_id != MISSION_ID:
		return {}
	var has_move := false
	var has_acquire := false
	var has_exit := false
	for a in actions:
		match str(a.get("type", "")):
			"move_to": has_move = true
			"acquire": has_acquire = true
			"exit": has_exit = true
	if not scrubbed and not has_move:
		return _s(0, "Drag the slider to watch the guard's patrol. The tinted area is what the guard can see.")
	if not has_move:
		return _s(1, "Tap a floor cell to plan a move. Hold to preview the route before you let go.")
	if not has_acquire:
		return _s(2, "Route to the $ target, then press Take target in the toolbar.")
	if not has_exit:
		return _s(3, "Now route to EXIT and press Exit. Stay out of the guard's cone at every tick!")
	return _s(4, "Plan complete. Press EXECUTE and watch it run. Unseen = more stars.")

static func _s(i: int, text: String) -> Dictionary:
	return {"index": i, "total": TOTAL, "text": "%d/%d  %s" % [i + 1, TOTAL, text]}
