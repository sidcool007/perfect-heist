## First-mission tutorial: the pure step function and its integration into the main screen.
extends RefCounted
const Tutorial = preload("res://src/app/tutorial.gd")
var t

func run(runner) -> void:
	t = runner
	print("tutorial")
	var mv := {"type": "move_to", "cell": [3, 3]}
	var acq := {"type": "acquire"}
	var ex := {"type": "exit"}
	t.check(Tutorial.step("m1_gallery", [], false, true)["index"] == 0, "fresh plan, slider untouched -> step 1 (study the patrol)")
	t.check(Tutorial.step("m1_gallery", [], true, true)["index"] == 1, "after scrubbing, no move -> step 2 (tap to move)")
	t.check(Tutorial.step("m1_gallery", [mv], true, true)["index"] == 2, "a move planned -> step 3 (take the target)")
	t.check(Tutorial.step("m1_gallery", [mv, acq], true, true)["index"] == 3, "target taken -> step 4 (exit)")
	t.check(Tutorial.step("m1_gallery", [mv, acq, ex], true, true)["index"] == 4, "complete plan -> step 5 (EXECUTE)")
	t.check(Tutorial.step("m1_gallery", [mv], false, true)["index"] == 2, "a restored draft with moves skips the early steps even if the slider was not touched")
	t.check(Tutorial.step("m2_back_office", [], false, true).is_empty() and Tutorial.step("m1_gallery", [], false, false).is_empty(), "no coaching on other missions or when disabled")
	t.check(str(Tutorial.step("m1_gallery", [], false, true)["text"]).begins_with("1/5"), "text carries the step counter")
	# --- integration
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://tut_%d.json" % OS.get_process_id()
	t.root.add_child(main)
	await t.process_frame
	main.load_mission("m1_gallery")
	main._close_sheet()
	t.check(main.coach_text.begins_with("1/5") and main.coach_panel.visible and main.coach_label.text == main.coach_text, "opening mission 1 shows step 1 in the coaching row")
	main._say("some transient message")
	main.toast_timer.timeout.emit()
	t.check(main.coach_panel.visible and main.coach_label.text == main.coach_text and not main.toast.visible, "the coaching row is untouched by a transient toast, which fades on its own")
	main._say("")
	t.check(main.coach_panel.visible and main.coach_label.text == main.coach_text, "clearing a message does not wipe the coaching")
	main.tick_slider.value = 5
	t.check(main.coach_text.begins_with("2/5"), "scrubbing advances to step 2")
	var ref: Array = main.mission.data["reference_solutions"][0]["actions"]
	for a in ref:
		main.planner.try_append(a)
	main._refresh_plan()
	t.check(main.coach_text.begins_with("5/5"), "a finished plan shows the EXECUTE step")
	main._execute()
	t.check(main.save_mgr.data["settings"]["tutorial"] == false and main.coach_text == "", "executing completes the tutorial (and the coaching line disappears)")
	main.load_mission("m1_gallery")
	main._close_sheet()
	t.check(main.coach_text == "", "the tutorial does not return on the next visit")
	main.save_mgr.set_setting("tutorial", true)
	main.load_mission("m1_gallery")
	main._close_sheet()
	t.check(main.coach_text != "", "switching it back on in Settings replays it")
	main.load_mission("m2_back_office")
	main._close_sheet()
	t.check(main.coach_text == "", "other missions are never coached")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame
