## Board: draws a mission map plus a "view" (positions at one tick). Presentation only; reads state, never mutates it.
## Vision overlays come from Vision.visible_cells, the exact function the simulation uses for detection.
extends Control

const Vision = preload("res://src/sim/vision.gd")
const MissionSchema = preload("res://src/sim/mission_schema.gd")

signal cell_clicked(cell: Vector2i)
signal cell_pressed(cell: Vector2i)   # a finger went down on a cell (preview what a tap would do)
signal press_ended()                    # the press became a tap, a drag, a pinch or was released

var mission
var view: Dictionary = {}       # {guards:[{id,pos,facing,suspicion}], cameras:[...], player?:Vector2i, acquired?, has_key?}
var plan_cells: Array = []      # polyline of planned move waypoints
var show_player := false
var threshold := 3
var cell_px := 32.0
var origin := Vector2.ZERO

const C_FLOOR := Color("23262e")
const C_WALL := Color("0c0d11")
const C_GRID := Color("2f333d")
const C_FLOOR_B := Color("272a33")      # second checker tone: gives the floor a subtle tile rhythm
const C_WALL_FACE := Color("1b1e27")    # the lit front face of a wall, drawn when floor lies south of it (depth)
const C_WALL_LIP := Color("3a3f4d")
const C_SHADOW := Color(0, 0, 0, 0.38)
const C_VISION := Color(1.0, 0.76, 0.2, 0.28)
const C_CAMVIS := Color(1.0, 0.35, 0.35, 0.30)
const C_GUARD := Color("ffb347")
const C_CAM := Color("ff6b6b")
const C_PLAYER := Color("5ad1ff")
const C_PLAN := Color("5ad1ff")
const C_TEXT := Color("e8eaf0")

const MIN_ZOOM := 1.0
const MAX_ZOOM := 3.0
const TAP_SLOP := 14.0   # px a finger may wobble and still count as a tap

var prev_view: Dictionary = {}    # previous tick's positions: actors glide from these to `view` while blend < 1
var blend := 1.0                 # 0..1 progress between prev_view and view (1 = snap; reduce-motion keeps it at 1)
var alert_cells: Array = []      # cells to ring in red at a detection/contact moment (set by the replay)
var preview_path: Array = []       # cells a tap would walk (drawn while the finger is down)
var preview_blocked := false      # true if the tap would be refused
var danger_cell := Vector2i(-1, -1)   # where the plan so far would get the player caught (planning-phase projection)
var press_cell := Vector2i(-1, -1)   # cell under a finger that is currently down (instant tap feedback)
var zoom := 1.0                  # 1.0 = whole map fits; > 1 magnifies for precise taps
var pan := Vector2.ZERO          # screen-space offset of the magnified map (always clamped)
var _press_pos := Vector2.ZERO
var _pressing := false
var _dragged := false
var _touches := {}               # finger index -> position (multi-touch pinch)
var _pinch_start_dist := 0.0
var _pinch_start_zoom := 1.0
var _pinching := false

func set_mission(m) -> void:
	mission = m
	reset_view()
	queue_redraw()

func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	_touches.clear()
	_pinching = false
	_pressing = false
	queue_redraw()

## Base cell size at zoom 1 (map fits the control).
func base_cell_px() -> float:
	var g = mission.grid
	return maxf(1.0, floorf(minf(size.x / g.width, size.y / g.height)))

func _clamp_pan() -> void:
	var g = mission.grid
	var map_size := Vector2(g.width, g.height) * base_cell_px() * zoom
	for axis in 2:
		if map_size[axis] <= size[axis]:
			pan[axis] = 0.0   # the map fits on this axis: keep it centred
		else:
			var slack: float = (map_size[axis] - size[axis]) / 2.0
			pan[axis] = clampf(pan[axis], -slack, slack)   # never let the map be dragged out of reach

func _layout() -> void:
	if mission == null:
		return
	var g = mission.grid
	clip_contents = true
	_clamp_pan()
	cell_px = base_cell_px() * zoom
	origin = Vector2((size.x - cell_px * g.width) / 2.0, (size.y - cell_px * g.height) / 2.0) + pan

## Screen position -> map cell (may be out of bounds).
func cell_at(pos: Vector2) -> Vector2i:
	_layout()
	var p: Vector2 = (pos - origin) / cell_px
	return Vector2i(floori(p.x), floori(p.y))

## Zoom by `factor` keeping the map point under `anchor` (screen position) fixed.
func zoom_at(anchor: Vector2, factor: float) -> void:
	if mission == null:
		return
	_layout()
	var before: Vector2 = (anchor - origin) / cell_px   # map coordinates (in cells) under the anchor
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	cell_px = base_cell_px() * zoom
	var g = mission.grid
	var centred := Vector2((size.x - cell_px * g.width) / 2.0, (size.y - cell_px * g.height) / 2.0)
	pan = anchor - before * cell_px - centred
	_clamp_pan()
	queue_redraw()

func pan_by(delta: Vector2) -> void:
	if mission == null:
		return
	pan += delta
	_clamp_pan()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if mission == null:
		return
	# --- multi-touch pinch (two fingers) ---
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			_pinch_start_dist = maxf(1.0, (pts[0] - pts[1]).length())
			_pinch_start_zoom = zoom
			_pinching = true
			_pressing = false   # a pinch is never a tap
			press_cell = Vector2i(-1, -1)
			preview_path = []
			press_ended.emit()
		elif _touches.size() < 2 and _pinching and _touches.is_empty():
			_pinching = false
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 2 and _pinching:
			var pts2: Array = _touches.values()
			var mid: Vector2 = (pts2[0] + pts2[1]) / 2.0
			var dist: float = maxf(1.0, (pts2[0] - pts2[1]).length())
			var target: float = clampf(_pinch_start_zoom * dist / _pinch_start_dist, MIN_ZOOM, MAX_ZOOM)
			zoom_at(mid, target / zoom)
			pan_by(event.relative / 2.0)
		return
	# --- mouse (and touch emulated as mouse): tap vs drag ---
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_at(event.position, 1.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_at(event.position, 1.0 / 1.15)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressing = not _pinching
				_dragged = false
				_press_pos = event.position
				var pc := cell_at(event.position)
				press_cell = pc if mission.grid.in_bounds(pc) and _pressing else Vector2i(-1, -1)
				if press_cell != Vector2i(-1, -1):
					cell_pressed.emit(press_cell)
				queue_redraw()
			else:
				var was_tap := _pressing and not _dragged and not _pinching
				_pressing = false
				press_cell = Vector2i(-1, -1)
				preview_path = []
				press_ended.emit()
				queue_redraw()
				if was_tap:
					var c := cell_at(event.position)
					if mission.grid.in_bounds(c):
						cell_clicked.emit(c)
	elif event is InputEventMouseMotion and _pressing and not _pinching:
		if not _dragged and (event.position - _press_pos).length() > TAP_SLOP:
			_dragged = true
			press_cell = Vector2i(-1, -1)   # it became a drag: no tap highlight
			preview_path = []
			press_ended.emit()
		if _dragged:
			pan_by(event.relative)   # only has an effect while zoomed in; the map is clamped otherwise

func _rect(c: Vector2i) -> Rect2:
	return Rect2(origin + Vector2(c) * cell_px, Vector2(cell_px, cell_px))

## Screen centre of an actor: gliding between its previous and current cell while blend < 1.
func actor_center(id: String, cell: Vector2i, is_player := false) -> Vector2:
	var cur := _center(cell)
	if blend >= 1.0 or prev_view.is_empty():
		return cur
	var prev_cell: Variant = null
	if is_player:
		prev_cell = prev_view.get("player")
	else:
		for key in ["guards", "cameras"]:
			for w in prev_view.get(key, []):
				if w["id"] == id:
					prev_cell = w["pos"]
	if prev_cell == null:
		return cur
	return _center(prev_cell).lerp(cur, clampf(blend, 0.0, 1.0))

## Facing of a guard as a unit vector: turns smoothly from its previous facing while blend < 1 (snaps otherwise).
func facing_of(id: String, cur: Vector2i) -> Vector2:
	var f := Vector2(cur) if cur != Vector2i.ZERO else Vector2(1, 0)
	if blend >= 1.0 or prev_view.is_empty():
		return f
	for w in prev_view.get("guards", []):
		if w["id"] == id and w["facing"] != Vector2i.ZERO:
			return Vector2.from_angle(lerp_angle(Vector2(w["facing"]).angle(), f.angle(), blend))
	return f

func _center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell_px

func _label(c: Vector2i, txt: String, col := C_TEXT) -> void:
	var f := ThemeDB.fallback_font
	var fs := int(cell_px * 0.55)
	var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(f, _center(c) + Vector2(-sz.x / 2.0, sz.y * 0.3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw() -> void:
	if mission == null:
		return
	_layout()
	var g = mission.grid
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var r := _rect(c)
			var t: String = g.tile(c)
			if t == "#":
				draw_rect(r, C_WALL)
				if g.in_bounds(c + Vector2i(0, 1)) and g.tile(c + Vector2i(0, 1)) != "#":   # wall front face + highlight lip
					var face := Rect2(r.position + Vector2(0, r.size.y * 0.66), Vector2(r.size.x, r.size.y * 0.34))
					draw_rect(face, C_WALL_FACE)
					draw_rect(Rect2(face.position, Vector2(face.size.x, maxf(1.5, cell_px * 0.05))), C_WALL_LIP)
				continue
			draw_rect(r, C_FLOOR if (x + y) % 2 == 0 else C_FLOOR_B)
			draw_rect(r, C_GRID, false, 1.0)
	# vision overlays (under icons). Hatch lines make coverage readable without relying on colour alone.
	for gd in view.get("guards", []):
		if gd.get("known", true):
			_draw_vision(gd, _range_of(gd["id"]), C_VISION)
	for cd in view.get("cameras", []):
		if not cd["disabled"] and cd.get("known", true):
			_draw_vision(cd, _range_of(cd["id"]), C_CAMVIS)
	# special tiles
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			match g.tile(c):
				"S":
					draw_rect(_rect(c), Color(0.35, 0.82, 1.0, 0.10))
					_label(c, "IN", C_PLAYER)
				"X":
					draw_rect(_rect(c), Color(0.49, 0.99, 0.6, 0.12))
					_label(c, "EXIT", Color("7CFC9A"))
				"T":
					var tc := _center(c)   # a gold gem behind the dollar sign
					var tr := cell_px * 0.42
					var gem := PackedVector2Array([tc + Vector2(0, -tr), tc + Vector2(tr, 0), tc + Vector2(0, tr), tc + Vector2(-tr, 0)])
					draw_colored_polygon(gem, Color(1.0, 0.83, 0.3, 0.20))
					draw_polyline(PackedVector2Array([gem[0], gem[1], gem[2], gem[3], gem[0]]), Color(1.0, 0.83, 0.3, 0.75), 2.0)
					_label(c, "$", Color("ffd34d"))
				"K":
					draw_rect(_rect(c).grow(-cell_px * 0.1), Color(0.79, 0.63, 1.0, 0.16))
					_label(c, "KEY", Color("c9a0ff"))
				"D":
					var dr := _rect(c).grow(-cell_px * 0.15)   # a door: filled leaf, frame and a handle
					draw_rect(dr, Color("5a4526"))
					draw_rect(dr, Color("8a6d3b"), false, 3.0)
					draw_circle(dr.position + Vector2(dr.size.x * 0.78, dr.size.y * 0.5), maxf(2.0, cell_px * 0.05), Color("d9b873"))
				"L":
					draw_rect(_rect(c).grow(-cell_px * 0.12), Color("a33"), true)
					draw_arc(_center(c) + Vector2(0, -cell_px * 0.27), cell_px * 0.13, PI, TAU, 12, C_TEXT, 2.0)   # padlock shackle
					_label(c, "L", C_TEXT)
	for cd in mission.data.get("cameras", []):
		for pc in MissionSchema.panel_cells(cd):
			draw_rect(_rect(pc).grow(-cell_px * 0.2), Color("ff6b6b"), false, 2.0)
			_label(pc, "P", C_CAM)
	# plan polyline
	if plan_cells.size() > 1:
		var pts := PackedVector2Array()
		for c in plan_cells:
			pts.append(_center(c))
		draw_polyline(pts, C_PLAN, 3.0)
		for i in range(1, plan_cells.size()):
			draw_circle(_center(plan_cells[i]), cell_px * 0.12, C_PLAN)
	# cameras
	for cd in view.get("cameras", []):
		var cc: Vector2i = cd["pos"]
		var col := Color("777777") if cd["disabled"] else C_CAM
		draw_rect(_rect(cc).grow(-cell_px * 0.1), col)
		if not cd.get("known", true):
			_label(cc, "?", Color.BLACK)
			continue
		if not cd["disabled"]:
			draw_line(_center(cc), _center(cc) + Vector2(cd["facing"]) * cell_px * 0.9, Color.WHITE, 3.0)
		_label(cc, "C", Color.BLACK)
		_draw_meter(cc, cd["suspicion"])
	# guards
	for gd in view.get("guards", []):
		if not gd.get("known", true):   # unknown: marker only, no facing, no patrol, no vision (spend intel to learn it)
			draw_arc(_center(gd["pos"]), cell_px * 0.34, 0, TAU, 20, C_GUARD, 2.0)
			_label(gd["pos"], "?", C_GUARD)
			continue
		_draw_actor(actor_center(gd["id"], gd["pos"]), facing_of(gd["id"], gd["facing"]), C_GUARD, true)
		_draw_meter(gd["pos"], gd["suspicion"])
		var st: String = gd.get("state", "PATROL")
		if st != "PATROL":   # glyph as well as colour: ! = staring at you, ? = going to look
			var f := ThemeDB.fallback_font
			draw_string(f, _center(gd["pos"]) + Vector2(cell_px * 0.1, -cell_px * 0.5), "!" if st == "SUSPICIOUS" else "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(cell_px * 0.7), Color.WHITE)
	if show_player and view.has("player"):
		_draw_actor(actor_center("", view["player"], true), Vector2.ZERO, C_PLAYER, false)
	_draw_overlays()

func _draw_overlays() -> void:
	if preview_path.size() > 0 or (preview_blocked and press_cell != Vector2i(-1, -1)):
		var pts := PackedVector2Array()
		pts.append(_center(plan_cells[plan_cells.size() - 1] if plan_cells.size() > 0 else mission.grid.entry))
		for c in preview_path:
			pts.append(_center(c))
		if pts.size() > 1:
			draw_polyline(pts, Color(0.35, 0.82, 1.0, 0.55), maxf(3.0, cell_px * 0.12))
		if preview_blocked and press_cell != Vector2i(-1, -1):
			var rc := _center(press_cell)   # refused: a red cross (shape, not just colour)
			var r := cell_px * 0.3
			draw_line(rc + Vector2(-r, -r), rc + Vector2(r, r), Color("ff5a5a"), 4.0)
			draw_line(rc + Vector2(-r, r), rc + Vector2(r, -r), Color("ff5a5a"), 4.0)
	if danger_cell != Vector2i(-1, -1) and mission.grid.in_bounds(danger_cell):   # a red cross-in-ring: "your route breaks here"
		var dc := _center(danger_cell)
		var dr := cell_px * 0.3
		draw_arc(dc, cell_px * 0.5, 0, TAU, 24, Color("ff4d4d"), 3.0)
		draw_line(dc + Vector2(-dr, -dr), dc + Vector2(dr, dr), Color("ff4d4d"), 3.0)
		draw_line(dc + Vector2(-dr, dr), dc + Vector2(dr, -dr), Color("ff4d4d"), 3.0)
	if press_cell != Vector2i(-1, -1) and mission.grid.in_bounds(press_cell):
		draw_rect(_rect(press_cell), Color(1, 1, 1, 0.22))
		draw_rect(_rect(press_cell), Color(1, 1, 1, 0.9), false, 2.0)
	if alert_cells.size() >= 1:   # detection / contact moment: ring the cells involved and join them with a line
		for c in alert_cells:
			draw_arc(_center(c), cell_px * 0.62, 0, TAU, 28, Color("ff4d4d"), 4.0)
		if alert_cells.size() >= 2:
			draw_line(_center(alert_cells[0]), _center(alert_cells[1]), Color("ff4d4d"), 3.0)

func _range_of(id: String) -> int:
	for gd in mission.data.get("guards", []):
		if gd["id"] == id:
			return int(gd.get("vision_range", 5))
	for cd in mission.data.get("cameras", []):
		if cd["id"] == id:
			return int(cd.get("range", 6))
	return 5

func _draw_vision(w: Dictionary, rng: int, col: Color) -> void:
	for c in Vision.visible_cells(mission.grid, w["pos"], w["facing"], rng):
		var r := _rect(c)
		var d := maxi(absi(c.x - w["pos"].x), absi(c.y - w["pos"].y))   # coverage is strongest near the watcher and fades with range
		var k := 1.3 - 0.65 * float(d) / maxf(float(rng), 1.0)
		draw_rect(r, Color(col.r, col.g, col.b, clampf(col.a * k, 0.08, 0.6)))
		# diagonal hatch so coverage is visible without colour
		draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), Color(1, 1, 1, 0.18), 1.0)

func _draw_shadow(ctr: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(ctr + Vector2(0, r * 0.85) + Vector2(cos(a) * r * 1.05, sin(a) * r * 0.38))
	draw_colored_polygon(pts, C_SHADOW)

func _draw_actor(ctr: Vector2, facing: Vector2, col: Color, is_guard: bool) -> void:
	var r := cell_px * 0.34
	_draw_shadow(ctr, r)
	if is_guard:
		var f := facing if facing != Vector2.ZERO else Vector2(1, 0)
		var side := Vector2(-f.y, f.x)
		var tri := PackedVector2Array([ctr + f * r * 1.4, ctr - f * r + side * r, ctr - f * r - side * r])
		draw_colored_polygon(tri, col)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.1, 0.08, 0.04, 0.9), 2.0)   # dark outline reads on any tint
		draw_circle(ctr + f * r * 0.35, maxf(2.0, r * 0.2), Color("fff6d6"))   # the "eye": shows where the guard is looking
	else:
		draw_circle(ctr, r, col)
		draw_rect(Rect2(ctr + Vector2(-r * 0.85, -r * 0.4), Vector2(r * 1.7, r * 0.42)), Color("12212b"))   # a burglar's mask
		draw_circle(ctr + Vector2(-r * 0.32, -r * 0.2), maxf(1.5, r * 0.1), Color.WHITE)
		draw_circle(ctr + Vector2(r * 0.32, -r * 0.2), maxf(1.5, r * 0.1), Color.WHITE)
		draw_arc(ctr, r, 0, TAU, 24, Color.WHITE, 2.0)

func _draw_meter(c: Vector2i, suspicion: int) -> void:
	if suspicion <= 0:
		return
	var r := _rect(c)
	var w := r.size.x / maxf(threshold, 1)
	for i in threshold:
		var seg := Rect2(r.position + Vector2(i * w, -6), Vector2(w - 2, 5))
		draw_rect(seg, Color("ff4d4d") if i < suspicion else Color(1, 1, 1, 0.2))
