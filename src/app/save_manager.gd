## SaveManager: versioned local progress + settings + plan drafts.
##
## Safety rules (each has a regression test):
##  * The last known-good save can never be destroyed by a failed write: new data goes to a temp file, is read back and
##    verified, and only then renamed over the primary. The primary is NEVER deleted as a rename fallback.
##  * The backup (.bak) only ever receives a primary that passed FULL validation, and the copy is itself verified.
##  * Every filesystem return code is checked; failures set `last_error` and leave `dirty` true so the UI can warn and retry.
##  * Saves written by a NEWER version are never modified (byte-for-byte preserved): the manager goes read-only for that file.
##  * Older supported versions are upgraded by explicit migration functions.
##  * Each section (missions, drafts, settings) is validated independently; one bad section does not discard the others.
extends RefCounted

const FS = preload("res://src/app/fs.gd")
const VERSION := 2

var path: String
var fs
var data := {}
var dirty := false
var last_result := {"ok": true, "stage": "none", "message": ""}   # structured outcome of the latest save(): {ok, stage, message}
var last_error := {}            # {} when healthy, else {"code", "message"} (player-readable)
var locked_future := false      # file written by a newer game version: never overwritten
var load_issues: Array = []     # [{code, path, message}] found while loading (sections dropped, etc.)
var recovered_from := ""        # "", "backup", "fresh", "future_locked"

func _init(p := "user://perfect_heist_save.json", filesystem = null) -> void:
	path = p
	fs = filesystem if filesystem != null else FS.new()
	data = fresh()

static func fresh() -> Dictionary:
	return {"version": VERSION, "missions": {}, "drafts": {}, "settings": default_settings()}

static func default_settings() -> Dictionary:
	return {"ui_scale": 1.0, "speed": 2.0, "sound": true, "music": true, "tutorial": true, "reduce_motion": false,
		"volume": 0.8, "vision_cones": true, "guard_paths": false, "tick_labels": false, "high_contrast": false, "marker_labels": false, "haptics": true}
const BOOL_SETTINGS := ["vision_cones", "guard_paths", "tick_labels", "high_contrast", "marker_labels", "haptics"]

# ---------- pure validation / migration (no I/O) ----------
static func _is_int(v: Variant) -> bool:
	return (v is int) or (v is float and v == floorf(v) and absf(v) < 1.0e9)

static func _issue(code: String, p: String, msg: String) -> Dictionary:
	return {"code": code, "path": p, "message": msg}

## Parse text without printing engine errors. Returns the value, or null when it is not valid JSON.
static func parse_text(text: Variant) -> Variant:
	if not (text is String):
		return null
	var j := JSON.new()
	if j.parse(text) != OK:
		return null
	return j.data

## Inspect a parsed save. Returns {"status": "invalid"|"future"|"ok", "data": sanitized Dictionary, "issues": Array, "version": int}.
## "ok" data is always safe to use; sections that failed validation are dropped individually and listed in issues.
static func inspect(parsed: Variant) -> Dictionary:
	var out := {"status": "invalid", "data": fresh(), "issues": [], "version": 0}
	if not (parsed is Dictionary):
		out["issues"].append(_issue("E_SAVE_NOT_OBJECT", "", "The save file is not a JSON object."))
		return out
	if not parsed.has("version") or not _is_int(parsed["version"]):
		out["issues"].append(_issue("E_SAVE_NO_VERSION", "version", "The save file has no valid version number."))
		return out
	var v := int(parsed["version"])
	out["version"] = v
	if v > VERSION:
		out["status"] = "future"
		out["issues"].append(_issue("E_SAVE_FUTURE", "version", "This save was written by a newer version of the game."))
		return out
	if v < 1:
		out["issues"].append(_issue("E_SAVE_BAD_VERSION", "version", "Unsupported save version %d." % v))
		return out
	var d: Dictionary = parsed.duplicate(true)
	while v < VERSION:   # explicit, ordered migrations
		d = _migrate_step(d, v)
		v += 1
	var res := fresh()
	var m := _clean_missions(d.get("missions", {}))
	var dr := _clean_drafts(d.get("drafts", {}))
	var st := _clean_settings(d.get("settings", {}))
	res["missions"] = m["value"]
	res["drafts"] = dr["value"]
	res["settings"] = st["value"]
	out["issues"].append_array(m["issues"])
	out["issues"].append_array(dr["issues"])
	out["issues"].append_array(st["issues"])
	out["data"] = res
	out["status"] = "ok"
	return out

static func _migrate_step(d: Dictionary, from_version: int) -> Dictionary:
	match from_version:
		1:   # v1 -> v2: plan drafts were added
			if not d.has("drafts"):
				d["drafts"] = {}
			d["version"] = 2
	return d

static func _clean_missions(raw: Variant) -> Dictionary:
	var out := {}
	var issues := []
	if not (raw is Dictionary):
		return {"value": out, "issues": [_issue("E_SAVE_SECTION_TYPE", "missions", "Mission progress was not an object and was reset.")]}
	for id in raw:
		var e: Variant = raw[id]
		var p := "missions.%s" % id
		if not (id is String) or not (e is Dictionary):
			issues.append(_issue("E_SAVE_ENTRY_TYPE", p, "Progress entry is malformed and was dropped."))
			continue
		if not _is_int(e.get("stars", null)) or not _is_int(e.get("best_ticks", null)) or int(e["stars"]) < 0 or int(e["stars"]) > 3 or int(e["best_ticks"]) < 0:
			issues.append(_issue("E_SAVE_ENTRY_VALUE", p, "Progress entry has out-of-range values and was dropped."))
			continue
		var ch := []
		var rawc: Variant = e.get("challenges", [])
		if rawc is Array:
			for c in rawc:
				if c is String and not ch.has(c):
					ch.append(c)
		elif e.has("challenges"):
			issues.append(_issue("E_SAVE_ENTRY_VALUE", p + ".challenges", "Completed-challenge list was invalid and was reset."))
		out[id] = {"stars": int(e["stars"]), "best_ticks": int(e["best_ticks"]), "challenges": ch}
	return {"value": out, "issues": issues}

static func _clean_drafts(raw: Variant) -> Dictionary:
	var out := {}
	var issues := []
	if not (raw is Dictionary):
		return {"value": out, "issues": [_issue("E_SAVE_SECTION_TYPE", "drafts", "Saved plans were not an object and were reset.")]}
	for id in raw:
		var e: Variant = raw[id]
		var p := "drafts.%s" % id
		if not (id is String) or not (e is Dictionary) or not (e.get("actions") is Array) or e["actions"].size() > 500:
			issues.append(_issue("E_SAVE_ENTRY_TYPE", p, "Saved plan is malformed and was dropped."))
			continue
		var ok := true
		for a in e["actions"]:
			if not (a is Dictionary) or not (a.get("type") is String):
				ok = false
		var rev: Variant = e.get("revealed", [])
		if not ok or not (rev is Array):
			issues.append(_issue("E_SAVE_ENTRY_TYPE", p, "Saved plan has malformed steps and was dropped."))
			continue
		var rev_clean := []
		for r in rev:
			if r is String:
				rev_clean.append(r)
		out[id] = {"actions": e["actions"], "revealed": rev_clean, "intel_left": int(e["intel_left"]) if _is_int(e.get("intel_left", null)) and int(e["intel_left"]) >= 0 else 0}
	return {"value": out, "issues": issues}

static func _clean_settings(raw: Variant) -> Dictionary:
	var out := default_settings()
	var issues := []
	if not (raw is Dictionary):
		return {"value": out, "issues": [_issue("E_SAVE_SECTION_TYPE", "settings", "Settings were not an object and were reset.")]}
	var s: Variant = raw.get("ui_scale", null)
	if s != null:
		if (s is float or s is int) and float(s) >= 0.8 and float(s) <= 1.5:
			out["ui_scale"] = float(s)
		else:
			issues.append(_issue("E_SAVE_SETTING", "settings.ui_scale", "Interface size was invalid and was reset."))
	var sp: Variant = raw.get("speed", null)
	if sp != null:
		if (sp is float or sp is int) and [1.0, 2.0, 4.0].has(float(sp)):
			out["speed"] = float(sp)
		else:
			issues.append(_issue("E_SAVE_SETTING", "settings.speed", "Playback speed was invalid and was reset."))
	var so: Variant = raw.get("sound", null)
	if so != null:
		if so is bool:
			out["sound"] = so
		else:
			issues.append(_issue("E_SAVE_SETTING", "settings.sound", "Sound setting was invalid and was reset."))
	var mu: Variant = raw.get("music", null)
	if mu != null:
		if mu is bool:
			out["music"] = mu
		else:
			issues.append(_issue("E_SAVE_SETTING", "settings.music", "Music setting was invalid and was reset."))
	var tu: Variant = raw.get("tutorial", null)
	if tu != null:
		if tu is bool:
			out["tutorial"] = tu
		else:
			issues.append(_issue("E_SAVE_SETTING", "settings.tutorial", "Tutorial setting was invalid and was reset."))
	for key in BOOL_SETTINGS:   # spec A14: vision cones, guard paths, tick labels, contrast, colour-independent markers, haptics
		var bv: Variant = raw.get(key, null)
		if bv != null:
			if bv is bool:
				out[key] = bv
			else:
				issues.append(_issue("E_SAVE_SETTING", "settings." + key, "Setting '%s' was invalid and was reset." % key))
	var vol: Variant = raw.get("volume", null)
	if vol != null:
		if (vol is float or vol is int) and float(vol) >= 0.0 and float(vol) <= 1.0:
			out["volume"] = float(vol)
		else:
			issues.append(_issue("E_SAVE_SETTING", "settings.volume", "Volume was invalid and was reset."))
	var rm: Variant = raw.get("reduce_motion", null)
	if rm != null:
		if rm is bool:
			out["reduce_motion"] = rm
		else:
			issues.append(_issue("E_SAVE_SETTING", "settings.reduce_motion", "Reduce-motion setting was invalid and was reset."))
	return {"value": out, "issues": issues}

# ---------- load ----------
## Returns "" (clean primary), "backup" (primary unusable, backup used), "fresh" (nothing usable), "future_locked".
func load_data() -> String:
	load_issues = []
	locked_future = false
	last_error = {}
	dirty = false
	var p_text: Variant = fs.read_text(path)
	var p := inspect(parse_text(p_text)) if p_text != null else {"status": "missing", "issues": []}
	if p["status"] == "future":
		return _lock_future(p)
	if p["status"] == "ok":
		data = p["data"]
		load_issues = p["issues"]
		recovered_from = ""
		return ""
	var b_text: Variant = fs.read_text(path + ".bak")
	var b := inspect(parse_text(b_text)) if b_text != null else {"status": "missing", "issues": []}
	if b["status"] == "future":
		return _lock_future(b)
	if b["status"] == "ok":
		data = b["data"]
		load_issues = b["issues"] + p["issues"]
		recovered_from = "backup"
		dirty = true   # the primary needs rewriting from the recovered data
		return "backup"
	data = fresh()
	load_issues = p["issues"] + b["issues"]
	recovered_from = "fresh"
	return "fresh"

func _lock_future(info: Dictionary) -> String:
	locked_future = true
	data = fresh()
	load_issues = info["issues"]
	recovered_from = "future_locked"
	last_error = {"code": "E_SAVE_FUTURE_LOCKED", "message": "Your save was made by a newer version of the game. Progress will not be saved until you update."}
	return "future_locked"

# ---------- save ----------
const STAGES := {"E_SAVE_WRITE": "write_temp", "E_SAVE_VERIFY": "verify", "E_SAVE_RENAME": "commit", "E_SAVE_FUTURE_LOCKED": "locked", "E_SAVE_INVALID": "validate"}

func _fail(code: String, msg: String) -> bool:
	last_error = {"code": code, "message": msg}
	last_result = {"ok": false, "stage": STAGES.get(code, "unknown"), "message": msg}
	dirty = true
	return false

## Atomic, verified save. Returns true only when the new data is committed AND read back identically.
func save() -> bool:
	if locked_future:
		last_error = {"code": "E_SAVE_FUTURE_LOCKED", "message": "Your save was made by a newer version of the game. Progress will not be saved until you update."}
		last_result = {"ok": false, "stage": "locked", "message": last_error["message"]}
		return false
	var text := JSON.stringify(data, " ")
	# 0. never write what we could not read back: serialise -> parse -> validate BEFORE touching the disk
	var parsed: Variant = JSON.parse_string(text)
	var chk: Dictionary = inspect(parsed) if parsed is Dictionary else {"status": "bad", "issues": []}
	if chk["status"] != "ok" or not chk["issues"].is_empty():   # any issue means a reload would silently change the data
		return _fail("E_SAVE_INVALID", "Your progress could not be prepared for saving. Nothing was written; please retry.")
	var tmp := path + ".tmp"
	# 1. write the new data beside the primary and verify it byte-for-byte
	var e: int = fs.write_text(tmp, text)
	if e != OK:
		fs.remove(tmp)
		return _fail("E_SAVE_WRITE", "Could not write your progress (error %d). Free some storage space and retry." % e)
	if fs.read_text(tmp) != text:
		fs.remove(tmp)
		return _fail("E_SAVE_VERIFY", "Your progress did not save correctly. Please retry.")
	# 2. rotate the backup, but only from a primary that is FULLY valid and unchanged by sanitising
	if fs.exists(path):
		var cur: Variant = fs.read_text(path)
		var ins := inspect(parse_text(cur))
		if ins["status"] == "ok" and ins["issues"].is_empty():
			var btmp := path + ".bak.tmp"
			var ce: int = fs.copy(path, btmp)
			if ce == OK and fs.read_text(btmp) == cur:
				if fs.rename(btmp, path + ".bak") != OK:
					fs.remove(btmp)   # backup not rotated; the previous backup (if any) is untouched
			else:
				fs.remove(btmp)
		elif ins["status"] == "future":
			fs.remove(tmp)
			locked_future = true
			return _fail("E_SAVE_FUTURE_LOCKED", "A save from a newer game version appeared on disk; it was left untouched.")
		else:
			_quarantine(cur)   # keep an unreadable primary for manual recovery instead of silently overwriting it
	# 3. commit: rename over the primary. On failure the primary is left exactly as it was (never deleted).
	var re: int = fs.rename(tmp, path)
	if re != OK:
		fs.remove(tmp)
		return _fail("E_SAVE_RENAME", "Could not finish saving (error %d). Your previous progress is safe. Please retry." % re)
	if fs.read_text(path) != text:
		return _fail("E_SAVE_VERIFY", "Your progress did not save correctly. Please retry.")
	dirty = false
	last_error = {}
	last_result = {"ok": true, "stage": "done", "message": "Progress saved"}
	return true

func _quarantine(content: Variant) -> void:
	if content is String and not fs.exists(path + ".corrupt"):
		fs.write_text(path + ".corrupt", content)

# ---------- data access ----------
func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	dirty = true

## Keep the best result per mission; never downgrades.
func record(mission_id: String, stars: int, ticks: int) -> void:
	var cur: Dictionary = data["missions"].get(mission_id, {"stars": 0, "best_ticks": 0, "challenges": []})
	cur["stars"] = maxi(int(cur["stars"]), stars)
	if stars > 0 and (int(cur["best_ticks"]) == 0 or ticks < int(cur["best_ticks"])):
		cur["best_ticks"] = ticks
	data["missions"][mission_id] = cur
	dirty = true

## Optional challenges completed for a mission (independent of stars; never gates progress).
func challenges_done(mission_id: String) -> Array:
	return data["missions"].get(mission_id, {}).get("challenges", [])

func record_challenges(mission_id: String, ids: Array) -> void:
	var cur: Dictionary = data["missions"].get(mission_id, {"stars": 0, "best_ticks": 0, "challenges": []})
	var have: Array = cur.get("challenges", [])
	for c in ids:
		if c is String and not have.has(c):
			have.append(c)
			dirty = true
	cur["challenges"] = have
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
	dirty = true

## Unfinished plan per mission, so backgrounding/killing the app never loses work.
func set_draft(mission_id: String, draft: Dictionary) -> void:
	data["drafts"][mission_id] = draft
	dirty = true

func get_draft(mission_id: String) -> Dictionary:
	var d = data["drafts"].get(mission_id, {})
	return d if d is Dictionary else {}

func clear_draft(mission_id: String) -> void:
	if data["drafts"].erase(mission_id):
		dirty = true
