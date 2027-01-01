## Board: draws a mission map plus a "view" (positions at one tick). Presentation only; reads state, never mutates it.
## Vision overlays come from Vision.visible_cells, the exact function the simulation uses for detection.
extends Control

const Vision = preload("res://src/sim/vision.gd")
const MissionSchema = preload("res://src/sim/mission_schema.gd")
const Style = preload("res://src/ui/style.gd")
const Art = preload("res://src/ui/art.gd")

signal cell_clicked(cell: Vector2i)
signal cell_pressed(cell: Vector2i)   # a finger went down on a cell (preview what a tap would do)
signal press_ended()                    # the press became a tap, a drag, a pinch or was released

var mission
var view: Dictionary = {}       # {guards:[{id,pos,facing,suspicion}], cameras:[...], player?:Vector2i, acquired?, has_key?}
var plan_cells: Array = []      # every cell of the planned walk (drawn as the route line)
var plan_nodes: Array = []      # the tapped waypoints (marked with dots)
var show_player := false
var threshold := 3
var cell_px := 32.0
var origin := Vector2.ZERO

const C_FLOOR := Color("08182a")
const C_WALL := Color("2e4a61")
const C_GRID := Color(0.17, 0.26, 0.44, 0.55)
const C_FLOOR_B := Color("0a1d31")      # second checker tone: gives the floor a subtle tile rhythm
const C_WALL_FACE := Color("1f3447")    # the lit front face of a wall, drawn when floor lies south of it (depth)
const C_WALL_LIP := Color("5a7a94")
const C_SHADOW := Color(0, 0, 0, 0.38)
const C_VISION := Color(1.0, 0.30, 0.33, 0.30)
const C_CAMVIS := Color(0.21, 0.66, 1.0, 0.30)
const C_GUARD := Color("ff4d55")
const C_CAM := Color("35a9ff")
const C_PLAYER := Color("27c8f4")
const C_PLAN := Color("27c8f4")
const C_TEXT := Color("f4f7fa")

const MIN_ZOOM := 1.0
const MAX_ZOOM := 3.0
const TAP_SLOP := 14.0   # px a finger may wobble and still count as a tap

var prev_view: Dictionary = {}    # previous tick's positions: actors glide from these to `view` while blend < 1
var blend := 1.0                 # 0..1 progress between prev_view and view (1 = snap; reduce-motion keeps it at 1)
var alert_cells: Array = []      # cells to ring in red at a detection/contact moment (set by the replay)
var preview_path: Array = []       # cells a tap would walk (drawn while the finger is down)
var preview_blocked := false      # true if the tap would be refused
var danger_cell := Vector2i(-1, -1)   # where the plan so far would get the player caught (planning-phase projection)
var show_cones := true            # settings: vision cones
var show_guard_paths := false     # settings: patrol routes of KNOWN guards
var show_tick_labels := false     # settings: step numbers along the planned route
var high_contrast := false        # settings: stronger outlines and cones
var marker_labels := false        # settings: letters (G1, C1) on guards and cameras, not only colour
var animate := false             # idle motion (gem glint, exit glow); off under Reduce motion and in tests
var anim_t := 0.0
var _redraw_acc := 0.0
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

## Display transposition: a wide map on a tall (portrait) board is shown turned 90 degrees when that gives clearly larger cells.
## Purely a DISPLAY mapping (x,y swapped when drawing and tapping); the simulation and its coordinates are untouched.
var allow_transpose := false
var transposed := false

func _decide_transpose() -> void:
	if mission == null or not allow_transpose:
		transposed = false
		return
	var g = mission.grid
	var normal := floorf(minf(size.x / g.width, size.y / g.height))
	var alt := floorf(minf(size.x / g.height, size.y / g.width))
	transposed = alt >= normal and size.y > size.x   # portrait board: turn a wide map when that is at least as large

## Map size in SCREEN cells (width, height), after any transposition.
func _dims() -> Vector2:
	var g = mission.grid
	return Vector2(g.height, g.width) if transposed else Vector2(g.width, g.height)

func _tr(c: Vector2i) -> Vector2i:   # grid cell -> screen cell
	return Vector2i(c.y, c.x) if transposed else c

func _sdir(d: Vector2i) -> Vector2i:   # a direction on screen -> the matching grid direction (the swap is its own inverse)
	return Vector2i(d.y, d.x) if transposed else d

func _sv(v: Vector2) -> Vector2:   # a grid vector (e.g. a facing) -> screen vector
	return Vector2(v.y, v.x) if transposed else v

## Is the neighbour of grid cell `c` in SCREEN direction `d` inside the map and not a wall?
func _open_toward(c: Vector2i, d: Vector2i) -> bool:
	var n: Vector2i = c + _sdir(d)
	return mission.grid.in_bounds(n) and mission.grid.tile(n) != "#"

## Base cell size at zoom 1 (map fits the control).
func base_cell_px() -> float:
	_decide_transpose()
	var d := _dims()
	return maxf(1.0, floorf(minf(size.x / d.x, size.y / d.y)))

func _clamp_pan() -> void:
	var map_size := _dims() * base_cell_px() * zoom
	for axis in 2:
		if map_size[axis] <= size[axis]:
			pan[axis] = 0.0   # the map fits on this axis: keep it centred
		else:
			var slack: float = (map_size[axis] - size[axis]) / 2.0
			pan[axis] = clampf(pan[axis], -slack, slack)   # never let the map be dragged out of reach

func _layout() -> void:
	if mission == null:
		return
	clip_contents = true
	_clamp_pan()
	cell_px = base_cell_px() * zoom
	var d := _dims()
	origin = Vector2((size.x - cell_px * d.x) / 2.0, (size.y - cell_px * d.y) / 2.0) + pan

## Screen position -> map cell (may be out of bounds).
func cell_at(pos: Vector2) -> Vector2i:
	_layout()
	var p: Vector2 = (pos - origin) / cell_px
	return _tr(Vector2i(floori(p.x), floori(p.y)))   # the swap is its own inverse

## Zoom by `factor` keeping the map point under `anchor` (screen position) fixed.
func zoom_at(anchor: Vector2, factor: float) -> void:
	if mission == null:
		return
	_layout()
	var before: Vector2 = (anchor - origin) / cell_px   # map coordinates (in cells) under the anchor
	zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
	cell_px = base_cell_px() * zoom
	var d := _dims()
	var centred := Vector2((size.x - cell_px * d.x) / 2.0, (size.y - cell_px * d.y) / 2.0)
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
	return Rect2(origin + Vector2(_tr(c)) * cell_px, Vector2(cell_px, cell_px))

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
	return origin + (Vector2(_tr(c)) + Vector2(0.5, 0.5)) * cell_px

## Centre-aligned caption for a tile. `small` captions sit at the bottom of the cell, under a sprite (text stays as a non-colour cue).
func _label(c: Vector2i, txt: String, col := C_TEXT, small := false) -> void:
	if small and cell_px < 26.0:
		return   # captions under sprites would be below the 12 sp floor on small cells: the legend carries the meaning instead
	var f := Style.font("bold")
	var fs := int(cell_px * (0.24 if small else 0.55))
	var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var at := _center(c) + (Vector2(-sz.x / 2.0, cell_px * 0.47) if small else Vector2(-sz.x / 2.0, sz.y * 0.3))
	if small:
		draw_string(f, at + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.7))   # keeps the caption legible over any sprite
	draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## Draw a sprite centred on `ctr`, `px` wide, rotated `rot` radians. Sizes are quantised so zooming does not re-rasterise every frame.
func _spr(kind: String, ctr: Vector2, px: float, rot := 0.0, tint := Color.WHITE) -> void:
	var q := maxi(16, int(ceilf(px / 8.0)) * 8)
	draw_set_transform(ctr, rot, Vector2.ONE)
	draw_texture_rect(Art.sprite(kind, q), Rect2(Vector2(-px, -px) * 0.5, Vector2(px, px)), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _process(delta: float) -> void:
	if animate and is_visible_in_tree() and mission != null:
		anim_t += delta
		_redraw_acc += delta
		if _redraw_acc >= 1.0 / 24.0:   # idle motion (gem glint, exit glow) at a cheap 24 fps
			_redraw_acc = 0.0
			queue_redraw()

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
				if _open_toward(c, Vector2i(0, 1)):   # wall front face + highlight lip (depth): floor lies SOUTH of it on screen
					var face := Rect2(r.position + Vector2(0, r.size.y * 0.66), Vector2(r.size.x, r.size.y * 0.34))
					draw_rect(face, C_WALL_FACE)
					draw_rect(Rect2(face.position, Vector2(face.size.x, maxf(1.5, cell_px * 0.05))), C_WALL_LIP)
				continue
			draw_rect(r, C_FLOOR if (x + y) % 2 == 0 else C_FLOOR_B)
			draw_rect(r, C_GRID, false, 1.0)
	# blueprint outline: a cyan line wherever a wall meets floor
	var edge_col := Color(Style.CYAN.r, Style.CYAN.g, Style.CYAN.b, 0.55)
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			if g.tile(c) != "#":
				continue
			var r := _rect(c)
			if _open_toward(c, Vector2i(1, 0)):
				draw_line(r.position + Vector2(r.size.x, 0), r.end, edge_col, 2.0)
			if _open_toward(c, Vector2i(-1, 0)):
				draw_line(r.position, r.position + Vector2(0, r.size.y), edge_col, 2.0)
			if _open_toward(c, Vector2i(0, -1)):
				draw_line(r.position, r.position + Vector2(r.size.x, 0), edge_col, 2.0)
			if _open_toward(c, Vector2i(0, 1)):
				draw_line(r.position + Vector2(0, r.size.y), r.end, edge_col, 2.0)
	# vision overlays (under icons). Hatch lines make coverage readable without relying on colour alone.
	if show_cones:
		for gd in view.get("guards", []):
			if gd.get("known", true):
				_draw_vision(gd, _range_of(gd["id"]), C_VISION)
		for cd in view.get("cameras", []):
			if not cd["disabled"] and cd.get("known", true):
				_draw_vision(cd, _range_of(cd["id"]), C_CAMVIS)
	if show_guard_paths:
		_draw_patrols()
	# special tiles
	var pulse := 1.0 + (0.07 * sin(anim_t * 3.2) if animate else 0.0)
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var ctr := _center(c)
			match g.tile(c):
				"S":
					draw_rect(_rect(c), Color(0.31, 0.85, 0.9, 0.10))
					_spr("entry", ctr, cell_px * 0.8)
					_label(c, "IN", C_PLAYER, true)
				"X":
					draw_rect(_rect(c), Color(0.24, 0.86, 0.59, 0.10 + (0.05 * sin(anim_t * 2.4) if animate else 0.0)))
					_spr("exit", ctr, cell_px * 0.86)
					_label(c, "EXIT", Color("7CFC9A"), true)
				"T":
					draw_circle(ctr, cell_px * 0.5 * pulse, Color(1.0, 0.78, 0.2, 0.12))   # a soft glow under the prize
					_spr("gem", ctr, cell_px * 0.78 * pulse)
					_label(c, "$", Color("ffd34d"), true)
				"K":
					_spr("key", ctr, cell_px * 0.78)
					_label(c, "KEY", Color("d9c2ff"), true)
				"D":
					var horizontal: bool = not _open_toward(c, Vector2i(-1, 0)) and not _open_toward(c, Vector2i(1, 0))
					_spr("door", ctr, cell_px * 0.98, PI / 2.0 if horizontal else 0.0)
				"L":
					var hz: bool = not _open_toward(c, Vector2i(-1, 0)) and not _open_toward(c, Vector2i(1, 0))
					_spr("locked", ctr, cell_px * 0.98, PI / 2.0 if hz else 0.0)
					_label(c, "L", C_TEXT, true)
	for cd in mission.data.get("cameras", []):
		for pc in MissionSchema.panel_cells(cd):
			_spr("panel", _center(pc), cell_px * 0.74)
			_label(pc, "P", C_CAM, true)
	# plan route: a soft glow under a crisp line, nodes at each waypoint
	if plan_cells.size() > 1:
		var pts := PackedVector2Array()
		for c in plan_cells:
			pts.append(_center(c))
		_draw_route(pts)
		for n in plan_nodes:
			draw_circle(_center(n), cell_px * 0.13, C_PLAN)
		if show_tick_labels and cell_px >= 16.0:
			var f := Style.font("bold")
			for i in range(1, plan_cells.size()):
				if i % 4 == 0 or i == plan_cells.size() - 1:
					var at := _center(plan_cells[i]) + Vector2(cell_px * 0.12, -cell_px * 0.12)
					draw_string(f, at + Vector2(1, 1), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(cell_px * 0.36)), Color(0, 0, 0, 0.8))
					draw_string(f, at, str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(cell_px * 0.36)), Color("e8fbff"))
		draw_arc(pts[pts.size() - 1], cell_px * 0.22, 0, TAU, 20, C_PLAN, 2.0)
	# cameras
	for cd in view.get("cameras", []):
		var cc: Vector2i = cd["pos"]
		var cpos := _center(cc)
		if not cd.get("known", true):
			draw_rect(_rect(cc).grow(-cell_px * 0.1), Color("777777"))
			_label(cc, "?", Color.BLACK)
			continue
		_spr("camera_off" if cd["disabled"] else "camera", cpos, cell_px * 0.92)
		if not cd["disabled"]:
			var cf := _sv(Vector2(cd["facing"]))
			draw_line(cpos, cpos + cf * cell_px * 0.62, Color.WHITE, 3.0)
			var side := Vector2(-cf.y, cf.x)
			draw_colored_polygon(PackedVector2Array([cpos + cf * cell_px * 0.85, cpos + cf * cell_px * 0.55 + side * cell_px * 0.16, cpos + cf * cell_px * 0.55 - side * cell_px * 0.16]), Color.WHITE)
		_label(cc, "C", Color.BLACK if cd["disabled"] else Color.WHITE, true)
		_draw_meter(cc, cd["suspicion"])
		if marker_labels:
			_marker(cc, "C" + str(cd["id"]).trim_prefix("c"), Color("d6ecff"))
	# guards
	for gd in view.get("guards", []):
		if not gd.get("known", true):   # unknown: marker only, no facing, no patrol, no vision (spend intel to learn it)
			draw_arc(_center(gd["pos"]), cell_px * 0.34, 0, TAU, 20, C_GUARD, 2.0)
			_label(gd["pos"], "?", C_GUARD)
			continue
		_draw_actor(actor_center(gd["id"], gd["pos"]), _sv(facing_of(gd["id"], gd["facing"])), C_GUARD, true)
		_draw_meter(gd["pos"], gd["suspicion"])
		if marker_labels:
			_marker(gd["pos"], "G" + str(gd["id"]).trim_prefix("g"), Color("ffd6d8"))
		var st: String = gd.get("state", "PATROL")
		if st != "PATROL":   # glyph as well as colour: ! = staring at you, ? = going to look
			var f := Style.font("display")
			var bc := _center(gd["pos"]) + Vector2(cell_px * 0.32, -cell_px * 0.5)
			draw_circle(bc, cell_px * 0.27, Color("ff5468") if st == "SUSPICIOUS" else Color("ffb938"))
			draw_circle(bc, cell_px * 0.27, Color(1, 1, 1, 0.9), false, 2.0)
			draw_string(f, bc + Vector2(-cell_px * 0.08, cell_px * 0.13), "!" if st == "SUSPICIOUS" else "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(cell_px * 0.44), Color("0a1020"))
	if show_player and view.has("player"):
		_draw_actor(actor_center("", view["player"], true), Vector2.ZERO, C_PLAYER, false)
	_draw_overlays()

## The planned route: a dashed cyan line with a directional arrowhead every few cells.
func _draw_route(pts: PackedVector2Array) -> void:
	var w := maxf(2.0, cell_px * 0.1)
	for i in range(pts.size() - 1):
		var a := pts[i]
		var d := pts[i + 1] - a
		var len := d.length()
		if len < 0.5:
			continue
		var dir := d / len
		var t := 0.0
		while t < len:
			var e := minf(t + cell_px * 0.36, len)
			draw_line(a + dir * t, a + dir * e, C_PLAN, w)
			t += cell_px * 0.56
		if i % 3 == 1 or i == pts.size() - 2:   # arrowheads show the direction of travel
			var m := a + dir * len * 0.5
			var side := Vector2(-dir.y, dir.x)
			var hs := maxf(3.5, cell_px * 0.2)
			draw_colored_polygon(PackedVector2Array([m + dir * hs, m - dir * hs * 0.6 + side * hs * 0.7, m - dir * hs * 0.6 - side * hs * 0.7]), C_PLAN)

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
	var cells: Array = Vision.visible_cells(mission.grid, w["pos"], w["facing"], rng)
	var set := {}
	for c in cells:
		set[c] = true
	for c in cells:
		var r := _rect(c)
		var d := maxi(absi(c.x - w["pos"].x), absi(c.y - w["pos"].y))   # coverage is strongest near the watcher and fades with range
		var k := 1.3 - 0.65 * float(d) / maxf(float(rng), 1.0)
		draw_rect(r, Color(col.r, col.g, col.b, clampf(col.a * k + (0.18 if high_contrast else 0.0), 0.08, 0.75)))
		# diagonal hatch so coverage is visible without colour
		draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), Color(1, 1, 1, 0.18), 1.0)
		var ec := Color(col.r, col.g, col.b, 0.95)   # crisp spotlight boundary
		var ew := 3.5 if high_contrast else 2.0
		if not set.has(c + _sdir(Vector2i(1, 0))):
			draw_line(r.position + Vector2(r.size.x, 0), r.end, ec, ew)
		if not set.has(c + _sdir(Vector2i(-1, 0))):
			draw_line(r.position, r.position + Vector2(0, r.size.y), ec, ew)
		if not set.has(c + _sdir(Vector2i(0, -1))):
			draw_line(r.position, r.position + Vector2(r.size.x, 0), ec, ew)
		if not set.has(c + _sdir(Vector2i(0, 1))):
			draw_line(r.position + Vector2(0, r.size.y), r.end, ec, ew)

## Patrol loops of guards the player already knows about (never reveals unknown guards).
func _draw_patrols() -> void:
	var known := {}
	for gd in view.get("guards", []):
		if gd.get("known", true):
			known[str(gd["id"])] = true
	for gd in mission.data.get("guards", []):
		if not known.has(str(gd["id"])):
			continue
		var pts := PackedVector2Array()
		for p in gd["patrol"]:
			pts.append(_center(Vector2i(int(p[0]), int(p[1]))))
		if pts.size() >= 2:
			pts.append(pts[0])
			for i in range(pts.size() - 1):
				var d := pts[i + 1] - pts[i]
				var len := d.length()
				if len < 1.0:
					continue
				var dir := d / len
				var t := 0.0
				while t < len:
					draw_line(pts[i] + dir * t, pts[i] + dir * minf(t + cell_px * 0.22, len), Color(C_GUARD.r, C_GUARD.g, C_GUARD.b, 0.8), 2.0)
					t += cell_px * 0.44

## Letter badge next to a watcher (colour-independent marker setting).
func _marker(c: Vector2i, txt: String, col: Color) -> void:
	var f := Style.font("bold")
	var fs := maxi(10, int(cell_px * 0.34))
	var at := _center(c) + Vector2(cell_px * 0.18, cell_px * 0.62)
	var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_rect(Rect2(at - Vector2(2, sz.y * 0.85), sz + Vector2(4, 2)), Color(0.02, 0.07, 0.11, 0.85))
	draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_shadow(ctr: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(ctr + Vector2(0, r * 0.85) + Vector2(cos(a) * r * 1.05, sin(a) * r * 0.38))
	draw_colored_polygon(pts, C_SHADOW)

func _draw_actor(ctr: Vector2, facing: Vector2, _col: Color, is_guard: bool) -> void:
	var r := cell_px * 0.34
	_draw_shadow(ctr, r)
	if is_guard:
		var f := facing if facing != Vector2.ZERO else Vector2(1, 0)
		_spr("guard", ctr, cell_px * 1.0, f.angle())
	else:
		_spr("player", ctr, cell_px * 0.92)

func _draw_meter(c: Vector2i, suspicion: int) -> void:
	if suspicion <= 0:
		return
	var r := _rect(c)
	var w := r.size.x / maxf(threshold, 1)
	for i in threshold:
		var seg := Rect2(r.position + Vector2(i * w, -6), Vector2(w - 2, 5))
		draw_rect(seg, Color("ff4d4d") if i < suspicion else Color(1, 1, 1, 0.2))
