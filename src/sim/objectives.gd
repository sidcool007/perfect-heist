## ObjectiveEvaluator: the three-star model (GDD §13). Dimensions are kept separate and a speed bonus can never
## compensate for failing the primary objective.
##   1 star  : extracted with the target.
##   2 stars : ... and never seen by any guard or camera ("unseen").
##   3 stars : ... unseen AND within the mission's par_ticks.
## Any valid approach (door choice, camera panel vs timing, noisemaker or not) is eligible for every star.
extends RefCounted

static func evaluate(mission, result: Dictionary) -> Dictionary:
	var out := {"stars": 0, "completed": false, "unseen": false, "within_par": false, "par": int(mission.data.get("par_ticks", 0))}
	if not result.get("valid", false) or result.get("outcome", "") != "success":
		return out
	out["completed"] = true
	var seen := false
	for e in result["events"]:
		if e["type"] == "sighted":
			seen = true
	out["unseen"] = not seen
	out["within_par"] = out["par"] > 0 and int(result["ticks"]) <= out["par"]
	out["stars"] = 1 + (1 if out["unseen"] else 0) + (1 if out["unseen"] and out["within_par"] else 0)
	return out
