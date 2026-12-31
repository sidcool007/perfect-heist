## Screenshots of the mobile layout. xvfb-run godot --path . --rendering-driver opengl3 --resolution WxH -s res://tools/mobile_shot.gd -- <outdir> <tag>
extends SceneTree
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var tag: String = OS.get_cmdline_user_args()[1]
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://mshot_%s.json" % tag
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	root.add_child(main)
	await _f(4)
	_save(out, tag, "menu")
	main.load_mission("m2_back_office")
	await _f(4)
	_save(out, tag, "brief")
	main._close_sheet()
	for a in main.mission.data["reference_solutions"][0]["actions"].slice(0, 6):
		main.planner.try_append(a)
	main.tick_slider.value = 12
	main._refresh_plan()
	await _f(4)
	_save(out, tag, "plan")
	main.board.zoom_at(main.board._center(Vector2i(7, 1)) if false else Vector2(900, 300), 2.2)
	await _f(3)
	_save(out, tag, "zoom")
	main.board.reset_view()
	main._refresh_steps()
	main._show_page("steps", "Your plan")
	await _f(3)
	_save(out, tag, "steps")
	main._close_sheet()
	main.load_mission("m3_vault")
	main._close_sheet()
	main._show_page("intel", "Intelligence")
	await _f(3)
	_save(out, tag, "intel")
	main._close_sheet()
	for a in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(a)
	main._execute()
	main._advance_to(6.0)
	await _f(3)
	_save(out, tag, "run")
	main._advance_to(1.0e9)
	await _f(4)
	_save(out, tag, "result")
	var det := -1
	for e in main.result["events"]:
		if e["type"] == "detected" or e["type"] == "contact":
			det = int(e["tick"])
	main.seek(float(det + 1), false)
	main._close_sheet()
	await main.get_tree().create_timer(1.2).timeout   # let the end-of-run flash finish so the shot shows the board, not the wash
	await _f(3)
	_save(out, tag, "alert")
	main._show_page("help", "How to play")
	await _f(3)
	_save(out, tag, "help")
	main._close_sheet()
	await _f(3)
	_save(out, tag, "after")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	quit()
func _f(n: int) -> void:
	for i in n:
		await process_frame
func _save(out: String, tag: String, name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
