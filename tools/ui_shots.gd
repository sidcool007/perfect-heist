## Screenshot set of the real UI for design review and store art.  Run (needs a renderer, --fixed-fps keeps waits short):
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 --fixed-fps 60 -s res://tools/ui_shots.gd -- <dir> <prefix>
extends SceneTree
var main
var out := ""
func _f(n := 4) -> void:
	for i in n:
		await process_frame
func _shot(name: String) -> void:
	await _f(6)
	root.get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, name])
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = "%s/%s" % [a[0], a[1]]
	main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://ui_shots.json"
	main.build_music = false
	root.add_child(main)
	await _f(8)
	main.save_mgr.record("m1_gallery", 3, 36)
	main.save_mgr.record("m1b_archive", 2, 41)
	main.save_mgr.record("m2_back_office", 1, 55)
	main.save_mgr.set_draft("m4_loading_dock", {"actions": [{"type": "move_to", "cell": [3, 3]}]})
	main.show_title()
	await _f(90)   # let the backdrop animate
	await _shot("1_title")
	main.show_cases()
	await _shot("2_cases")
	main.load_mission(OS.get_environment("PH_SHOT_MISSION") if OS.get_environment("PH_SHOT_MISSION") != "" else "m2_back_office")
	await _shot("3_brief")
	main._close_sheet()
	for act in main.mission.data["reference_solutions"][0]["actions"].slice(0, 6):
		main.planner.try_append(act)
	main._refresh_plan()
	main.tick_slider.value = 12
	await _shot("4_plan")
	main.planner.clear()
	for act in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(act)
	main._refresh_plan()
	await _f(2)
	main._execute()
	main.paused = true
	main.seek(8.0, false)
	await _shot("5_run")
	main.seek(1.0e9, false)
	await main.get_tree().create_timer(1.4).timeout
	await _shot("6_fail")
	main._close_sheet()
	main._edit_plan()
	main.planner.clear()
	for act in main.mission.data["reference_solutions"][0]["actions"]:
		main.planner.try_append(act)
	main._refresh_plan()
	main._execute()
	main.seek(1.0e9, false)
	await main.get_tree().create_timer(2.5).timeout
	await _shot("7_win")
	main._show_page("help", "How to play")
	await _shot("8_help")
	main._show_page("settings", "Settings")
	await _shot("9_settings")
	quit()
