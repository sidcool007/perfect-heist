## Mission: data loaded from external JSON. No mission logic lives in scene/UI code.
extends RefCounted

const MapGrid = preload("res://src/sim/map_grid.gd")
const Guard = preload("res://src/sim/guard.gd")
const Camera = preload("res://src/sim/camera.gd")
const MissionSchema = preload("res://src/sim/mission_schema.gd")

var data: Dictionary
var id: String
var grid
var suspicion_threshold := 3
var close_range := 2      # Manhattan distance at or below which suspicion builds twice as fast
var max_ticks := 150
var acquire_ticks := 2
var noise_radius := 8     # guards within this Manhattan distance of a thrown noisemaker go to investigate it
var throw_range := 6      # max Manhattan distance the player can throw
var noisemakers := 0

## Errors from the most recent load_file/parse call: [{code, path, message}] (empty on success).
static var last_errors: Array = []

## Strict entry point for ALL external data (files, generated missions): validates the schema first and only then builds
## objects. Returns {"ok", "mission", "errors"}. Never asserts or crashes on malformed input.
static func parse(data: Variant) -> Dictionary:
	var errs := MissionSchema.validate(data)
	if not errs.is_empty():
		last_errors = errs
		return {"ok": false, "mission": null, "errors": errs}
	var m = from_dict(data)
	# patrols / cameras must also construct (they can only fail on data the schema should already have rejected)
	if m.make_guards().size() != data.get("guards", []).size() or m.make_cameras().size() != data.get("cameras", []).size():
		errs = [{"code": "E_ENTITY_BUILD", "path": "guards", "message": "A guard or camera could not be built from this data."}]
		last_errors = errs
		return {"ok": false, "mission": null, "errors": errs}
	last_errors = []
	return {"ok": true, "mission": m, "errors": []}

## Loads and validates a mission file. Returns the Mission, or null (see last_errors) - never crashes.
static func load_file(path: String):
	if not FileAccess.file_exists(path):
		last_errors = [{"code": "E_FILE_MISSING", "path": path, "message": "Mission file not found."}]
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		last_errors = [{"code": "E_FILE_READ", "path": path, "message": "Mission file could not be opened."}]
		return null
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(text) != OK:
		last_errors = [{"code": "E_JSON", "path": path, "message": "Mission file is not valid JSON (line %d)." % j.get_error_line()}]
		return null
	var res := parse(j.data)
	return res["mission"]

## TRUSTED builder: assumes `d` already passed MissionSchema (or is a hand-built micro-scenario in a unit test).
## Do not feed it external data; use parse()/load_file().
static func from_dict(d: Dictionary):
	var m = load("res://src/sim/mission.gd").new()
	m.data = d
	m.id = d["id"]
	m.grid = MapGrid.from_rows(d["map"])
	var rules: Dictionary = d.get("rules", {})
	m.suspicion_threshold = int(rules.get("suspicion_threshold", 3))
	m.close_range = int(rules.get("close_range", 2))
	m.max_ticks = int(rules.get("max_ticks", 150))
	m.acquire_ticks = int(rules.get("acquire_ticks", 2))
	m.noise_radius = int(rules.get("noise_radius", 8))
	m.throw_range = int(rules.get("throw_range", 6))
	m.noisemakers = int(d.get("equipment", {}).get("noisemaker", 0))
	return m

func make_guards() -> Array:
	var out := []
	for gd in data.get("guards", []):
		var g = Guard.create(grid, gd)
		if g != null:
			out.append(g)
	return out

func make_cameras() -> Array:
	var out := []
	for cd in data.get("cameras", []):
		var c = Camera.create(cd)
		if c != null:
			out.append(c)
	return out

## Copy of this mission with equipment removed (used to prove an approach exists without it).
func without_equipment():
	var d: Dictionary = data.duplicate(true)
	d["equipment"] = {}
	return load("res://src/sim/mission.gd").from_dict(d)
