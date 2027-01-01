## Authoring aid: per reference solution, counts used by the mastery challenges (actions / waits / throws / disables).
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
func _init() -> void:
	for f in DirAccess.get_files_at("res://missions"):
		if not f.ends_with(".json") or f.begins_with("_"):
			continue
		var m = Mission.load_file("res://missions/" + f)
		var rows := []
		for r in m.data["reference_solutions"]:
			var c := {"n": r["actions"].size(), "wait": 0, "throw": 0, "disable": 0}
			for a in r["actions"]:
				if c.has(str(a["type"])):
					c[str(a["type"])] += 1
			rows.append("%s:%s/%d" % [str(r["name"]).left(18), c, int(r["stars"])])
		print(f, " ", rows)
	quit()
