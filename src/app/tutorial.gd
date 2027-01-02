## Tutorial: first-mission coaching as a PURE function of the plan state (so it cannot drift out of sync with what the player did).
extends RefCounted
const Strings = preload("res://src/app/strings.gd")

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
		return _s(0, Strings.t("tutorial.step1"))
	if not has_move:
		return _s(1, Strings.t("tutorial.step2"))
	if not has_acquire:
		return _s(2, Strings.t("tutorial.step3"))
	if not has_exit:
		return _s(3, Strings.t("tutorial.step4"))
	return _s(4, Strings.t("tutorial.step5"))

static func _s(i: int, text: String) -> Dictionary:
	return {"index": i, "total": TOTAL, "text": "%d/%d  %s" % [i + 1, TOTAL, text]}
