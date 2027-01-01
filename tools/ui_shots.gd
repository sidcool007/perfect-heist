## Screenshots of the real PORTRAIT build for review and evidence (spec A16). Needs a renderer:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 786x1704 --fixed-fps 60 -s res://tools/ui_shots.gd -- <dir> <prefix> [mission_id]
## 786x1704 is 2x of the 393x852 logical design baseline (use 720x1280 for the 360x640 check: pass --resolution 720x1280).
extends SceneTree
var main
var out := ""
func _f(n := 4) -> void:
	for i in n:
		await process_frame
func _shot(name: String) -> void:
	await _f(24)   # let fade-ins finish
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, name])
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = "%s/%s" % [a[0], a[1]]
	var mid: String = a[2] if a.size() > 2 else "m2_back_office"
	main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://ui_shots.json"
	main.build_music = false
	root.add_child(main)
	await _f(8)
	main.save_mgr.record("m1_gallery", 3, 36)
	main.save_mgr.record("m1b_archive", 2, 41)
	main.save_mgr.record("m2_back_office", 1, 55)
	main.save_mgr.record_challenges("m1_gallery", ["first_clear"])
	main.show_title()
	await _f(20)
	await _shot("01_main_menu")
	main.show_campaign()
	await _shot("02_campaign")
	main.show_missions(1)
	await _shot("03_mission_select")
	main.load_mission(mid)
	await _shot("04_briefing")
	main._set_brief_tab("intel")
	await _shot("04b_briefing_intel")
	main._set_brief_tab("briefing")
	main._close_sheet()
	for act in main.mission.data["reference_solutions"][0]["actions"].slice(0, 6):
		main.planner.try_append(act)
	main._refresh_plan()
	main.tick_slider.value = 12
	await _shot("05_planning")
	main._show_page("actions", "Action list")
	await _shot("06_action_list")
	main._close_sheet()
	main.planner.clear()
	for act in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(act)
	main._refresh_plan()
	await _f(2)
	main._execute()
	main.paused = true
	main.seek(5.0, false)
	await _shot("07_execution_paused")
	var det := -1
	for e in main.result["events"]:
		if e["type"] == "detected" or e["type"] == "contact":
			det = int(e["tick"])
	main.seek(float(det + 1), false)
	await _shot("08_execution_detection")
	main._show_page("event_log", "Event log")
	await _shot("09_event_log")
	main._show_page("debrief", "Debrief")
	await main.get_tree().create_timer(0.4).timeout
	await _shot("10_failure_debrief")
	main._close_sheet()
	main._edit_plan()
	main.planner.clear()
	for act in main.mission.data["reference_solutions"][0]["actions"]:
		main.planner.try_append(act)
	main._refresh_plan()
	main._execute()
	main.seek(1.0e9, false)
	await main.get_tree().create_timer(0.4).timeout
	await _shot("11_success_debrief")
	main._close_sheet()
	main._show_page("challenges", "Challenges")
	await _shot("12_challenges")
	main._show_page("settings", "Settings")
	await _shot("13_settings")
	main._show_page("settings_display", "Display")
	await _shot("13b_settings_display")
	main._close_sheet()
	main.load_state_seen = "backup"
	main.recovery_dismissed = false
	main.show_title()
	main._update_save_ui()
	await _shot("14_save_recovery_warning")
	main.save_mgr.locked_future = true
	main._update_save_ui()
	await _shot("15_future_version_warning")
	quit()
