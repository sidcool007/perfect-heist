## The design system and the redesigned screens (title, case files, report, route drawing).
extends RefCounted
const Style = preload("res://src/ui/style.gd")
const Art = preload("res://src/ui/art.gd")
const Mission = preload("res://src/sim/mission.gd")
const Planner = preload("res://src/app/planner.gd")
var t

func _opaque_pixels(tex: ImageTexture) -> int:
	var img := tex.get_image()
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.2:
				n += 1
	return n

func run(runner) -> void:
	t = runner
	print("design system + redesigned screens")
	# --- fonts really load (a silent fallback to the engine font would lose the whole identity)
	for k in ["display", "body", "bold"]:
		t.check(Style.font(k) != ThemeDB.fallback_font and Style.font(k) is FontFile, "font '%s' loads from the bundled file" % k)
	t.check(FileAccess.file_exists("res://assets/fonts/OFL-BebasNeue.txt") and FileAccess.file_exists("res://assets/fonts/OFL-Barlow.txt"), "font licences (SIL OFL) ship next to the fonts")
	# --- every icon and sprite rasterises to real pixels at phone sizes
	var empty_icons := []
	for k in Art.kinds():
		var tex := Art.icon(k, 40, Color.WHITE)
		if tex == null or _opaque_pixels(tex) < 40:
			empty_icons.append(k)
	t.check(empty_icons.is_empty() and Art.kinds().size() >= 25, "all %d icons rasterise (empty: %s)" % [Art.kinds().size(), empty_icons])
	var empty_sprites := []
	for k in Art.SPRITES.keys():
		var tex2 := Art.sprite(k, 64)
		if _opaque_pixels(tex2) < 200:
			empty_sprites.append(k)
	t.check(empty_sprites.is_empty(), "all %d board sprites rasterise (empty: %s)" % [Art.SPRITES.size(), empty_sprites])
	t.check(Art.icon("play", 40, Color.WHITE) == Art.icon("play", 40, Color.WHITE) and Art.icon("play", 40, Color.WHITE) != Art.icon("play", 40, Color.RED), "icons are cached per (kind, size, colour)")
	# icon colour really changes the pixels (themeable)
	var px := Art.icon("check", 48, Color("ff0000")).get_image()
	var reddish := 0
	for y in px.get_height():
		for x in px.get_width():
			var c := px.get_pixel(x, y)
			if c.a > 0.5 and c.r > 0.8 and c.g < 0.3:
				reddish += 1
	t.check(reddish > 30, "an icon takes the requested colour (%d red pixels)" % reddish)
	# --- theme variations that the screens rely on
	var th := Style.build_theme()
	for v in ["Primary", "Tool", "Ghost", "Card"]:
		t.check(th.get_type_variation_base(v) == "Button" and th.has_stylebox("normal", v) and th.has_stylebox("pressed", v), "theme variation '%s' has normal/pressed styles" % v)
	t.check(th.has_icon("checked", "CheckBox") and th.has_icon("grabber", "HSlider"), "custom toggle and slider thumb icons exist")
	# --- route drawing follows real walkable paths on every mission
	var bad := 0
	var checked := 0
	for id in ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m5_penthouse", "m6_server_farm"]:
		var m = Mission.load_file("res://missions/%s.json" % id)
		var pl = Planner.new(m)
		for a in m.data["reference_solutions"][0]["actions"]:
			pl.try_append(a)
		var rt: Dictionary = pl.route()
		var cells: Array = rt["cells"]
		var prev: Vector2i = cells[0]
		var ok: bool = cells[0] == m.grid.entry
		for i in range(1, cells.size()):
			var c: Vector2i = cells[i]
			if absi(c.x - prev.x) + absi(c.y - prev.y) > 1 or m.grid.tile(c) == "#":
				ok = false
			prev = c
		checked += 1
		if not ok:
			bad += 1
		t.check(ok and rt["nodes"].size() > 0, "%s: the drawn route is a continuous walk through floor cells (%d cells, %d waypoints)" % [id, cells.size(), rt["nodes"].size()])
	t.check(checked == 7 and bad == 0, "route check covered all missions")
	# --- screens
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://design_%d.json" % OS.get_process_id()
	main.build_music = false
	t.root.add_child(main)
	await t.process_frame
	await t.process_frame
	t.check(main.title.visible and not main.cases.visible and main.mode == main.Mode.MENU, "the app opens on the title screen")
	t.check(main.title.play_btn.custom_minimum_size.y >= 72 and main.title.cases_btn.custom_minimum_size.y >= 72 and main.title.settings_btn.custom_minimum_size.x >= 72, "title buttons meet the touch floor")
	t.check(main.continue_target() == "m1_gallery" and main.title.play_btn.text.contains("PLAY"), "a fresh save continues into case 1 and says PLAY")
	main.save_mgr.record("m1_gallery", 2, 40)
	main.show_title()
	t.check(main.continue_target() == "m1b_archive" and main.title.play_btn.text.contains("CASE 02"), "after clearing case 1, CONTINUE points at case 2 (%s)" % main.title.play_btn.text)
	main.show_cases()
	await t.process_frame
	var locked: Button = main.menu_list.get_node("Mission_m2_back_office")
	var open_card: Button = main.menu_list.get_node("Mission_m1b_archive")
	t.check(locked.disabled and not open_card.disabled and main.menu_list.get_child_count() == main.MISSIONS.size(), "locked cases are disabled, the next one is open, every mission has a card")
	t.check(main.cases.visible and not main.title.visible, "the case files replace the title screen")
	main._go_back()
	t.check(main.title.visible and not main.cases.visible, "back from the case files returns to the title (not out of the app)")
	main.show_cases()
	main.load_mission("m1_gallery")
	t.check(main.mode == main.Mode.PLAN and not main.menu.visible, "opening a card starts the mission")
	main.show_menu("")
	t.check(main.cases.visible, "leaving a mission returns to the case files")
	# --- the report
	main.save_mgr.set_setting("reduce_motion", true)
	main.load_mission("m1_gallery")
	main._close_sheet()
	main.planner.clear()
	for a in main.mission.data["reference_solutions"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	main.seek(1.0e9, false)
	t.check(main.stamp_label.text == "ESCAPED" and main.stats_label.text.begins_with("IN "), "success shows the ESCAPED stamp and the step count (%s)" % main.stats_label.text)
	var earned := 0
	for i in 3:
		var tx: ImageTexture = (main.star_row.get_child(i) as TextureRect).texture
		if tx == Art.icon("star_fill", 64, Style.AMBER):
			earned += 1
	t.check(earned == int(main.result["rating"]["stars"]) and main.stamp.modulate.a == 1.0 and main.stamp.scale == Vector2.ONE, "the report shows exactly the stars earned (%d), instantly under Reduce motion" % earned)
	var rows: int = main.obj_box.get_child_count()
	t.check(main.obj_box.visible and rows == 3, "three objective rows are listed")
	main.save_mgr.set_setting("reduce_motion", false)
	main._edit_plan()
	main.planner.clear()
	for a in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	main.seek(1.0e9, false)
	t.check(main.stamp_label.text == "COMPROMISED" and not main.obj_box.visible and main.stats_label.text.begins_with("SPOTTED"), "failure shows COMPROMISED, no objective list, and where it was spotted")
	t.check(main.stamp.scale.x > 1.5 and main.stamp.modulate.a < 0.5, "with motion on, the stamp starts big and transparent (it is about to slam in)")
	await t.create_timer(0.7).timeout
	t.check(is_equal_approx(main.stamp.scale.x, 1.0) and main.stamp.modulate.a > 0.99, "...and settles at normal size")
	# --- motion layer: confetti only for three stars; press feedback respects Reduce motion; fades
	main.save_mgr.set_setting("reduce_motion", true)
	main._apply_settings()
	t.check(Style.reduce_motion, "the reduce-motion setting reaches the motion helpers")
	var probe := Button.new()
	probe.size = Vector2(100, 80)
	main.add_child(probe)
	Style.press_fx(probe)
	probe.button_down.emit()
	t.check(probe.scale == Vector2.ONE, "press squish is skipped under Reduce motion")
	main.save_mgr.set_setting("reduce_motion", false)
	main._apply_settings()
	probe.button_down.emit()
	await t.create_timer(0.15).timeout
	t.check(probe.scale.x < 0.99, "a held button squishes slightly (%.2f)" % probe.scale.x)
	probe.button_up.emit()
	await t.create_timer(0.3).timeout
	t.check(is_equal_approx(probe.scale.x, 1.0), "and springs back on release")
	probe.queue_free()
	main.confetti.stop()
	main._edit_plan()
	main.planner.clear()
	for a in main.mission.data["reference_solutions"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	main.seek(1.0e9, false)
	await t.create_timer(1.6).timeout
	var stars_now := int(main.result["rating"]["stars"])
	t.check(main.confetti.active == (stars_now >= 3), "confetti fires exactly for a 3-star result (stars=%d, active=%s)" % [stars_now, str(main.confetti.active)])
	main.confetti.burst(Vector2(300, 300))
	t.check(main.confetti.active and main.confetti._parts.size() == 70, "a burst launches 70 pieces")
	await t.create_timer(2.1).timeout
	t.check(not main.confetti.active and not main.confetti.visible, "confetti stops by itself")
	# --- board art uses the sprite library
	var src := FileAccess.get_file_as_string("res://src/ui/board.gd")
	t.check(src.contains('_spr("guard"') and src.contains('_spr("player"') and src.contains('"camera_off" if cd["disabled"] else "camera"') and src.contains('_spr("gem"') and src.contains('_spr("locked"') and src.contains('_spr("door"') and src.contains('_spr("key"'), "the board draws sprites for every actor and item")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame
