## SaveManager: versioned local progress + settings. Writes are atomic (temp file then rename) and the previous good save
## is kept as .bak, so an interrupted write or corrupt file never loses progress: load() falls back to the backup.
extends RefCounted

const VERSION := 1

var path: String
var data := {}

func _init(p := "user://perfect_heist_save.json") -> void:
	path = p
	data = _fresh()

static func _fresh() -> Dictionary:
	return {"version": VERSION, "missions": {}, "drafts": {}, "settings": {"ui_scale": 1.0, "speed": 2.0, "sound": true}}

## Returns "" when loaded cleanly, "backup" when recovered from .bak, "fresh" when nothing usable exists.
func load_data() -> String:
	for candidate in [[path, ""], [path + ".bak", "backup"]]:
		var parsed = _read(candidate[0])
		if parsed != null:
			data = _migrate(parsed)
			return candidate[1]
	data = _fresh()
	return "fresh"

func _read(p: String):
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary and parsed.has("version") and parsed.get("missions") is Dictionary:
		return parsed
	return null

## Explicit migrations live here; unknown newer versions are kept readable but never downgraded silently.
func _migrate(d: Dictionary) -> Dictionary:
	var out := _fresh()
	out["version"] = maxi(int(d["version"]), VERSION)
	out["missions"] = d["missions"]
	if d.get("drafts") is Dictionary:
		out["drafts"] = d["drafts"]
	var st = d.get("settings", {})
	if st is Dictionary:
		out["settings"].merge(st, true)
	return out

func save() -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, " "))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp, path)
	return err == OK

## Keep the best result per mission; never downgrades.
func record(mission_id: String, stars: int, ticks: int) -> void:
	var cur: Dictionary = data["missions"].get(mission_id, {"stars": 0, "best_ticks": 0})
	cur["stars"] = maxi(int(cur["stars"]), stars)
	if stars > 0 and (int(cur["best_ticks"]) == 0 or ticks < int(cur["best_ticks"])):
		cur["best_ticks"] = ticks
	data["missions"][mission_id] = cur

func stars(mission_id: String) -> int:
	return int(data["missions"].get(mission_id, {}).get("stars", 0))

func best_ticks(mission_id: String) -> int:
	return int(data["missions"].get(mission_id, {}).get("best_ticks", 0))

## A mission unlocks when the previous one in campaign order has at least one star.
func is_unlocked(order: Array, mission_id: String) -> bool:
	var i := order.find(mission_id)
	return i == 0 or (i > 0 and stars(order[i - 1]) >= 1)

func reset_progress() -> void:
	data["missions"] = {}
	data["drafts"] = {}

## Unfinished plan per mission, so backgrounding/killing the app never loses work.
func set_draft(mission_id: String, draft: Dictionary) -> void:
	data["drafts"][mission_id] = draft

func get_draft(mission_id: String) -> Dictionary:
	var d = data["drafts"].get(mission_id, {})
	return d if d is Dictionary else {}

func clear_draft(mission_id: String) -> void:
	data["drafts"].erase(mission_id)
