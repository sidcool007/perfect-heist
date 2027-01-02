## Phase 4 (plan 7.2, 7.3): mission loading, registry/file agreement, campaign graph (reachability, no dead ends, monotone progress),
## copy limits, and duplicate-ID rejection. The registry is read from the real UI source, not duplicated here.
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const Schema = preload("res://src/sim/mission_schema.gd")
const SaveManager = preload("res://src/app/save_manager.gd")
const Main = preload("res://src/ui/main.gd")

var t

func run(runner) -> void:
	t = runner
	print("campaign graph + mission loading (plan 7.2, 7.3)")
	_registry()
	_graph()
	_progress_monotone()
	_copy_limits()
	_load_failures()
	_duplicates()

func _files() -> Array:
	var out := []
	for f in DirAccess.get_files_at("res://missions"):
		if f.ends_with(".json") and not f.begins_with("_"):
			out.append(f.trim_suffix(".json"))
	out.sort()
	return out

func _registry() -> void:
	var reg: Array = Main.MISSIONS.duplicate()
	var files := _files()
	var sorted := reg.duplicate()
	sorted.sort()
	t.check(sorted == files, "registry (%d) and mission files (%d) are the same set: no orphan file, no missing file" % [reg.size(), files.size()])
	var loaded := 0
	var ids := {}
	var chapters := []
	for id in reg:
		var m = Mission.load_file("res://missions/%s.json" % id)
		if m != null:
			loaded += 1
			ids[str(m.data["id"])] = true
			chapters.append(int(m.data["chapter"]))
	t.check(loaded == reg.size() and ids.size() == reg.size(), "every registered mission passes the schema and has a unique id (%d/%d)" % [loaded, reg.size()])
	var contiguous := true
	for i in range(1, chapters.size()):
		contiguous = contiguous and chapters[i] >= chapters[i - 1]
	t.check(contiguous and chapters[0] == 1 and chapters.max() == Main.CHAPTERS.size(), "chapters are contiguous in campaign order and all %d chapters are populated" % Main.CHAPTERS.size())

func _graph() -> void:
	# Unlocking is strictly linear: mission i needs >= 1 star on mission i-1. Prove there is no dead end and no cycle by playing through.
	var order: Array = Main.MISSIONS
	var sm = SaveManager.new("user://campaign_graph_%d.json" % OS.get_process_id())
	sm.load_data()
	var reachable := 0
	var dead_end := ""
	for i in order.size():
		if not sm.is_unlocked(order, order[i]):
			dead_end = order[i]
			break
		reachable += 1
		for j in range(i + 1, order.size()):
			if sm.is_unlocked(order, order[j]):
				dead_end = "%s unlocked early" % order[j]
		sm.record(order[i], 1, 99)
	t.check(reachable == order.size() and dead_end == "", "campaign graph: clearing missions in order unlocks every mission, none earlier than intended (%d/%d, %s)" % [reachable, order.size(), dead_end])
	# a mission id that is not in the registry is never unlocked, and never crashes
	t.check(not sm.is_unlocked(order, "no_such_mission"), "an unknown mission id is never unlocked")
	for s in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(sm.path + s)

func _progress_monotone() -> void:
	var sm = SaveManager.new("user://campaign_mono_%d.json" % OS.get_process_id())
	sm.load_data()
	sm.record("m1_gallery", 2, 40)
	sm.record("m1_gallery", 1, 60)   # a worse replay
	sm.record("m1_gallery", 3, 55)   # more stars but slower
	t.check(sm.stars("m1_gallery") == 3 and sm.best_ticks("m1_gallery") == 40, "replays never lower stars or raise the best time (stars %d, best %d)" % [sm.stars("m1_gallery"), sm.best_ticks("m1_gallery")])
	sm.record_challenges("m1_gallery", ["minimal"])
	sm.record_challenges("m1_gallery", [])
	t.check(sm.challenges_done("m1_gallery") == ["minimal"], "a completed challenge stays completed after a later run that misses it")
	sm.set_setting("sound", false)
	sm.reset_progress()
	t.check(sm.stars("m1_gallery") == 0 and sm.get_draft("m1_gallery").is_empty() and not bool(sm.data["settings"]["sound"]), "reset clears progress and drafts but keeps the player's settings")
	for s in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(sm.path + s)

func _copy_limits() -> void:
	var worst := []
	for id in Main.MISSIONS:
		var d: Dictionary = Mission.load_file("res://missions/%s.json" % id).data
		if str(d["name"]).length() > 30:
			worst.append("%s name %d" % [id, str(d["name"]).length()])
		if str(d.get("skill", "")).length() > 70 or str(d.get("skill", "")).length() < 10:
			worst.append("%s skill %d" % [id, str(d.get("skill", "")).length()])
		for c in d.get("challenges", []):
			if str(c["name"]).length() > 24 or str(c["description"]).length() > 70:
				worst.append("%s challenge %s" % [id, c["id"]])
		for k in ["briefing", "hint", "learning_outcome"]:
			if str(d[k]).length() < 20 or str(d[k]).length() > 400:
				worst.append("%s %s %d" % [id, k, str(d[k]).length()])
	t.check(worst.is_empty(), "mission copy fits the layout limits (name <= 30, skill 10-70, challenge name <= 24, text 20-400 chars) %s" % [worst])

func _load_failures() -> void:
	var r = Mission.load_file("res://missions/does_not_exist.json")
	var e1: Array = Mission.last_errors
	t.check(r == null and not e1.is_empty() and e1[0]["code"] == "E_FILE_MISSING" and e1[0]["path"].ends_with("does_not_exist.json"), "a missing mission file returns null with a coded error carrying the path")
	var p := "user://bad_mission_%d.json" % OS.get_process_id()
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	var r2 = Mission.load_file(p)
	t.check(r2 == null and Mission.last_errors[0]["code"] == "E_JSON", "invalid JSON returns null with E_JSON (%s)" % Mission.last_errors[0]["code"])
	var d: Dictionary = Mission.load_file("res://missions/m1_gallery.json").data.duplicate(true)
	d["map"] = ["####", "#SS#", "#XT#", "####"]   # two starts
	var errs: Array = Schema.validate(d)
	t.check(errs.any(func(x): return x["path"].begins_with("map")), "two player starts are rejected with a map error (%d errors)" % errs.size())
	d = Mission.load_file("res://missions/m1_gallery.json").data.duplicate(true)
	d["map"] = ["#####", "#S.?X", "#####"]   # unknown glyph and ragged row
	errs = Schema.validate(d)
	t.check(not errs.is_empty(), "an unknown tile glyph / ragged map is rejected")
	d = Mission.load_file("res://missions/m1_gallery.json").data.duplicate(true)
	d["challenges"] = [{"id": "a", "name": "A", "description": "d", "type": "no_waiting"}, {"id": "a", "name": "B", "description": "d", "type": "no_waiting"}]
	errs = Schema.validate(d)
	t.check(errs.any(func(x): return x["code"] == "E_CHALLENGE_ID"), "duplicate challenge ids are rejected (E_CHALLENGE_ID)")
	DirAccess.remove_absolute(p)

func _duplicates() -> void:
	var seen := {}
	var dup := []
	for id in _files():
		var d: Dictionary = Mission.load_file("res://missions/%s.json" % id).data
		if seen.has(d["id"]):
			dup.append(d["id"])
		seen[d["id"]] = true
		if d["id"] != id:
			dup.append("%s != file name %s" % [d["id"], id])
	t.check(dup.is_empty(), "no duplicate mission ids and every id equals its file name %s" % [dup])
