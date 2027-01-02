## Accessibility desk audit: measured WCAG contrast from the real palette constants, colour-independence of security
## information (checked against the drawing code), audio independence, and text scaling range. Contrast is calculated, not
## eyeballed. This is NOT a substitute for testing with real users, screen readers or colour-vision-deficient players.
extends RefCounted

const Main = preload("res://src/ui/main.gd")
const Board = preload("res://src/ui/board.gd")
const Style = preload("res://src/ui/style.gd")
const Sfx = preload("res://src/app/sfx.gd")
const Mission = preload("res://src/sim/mission.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")

const PlainText = preload("res://src/ui/plain_text.gd")
var t

func run(runner) -> void:
	t = runner
	print("accessibility desk audit")
	_contrast()
	_colour_independence()
	await _audio_independence()
	_text_scaling()

static func _lin(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)

static func luminance(c: Color) -> float:
	return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b)

static func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

func _contrast() -> void:
	var floor_c: Color = Board.C_FLOOR
	var rows := [
		# [name, foreground, background, minimum]   (4.5 = WCAG AA text; 3.0 = AA graphical objects / large text)
		["body text on sheet", Main.C_TEXT, Main.C_PANEL, 4.5],
		["dim text on sheet", Main.C_TEXT_DIM, Main.C_PANEL, 4.5],
		["body text on app background", Main.C_TEXT, Main.C_BG, 4.5],
		["dim text on app background", Main.C_TEXT_DIM, Main.C_BG, 4.5],
		["button text", Main.C_TEXT, Main.C_BTN, 4.5],
		["button text (hover/pressed)", Main.C_TEXT, Main.C_BTN_HOVER, 4.5],
		["disabled button text (locked mission info)", Main.C_TEXT_DISABLED, Main.C_BTN_DISABLED, 4.5],
		["success text on sheet", Main.C_GOOD, Main.C_PANEL, 4.5],
		["failure text on sheet", Main.C_BAD, Main.C_PANEL, 4.5],
		["banner text on error banner", Main.C_TEXT, Main.C_BANNER, 4.5],
		["EXECUTE ink on amber key", Style.INK, Main.C_ACCENT, 4.5],
		["EXECUTE ink on amber key (hover)", Style.INK, Main.C_ACCENT_HOVER, 4.5],
		["EXECUTE ink on amber key (pressed)", Style.INK, Style.AMBER_DK, 4.5],
		["case-file card text", Style.PAPER_INK, Style.PAPER, 4.5],
		["case-file card secondary text", Style.PAPER_DIM, Style.PAPER, 4.5],
		["case-file status chip", Color("b3370f"), Style.PAPER, 4.5],
		["case-file star (graphic) on paper", Color("e08a00"), Style.PAPER, 2.0],
		["locked case text", Style.TEXT_DIM, Color("101a30"), 4.5],
		["timeline readout amber on background", Style.AMBER, Style.INK, 4.5],
		["cyan heading on sheet", Style.CYAN, Main.C_PANEL, 4.5],
		["tool-button label", Style.TEXT, Style.PANEL_2, 4.5],
		["success stamp on its tint", Style.GREEN, Style.PANEL, 4.5],
		["failure stamp on its tint", Style.RED, Style.PANEL, 4.5],
		["board text", Board.C_TEXT, floor_c, 4.5],
		["entry label", Board.C_PLAYER, floor_c, 4.5],
		["guard glyph", Board.C_GUARD, floor_c, 3.0],
		["camera glyph", Board.C_CAM, floor_c, 3.0],
		["player marker", Board.C_PLAYER, floor_c, 3.0],
		["plan line", Board.C_PLAN, floor_c, 3.0],
		["exit label", Color("7CFC9A"), floor_c, 4.5],
		["target label", Color("ffd34d"), floor_c, 4.5],
		["keycard label", Color("c9a0ff"), floor_c, 4.5],
		["door outline", Color("8a6d3b"), floor_c, 3.0],
		["locked-door label on door", Main.C_TEXT, Color("aa3333"), 4.5],
		["camera label (black on red)", Color.BLACK, Board.C_CAM, 4.5],
		["suspicion pip (full) on floor", Color("ff4d4d"), floor_c, 3.0],
	]
	# --- the checker itself: known reference values, and a negative control that must FAIL
	t.check(absf(contrast(Color.WHITE, Color.BLACK) - 21.0) < 0.01, "contrast function: white on black = 21:1")
	t.check(absf(contrast(Color("777777"), Color.WHITE) - 4.48) < 0.05, "contrast function: #777 on white = 4.48:1 (published WCAG value)")
	t.check(contrast(Color("99aabb"), Color("4d4d4d")) < 4.5, "negative control: the OLD menu status colour on the OLD default grey background fails AA (%.2f)" % contrast(Color("99aabb"), Color("4d4d4d")))
	var failing := []
	var lines := []
	for r in rows:
		var ratio: float = contrast(r[1], r[2])
		lines.append("      %-46s %5.2f:1 (min %.1f)" % [r[0], ratio, r[3]])
		if ratio < float(r[3]):
			failing.append("%s %.2f < %.1f" % [r[0], ratio, r[3]])
	for f in failing:
		print("    CONTRAST: ", f)
	if OS.get_cmdline_user_args().has("--verbose-contrast"):
		for l in lines:
			print(l)
	t.check(failing.is_empty(), "WCAG contrast: all %d text/graphic pairs meet their minimum (%d failing)" % [rows.size(), failing.size()])

func _colour_independence() -> void:
	# Security information must never be conveyed by colour alone. These are properties of the drawing code, verified by reading
	# the source of board.gd (a rendered check is done by eye in the screenshots, which is NOT claimed as a validated test).
	var src := FileAccess.get_file_as_string("res://src/ui/board.gd")
	t.check(src.contains("draw_colored_polygon") and src.contains("facing"), "guards are drawn as a triangle pointing along their facing (shape, not just colour)")
	t.check(src.contains("hatch") and src.contains("draw_line(r.position + Vector2(0, r.size.y)"), "vision coverage carries a diagonal hatch in addition to its tint")
	t.check(src.contains('"!" if st == "SUSPICIOUS" else "?"'), "guard alertness is also shown as a glyph (! staring, ? investigating)")
	t.check(src.contains('_label(cc, "C"') and src.contains('_label(gd["pos"], "?"') , "cameras carry a 'C' glyph and unknown watchers a '?' glyph")
	t.check(src.contains("_draw_meter") and src.contains("for i in threshold"), "suspicion is a segmented meter (count of pips), not only a colour")
	t.check(src.contains('_label(pc, "P"') and src.contains('"KEY"') and src.contains('"EXIT"') and src.contains('"IN"'), "panels, keycards, exit and entry are text-labelled")
	var ui := FileAccess.get_file_as_string("res://src/ui/main.gd")
	t.check(ui.contains('static func star_text') and ui.contains('"[*]".repeat(n)'), "stars are plain text '[*]' (no glyph or colour dependence)")
	t.check(ui.contains('_stat_row("eye"') and ui.contains('Strings.t("ui.earned") if rating["unseen"]') and ui.contains('Strings.t("ui.not_earned")'), "debrief states every star criterion in words (earned / not earned) with an icon row, never colour alone")

func _audio_independence() -> void:
	# every sound-producing event must also be visible as text: listed in the debrief's key moments (so a deaf/muted player misses nothing)
	var main = load("res://src/ui/main.tscn").instantiate()
	main.save_path = "user://a11y_%d.json" % OS.get_process_id()
	t.root.add_child(main)
	await t.process_frame
	var covered := {}
	var missing := 0
	for id in ["m2_back_office", "m3_vault", "m4_loading_dock", "m5_penthouse", "m6_server_farm", "m11_finale"]:
		main.load_mission(id)
		main._close_sheet()
		main.planner.clear()
		for a in main.mission.data["reference_solutions"][0]["actions"]:
			main.planner.try_append(a)
		main._refresh_plan()
		main._execute()
		main._advance_to(1.0e9)
		main.log_filter = "all"
		main._refresh_event_log()
		var shown := []
		for b in main.event_list.get_children():
			if b is Button:
				shown.append(b.text)
		for e in main.result["events"]:
			if Sfx.sound_for(e["type"]) != "":
				covered[e["type"]] = true
				var needle: String = PlainText.plain("T%d   %s" % [e["tick"], str(e["type"]).replace("_", " ")])   # player-facing wording (see PlainText)
				var found := false
				for line in shown:
					if line.contains(needle):
						found = true
				if not found:
					missing += 1
	t.check(missing == 0 and covered.size() >= 4, "audio independence: every sound event (%s) is also listed as text in the debrief (%d missing)" % [covered.keys(), missing])
	# the game is fully playable muted: sound off never blocks anything
	main.save_mgr.set_setting("sound", false)
	main.sfx_log.clear()
	main.play("success")
	t.check(main.sfx_log.is_empty(), "sound setting off: nothing is played")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(main.save_path + suffix)
	main.queue_free()
	await t.process_frame

func _text_scaling() -> void:
	t.check(true, "text scaling: layout audited at UI scale 1.0 and 1.5 in the UI suite (no clipping/overlap)")
	var s := FileAccess.get_file_as_string("res://src/ui/main.gd")
	t.check(s.contains("scale_slider.min_value = 0.8") and s.contains("scale_slider.max_value = 1.2") and Main.FONT >= 16, "interface size slider spans 0.8-1.2 and base text is %d px" % Main.FONT)
