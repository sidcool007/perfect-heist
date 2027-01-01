## Player-facing wording and flow, found by playing the game as a newcomer (see PLAYER_STUDY.md).
extends RefCounted
const PlainText = preload("res://src/ui/plain_text.gd")
const Mission = preload("res://src/sim/mission.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
var t

func _leaks(s: String) -> Array:
	var bad: Array = []
	for pat in ["\\(\\d+,\\s*\\d+\\)", "\\btick", "\\b[cg]\\d+\\b", "suspicion", "->", "distance \\d"]:
		var re := RegEx.new()
		re.compile(pat)
		if re.search(s) != null:
			bad.append(pat)
	return bad

func run(runner) -> void:
	t = runner
	print("player experience")
	t.check(PlainText.plain("Detected by camera c1 at tick 9: you were at (9,3), distance 3 from it; suspicion 2 -> 3 (limit 3).") == "Detected by camera 1 at step 9: alert meter 3 of 3.", "a detection line reads as plain English (%s)" % PlainText.plain("Detected by camera c1 at tick 9: you were at (9,3), distance 3 from it; suspicion 2 -> 3 (limit 3)."))
	t.check(PlainText.plain("First sighted by g2 at tick 4 at (7,2).") == "First sighted by guard 2 at step 4.", "coordinates and ids are translated (%s)" % PlainText.plain("First sighted by g2 at tick 4 at (7,2)."))
	t.check(PlainText.plain("Wait 3 ticks") == "Wait 3 steps" and PlainText.plain("camera c1") == "camera 1", "ticks become steps; 'camera c1' does not double the noun")
	# every real failure in the campaign, rendered through the same path the UI uses, must be free of jargon
	var checked := 0
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		var m = Mission.load_file("res://missions/%s.json" % id)
		for kf in m.data["known_failures"]:
			var r := Executor.run(m, Plan.from_array(kf["actions"]))
			var d: Dictionary = r["debrief"]
			var lines: Array = d["failed"] + d["succeeded"] + d["timeline"] + [d["first_mistake"], d["suggestion"]]
			for ln in lines:
				var leaks := _leaks(PlainText.plain(str(ln)))
				checked += 1
				t.check(leaks.is_empty(), "%s debrief line is jargon-free: '%s' %s" % [id, PlainText.plain(str(ln)), leaks])
	t.check(checked >= 14, "enough real debrief lines were checked (%d)" % checked)
	# --- live projection of the plan so far (planning-phase feedback)
	var Planner = preload("res://src/app/planner.gd")
	var pm = Mission.load_file("res://missions/m2_back_office.json")
	var pp = Planner.new(pm)
	t.check(pp.projection()["status"] == "empty", "an empty plan projects 'empty'")
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]:
		var mm = Mission.load_file("res://missions/%s.json" % id)
		# a reference 3-star plan projects 'done' with exactly the stars EXECUTE awards
		var ref: Dictionary = mm.data["reference_solutions"][0]
		for rr in mm.data["reference_solutions"]:
			if int(rr.get("stars", 0)) == 3:
				ref = rr
		var pl = Planner.new(mm)
		for a in ref["actions"]:
			pl.try_append(a)
		var proj: Dictionary = pl.projection()
		var real: Dictionary = pl.run()
		t.check(proj["status"] == "done" and proj["stars"] == int(real["rating"]["stars"]) and proj["steps"] == int(real["ticks"]), "%s: a finished plan projects exactly what EXECUTE would award (%s stars)" % [id, str(proj.get("stars"))])
		# every prefix of a known failure: projection agrees with the engine about WHEN it goes wrong
		for kf in mm.data["known_failures"]:
			var pk = Planner.new(mm)
			var caught_tick := -1
			for a in kf["actions"]:
				pk.try_append(a)
				var pj: Dictionary = pk.projection()
				if pj["status"] == "caught":
					caught_tick = int(pj["tick"])
					break
			var full := Executor.run(mm, Plan.from_array(kf["actions"]))
			t.check(caught_tick == int(full["cause"]["tick"]), "%s: projection catches the known failure at the same step as EXECUTE (%d vs %d)" % [id, caught_tick, int(full["cause"]["tick"])])
	# --- integration: hints are opt-in, debrief wording, closing sound
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://pe_%d.json" % OS.get_process_id()
	t.root.add_child(main)
	await t.process_frame
	main.load_mission("m2_back_office")
	main._close_sheet()
	var hint: String = main.mission.data["hint"]
	t.check(not main.briefing.text.contains(hint.substr(0, 30)) and not main.hint_label.visible and main.hint_btn.visible, "the briefing no longer gives the solution away; the hint is behind a button")
	main._reveal_hint()
	var tiers: Array = main.hint_tiers(hint)
	t.check(tiers.size() == 2 and tiers[0].length() < hint.length() and main.hint_label.visible and main.hint_label.text.contains(tiers[0]) and not main.hint_label.text.contains(tiers[1].substr(tiers[0].length() + 2)) and main.hint_btn.visible, "the first tap shows only a short nudge (%d of %d characters)" % [tiers[0].length(), hint.length()])
	main._reveal_hint()
	t.check(main.hint_label.text.contains(hint) and not main.hint_btn.visible, "the second tap shows the full hint")
	t.check(main.hint_tiers("One sentence only").size() == 1 and main.hint_tiers("").size() == 1, "a single-sentence hint has one tier (no crash on empty)")
	main.load_mission("m2_back_office")
	main._close_sheet()
	t.check(not main.hint_label.visible, "a fresh visit hides the hint again")
	var fail: Array = main.mission.data["known_failures"][0]["actions"]
	for a in fail:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	main.seek(1.0e9, false)
	await t.create_timer(0.9).timeout   # the verdict stamp lands, then the closing sound plays
	var shown: String = main.detail.text + " " + main.deb_suggest_label.text + " " + main.deb_status_sub.text
	t.check(main.detail.text.contains("Trigger") and _leaks(shown.replace("[", " ")).is_empty(), "the debrief page shows plain wording (leaks: %s)" % [_leaks(shown)])
	t.check(not main.detail.text.contains("Stuck?"), "no 'stuck' nudge after a single failure")
	t.check(main.sfx_log.size() > 0 and main.sfx_log[main.sfx_log.size() - 1] == "fail", "a failed run ends with the fail sting, not the detection sting playing over it (%s)" % [main.sfx_log])
	t.check(main.route_chip.text == "", "the route chip is blank outside planning")
	main._edit_plan()
	main.planner.clear()
	main._refresh_plan()
	t.check(main.route_chip.text.begins_with("Tap the map"), "an empty plan shows the prompt to plan a route, not a status (%s)" % main.route_chip.text)
	main.planner.try_append(fail[0])
	main._refresh_plan()
	t.check(main.route_chip.text.begins_with("OK") or main.route_chip.text.begins_with("!") or main.route_chip.text.begins_with("X"), "after one move the chip shows a status with a symbol (%s)" % main.route_chip.text)
	main.planner.clear()
	for a in fail:
		main.planner.try_append(a)
	main._refresh_plan()
	await t.process_frame
	await t.process_frame
	t.check(main.route_chip.text.begins_with("X  Caught at step") and main.route_chip.get_global_rect().size.y >= 30.0, "the chip has a real height so its text is visible (%s)" % [main.route_chip.get_global_rect().size])
	t.check(main.board.danger_cell != Vector2i(-1, -1), "a caught projection marks the cell where the route breaks")
	main._execute()
	main.seek(1.0e9, false)
	t.check(main.detail.text.contains("Stuck?"), "after two failures the debrief points to the hint")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame
