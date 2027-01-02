## Headless test runner. Run: godot --headless --path perfect-heist -s res://tests/run_tests.gd
extends SceneTree

const Mission = preload("res://src/sim/mission.gd")
const MapGrid = preload("res://src/sim/map_grid.gd")
const Pathfinding = preload("res://src/sim/pathfinding.gd")
const Vision = preload("res://src/sim/vision.gd")
const Guard = preload("res://src/sim/guard.gd")
const Plan = preload("res://src/sim/plan.gd")
const PlanValidator = preload("res://src/sim/plan_validator.gd")
const Executor = preload("res://src/sim/executor.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Solver = preload("res://src/sim/solver.gd")
const Planner = preload("res://src/app/planner.gd")
const SaveManager = preload("res://src/app/save_manager.gd")
const Sfx = preload("res://src/app/sfx.gd")
const Objectives = preload("res://src/sim/objectives.gd")
const Preview = preload("res://src/app/preview.gd")

var passed := 0
var app_layer_done := false
var mobile_done := false
var failed := 0

var inconclusive_n := 0
## A case that could not be decided (e.g. a capped reference search). Never counted as a pass; printed and totalled so it is visible.
func inconclusive(name: String) -> void:
	inconclusive_n += 1
	print("  INCONCLUSIVE: ", name)

func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: ", name)

func small_mission(rows: Array, guards: Array = [], rules: Dictionary = {}):
	return Mission.from_dict({"id": "t", "map": rows, "guards": guards, "rules": rules})

func _init() -> void:
	_run()

func _run() -> void:
	test_pathfinding()
	test_vision()
	test_guard_patrol()
	test_detection_and_suspicion()
	test_contact()
	test_validator()
	test_determinism_and_replay()
	test_guard_states()
	test_noisemaker()
	test_intel()
	test_stars()
	await preload("res://tests/suites/save_suite.gd").new().run(self)
	preload("res://tests/suites/savematrix_suite.gd").new().run(self)
	preload("res://tests/suites/campaign_suite.gd").new().run(self)
	preload("res://tests/suites/exploit_suite.gd").new().run(self)
	preload("res://tests/suites/cvd_suite.gd").new().run(self)
	await preload("res://tests/suites/l10n_suite.gd").new().run(self)
	preload("res://tests/suites/solver_suite.gd").new().run(self)
	await preload("res://tests/suites/schema_suite.gd").new().run(self)
	await preload("res://tests/suites/ui_suite.gd").new().run(self)
	preload("res://tests/suites/content_suite.gd").new().run(self)
	await preload("res://tests/suites/accessibility_suite.gd").new().run(self)
	await preload("res://tests/suites/audio_suite.gd").new().run(self)
	await preload("res://tests/suites/tutorial_suite.gd").new().run(self)
	await preload("res://tests/suites/player_experience_suite.gd").new().run(self)
	await preload("res://tests/suites/design_suite.gd").new().run(self)
	preload("res://tests/suites/guard_suite.gd").new().run(self)
	preload("res://tests/suites/simkey_suite.gd").new().run(self)
	preload("res://tests/suites/tickorder_suite.gd").new().run(self)
	await preload("res://tests/suites/board_suite.gd").new().run(self)
	test_cameras_doors_keys()
	test_missions()
	await test_app_layer()
	await test_mobile()
	check(mobile_done, "async mobile tests ran to completion")
	check(app_layer_done, "async UI tests ran to completion (a script error inside them would leave this false)")
	print("\n%d passed, %d failed, %d inconclusive" % [passed, failed, inconclusive_n])
	quit(1 if failed > 0 else 0)

func test_pathfinding() -> void:
	print("pathfinding")
	var g = MapGrid.from_rows(["#####", "#S..#", "#.#.#", "#..X#", "#####"])
	var p = Pathfinding.path(g, g.entry, g.exit_cell)
	check(p != null and p.size() == 4, "shortest path length 4")
	check(Pathfinding.path(g, g.entry, g.exit_cell) == p, "path is deterministic")
	check(Pathfinding.path(g, g.entry, Vector2i(2, 2)) == null, "wall target unreachable")
	check(Pathfinding.path(g, g.entry, g.entry) == [], "same cell -> empty path")
	var closed = MapGrid.from_rows(["#####", "#S#.#", "#####"])
	check(Pathfinding.path(closed, Vector2i(1, 1), Vector2i(3, 1)) == null, "disconnected -> null")

func test_vision() -> void:
	print("vision")
	var g = MapGrid.from_rows(["#########", "#.......#", "#...#...#", "#.......#", "#########"])
	var o := Vector2i(1, 2)
	var east := Vector2i(1, 0)
	check(Vision.can_see(g, o, east, 5, Vector2i(3, 2)), "sees straight ahead")
	check(not Vision.can_see(g, o, east, 5, Vector2i(5, 2)), "wall blocks sight")
	check(not Vision.can_see(g, o, east, 5, Vector2i(0, 2)) , "cannot see behind")
	check(not Vision.can_see(g, o, east, 2, Vector2i(4, 2)), "range limit")
	check(Vision.can_see(g, o, east, 5, Vector2i(3, 1)), "cone includes diagonal-ish")
	check(not Vision.can_see(g, Vector2i(2, 1), Vector2i(1, 0), 5, Vector2i(2, 3)), "side not visible")
	check(Vision.can_see(g, o, east, 5, o), "own cell visible")
	# symmetry of the 'blocked by wall' rule in both directions
	check(Vision.line_of_sight(g, Vector2i(1, 1), Vector2i(7, 1)), "clear row has LOS")
	check(not Vision.line_of_sight(g, Vector2i(3, 2), Vector2i(5, 2)), "LOS blocked through wall cell")
	var vis = Vision.visible_cells(g, o, east, 5)
	check(vis.has(Vector2i(2, 2)) and not vis.has(Vector2i(5, 2)), "visible_cells consistent with can_see")
	for c in vis:
		check(Vision.can_see(g, o, east, 5, c), "overlay cell %s agrees" % c)

func test_guard_patrol() -> void:
	print("guard patrol")
	var m = small_mission(["######", "#S...#", "#....#", "######"],
		[{"id": "g", "patrol": [[1, 1], [4, 1], [4, 2], [1, 2]], "vision_range": 3}])
	var gs = m.make_guards()
	var g = gs[0]
	check(g.cells.size() == 8, "loop has 8 cells")
	check(g.facing == Vector2i(1, 0), "initial facing along first segment")
	for i in 8:
		g.advance(m.grid)
	check(g.pos == Vector2i(1, 1), "returns to start after one loop")
	check(g.facing == Vector2i(0, -1), "facing = last move direction")

func test_detection_and_suspicion() -> void:
	print("detection")
	# Corridor; guard faces east at far left looking along the corridor.
	var m2 = small_mission(["###########", "#.......S.X", "###########"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], {"suspicion_threshold": 3})
	var s2 = Simulation.new(m2)
	# Stationary guard (single-cell patrol) facing east (default). Player stands 7 cells away.
	s2.step({"type": "wait"})
	check(s2.guards[0].suspicion == 1, "suspicion +1 when seen far away")
	s2.step({"type": "wait"})
	check(s2.guards[0].suspicion == 2, "suspicion accumulates")
	check(not s2.done, "not detected below threshold")
	s2.step({"type": "wait"})
	check(s2.done and s2.outcome == "failure" and s2.cause["reason"] == "detected", "detected at threshold")
	check(s2.cause["tick"] == 2, "detection tick recorded (3rd step = tick 2)")
	check(s2.cause["dist"] == 7, "detection distance recorded")
	# Decay: step out of sight? use a walled pocket.
	var m3 = small_mission(["#########", "#.......#", "#.#####.#", "#S..#...#", "#########"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], {"suspicion_threshold": 3})
	var s3 = Simulation.new(m3)
	check(s3.guards[0].facing == Vector2i(1, 0), "guard default facing east")
	s3.step({"type": "wait"})
	check(s3.guards[0].suspicion == 0, "player out of sight: no suspicion")
	# Close range doubles gain
	var m4 = small_mission(["#######", "#..S..#", "#######"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 5}], {"suspicion_threshold": 3, "close_range": 2})
	var s4 = Simulation.new(m4)
	s4.step({"type": "wait"})
	check(s4.guards[0].suspicion == 2, "close range gives +2")
	s4.step({"type": "move", "dir": Vector2i(1, 0)})
	check(s4.done and s4.cause["reason"] == "detected", "second step crosses threshold")
	# Suspicion decays by 1 per unseen tick: step behind a wall after being seen once.
	var m5 = small_mission(["#########", "#...#####", "###.#####", "###S#####", "#########"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], {"suspicion_threshold": 3})
	var s5 = Simulation.new(m5)
	check(s5.guards[0].facing == Vector2i(1, 0), "guard faces east")
	s5.guards[0].suspicion = 2
	s5.step({"type": "wait"})
	check(s5.guards[0].suspicion == 1, "suspicion decays by 1 when unseen")
	s5.step({"type": "wait"}); s5.step({"type": "wait"})
	check(s5.guards[0].suspicion == 0, "suspicion floors at 0")
	# Detection on the exit tick still fails the mission (terminal check order).
	var m6 = small_mission(["#######", "#T.X..#", "#######"], [{"id": "g", "patrol": [[5, 1], [5, 1]], "vision_range": 9}], {"suspicion_threshold": 1})
	var s6 = Simulation.new(m6)
	s6.target_acquired = true
	s6.player = Vector2i(3, 1)
	s6.guards[0].facing = Vector2i(-1, 0)
	s6.step({"type": "exit"})
	check(s6.outcome == "failure" and s6.cause["reason"] == "detected", "seen on exit tick = failure, not success")

func test_contact() -> void:
	print("contact")
	var m = small_mission(["#####", "#S..#", "#####"],
		[{"id": "g", "patrol": [[3, 1], [2, 1]], "vision_range": 0}], {})
	var s = Simulation.new(m)
	s.step({"type": "move", "dir": Vector2i(1, 0)}) # player to (2,1); guard moves 3->2 -> same cell
	check(s.done and s.cause["reason"] == "contact", "guard stepping onto player = contact")
	var m2 = small_mission(["#####", "#S..#", "#####"],
		[{"id": "g", "patrol": [[2, 1], [2, 1]], "vision_range": 0}], {})
	var s2 = Simulation.new(m2)
	s2.step({"type": "move", "dir": Vector2i(1, 0)})
	check(s2.done and s2.cause["reason"] == "contact", "player walking into guard = contact")

func test_validator() -> void:
	print("validator")
	var m = Mission.load_file("res://missions/m1_gallery.json")
	var V = PlanValidator
	check(V.validate(m, Plan.from_array([])).size() == 1, "empty plan rejected")
	check(not V.validate(m, Plan.from_array([{"type": "move_to", "cell": [0, 0]}, {"type": "exit"}])).is_empty(), "wall target rejected")
	check(not V.validate(m, Plan.from_array([{"type": "acquire"}])).is_empty(), "acquire off target rejected")
	check(not V.validate(m, Plan.from_array([{"type": "move_to", "cell": [1, 7]}, {"type": "exit"}])).is_empty(), "exit before target rejected")
	check(not V.validate(m, Plan.from_array([{"type": "move_to", "cell": [11, 3]}, {"type": "acquire"}])).is_empty(), "no termination rejected")
	check(not V.validate(m, Plan.from_array([{"type": "wait", "ticks": 0}])).is_empty(), "wait 0 rejected")
	check(not V.validate(m, Plan.from_array([{"type": "dance"}])).is_empty(), "unknown action rejected")
	var errs := V.validate(m, Plan.from_array([{"type": "acquire"}]))
	check(errs[0].contains("standing on the target"), "error explains why")
	var r := Executor.run(m, Plan.from_array([]))
	check(r["valid"] == false and r["outcome"] == "invalid", "executor refuses invalid plan")

func test_determinism_and_replay() -> void:
	print("determinism / replay")
	var m = Mission.load_file("res://missions/m1_gallery.json")
	var plan = Plan.from_array(m.data["reference_solutions"][0]["actions"])
	var a := Executor.run(m, plan)
	var b := Executor.run(m, plan)
	check(JSON.stringify(a["events"]) == JSON.stringify(b["events"]), "identical events across runs")
	check(str(a["trace"]) == str(b["trace"]), "identical trace across runs")
	check(a["trace"].size() == a["ticks"] + 1, "trace has initial + one snapshot per tick")
	check(a["trace"][0]["player"] == m.grid.entry, "trace starts at entry")
	check(a["trace"][a["trace"].size() - 1]["player"] == m.grid.exit_cell, "trace ends at exit")
	# clone equivalence
	var s = Simulation.new(m)
	s.step({"type": "wait"})
	var c = s.clone()
	s.step({"type": "wait"}); c.step({"type": "wait"})
	check(s.state_key() == c.state_key() and str(s.trace) == str(c.trace), "clone evolves identically")

func test_missions() -> void:
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		print("mission ", id)
		var m = Mission.load_file("res://missions/%s.json" % id)
		var g = m.grid
		check(g.entry != Vector2i(-1, -1) and g.exit_cell != Vector2i(-1, -1) and g.target != Vector2i(-1, -1), id + ": entry/exit/target present")
		check(not m.data["reference_solutions"].is_empty(), id + ": has reference solutions")
		for ref in m.data["reference_solutions"]:
			var r := Executor.run(m, Plan.from_array(ref["actions"]))
			check(r["valid"] and r["outcome"] == "success", "%s: reference '%s' succeeds" % [id, ref["name"]])
			check(r.get("ticks", -1) == int(ref["ticks"]), "%s: reference '%s' tick count stable" % [id, ref["name"]])
		for bad in m.data["known_failures"]:
			var r := Executor.run(m, Plan.from_array(bad["actions"]))
			check(r["valid"] and r["outcome"] == "failure" and r["cause"]["reason"] == bad["expect_reason"], "%s: known failure '%s' fails as '%s'" % [id, bad["name"], bad["expect_reason"]])
			check(not r["debrief"]["failed"].is_empty() and r["debrief"]["first_mistake"] != "", "%s: debrief explains '%s'" % [id, bad["name"]])
		# Automated search: solvable, no reference slower than... and every declared alternative approach is solvable.
		var any = Solver.solve(m)
		check(any["solved"], id + ": solver finds a solution")
		var fastest := 9999
		for ref in m.data["reference_solutions"]:
			fastest = mini(fastest, int(ref["ticks"]))
		check(any["solved"] and any["ticks"] <= fastest, id + ": solver fastest <= every reference")
		for b in m.data.get("alt_bans", []):
			var cells: Array = []
			for c in b["cells"]:
				cells.append(Vector2i(int(c[0]), int(c[1])))
			var expect: bool = b.get("expect_solvable", true)
			var sr: Dictionary = Solver.solve(m.without_equipment() if b.get("no_equipment", false) else m, cells)
			check(sr["solved"] == expect, "%s: '%s' solvable == %s" % [id, b["name"], expect])
			if not expect:
				check(sr["status"] == "exhausted", "%s: '%s' unsolvability is PROVEN (status=exhausted, not a state-limit stop)" % [id, b["name"]])
			elif sr["solved"]:
				var rep := Solver.replay(m.without_equipment() if b.get("no_equipment", false) else m, sr["primitives"])
				check(rep["outcome"] == "success" and rep["ticks"] == sr["ticks"], "%s: '%s' solution replays through the simulation" % [id, b["name"]])
	var odd := Executor.run(Mission.load_file("res://missions/m1_gallery.json"), Plan.from_array([{"type": "move_to", "cell": [1, 1]}, {"type": "move_to", "cell": [1, 7]}, {"type": "exit"}]))
	check(odd["outcome"] == "invalid", "exit without target is invalid, not merely 'different'")

func test_cameras_doors_keys() -> void:
	print("cameras / doors / keys")
	# Camera rotation is deterministic: hold 2, facings E then W.
	var rows := ["#########", "#S......#", "#########"]
	var cam := {"id": "c", "pos": [0, 1], "facings": [[1, 0], [-1, 0]], "hold": 2, "range": 8, "panel": [3, 1]}
	var m = Mission.from_dict({"id": "t", "map": rows, "cameras": [cam], "rules": {"suspicion_threshold": 99, "close_range": 0}})
	var s = Simulation.new(m)
	var seq := []
	for i in 6:
		s.step({"type": "wait"})
		seq.append(s.cameras[0].facing.x)
	check(seq == [1, -1, -1, 1, 1, -1], "camera rotation sequence %s" % [seq])
	# Seen by camera facing east, not seen while it faces west (behind it nothing to see; cone excludes behind).
	var s2 = Simulation.new(m)
	s2.step({"type": "wait"})
	check(s2.cameras[0].suspicion == 1, "camera sees player in its cone")
	s2.step({"type": "wait"}); s2.step({"type": "wait"})
	check(s2.cameras[0].suspicion == 0 and not s2.cameras[0].sees_player, "camera facing away: suspicion decays")
	# Detection by camera is attributed to the camera.
	var m2 = Mission.from_dict({"id": "t", "map": rows, "cameras": [{"id": "c", "pos": [0, 1], "facings": [[1, 0]], "hold": 2, "range": 8}], "rules": {"suspicion_threshold": 3, "close_range": 0}})
	var s3 = Simulation.new(m2)
	for i in 3:
		s3.step({"type": "wait"})
	check(s3.done and s3.cause["reason"] == "detected" and s3.cause["kind"] == "camera" and s3.cause["guard"] == "c", "camera detection reported with kind=camera")
	# Disable from panel.
	var s4 = Simulation.new(m)
	s4.player = Vector2i(3, 1)
	s4.step({"type": "disable", "camera": "c"})
	check(s4.cameras[0].disabled and s4.cameras[0].suspicion == 0, "camera disabled at panel")
	for i in 5:
		s4.step({"type": "wait"})
	check(not s4.done and s4.cameras[0].suspicion == 0, "disabled camera never detects")
	var s5 = Simulation.new(m)
	s5.step({"type": "disable", "camera": "c"})
	check(s5.done and s5.cause["reason"] == "disable_off_panel", "disable off panel fails")
	# Locked door / keycard.
	var km = Mission.from_dict({"id": "k", "map": ["#######", "#SK.L.#", "#######"], "rules": {}})
	check(km.grid.is_walkable(Vector2i(4, 1), true) and not km.grid.is_walkable(Vector2i(4, 1), false), "locked door passable only with key")
	check(Pathfinding.path(km.grid, Vector2i(1, 1), Vector2i(5, 1), false) == null, "no path through locked door without key")
	check(Pathfinding.path(km.grid, Vector2i(1, 1), Vector2i(5, 1), true).size() == 4, "path through locked door with key")
	var s6 = Simulation.new(km)
	s6.step({"type": "move", "dir": Vector2i(1, 0)})
	s6.step({"type": "pickup"})
	check(s6.has_key and s6.events.any(func(e): return e["type"] == "key_acquired"), "pickup grants key and logs event")
	s6.step({"type": "move", "dir": Vector2i(1, 0)}); s6.step({"type": "move", "dir": Vector2i(1, 0)})
	check(not s6.done and s6.player == Vector2i(4, 1), "can step onto locked door with key")
	var s7 = Simulation.new(km)
	s7.step({"type": "pickup"})
	check(s7.done and s7.cause["reason"] == "pickup_off_key", "pickup off key fails")
	# Doors block sight.
	var dm = Mission.from_dict({"id": "d", "map": ["#######", "#.D..S#", "#######"], "guards": [{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], "rules": {}})
	var sd = Simulation.new(dm)
	sd.step({"type": "wait"})
	check(sd.guards[0].suspicion == 0, "closed door blocks line of sight")
	# Validator for new actions.
	var vm = Mission.load_file("res://missions/m2_back_office.json")
	var V = PlanValidator
	check(not V.validate(vm, Plan.from_array([{"type": "move_to", "cell": [12, 3]}, {"type": "exit"}])).is_empty(), "locked door cell rejected without key")
	check(V.validate(vm, Plan.from_array([{"type": "pickup"}])).size() >= 1, "pickup off key rejected")
	check(V.validate(vm, Plan.from_array([{"type": "disable", "camera": "nope"}])).size() >= 1, "unknown camera rejected")
	var e := V.validate(vm, Plan.from_array([{"type": "disable", "camera": "c1"}]))
	check(e.size() >= 1 and e[0].contains("panel"), "disable-off-panel error mentions panel")
	var ok := V.validate(vm, Plan.from_array([{"type": "move_to", "cell": [7, 1]}, {"type": "pickup"}, {"type": "move_to", "cell": [16, 3]}, {"type": "acquire"}, {"type": "move_to", "cell": [1, 6]}, {"type": "exit"}]))
	check(ok.is_empty(), "key makes locked door reachable in validation: %s" % [ok])

func test_app_layer() -> void:
	print("planner / preview / UI smoke")
	var m = Mission.load_file("res://missions/m2_back_office.json")
	var pl = Planner.new(m)
	check(pl.try_move_to(Vector2i(0, 0)) != "", "planner rejects wall")
	check(pl.actions.is_empty(), "rejected action leaves plan unchanged")
	check(pl.try_move_to(Vector2i(12, 3)) != "", "planner rejects locked door without key")
	check(pl.try_append({"type": "acquire"}) != "", "planner rejects acquire off target")
	check(pl.try_move_to(Vector2i(7, 1)) == "" and pl.try_append({"type": "pickup"}) == "", "planner accepts legal move + pickup")
	check(pl.has_key() and pl.virtual_pos() == Vector2i(7, 1), "planner tracks key and virtual position")
	check(pl.try_move_to(Vector2i(16, 3)) == "", "locked door becomes passable after pickup in planner")
	check(not pl.is_complete() and pl.completion_hint() != "", "incomplete plan reports what is missing")
	pl.undo(); pl.undo(); pl.undo()
	check(pl.actions.is_empty(), "undo removes actions")
	# Preview must agree with the authoritative simulation (same guard/camera positions at every tick).
	var ref = m.data["reference_solutions"][0]
	var res := Executor.run(m, Plan.from_array(ref["actions"]))
	var agree := true
	for t in [0, 5, 13, 29, res["ticks"]]:
		var snap: Dictionary = Preview.snapshot(m, t)
		var tr: Dictionary = res["trace"][t]
		for i in snap["guards"].size():
			agree = agree and snap["guards"][i]["pos"] == tr["guards"][i]["pos"] and snap["guards"][i]["facing"] == tr["guards"][i]["facing"]
		agree = agree and snap["cameras"][0]["facing"] == tr["cameras"][0]["facing"]
	check(agree, "Preview agrees with simulation trace")
	# UI smoke test: build the real scene, plan, execute, finish.
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://test_save_%s.json" % OS.get_process_id()
	root.add_child(main)
	await process_frame
	main.load_mission("m3_vault")
	for a in main.mission.data["reference_solutions"][0]["actions"]:
		check(main.planner.try_append(a) == "", "UI planner accepts reference step")
	main._refresh_plan()
	main._execute()
	check(main.mode == main.Mode.RUN, "UI enters RUN mode")
	main._advance_to(100000.0)
	check(main.mode == main.Mode.RESULT and main.deb_status_label.text.begins_with("Mission Complete") and main.sheet_open(), "UI reaches success result and opens the debrief")
	main.load_mission("m1_gallery")
	for a in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(a)
	main._execute(); main._advance_to(100000.0)
	check(main.deb_status_label.text == "Mission Failed" and main.detail.text.contains("Trigger"), "UI shows failure debrief")
	# Intel flow in the real UI.
	main.load_mission("m3_vault")
	check(main.intel_row.visible and main.planner.intel_left == 2, "UI shows intel row with budget")
	main.tick_slider.value = 8
	check(main.board.view["guards"].is_empty(), "UI hides unknown guards when scrubbing")
	main.intel_pick.select(0)
	main._investigate()
	check(main.planner.intel_left == 1 and main.board.view["guards"].size() == 1, "UI investigate reveals the guard")
	main.load_mission("m4_loading_dock")
	check(not main.intel_row.visible, "intel row hidden in missions without intel")
	# Campaign flow: locks, stars persisted, unlocking.
	main.queue_free()
	var m2 = load("res://src/ui/main.tscn").instantiate()
	m2.save_path = "user://test_save_flow_%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(m2.save_path)
	root.add_child(m2)
	await process_frame
	await process_frame
	check(m2.mode == m2.Mode.MENU and m2.title.visible, "app starts on the title screen")
	m2.show_cases()
	await process_frame
	m2.show_missions(1)
	await process_frame
	check(not m2.menu_list.get_node("Mission_m1_gallery").disabled and m2.menu_list.get_node("Mission_m1b_archive").disabled, "mission 2 locked until mission 1 is cleared")
	m2.load_mission("m1_gallery")
	for a in m2.mission.data["reference_solutions"][0]["actions"]:
		m2.planner.try_append(a)
	m2._execute(); m2._advance_to(100000.0)
	check(m2.save_mgr.stars("m1_gallery") >= 1, "result recorded in save")
	var stat_texts := []
	for row in m2.deb_stats.get_children():
		for ch in row.get_children():
			if ch is Label:
				stat_texts.append(ch.text)
	check(stat_texts.size() == 4 and stat_texts[1].begins_with("Seen:") and m2.detail.text.contains("3 stars"), "debrief lists time, seen, actions, challenges and the rule for each star (%s)" % [stat_texts])
	m2.show_menu("")
	await process_frame
	await process_frame
	check(not m2.menu_list.get_node("Mission_m1b_archive").disabled, "mission 2 unlocked after clearing mission 1")
	check(m2.event_list.get_child_count() >= 1, "event log built")
	var reloaded = SaveManager.new(m2.save_path)
	reloaded.load_data()
	check(reloaded.stars("m1_gallery") >= 1, "progress survives restart (read back from disk)")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(m2.save_path + suffix)
	m2.queue_free()
	app_layer_done = true

func test_guard_states() -> void:
	print("guard state machine")
	var rows := ["#########", "#.......#", "#####.###", "#####.###", "#####S###", "#########"]
	# Guard patrols (1,1)<->(3,1), facing east. Player starts in a side alcove at (5,4).
	var m = small_mission(rows, [{"id": "g", "patrol": [[1, 1], [3, 1]], "vision_range": 6}], {"suspicion_threshold": 3, "close_range": 0})
	var s = Simulation.new(m)
	var g = s.guards[0]
	# Walk up to the corridor (5,1): guard must freeze while it sees us.
	s.step({"type": "wait"}); s.step({"type": "wait"})   # time it so the guard is walking east when we step out
	for d in [Vector2i(0, -1), Vector2i(0, -1)]:
		s.step({"type": "move", "dir": d})
	s.step({"type": "move", "dir": Vector2i(0, -1)})   # now at (5,1), in the guard's corridor
	check(g.sees_player, "setup: guard sees the player in the corridor (freeze test is not vacuous)")
	if g.sees_player:
		var p1 = g.pos
		s.step({"type": "wait"})
		check(g.pos == p1 or s.done, "guard freezes in place while it sees the player")
		check(g.state_name(3) in ["SUSPICIOUS", "ALERT"], "state is SUSPICIOUS while seen")
	# Fresh scenario for investigation: build suspicion 2, then hide.
	var s2 = Simulation.new(m)
	var g2 = s2.guards[0]
	g2.suspicion = 2
	g2.sees_player = true
	g2.last_seen = Vector2i(5, 1)
	s2.step({"type": "wait"})   # player at (5,4): unseen -> suspicion 1, lost sight -> investigation starts
	check(g2.is_investigating(), "guard starts investigating after losing sight with suspicion left")
	check(g2.state_name(3) == "INVESTIGATE", "state is INVESTIGATE")
	check(s2.events.any(func(e): return e["type"] == "investigating" and e["target"] == Vector2i(5, 1)), "investigation event logged with target")
	var ticks := 0
	var visited_target := false
	while g2.is_investigating() and ticks < 40 and not s2.done:
		s2.step({"type": "wait"})
		visited_target = visited_target or g2.pos == Vector2i(5, 1)
		ticks += 1
	check(not s2.done, "player stayed hidden: no detection")
	check(visited_target, "guard walked to the last seen cell")
	check(ticks < 40 and not g2.is_investigating(), "investigation terminates")
	check(g2.pos == g2.cells[g2.idx], "guard is back on its patrol loop")
	check(g2.state_name(3) == "PATROL", "state returns to PATROL")
	# Determinism of the whole thing.
	var a = Simulation.new(m); var b = Simulation.new(m)
	for i in 30:
		a.step({"type": "wait"}); b.step({"type": "wait"})
	check(str(a.trace) == str(b.trace), "guard state machine is deterministic")
	# Preview (no player) never triggers detours.
	var snap: Dictionary = Preview.snapshot(m, 10)
	check(snap["guards"][0]["state"] == "PATROL", "preview guards just patrol")

func test_noisemaker() -> void:
	print("noisemaker")
	var m = Mission.load_file("res://missions/m4_loading_dock.json")
	var V = PlanValidator
	check(not V.validate(m, Plan.from_array([{"type": "throw", "cell": [18, 5]}])).is_empty(), "throw out of range rejected")
	check(not V.validate(m, Plan.from_array([{"type": "throw", "cell": [0, 0]}])).is_empty(), "throw at wall rejected")
	check(not V.validate(m, Plan.from_array([{"type": "throw", "cell": [9, 1]}, {"type": "throw", "cell": [9, 1]}])).is_empty(), "second throw rejected (stock of 1)")
	var s = Simulation.new(m)
	s.player = Vector2i(7, 3)
	s.step({"type": "throw", "cell": Vector2i(9, 1)})
	check(s.noise_left == 0 and s.events.any(func(e): return e["type"] == "noise" and e["lured"] == ["g1"]), "noise lures the guard and consumes the item")
	check(s.guards[0].is_investigating(), "lured guard investigates")
	var s2 = Simulation.new(m.without_equipment())
	s2.step({"type": "throw", "cell": Vector2i(2, 1)})
	check(s2.done and s2.cause["reason"] == "illegal_throw", "runtime refuses throw with no stock")

func test_stars() -> void:
	print("star model")
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var un = Solver.solve(m, [], 400000, true)
		check(un["solved"], id + ": an unseen solution exists (2 stars achievable)")
		check(int(m.data["unseen_fastest"]) == int(un["ticks"]) and int(m.data["par_ticks"]) >= int(un["ticks"]) + 4, id + ": unseen_fastest matches solver and par >= it + 4 (par policy itself is tested in the content suite)")
		var r := Executor.run(m, Plan.from_array(Solver.to_plan_actions(m, un["primitives"])))
		check(r["rating"]["stars"] == 3, id + ": fastest unseen plan earns 3 stars")
		# A plan that succeeds but is seen is capped at 1 star (reference 'fastest approach' of m3 is seen).
		for ref in m.data["reference_solutions"]:
			var rr := Executor.run(m, Plan.from_array(ref["actions"]))
			check(rr["rating"]["stars"] >= 1 and rr["rating"]["completed"], "%s: reference '%s' earns >= 1 star" % [id, ref["name"]])
			check(rr["rating"]["stars"] == 1 + (1 if rr["rating"]["unseen"] else 0) + (1 if rr["rating"]["unseen"] and rr["ticks"] <= m.data["par_ticks"] else 0), "%s: star arithmetic consistent for '%s'" % [id, ref["name"]])
	# Speed can never buy stars: across ALL missions, every reference route that was seen earns exactly 1 star however fast it is.
	var seen_refs := 0
	for mid in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		var mm = Mission.load_file("res://missions/%s.json" % mid)
		for ref in mm.data["reference_solutions"]:
			var rr := Executor.run(mm, Plan.from_array(ref["actions"]))
			if not rr["rating"]["unseen"]:
				seen_refs += 1
				check(rr["rating"]["stars"] == 1, "%s: seen route '%s' (%d ticks, within par: %s) earns exactly 1 star" % [mid, ref["name"], rr["ticks"], rr["rating"]["within_par"]])
	check(seen_refs >= 3, "the campaign contains several seen-but-fast routes to prove the rule (%d)" % seen_refs)
	var m3 = Mission.load_file("res://missions/m3_vault.json")
	var bad := Executor.run(m3, Plan.from_array(m3.data["known_failures"][0]["actions"]))
	check(bad["rating"]["stars"] == 0, "failure earns 0 stars")

func test_intel() -> void:
	print("intelligence")
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var intel: Dictionary = m.data.get("intel", {})
		var ids := []
		for g in m.data.get("guards", []):
			ids.append(g["id"])
		for c in m.data.get("cameras", []):
			ids.append(c["id"])
		var cheapest := {}
		for it in intel.get("items", []):
			check(ids.has(it["target"]), "%s: intel item %s targets an existing guard/camera" % [id, it["id"]])
			check(int(it["cost"]) >= 1 and it["label"] != "", "%s: intel item %s has cost and label" % [id, it["id"]])
			cheapest[it["target"]] = mini(int(cheapest.get(it["target"], 99)), int(it["cost"]))
		for t in cheapest:
			check(int(cheapest[t]) <= int(intel["points"]), "%s: hidden %s is discoverable within the budget (never hide a rule with no way to find it)" % [id, t])
		if not intel.is_empty():
			var total := 0
			for it in intel["items"]:
				total += int(it["cost"])
			check(total > int(intel["points"]), "%s: budget forces a trade-off (cannot learn everything)" % id)
	var m3 = Mission.load_file("res://missions/m3_vault.json")
	var pl = Planner.new(m3)
	check(pl.intel_left == 2 and pl.has_intel(), "planner starts with the mission's points")
	check(not pl.is_known("g1") and not pl.is_known("c1"), "governed watchers start unknown")
	var t0 := pl.filter_view(Preview.snapshot(m3, 0))
	var t9 := pl.filter_view(Preview.snapshot(m3, 9))
	check(t0["guards"].size() == 2 and t0["guards"][0]["known"] == false, "tick 0 shows unknown guards as markers")
	check(t9["guards"].is_empty() and t9["cameras"].is_empty(), "later ticks hide unknown watchers entirely")
	check(pl.try_reveal("i_g1") == "" and pl.intel_left == 1 and pl.is_known("g1") and not pl.is_known("g2"), "revealing spends points and only reveals its target")
	check(pl.try_reveal("i_g1") != "" and pl.intel_left == 1, "cannot re-buy an item (no points spent)")
	check(pl.try_reveal("nope") != "", "unknown item rejected")
	check(pl.try_reveal("i_c1") == "" and pl.intel_left == 0, "second reveal uses the last point")
	check(pl.try_reveal("i_g2") != "" and not pl.is_known("g2"), "cannot overspend; item stays unknown")
	var t9b := pl.filter_view(Preview.snapshot(m3, 9))
	check(t9b["guards"].size() == 1 and t9b["guards"][0]["id"] == "g1" and t9b["cameras"].size() == 1, "revealed watchers are visible at any tick")
	# Intel is presentation only: the simulation result is identical with or without any reveals.
	var before := Executor.run(m3, Plan.from_array(m3.data["reference_solutions"][0]["actions"]))
	var after := Executor.run(m3, Plan.from_array(m3.data["reference_solutions"][0]["actions"]))
	check(str(before["trace"]) == str(after["trace"]) and not before["trace"][5]["guards"].is_empty(), "execution is unaffected by intel and always shows everything")
	var m4 = Mission.load_file("res://missions/m4_loading_dock.json")
	var p4 = Planner.new(m4)
	check(not p4.has_intel() and p4.is_known("g1") and p4.filter_view(Preview.snapshot(m4, 7))["guards"].size() == 1, "missions without intel show everything")

func _fresh_main(path: String):
	var m = load("res://src/ui/main.tscn").instantiate()
	m.save_path = path
	root.add_child(m)
	return m

func _rm_save(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)

func test_mobile() -> void:
	print("mobile behaviour")
	# --- planner: step removal and drafts
	var m2 = Mission.load_file("res://missions/m2_back_office.json")
	var pl = Planner.new(m2)
	for a in [{"type": "move_to", "cell": [7, 1]}, {"type": "pickup"}, {"type": "move_to", "cell": [16, 3]}, {"type": "acquire"}]:
		check(pl.try_append(a) == "", "setup step accepted")
	check(pl.try_remove(1) != "" and pl.actions.size() == 4, "removing the keycard pickup is refused (later steps depend on it), plan unchanged")
	check(pl.try_remove(99) != "", "removing a missing step is refused")
	pl.try_append({"type": "wait", "ticks": 2})
	check(pl.try_remove(4) == "" and pl.actions.size() == 4, "removing an independent step works")
	var draft := pl.to_draft()
	var pl2 = Planner.new(m2)
	check(pl2.restore_draft(draft) and pl2.actions == pl.actions, "draft round-trips")
	check(not Planner.new(m2).restore_draft({"actions": [{"type": "move_to", "cell": [0, 0]}]}), "illegal draft rejected (mission data may have changed)")
	check(not Planner.new(m2).restore_draft({"nonsense": 1}), "garbage draft rejected")
	var m3 = Mission.load_file("res://missions/m3_vault.json")
	var p3 = Planner.new(m3)
	p3.try_reveal("i_g1")
	var p3b = Planner.new(m3)
	check(p3b.restore_draft(p3.to_draft()) and p3b.intel_left == 1 and p3b.is_known("g1"), "draft restores spent intel")
	# --- save manager drafts
	var spath := "user://test_drafts_%d.json" % OS.get_process_id()
	_rm_save(spath)
	var sm = SaveManager.new(spath)
	sm.load_data()
	sm.set_draft("m1", {"actions": [{"type": "wait", "ticks": 1}]})
	sm.save()
	var sm2 = SaveManager.new(spath)
	sm2.load_data()
	var got: Array = sm2.get_draft("m1").get("actions", [])
	check(got.size() == 1 and got[0]["type"] == "wait" and sm2.get_draft("zzz").is_empty(), "drafts persist (JSON numbers come back as floats, so compare numerically) and default to empty")
	sm2.clear_draft("m1")
	check(sm2.get_draft("m1").is_empty(), "draft cleared")
	_rm_save(spath)
	# --- UI: touch targets, toolbar contents, sheets, lifecycle
	var path := "user://test_mobile_%d.json" % OS.get_process_id()
	_rm_save(path)
	var main = _fresh_main(path)
	await process_frame
	main.load_mission("m2_back_office")
	check(main.sheet_open(), "briefing sheet opens on a new mission")
	var small := []
	for grp in [main.dock_main, main.top_bar, main.plan_strip]:
		for b in grp.get_children():
			if b is Button and b.custom_minimum_size.y < 48:
				small.append(b.text)
	check(small.is_empty(), "all dock / header / plan-strip buttons are >= 48 dp tall: %s" % [small])
	var labels := []
	for b in main.dock_main.get_children():
		labels.append(b.text)
	check(labels == ["MOVE", "WAIT", "MORE"], "m2 dock: MOVE, WAIT, MORE only (no NOISE without a noisemaker): %s" % [labels])
	check(main.dock_ctx.get_child_count() == 0, "no contextual action is offered before the plan reaches a place where one works")
	main._close_sheet()
	check(not main.sheet_open(), "sheet closes")
	main._show_page("actions", "Action list")
	main._go_back()
	check(not main.sheet_open() and main.mode == main.Mode.PLAN, "Android back closes an open sheet first, stays in the mission")
	main._add({"type": "move_to", "cell": [7, 1]})
	main._add({"type": "pickup"})
	check(main.actions_btn.text == "Actions (2)", "actions counter updates")
	main.board.cell_clicked.emit(Vector2i(0, 0))
	check(main.message.text != "" and main.planner.actions.size() == 2, "tapping a wall explains why and changes nothing")
	# background the app: the draft must already be on disk
	main._notification(MainClass_PAUSED())
	var disk = SaveManager.new(path)
	disk.load_data()
	check(not disk.get_draft("m2_back_office").is_empty() and disk.get_draft("m2_back_office")["actions"].size() == 2, "pausing the app persists the unfinished plan")
	main._go_back()
	check(main.sheet_open() and main.current_page == "briefing", "Android back from planning returns to the briefing")
	main._go_back()
	check(main.mode == main.Mode.MENU and main.menu_view == "missions", "Android back from the briefing returns to the mission list")
	check(main.menu_list.get_node("Mission_m1_gallery") != null, "mission list rebuilt")
	main.queue_free()
	await process_frame
	# cold start (process killed): plan comes back
	var main2 = _fresh_main(path)
	await process_frame
	await process_frame
	main2.load_mission("m2_back_office")
	check(main2.planner.actions.size() == 2 and not main2.sheet_open(), "restart restores the unfinished plan and skips the briefing")
	check(main2.message.text.contains("Restored"), "player is told the plan was restored")
	main2.load_mission("m4_loading_dock")
	var labels4 := []
	for b in main2.dock_main.get_children():
		labels4.append(b.text)
	check(labels4 == ["MOVE", "WAIT", "NOISE", "MORE"], "m4 dock: NOISE appears because the mission grants a noisemaker: %s" % [labels4])
	# finishing a mission clears its draft
	main2.load_mission("m1_gallery")
	for a in main2.mission.data["reference_solutions"][0]["actions"]:
		main2.planner.try_append(a)
	main2._refresh_plan()
	main2._execute()
	main2._advance_to(1.0e9)
	check(main2.save_mgr.get_draft("m1_gallery").is_empty() and main2.save_mgr.stars("m1_gallery") >= 1, "success records stars and clears the draft")
	check(main2.sheet_open() and main2.result_btn.visible, "debrief sheet opens automatically and can be reopened")
	main2._jump_to_event(int(main2.result["events"][0]["tick"]))
	check(not main2.sheet_open(), "jumping to an event closes the page to show the board at that moment")
	main2.queue_free()
	_rm_save(path)
	mobile_done = true

func MainClass_PAUSED() -> int:
	return MainLoop.NOTIFICATION_APPLICATION_PAUSED
