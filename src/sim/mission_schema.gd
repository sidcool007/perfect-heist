## MissionSchema: validates raw mission data BEFORE any object is constructed. Pure, total (never asserts, never indexes
## unchecked data) and returns structured errors: [{"code", "path", "message"}]. An empty array means the mission is safe to
## construct and simulate. Unknown fields are rejected so typos cannot silently change a mission.
extends RefCounted

const TILES := "#.SXTDLK"
const MAX_W := 60
const MAX_H := 40

const TOP_KEYS := ["id", "name", "briefing", "hint", "learning_outcome", "difficulty", "map", "guards", "cameras", "rules", "equipment",
	"intel", "par_ticks", "unseen_fastest", "reference_solutions", "known_failures", "alt_bans", "chapter", "skill", "challenges"]
const CHALLENGE_TYPES := ["no_camera_disabled", "no_noisemaker", "max_actions", "no_waiting", "avoid_cells"]
const RULE_KEYS := {"suspicion_threshold": [1, 10], "close_range": [0, 10], "max_ticks": [10, 1000], "acquire_ticks": [1, 10],
	"noise_radius": [0, 30], "throw_range": [0, 30]}
const DIRS4 := [[0, -1], [1, 0], [0, 1], [-1, 0]]

static func _e(code: String, path: String, msg: String) -> Dictionary:
	return {"code": code, "path": path, "message": msg}

## Integer-valued number (JSON gives floats) within sane bounds, else null.
static func as_int(v: Variant) -> Variant:
	if v is bool:
		return null
	if v is int:
		return v if absi(v) <= 1000000 else null
	if v is float and is_finite(v) and v == floorf(v) and absf(v) <= 1000000.0:
		return int(v)
	return null

## [x, y] of two integers -> Vector2i, else null.
static func as_cell(v: Variant) -> Variant:
	if not (v is Array) or v.size() != 2:
		return null
	var x: Variant = as_int(v[0])
	var y: Variant = as_int(v[1])
	if x == null or y == null:
		return null
	return Vector2i(x, y)

static func _check_keys(d: Dictionary, allowed: Array, path: String, errs: Array) -> void:
	for k in d:
		if not (k is String) or not allowed.has(k):
			errs.append(_e("E_FIELD_UNKNOWN", path + ("." if path != "" else "") + str(k), "Unknown field '%s' (check the spelling)." % str(k)))

static func _need_int(d: Dictionary, key: String, lo: int, hi: int, path: String, errs: Array, default_ok := false) -> Variant:
	var p := path + ("." if path != "" else "") + key
	if not d.has(key):
		if not default_ok:
			errs.append(_e("E_FIELD_MISSING", p, "Missing required field '%s'." % key))
		return null
	var v: Variant = as_int(d[key])
	if v == null:
		errs.append(_e("E_FIELD_TYPE", p, "'%s' must be a whole number." % key))
		return null
	if v < lo or v > hi:
		errs.append(_e("E_FIELD_RANGE", p, "'%s' must be between %d and %d." % [key, lo, hi]))
		return null
	return v

static func _need_str(d: Dictionary, key: String, path: String, errs: Array, required := true, max_len := 2000) -> void:
	var p := path + ("." if path != "" else "") + key
	if not d.has(key):
		if required:
			errs.append(_e("E_FIELD_MISSING", p, "Missing required field '%s'." % key))
		return
	if not (d[key] is String) or (required and d[key] == "") or d[key].length() > max_len:
		errs.append(_e("E_FIELD_TYPE", p, "'%s' must be a non-empty text value." % key))

## Optional mastery challenges: [{id, name, description, type, param?}]. They never affect stars or campaign progress.
static func _validate_challenges(v: Variant, errs: Array) -> void:
	if not (v is Array):
		errs.append(_e("E_FIELD_TYPE", "challenges", "'challenges' must be a list."))
		return
	var seen := {}
	for i in v.size():
		var c: Variant = v[i]
		var p := "challenges[%d]" % i
		if not (c is Dictionary):
			errs.append(_e("E_FIELD_TYPE", p, "A challenge must be an object."))
			continue
		_check_keys(c, ["id", "name", "description", "type", "param"], p, errs)
		if not (c.get("id") is String) or c["id"] == "" or seen.has(c["id"]):
			errs.append(_e("E_CHALLENGE_ID", p + ".id", "Each challenge needs a unique non-empty 'id'."))
		else:
			seen[c["id"]] = true
		for k in ["name", "description"]:
			if not (c.get(k) is String) or c[k] == "":
				errs.append(_e("E_FIELD_MISSING", p + "." + k, "Challenge '%s' is required." % k))
		if not (c.get("type") is String) or not CHALLENGE_TYPES.has(c["type"]):
			errs.append(_e("E_CHALLENGE_TYPE", p + ".type", "Unknown challenge type (allowed: %s)." % ", ".join(CHALLENGE_TYPES)))
		elif c["type"] == "max_actions" and (not _is_intlike(c.get("param")) or int(c["param"]) < 1):
			errs.append(_e("E_CHALLENGE_PARAM", p + ".param", "'max_actions' needs a whole-number 'param' of at least 1."))
		elif c["type"] == "avoid_cells" and (not (c.get("param") is Array) or c["param"].is_empty()):
			errs.append(_e("E_CHALLENGE_PARAM", p + ".param", "'avoid_cells' needs a non-empty list of [x, y] cells."))

static func _is_intlike(v: Variant) -> bool:
	return (v is int) or (v is float and v == floorf(v))

static func validate(d: Variant) -> Array:
	var errs: Array = []
	if not (d is Dictionary):
		return [_e("E_ROOT_TYPE", "", "The mission file must contain a JSON object.")]
	_check_keys(d, TOP_KEYS, "", errs)
	# --- id
	if not (d.get("id") is String) or d["id"] == "":
		errs.append(_e("E_FIELD_MISSING", "id", "Missing required text field 'id'."))
	else:
		var re := RegEx.new()
		re.compile("^[a-z0-9_]{1,40}$")
		if re.search(d["id"]) == null:
			errs.append(_e("E_ID_FORMAT", "id", "'id' may only use lowercase letters, digits and underscores (max 40)."))
	for k in ["name", "briefing", "hint", "learning_outcome"]:
		_need_str(d, k, "", errs, k == "name" or k == "briefing")
	if d.has("difficulty"):
		_need_int(d, "difficulty", 1, 5, "", errs)
	if d.has("chapter"):
		_need_int(d, "chapter", 1, 3, "", errs)
	if d.has("skill"):
		_need_str(d, "skill", "", errs, false)
	if d.has("challenges"):
		_validate_challenges(d["challenges"], errs)
	# --- map
	var grid: Variant = _validate_map(d, errs)
	var ids := {}
	# --- rules
	var rules: Variant = d.get("rules", {})
	if not (rules is Dictionary):
		errs.append(_e("E_FIELD_TYPE", "rules", "'rules' must be an object."))
	else:
		_check_keys(rules, RULE_KEYS.keys(), "rules", errs)
		for k in RULE_KEYS:
			if rules.has(k):
				_need_int(rules, k, RULE_KEYS[k][0], RULE_KEYS[k][1], "rules", errs)
	# --- guards / cameras (need a valid map to check coordinates)
	var guards: Variant = d.get("guards", [])
	if not (guards is Array):
		errs.append(_e("E_FIELD_TYPE", "guards", "'guards' must be a list."))
	elif guards.size() > 12:
		errs.append(_e("E_FIELD_RANGE", "guards", "At most 12 guards."))
	else:
		for i in guards.size():
			_validate_guard(guards[i], "guards[%d]" % i, grid, ids, errs)
	var cams: Variant = d.get("cameras", [])
	if not (cams is Array):
		errs.append(_e("E_FIELD_TYPE", "cameras", "'cameras' must be a list."))
	elif cams.size() > 12:
		errs.append(_e("E_FIELD_RANGE", "cameras", "At most 12 cameras."))
	else:
		for i in cams.size():
			_validate_camera(cams[i], "cameras[%d]" % i, grid, ids, errs)
	# --- equipment
	var eq: Variant = d.get("equipment", {})
	if not (eq is Dictionary):
		errs.append(_e("E_FIELD_TYPE", "equipment", "'equipment' must be an object."))
	else:
		_check_keys(eq, ["noisemaker"], "equipment", errs)
		if eq.has("noisemaker"):
			_need_int(eq, "noisemaker", 0, 9, "equipment", errs)
	# --- intel
	_validate_intel(d.get("intel", {}), ids, errs)
	# --- optional numeric metadata
	for k in ["par_ticks", "unseen_fastest"]:
		if d.has(k):
			_need_int(d, k, 0, 1000, "", errs)
	# --- authored test data: shape only (content is verified by running it)
	_validate_authored(d, errs)
	# --- cross checks that need a valid grid
	if grid != null and errs.is_empty():
		_cross_check(d, grid, errs)
	return errs

static func _validate_map(d: Dictionary, errs: Array) -> Variant:
	var rows: Variant = d.get("map")
	if not (rows is Array):
		errs.append(_e("E_FIELD_MISSING", "map", "Missing required field 'map' (a list of text rows)."))
		return null
	if rows.size() < 3 or rows.size() > MAX_H:
		errs.append(_e("E_MAP_SIZE", "map", "The map needs between 3 and %d rows." % MAX_H))
		return null
	var width := -1
	var ok := true
	for y in rows.size():
		if not (rows[y] is String):
			errs.append(_e("E_MAP_SHAPE", "map[%d]" % y, "Every map row must be text."))
			ok = false
			continue
		var r: String = rows[y]
		if width == -1:
			width = r.length()
		elif r.length() != width:
			errs.append(_e("E_MAP_SHAPE", "map[%d]" % y, "Row %d has a different width than row 0 (the map must be rectangular)." % y))
			ok = false
		for x in r.length():
			if not TILES.contains(r[x]):
				errs.append(_e("E_MAP_CHAR", "map[%d][%d]" % [y, x], "Unsupported tile '%s'. Allowed: %s" % [r[x], TILES]))
				ok = false
	if width < 3 or width > MAX_W:
		errs.append(_e("E_MAP_SIZE", "map", "The map needs between 3 and %d columns." % MAX_W))
		ok = false
	if not ok:
		return null
	var count := {"S": 0, "X": 0, "T": 0, "K": 0, "L": 0}
	for y in rows.size():
		for x in width:
			var c: String = rows[y][x]
			if count.has(c):
				count[c] += 1
	for name_tile in [["S", "entry"], ["X", "exit"], ["T", "target"]]:
		var n: int = count[name_tile[0]]
		if n == 0:
			errs.append(_e("E_TILE_MISSING", "map", "The map has no %s tile '%s'." % [name_tile[1], name_tile[0]]))
		elif n > 1:
			errs.append(_e("E_TILE_DUPLICATE", "map", "The map has %d %s tiles '%s'; exactly one is allowed." % [n, name_tile[1], name_tile[0]]))
	if count["K"] > 1:
		errs.append(_e("E_TILE_DUPLICATE", "map", "At most one keycard tile 'K' is allowed."))
	if count["L"] > 0 and count["K"] == 0:
		errs.append(_e("E_DOOR_NO_KEY", "map", "The map has a locked door 'L' but no keycard tile 'K'."))
	return {"rows": rows, "w": width, "h": rows.size()}

static func _cell_ok(grid: Variant, c: Vector2i, must_walk: bool) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= grid["w"] or c.y >= grid["h"]:
		return false
	return (not must_walk) or grid["rows"][c.y][c.x] != "#"

static func _reg_id(d: Dictionary, path: String, ids: Dictionary, errs: Array) -> void:
	_need_str(d, "id", path, errs, true, 40)
	if d.get("id") is String and d["id"] != "":
		if ids.has(d["id"]):
			errs.append(_e("E_ID_DUPLICATE", path + ".id", "Duplicate id '%s'; guard and camera ids must be unique." % d["id"]))
		ids[d["id"]] = true

static func _validate_guard(g: Variant, path: String, grid: Variant, ids: Dictionary, errs: Array) -> void:
	if not (g is Dictionary):
		errs.append(_e("E_FIELD_TYPE", path, "Each guard must be an object."))
		return
	_check_keys(g, ["id", "vision_range", "patrol"], path, errs)
	_reg_id(g, path, ids, errs)
	if g.has("vision_range"):
		_need_int(g, "vision_range", 0, 20, path, errs)
	var patrol: Variant = g.get("patrol")
	if not (patrol is Array) or patrol.is_empty() or patrol.size() > 40:
		errs.append(_e("E_FIELD_TYPE", path + ".patrol", "'patrol' must be a list of 1-40 [x, y] waypoints."))
		return
	var cells: Array = []
	for i in patrol.size():
		var c: Variant = as_cell(patrol[i])
		if c == null:
			errs.append(_e("E_COORD_TYPE", "%s.patrol[%d]" % [path, i], "Waypoint must be [x, y] whole numbers."))
		elif grid != null and not _cell_ok(grid, c, true):
			errs.append(_e("E_COORD_BOUNDS" if not _cell_ok(grid, c, false) else "E_COORD_BLOCKED", "%s.patrol[%d]" % [path, i], "Waypoint (%d,%d) is outside the map or inside a wall." % [c.x, c.y]))
		else:
			cells.append(c)
	if grid != null and cells.size() == patrol.size():
		for i in cells.size():
			var a: Vector2i = cells[i]
			var b: Vector2i = cells[(i + 1) % cells.size()]
			if not _connected(grid, a, b, true):
				errs.append(_e("E_PATROL_DISCONNECTED", "%s.patrol[%d]" % [path, i], "Guard waypoints (%d,%d) and (%d,%d) are not connected by walkable tiles." % [a.x, a.y, b.x, b.y]))
		# a guard may not start on the player's entry tile (instant contact at tick 0)
		var rows: Array = grid["rows"]
		var e: Variant = _find(rows, "S")
		if e != null and cells[0] == e:
			errs.append(_e("E_GUARD_ON_ENTRY", path + ".patrol[0]", "A guard cannot start on the player's entry tile."))

static func _validate_camera(c: Variant, path: String, grid: Variant, ids: Dictionary, errs: Array) -> void:
	if not (c is Dictionary):
		errs.append(_e("E_FIELD_TYPE", path, "Each camera must be an object."))
		return
	_check_keys(c, ["id", "pos", "facings", "hold", "range", "panel", "panels"], path, errs)
	_reg_id(c, path, ids, errs)
	var pos: Variant = as_cell(c.get("pos"))
	if pos == null:
		errs.append(_e("E_COORD_TYPE", path + ".pos", "Camera 'pos' must be [x, y] whole numbers."))
	elif grid != null and not _cell_ok(grid, pos, false):
		errs.append(_e("E_COORD_BOUNDS", path + ".pos", "Camera position (%d,%d) is outside the map." % [pos.x, pos.y]))
	var f: Variant = c.get("facings")
	if not (f is Array) or f.is_empty() or f.size() > 8:
		errs.append(_e("E_FIELD_TYPE", path + ".facings", "'facings' must be a list of 1-8 directions."))
	else:
		for i in f.size():
			var dv: Variant = as_cell(f[i])
			if dv == null or not DIRS4.has([dv.x, dv.y]):
				errs.append(_e("E_FIELD_RANGE", "%s.facings[%d]" % [path, i], "A facing must be one of [0,-1], [1,0], [0,1], [-1,0]."))
	_need_int(c, "hold", 1, 20, path, errs, true)
	_need_int(c, "range", 1, 20, path, errs, true)
	if c.has("panel") and c.has("panels"):
		errs.append(_e("E_FIELD_UNKNOWN", path + ".panels", "Use either 'panel' or 'panels', not both."))
	var plist: Array = []
	if c.has("panel"):
		plist = [c["panel"]]
	elif c.has("panels"):
		if not (c["panels"] is Array) or c["panels"].is_empty() or c["panels"].size() > 4:
			errs.append(_e("E_FIELD_TYPE", path + ".panels", "'panels' must be a list of 1-4 [x, y] cells."))
		else:
			plist = c["panels"]
	for i in plist.size():
		var key := "%s.panel" % path if c.has("panel") else "%s.panels[%d]" % [path, i]
		var pn: Variant = as_cell(plist[i])
		if pn == null:
			errs.append(_e("E_COORD_TYPE", key, "Camera panel must be [x, y] whole numbers."))
		elif grid != null and not _cell_ok(grid, pn, true):
			errs.append(_e("E_COORD_BLOCKED", key, "Camera panel (%d,%d) must be a walkable tile inside the map." % [pn.x, pn.y]))

## Panel cells declared for a camera definition (either `panel` or `panels`), as Vector2i. Total over malformed data.
static func panel_cells(cd: Variant) -> Array:
	var out: Array = []
	if not (cd is Dictionary):
		return out
	var raw: Array = []
	if cd.get("panels") is Array:
		raw = cd["panels"]
	elif cd.has("panel"):
		raw = [cd["panel"]]
	for pc in raw:
		var c: Variant = as_cell(pc)
		if c != null:
			out.append(c)
	return out

static func _validate_intel(intel: Variant, ids: Dictionary, errs: Array) -> void:
	if not (intel is Dictionary):
		errs.append(_e("E_FIELD_TYPE", "intel", "'intel' must be an object."))
		return
	if intel.is_empty():
		return
	_check_keys(intel, ["points", "items"], "intel", errs)
	_need_int(intel, "points", 0, 20, "intel", errs)
	var items: Variant = intel.get("items")
	if not (items is Array) or items.is_empty() or items.size() > 30:
		errs.append(_e("E_FIELD_TYPE", "intel.items", "'intel.items' must be a list of 1-30 items."))
		return
	var seen := {}
	for i in items.size():
		var it: Variant = items[i]
		var p := "intel.items[%d]" % i
		if not (it is Dictionary):
			errs.append(_e("E_FIELD_TYPE", p, "Each intel item must be an object."))
			continue
		_check_keys(it, ["id", "target", "cost", "label"], p, errs)
		_need_str(it, "id", p, errs, true, 40)
		_need_str(it, "label", p, errs, true, 80)
		_need_int(it, "cost", 1, 20, p, errs)
		if it.get("id") is String:
			if seen.has(it["id"]):
				errs.append(_e("E_ID_DUPLICATE", p + ".id", "Duplicate intel item id '%s'." % it["id"]))
			seen[it["id"]] = true
		if not (it.get("target") is String) or not ids.has(it["target"]):
			errs.append(_e("E_REF_UNKNOWN", p + ".target", "Intel target '%s' is not an existing guard or camera id." % str(it.get("target"))))

static func _validate_authored(d: Dictionary, errs: Array) -> void:
	for key in ["reference_solutions", "known_failures", "alt_bans"]:
		if not d.has(key):
			continue
		var arr: Variant = d[key]
		if not (arr is Array) or arr.size() > 30:
			errs.append(_e("E_FIELD_TYPE", key, "'%s' must be a list (max 30)." % key))
			continue
		for i in arr.size():
			var p := "%s[%d]" % [key, i]
			var e: Variant = arr[i]
			if not (e is Dictionary):
				errs.append(_e("E_FIELD_TYPE", p, "Each entry must be an object."))
				continue
			_need_str(e, "name", p, errs, true, 120)
			if key == "alt_bans":
				if not (e.get("cells") is Array) or (e.get("cells") as Array).size() > 200:
					errs.append(_e("E_FIELD_TYPE", p + ".cells", "'cells' must be a list of [x, y]."))
				else:
					for j in e["cells"].size():
						if as_cell(e["cells"][j]) == null:
							errs.append(_e("E_COORD_TYPE", "%s.cells[%d]" % [p, j], "Banned cell must be [x, y] whole numbers."))
			else:
				if not (e.get("actions") is Array) or (e.get("actions") as Array).size() > 500:
					errs.append(_e("E_FIELD_TYPE", p + ".actions", "'actions' must be a list (max 500)."))
				if key == "known_failures":
					_need_str(e, "expect_reason", p, errs, true, 60)
				else:
					_need_int(e, "ticks", 0, 1000, p, errs)

static func _find(rows: Array, ch: String) -> Variant:
	for y in rows.size():
		var x: int = rows[y].find(ch)
		if x >= 0:
			return Vector2i(x, y)
	return null

static func _connected(grid: Variant, a: Vector2i, b: Vector2i, has_key: bool) -> bool:
	if a == b:
		return true
	var rows: Array = grid["rows"]
	var seen := {a: true}
	var q: Array = [a]
	var head := 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		for dd in DIRS4:
			var n := Vector2i(cur.x + dd[0], cur.y + dd[1])
			if seen.has(n) or not _cell_ok(grid, n, true):
				continue
			if rows[n.y][n.x] == "L" and not has_key:
				continue
			if n == b:
				return true
			seen[n] = true
			q.append(n)
	return false

## Checks that need valid grid + entities: reachability of the objectives and intel/panel/entry consistency.
static func _cross_check(d: Dictionary, grid: Variant, errs: Array) -> void:
	var rows: Array = grid["rows"]
	var s: Variant = _find(rows, "S")
	var t: Variant = _find(rows, "T")
	var x: Variant = _find(rows, "X")
	var k: Variant = _find(rows, "K")
	if s == null or t == null or x == null:
		return
	if not _connected(grid, s, t, true):
		errs.append(_e("E_UNREACHABLE", "map", "The target 'T' cannot be reached from the entry 'S'."))
	if not _connected(grid, t, x, true):
		errs.append(_e("E_UNREACHABLE", "map", "The exit 'X' cannot be reached from the target 'T'."))
	if k != null and rows.any(func(r): return r.contains("L")) and not _connected(grid, s, k, false):
		errs.append(_e("E_UNREACHABLE", "map", "The keycard 'K' cannot be reached without already having it."))
