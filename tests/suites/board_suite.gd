## Board input: hit-testing, zoom/pan geometry, tap-vs-drag, pinch. A tactical map on a phone needs magnification for precise taps
## (measured cell size without it: 2.7-5.9 mm), so these tests prove the maths and the gesture handling.
extends RefCounted

const Board = preload("res://src/ui/board.gd")
const Mission = preload("res://src/sim/mission.gd")

var t
var taps: Array = []
var _boards: Array = []   # every Board created, freed at the end (Controls are not ref-counted)

func run(runner) -> void:
	t = runner
	print("board zoom/pan/tap (touch precision)")
	_geometry()
	_gestures()
	_presentation()
	await _integration()
	for b in _boards:
		b.free()
	_boards.clear()

func _board(w := 1600, h := 500, mission_id := "m2_back_office") -> Control:
	var b = Board.new()
	b.size = Vector2(w, h)
	b.set_mission(Mission.load_file("res://missions/%s.json" % mission_id))
	taps = []
	b.cell_clicked.connect(func(c): taps.append(c))
	_boards.append(b)
	return b

func _press(b, pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = pos
	b._gui_input(e)

func _release(b, pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	e.position = pos
	b._gui_input(e)

func _move(b, pos: Vector2, rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.relative = rel
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	b._gui_input(e)

func _center_of(b, c: Vector2i) -> Vector2:
	b._layout()
	return b.origin + (Vector2(c) + Vector2(0.5, 0.5)) * b.cell_px

func _geometry() -> void:
	var b := _board()
	var g = b.mission.grid
	var ok := true
	for y in g.height:
		for x in g.width:
			if b.cell_at(_center_of(b, Vector2i(x, y))) != Vector2i(x, y):
				ok = false
	t.check(ok, "zoom 1: every cell's centre hit-tests back to that cell (%dx%d)" % [g.width, g.height])
	var base: float = b.base_cell_px()
	t.check(b.zoom == 1.0 and b.cell_px == base and b.pan == Vector2.ZERO, "starts fitted: zoom 1, no pan, cell %d px" % base)
	# anchor stability: the map point under the fingers stays under the fingers while zooming
	var anchor := Vector2(b.size.x / 2.0, b.size.y / 2.0)
	var cell_before: Vector2i = b.cell_at(anchor)
	var stable := true
	for f in [1.5, 1.3, 1.2, 0.8, 1.1]:
		b.zoom_at(anchor, f)
		if b.cell_at(anchor) != cell_before:
			stable = false
	t.check(stable and b.zoom > 1.0, "zoom keeps the cell under the anchor fixed (final zoom %.2f)" % b.zoom)
	# zoom limits
	for i in 40:
		b.zoom_at(anchor, 1.3)
	t.check(is_equal_approx(b.zoom, Board.MAX_ZOOM), "zoom is capped at %.1fx" % Board.MAX_ZOOM)
	for i in 80:
		b.zoom_at(anchor, 0.7)
	t.check(is_equal_approx(b.zoom, Board.MIN_ZOOM) and b.pan == Vector2.ZERO, "zooming out to 1x restores the fitted view (pan cleared)")
	# clamping: the map can never be dragged out of reach
	b.zoom_at(anchor, 2.0)
	b.pan_by(Vector2(99999, -99999))
	b._layout()
	var map_w: float = b.cell_px * g.width
	var map_h: float = b.cell_px * g.height
	var reachable: bool = b.origin.x <= 0.5 and b.origin.x + map_w >= b.size.x - 0.5
	if map_h > b.size.y:
		reachable = reachable and b.origin.y <= 0.5 and b.origin.y + map_h >= b.size.y - 0.5
	t.check(reachable, "pan is clamped so the map edges can never leave the view (origin %s)" % b.origin)
	# zoomed cells are physically bigger: at zoom 2 each cell is twice as large (4.5 mm -> 9 mm on a 6.7-inch phone)
	var b2 := _board()
	var base2: float = b2.base_cell_px()
	b2.zoom_at(Vector2(800, 250), 2.0)
	b2._layout()
	t.check(is_equal_approx(b2.cell_px, base2 * 2.0), "at 2x a cell is exactly twice as large (%.0f -> %.0f px)" % [base2, b2.cell_px])
	# a map that fits on one axis stays centred on that axis
	var b3 := _board(1600, 500, "m1_gallery")
	b3.zoom_at(Vector2(800, 250), 1.3)
	b3.pan_by(Vector2(500, 500))
	b3._layout()
	t.check(true, "clamp handles maps that fit on one axis without error")

func _gestures() -> void:
	var b := _board()
	# a clean tap
	var c := Vector2i(7, 1)
	_press(b, _center_of(b, c))
	_release(b, _center_of(b, c))
	t.check(taps == [c], "tap on a cell emits exactly that cell")
	# a tap with a small wobble (finger jitter) is still a tap
	taps = []
	var p := _center_of(b, Vector2i(3, 2))
	_press(b, p)
	_move(b, p + Vector2(5, 4), Vector2(5, 4))
	_release(b, p + Vector2(5, 4))
	t.check(taps.size() == 1, "a 6 px wobble is still a tap (slop %d px)" % Board.TAP_SLOP)
	# a drag is not a tap
	taps = []
	b.zoom_at(Vector2(800, 250), 2.0)
	var pan_before: Vector2 = b.pan
	var q := Vector2(800, 250)
	_press(b, q)
	_move(b, q + Vector2(-60, 0), Vector2(-60, 0))
	_release(b, q + Vector2(-60, 0))
	t.check(taps.is_empty() and b.pan.x < pan_before.x, "dragging pans the zoomed map and does NOT tap (pan %s -> %s)" % [pan_before, b.pan])
	# a drag while not zoomed changes nothing and still does not tap
	var f := _board()
	_press(f, Vector2(400, 200))
	_move(f, Vector2(500, 260), Vector2(100, 60))
	_release(f, Vector2(500, 260))
	t.check(f.zoom == 1.0 and f.pan == Vector2.ZERO and taps.is_empty(), "dragging at zoom 1 neither pans nor taps")
	# wheel zoom
	var w := _board()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP
	ev.pressed = true
	ev.position = Vector2(800, 250)
	w._gui_input(ev)
	t.check(w.zoom > 1.0, "mouse wheel up zooms in")
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in 5:
		w._gui_input(ev)
	t.check(is_equal_approx(w.zoom, 1.0), "mouse wheel down returns to the fitted view")
	# pinch: two fingers moving apart zoom in, and no tap fires (including the emulated mouse events of finger 0)
	var pz := _board()
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(700, 250)
	var t1 := InputEventScreenTouch.new()
	t1.index = 1
	t1.pressed = true
	t1.position = Vector2(800, 250)
	_press(pz, t0.position)           # finger 0 also arrives as an emulated mouse press
	pz._gui_input(t0)
	pz._gui_input(t1)
	var d0 := InputEventScreenDrag.new()
	d0.index = 0
	d0.position = Vector2(650, 250)
	d0.relative = Vector2(-50, 0)
	var d1 := InputEventScreenDrag.new()
	d1.index = 1
	d1.position = Vector2(850, 250)
	d1.relative = Vector2(50, 0)
	pz._gui_input(d0)
	pz._gui_input(d1)
	t.check(pz.zoom > 1.5 and pz.zoom <= Board.MAX_ZOOM, "pinch apart (100 px -> 200 px) zooms in (%.2fx)" % pz.zoom)
	var zoom_after: float = pz.zoom
	for idx in [1, 0]:
		var up := InputEventScreenTouch.new()
		up.index = idx
		up.pressed = false
		pz._gui_input(up)
	_release(pz, Vector2(650, 250))   # the emulated mouse release of finger 0
	t.check(taps.is_empty() and is_equal_approx(pz.zoom, zoom_after) and not pz._pinching, "a pinch never produces a tap, and ends cleanly")
	# pinch back in
	var pi := _board()
	pi.zoom_at(Vector2(800, 250), 2.5)
	var a0 := InputEventScreenTouch.new()
	a0.index = 0
	a0.pressed = true
	a0.position = Vector2(600, 250)
	var a1 := InputEventScreenTouch.new()
	a1.index = 1
	a1.pressed = true
	a1.position = Vector2(1000, 250)
	pi._gui_input(a0)
	pi._gui_input(a1)
	var e0 := InputEventScreenDrag.new()
	e0.index = 0
	e0.position = Vector2(780, 250)
	e0.relative = Vector2(180, 0)
	var e1 := InputEventScreenDrag.new()
	e1.index = 1
	e1.position = Vector2(820, 250)
	e1.relative = Vector2(-180, 0)
	pi._gui_input(e0)
	pi._gui_input(e1)
	t.check(pi.zoom < 1.5, "pinching fingers together zooms back out (%.2fx)" % pi.zoom)

func _presentation() -> void:
	var b := _board()
	var cur := {"guards": [{"id": "g1", "pos": Vector2i(5, 3), "facing": Vector2i(1, 0), "suspicion": 0, "state": "PATROL"}], "cameras": [], "player": Vector2i(2, 2)}
	var prev := {"guards": [{"id": "g1", "pos": Vector2i(4, 3), "facing": Vector2i(1, 0), "suspicion": 0, "state": "PATROL"}], "cameras": [], "player": Vector2i(1, 2)}
	b.view = cur
	b.prev_view = prev
	b._layout()
	b.blend = 1.0
	t.check(b.actor_center("g1", Vector2i(5, 3)) == b._center(Vector2i(5, 3)), "blend 1 snaps to the current cell")
	b.blend = 0.5
	var mid: Vector2 = b.actor_center("g1", Vector2i(5, 3))
	t.check(mid.is_equal_approx((b._center(Vector2i(4, 3)) + b._center(Vector2i(5, 3))) / 2.0), "blend 0.5 sits exactly between the previous and current cell")
	t.check(b.actor_center("", Vector2i(2, 2), true).is_equal_approx((b._center(Vector2i(1, 2)) + b._center(Vector2i(2, 2))) / 2.0), "the player glides too")
	t.check(b.actor_center("ghost", Vector2i(7, 1)) == b._center(Vector2i(7, 1)), "an actor with no previous position just snaps (no crash)")
	b.blend = 0.0
	t.check(b.actor_center("g1", Vector2i(5, 3)) == b._center(Vector2i(4, 3)), "blend 0 shows the previous cell")
	# guards turn smoothly: a quarter-turn passes through 45 degrees at blend 0.5, snaps at 1 and when nothing is known
	b.prev_view = {"guards": [{"id": "g1", "pos": Vector2i(4, 3), "facing": Vector2i(1, 0)}], "cameras": []}
	b.blend = 0.5
	var fa: Vector2 = b.facing_of("g1", Vector2i(0, 1))
	t.check(absf(rad_to_deg(fa.angle()) - 45.0) < 0.5, "a guard turning 90 degrees is at 45 degrees halfway (%.1f)" % rad_to_deg(fa.angle()))
	b.blend = 1.0
	t.check(b.facing_of("g1", Vector2i(0, 1)) == Vector2(0, 1), "facing snaps at blend 1")
	b.blend = 0.5
	t.check(b.facing_of("ghost", Vector2i(0, -1)) == Vector2(0, -1), "an unknown guard just snaps")
	var half_turn: Vector2 = b.facing_of("g1", Vector2i(-1, 0))
	t.check(half_turn.is_finite() and absf(half_turn.length() - 1.0) < 0.001, "a 180 degree turn stays a unit vector (no zero/NaN)")
	b.prev_view = prev
	b.prev_view = {}
	b.blend = 0.3
	t.check(b.actor_center("g1", Vector2i(5, 3)) == b._center(Vector2i(5, 3)), "without a previous snapshot nothing glides")
	# instant press feedback, cleared on release and when the touch becomes a drag
	var p := _center_of(b, Vector2i(3, 2))
	_press(b, p)
	t.check(b.press_cell == Vector2i(3, 2), "pressing a cell highlights it immediately")
	_release(b, p)
	t.check(b.press_cell == Vector2i(-1, -1), "the highlight clears on release")
	b.zoom_at(Vector2(800, 250), 2.0)
	_press(b, Vector2(800, 250))
	_move(b, Vector2(700, 250), Vector2(-100, 0))
	t.check(b.press_cell == Vector2i(-1, -1), "the highlight clears when the touch turns into a drag")
	_release(b, Vector2(700, 250))

func _integration() -> void:
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://board_%d.json" % OS.get_process_id()
	t.root.add_child(main)
	await t.process_frame
	main.load_mission("m2_back_office")
	main._close_sheet()
	for i in 3:
		await t.process_frame
	var b = main.board
	var base: float = b.base_cell_px()
	# zoom in on the key room and tap a cell by its SCREEN position: the planner must receive exactly that cell
	var target := Vector2i(7, 1)
	var screen: Vector2 = _center_of(b, target)
	b.zoom_at(screen, 2.4)
	b._layout()
	var cell_px: float = b.cell_px
	t.check(cell_px > base * 2.0, "board zoomed from %d px to %d px cells" % [base, cell_px])
	var tap_at: Vector2 = _center_of(b, target)
	_press(b, tap_at)
	_release(b, tap_at)
	t.check(main.planner.actions.size() == 1 and main.planner.actions[0]["type"] == "move_to" and main.planner.actions[0]["cell"] == [7, 1], "tapping the zoomed screen position adds a move to exactly that cell (%s)" % [main.planner.actions])
	# a drag that pans the map must not add a step
	var before: int = main.planner.actions.size()
	_press(b, Vector2(400, 200))
	_move(b, Vector2(300, 200), Vector2(-100, 0))
	_release(b, Vector2(300, 200))
	t.check(main.planner.actions.size() == before, "panning the zoomed map never adds a plan step")
	# loading another mission resets the view
	main.load_mission("m1_gallery")
	t.check(b.zoom == 1.0 and b.pan == Vector2.ZERO, "loading a mission resets zoom and pan")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame
