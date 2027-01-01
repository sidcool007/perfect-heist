## Main screen (mobile-first, landscape): the board fills the screen; controls are a top bar, a thumb-reachable bottom
## toolbar and modal sheets. State changes go through Planner / Executor / SaveManager only.
extends Control

const Mission = preload("res://src/sim/mission.gd")
const Planner = preload("res://src/app/planner.gd")
const Preview = preload("res://src/app/preview.gd")
const SaveManager = preload("res://src/app/save_manager.gd")
const Sfx = preload("res://src/app/sfx.gd")
const Music = preload("res://src/app/music.gd")
const Tutorial = preload("res://src/app/tutorial.gd")
const PlainText = preload("res://src/ui/plain_text.gd")
const Board = preload("res://src/ui/board.gd")
const Style = preload("res://src/ui/style.gd")
const Art = preload("res://src/ui/art.gd")
const TitleScreen = preload("res://src/ui/title_screen.gd")
const CaseBoard = preload("res://src/ui/case_board.gd")
const Confetti = preload("res://src/ui/confetti.gd")

const MISSIONS := ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m5_penthouse", "m6_server_farm"]
const PREVIEW_MAX := 90
const BTN_H := 80          # touch target height (logical px at 1280x720, roughly 8 mm on a typical phone)
const FONT := 26
const TOP_H := 88
const BOTTOM_PLAN := 208
const BOTTOM_OTHER := 120
# Explicit palette (the accessibility suite measures contrast from these exact values).
const C_BG := Style.INK
const C_PANEL := Style.PANEL
const C_BTN := Style.PANEL_2
const C_BTN_HOVER := Color("22335a")
const C_BTN_DISABLED := Color("121a2e")
const C_TEXT := Style.TEXT
const C_TEXT_DIM := Style.TEXT_DIM
const C_TEXT_DISABLED := Color("8f9bb3")
const C_GOOD := Style.GREEN
const C_BAD := Color("ff8a96")
const C_BANNER := Color("7a1f2b")
const C_ACCENT := Style.AMBER              # primary action (EXECUTE)
const C_ACCENT_HOVER := Style.AMBER_HI
const EDGE := 14           # minimum screen-edge margin so nothing sits under a thumb bezel or rounded corner

const HELP_TEXT := "[b]Goal[/b]  Take the target ($) and leave through EXIT without being seen.\n\n[b]Plan, then watch[/b]  Drag the slider to study where guards and cameras will be at each step. Tap the map to add moves; the bottom bar adds waits, the keycard, camera shut-offs, a noisemaker and intel. Press EXECUTE and watch the plan run. Nothing is random: the same plan always gives the same result.\n\n[b]Map symbols[/b]  IN entry   EXIT exit   $ target   KEY keycard   L locked door (needs the key)   D door (blocks sight)   P camera panel   C camera   ? unknown (spend intel to learn it)\n\n[b]Guards[/b]  A triangle is a guard, pointing the way it faces. The tinted, hatched area is what it can see; walls and doors block sight. Suspicion pips fill while you are seen and a full meter ends the mission. ! means a guard is staring at you; ? means one is going to look at where it last saw you.\n\n[b]Stars[/b]  1 star: finish. 2 stars: never be seen. 3 stars: never be seen and finish within the par time.\n\n[b]Map controls[/b]  Pinch (or scroll wheel) to zoom for precise taps, drag to pan.\n\n[b]When it goes wrong[/b]  The debrief explains the cause, and you can tap a key moment to watch it with the guard and you ringed in red."

enum Mode { MENU, PLAN, RUN, RESULT }


var save_path := "user://perfect_heist_save.json"   # tests override before add_child
var save_fs = null                                    # tests inject a fault-injecting filesystem
var save_mgr
var mission
var planner
var board
var mode := Mode.MENU
var result: Dictionary = {}
var run_tick := 0.0
var speed := 2.0
var paused := false
var pending_throw := false
var next_event := 0
var sounds: Dictionary = {}
var sfx_player: AudioStreamPlayer
var sfx_log: Array = []   # every sound actually played (for tests / audio-sync checks)
var toast_timer: Timer
var save_timer: Timer
var save_banner: PanelContainer
var save_banner_label: Label
var save_retry_btn: Button
var save_status: Label
var stars_summary: Label

# containers
var safe_margin: MarginContainer
var menu: Control
var cases: Control      # CaseBoard (mission select)
var title: Control      # TitleScreen
var menu_list: BoxContainer
var game: Control
var flash: ColorRect   # full-screen colour wash on success / failure (skipped under Reduce motion)
var board_holder: MarginContainer
var top_bar: HBoxContainer
var title_label: Label
var back_btn: Button
var brief_btn: Button
var steps_btn: Button
var exec_btn: Button
var edit_btn: Button
var result_btn: Button
var toast: PanelContainer
var message: Label
var plan_bar: Control
var tick_slider: HSlider
var tick_label: Label
var toolbar: HBoxContainer
var run_bar: Control
var run_label: Label
var pause_btn: Button
var _pause_shown := false
# sheets
var sheet_layer: Control
var sheet: PanelContainer
var sheet_title: Label
var pages: Dictionary = {}
var briefing: RichTextLabel
var route_chip: Label   # live projection of the plan so far, in the top band
var star_rules: HBoxContainer   # the 1/2/3-star objectives as three cards in the briefing
var hint_btn: Button
var hint_label: RichTextLabel
var hint_level := 0     # 0 = no hint shown yet for this mission visit
var fails_in_row := 0   # consecutive failed runs of the current mission (offers the hint after two)
var plan_list: ItemList
var intel_row: Control
var intel_label: Label
var intel_pick: OptionButton
var detail: RichTextLabel
var event_list: ItemList
var obj_box: VBoxContainer   # the three star objectives as icon rows
var confetti: Control
var stamp: PanelContainer
var stamp_label: Label
var star_row: HBoxContainer
var stats_label: Label
var next_btn: Button
var scale_slider: HSlider
var sound_check: CheckBox
var music_check: CheckBox
var tutorial_check: CheckBox
var coach_text := ""            # persistent coaching line shown in the top band (tutorial); empty = none
var tutorial_scrubbed := false  # the player has dragged the study slider at least once in this mission
var music_player: AudioStreamPlayer
var music_thread: Thread
var music_stream: AudioStreamWAV
var build_music := true   # tests switch this off: rendering the loop takes seconds of CPU
var motion_check: CheckBox
var speed_pick: OptionButton

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(C_BG)
	get_tree().set_auto_accept_quit(false)   # we handle back button / close so drafts are saved first
	theme = _make_theme()
	save_mgr = SaveManager.new(save_path, save_fs)
	var load_state: String = save_mgr.load_data()
	sounds = Sfx.bank()
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -9.0   # music sits under the effects
	add_child(music_player)
	if build_music and DisplayServer.get_name() != "headless":
		music_thread = Thread.new()   # the loop is synthesized off the main thread so the menu appears immediately
		music_thread.start(func(): call_deferred("_music_ready", Music.stream()))
	save_timer = Timer.new()   # debounce: bursts of plan edits / slider drags become ONE write
	save_timer.one_shot = true
	save_timer.wait_time = 0.7
	save_timer.timeout.connect(_save_now)
	add_child(save_timer)
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.wait_time = 3.5
	toast_timer.timeout.connect(func():
		if coach_text != "":   # coaching comes back after a transient message
			message.text = coach_text
		else:
			toast.visible = false
		_sync_chip())
	add_child(toast_timer)
	safe_margin = MarginContainer.new()
	safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(safe_margin)
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_margin.add_child(stack)
	_build_game(stack)
	_build_menu(stack)
	_build_sheets(stack)
	_build_save_banner(stack)
	_apply_settings()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	show_title(load_state)
	_update_save_ui()

# ---------- theme & helpers ----------
func _make_theme() -> Theme:
	return Style.build_theme(FONT)

func _label(t: String, size := 0) -> Label:
	var l := Label.new()
	l.text = t
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l

func _btn(t: String, cb: Callable, w := 0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(w, BTN_H)
	b.pressed.connect(func(): play("click"); cb.call())
	Style.press_fx(b)
	return b

## Icon-only button (back, settings...). `tip` doubles as its accessible name.
func _ibtn(kind: String, tip: String, cb: Callable, px := 84, col := Style.CYAN) -> Button:
	var b := Button.new()
	b.icon = Art.icon(kind, 38, col)
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(px, BTN_H)
	b.pressed.connect(func(): play("click"); cb.call())
	Style.press_fx(b)
	return b

## Labelled button with a leading icon (top-bar actions).
func _cbtn(t: String, kind: String, cb: Callable, w := 0) -> Button:
	var b := _btn(t, cb, w)
	b.icon = Art.icon(kind, 30, Style.CYAN)
	b.add_theme_font_override("font", Style.font("bold"))
	b.add_theme_font_size_override("font_size", 24)
	return b

## Toolbar button: icon above a short label (the text stays the action's name, tests and screen readers rely on it).
func _tool(t: String, kind: String, cb: Callable, w := 124) -> Button:
	var b := _btn(t, cb, w)
	b.theme_type_variation = "Tool"
	b.icon = Art.icon(kind, 34, Style.CYAN)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = false
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b

## The route chip and the toast share the top band: only one of them is shown at a time.
func _sync_chip() -> void:
	if route_chip != null and toast != null:
		route_chip.modulate.a = 0.0 if toast.visible else 1.0

func _say(t: String) -> void:
	if t == "" and coach_text != "":   # clearing a message must not wipe the tutorial line
		t = coach_text
	message.text = t
	_place_toast()
	toast.visible = t != ""
	_sync_chip()
	if t != "" and t != coach_text:
		toast_timer.start()   # messages fade after a few seconds so they never hide the map for long

func _apply_safe_area() -> void:
	# Notches / rounded corners: keep controls inside DisplayServer's safe area (no-op on desktop).
	var inset := [EDGE, EDGE, EDGE, EDGE]   # left, top, right, bottom
	var win := DisplayServer.window_get_size()
	var vp := get_viewport_rect().size
	var r := DisplayServer.get_display_safe_area()
	if win.x > 0 and vp.x > 0 and r.size.x > 0 and r.size.y > 0:
		var k := vp.x / float(win.x)
		inset = [maxf(EDGE, r.position.x * k), maxf(EDGE, r.position.y * k), maxf(EDGE, (win.x - r.end.x) * k), maxf(EDGE, (win.y - r.end.y) * k)]
	for i in 4:
		safe_margin.add_theme_constant_override(["margin_left", "margin_top", "margin_right", "margin_bottom"][i], int(inset[i]))

# ---------- construction ----------
func _build_menu(parent: Control) -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(menu)
	cases = CaseBoard.new()
	cases.visible = false
	cases.back_pressed.connect(func(): play("click"); show_title())
	menu.add_child(cases)
	title = TitleScreen.new()
	title.play_pressed.connect(func(): play("click"); load_mission(continue_target()))
	title.cases_pressed.connect(func(): play("click"); show_cases())
	title.settings_pressed.connect(func(): play("click"); _show_page("settings", "Settings"))
	title.help_pressed.connect(func(): play("click"); _show_page("help", "How to play"))
	menu.add_child(title)
	menu_list = cases.list
	save_status = title.status_label
	stars_summary = cases.stars_label

func _build_game(parent: Control) -> void:
	game = Control.new()
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(game)
	board_holder = MarginContainer.new()
	board_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	board_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(board_holder)
	board = Board.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.cell_clicked.connect(_on_cell_clicked)
	board.cell_pressed.connect(_on_cell_pressed)
	board.press_ended.connect(func(): board.preview_path = []; board.preview_blocked = false; board.queue_redraw())
	board_holder.add_child(board)

	# top bar
	top_bar = HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size = Vector2(0, TOP_H)
	top_bar.add_theme_constant_override("separation", 8)
	game.add_child(top_bar)
	back_btn = _ibtn("back", "Back", func(): _go_back())
	top_bar.add_child(back_btn)
	title_label = _label("")
	Style.display(title_label, 40)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.clip_text = true   # a long mission title ellipsizes instead of pushing the buttons off-screen
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.custom_minimum_size = Vector2(60, 0)
	top_bar.add_child(title_label)
	route_chip = _label("")
	route_chip.add_theme_font_override("font", Style.font("bold"))
	route_chip.add_theme_font_size_override("font_size", 23)
	route_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route_chip.size_flags_vertical = Control.SIZE_EXPAND_FILL   # otherwise an autowrapping label collapses to a 1 px line
	route_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	route_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	route_chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	route_chip.max_lines_visible = 2
	route_chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	route_chip.custom_minimum_size = Vector2(60, 0)
	route_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(route_chip)
	brief_btn = _cbtn("Brief", "brief", func(): _show_page("briefing", "Briefing"), 150)
	top_bar.add_child(brief_btn)
	steps_btn = _cbtn("Steps", "list", func(): _refresh_steps(); _show_page("steps", "Your plan"), 170)
	top_bar.add_child(steps_btn)
	exec_btn = _btn("EXECUTE", _execute, 220)
	exec_btn.name = "ExecuteButton"
	exec_btn.theme_type_variation = "Primary"   # the one primary action: amber key, display face
	exec_btn.icon = Art.icon("play", 34, Style.INK)
	top_bar.add_child(exec_btn)
	edit_btn = _cbtn("Edit plan", "undo", _edit_plan, 210)
	top_bar.add_child(edit_btn)
	result_btn = _cbtn("Result", "flag", func(): _show_page("result", "Debrief"), 170)
	top_bar.add_child(result_btn)

	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.visible = false
	game.add_child(flash)

	# toast
	toast = PanelContainer.new()
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)   # lives in the top-bar band: it can never cover a board cell
	toast.offset_top = 6
	toast.offset_bottom = TOP_H - 6
	toast.clip_contents = true
	var tsb := StyleBoxFlat.new()   # slim padding: the band is 76 px tall and must fit two full lines of coaching text
	tsb.bg_color = C_PANEL
	tsb.set_corner_radius_all(10)
	tsb.content_margin_left = 14
	tsb.content_margin_right = 14
	tsb.content_margin_top = 3
	tsb.content_margin_bottom = 3
	toast.add_theme_stylebox_override("panel", tsb)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(toast)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", 19)   # two lines + panel padding fit the 88 px band
	message.max_lines_visible = 2   # the band is two lines tall: longer text ends in an ellipsis rather than growing over the map
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	message.custom_minimum_size = Vector2(120, 40)   # a real height, otherwise an autowrapping label collapses to 1 px inside the clipped band
	message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(message)
	toast.visible = false

	# plan bar (bottom): study slider + scrolling toolbar
	var pb := VBoxContainer.new()
	pb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pb.add_theme_constant_override("separation", 4)
	game.add_child(pb)
	plan_bar = pb
	var scrub := HBoxContainer.new()
	pb.add_child(scrub)
	var tl := _label("STEP")
	Style.display(tl, 30, Style.TEXT_DIM)
	scrub.add_child(tl)
	tick_slider = HSlider.new()
	tick_slider.min_value = 0
	tick_slider.max_value = PREVIEW_MAX
	tick_slider.step = 1
	tick_slider.custom_minimum_size = Vector2(0, 60)
	tick_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tick_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick_slider.value_changed.connect(func(_v):
		if mode == Mode.PLAN and mission != null:
			tutorial_scrubbed = true
		_refresh_preview()
		_update_tutorial())
	scrub.add_child(tick_slider)
	tick_label = _label("0")
	Style.display(tick_label, 44, Style.AMBER)
	tick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tick_label.custom_minimum_size = Vector2(72, 0)
	scrub.add_child(tick_label)
	var tscroll := ScrollContainer.new()
	tscroll.custom_minimum_size = Vector2(0, BTN_H + 8)
	tscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pb.add_child(tscroll)
	toolbar = HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	tscroll.add_child(toolbar)

	# run bar (bottom)
	var rb := HBoxContainer.new()
	rb.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	rb.grow_vertical = Control.GROW_DIRECTION_BEGIN
	rb.add_theme_constant_override("separation", 8)
	game.add_child(rb)
	run_bar = rb
	pause_btn = _ibtn("pause", "Pause or resume", func(): paused = not paused, 100, Style.AMBER)
	rb.add_child(pause_btn)
	rb.add_child(_ibtn("step_back", "Back one step", _step_back, 100))
	rb.add_child(_ibtn("step_fwd", "Forward one step", _step_once, 100))
	var sp1 := _btn("1x", func(): speed = 1.0, 84)
	sp1.add_theme_font_override("font", Style.font("display"))
	sp1.add_theme_font_size_override("font_size", 32)
	rb.add_child(sp1)
	var sp4 := _btn("4x", func(): speed = 4.0, 84)
	sp4.add_theme_font_override("font", Style.font("display"))
	sp4.add_theme_font_size_override("font_size", 32)
	rb.add_child(sp4)
	rb.add_child(_ibtn("skip", "Skip to the end", func(): _skip_to_end(), 100))
	run_label = _label("")
	Style.display(run_label, 40, Style.AMBER)
	run_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	run_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	run_label.clip_text = true
	run_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rb.add_child(run_label)

func _build_sheets(parent: Control) -> void:
	sheet_layer = Control.new()
	sheet_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under an open sheet can be tapped
	parent.add_child(sheet_layer)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet_layer.add_child(dim)
	sheet = PanelContainer.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.offset_left = 40
	sheet.offset_right = -40
	sheet.offset_top = 16
	sheet.offset_bottom = -16
	sheet_layer.add_child(sheet)
	confetti = Confetti.new()
	sheet_layer.add_child(confetti)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sheet.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	sheet_title = _label("")
	Style.display(sheet_title, 54, Style.CYAN)
	sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sheet_title)
	head.add_child(_cbtn("Close", "close", _close_sheet, 190))
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(body)

	# briefing: text scrolls, the Start button is pinned
	var pg := _page(body, "briefing")
	briefing = RichTextLabel.new()
	briefing.bbcode_enabled = true
	briefing.fit_content = true
	briefing.scroll_active = false
	briefing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg["content"].add_child(briefing)
	star_rules = HBoxContainer.new()
	star_rules.add_theme_constant_override("separation", 12)
	pg["content"].add_child(star_rules)
	hint_btn = _btn("Show hint (spoils part of the puzzle)", func(): _reveal_hint(), 0)
	hint_btn.custom_minimum_size = Vector2(0, BTN_H)
	pg["content"].add_child(hint_btn)
	hint_label = RichTextLabel.new()
	hint_label.bbcode_enabled = true
	hint_label.fit_content = true
	hint_label.scroll_active = false
	hint_label.visible = false
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg["content"].add_child(hint_label)
	var start_btn := _btn("START PLANNING", _close_sheet)
	start_btn.theme_type_variation = "Primary"
	start_btn.icon = Art.icon("play", 34, Style.INK)
	pg["foot"].add_child(start_btn)

	# steps: the list scrolls by itself, actions pinned
	pg = _page(body, "steps", false)
	plan_list = ItemList.new()
	plan_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plan_list.custom_minimum_size = Vector2(0, 120)
	plan_list.add_theme_constant_override("v_separation", 14)
	pg["content"].add_child(plan_list)
	var pr := HBoxContainer.new()
	pg["foot"].add_child(pr)
	pr.add_child(_btn("Remove selected", _remove_selected, 230))
	pr.add_child(_btn("Undo last", func(): planner.undo(); _say(""); _refresh_plan(); _refresh_steps(), 160))
	pr.add_child(_btn("Clear all", func(): planner.clear(); _say(""); _refresh_plan(); _refresh_steps(), 150))

	# intel
	pg = _page(body, "intel")
	intel_row = VBoxContainer.new()
	intel_row.add_theme_constant_override("separation", 14)
	intel_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg["content"].add_child(intel_row)
	intel_label = _label("")
	intel_row.add_child(intel_label)
	var intel_help := _label("Pick a lead, then spend the point. Unknown guards and cameras stay hidden while planning until investigated; the execution replay always shows everything.")
	intel_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intel_row.add_child(intel_help)
	intel_pick = OptionButton.new()
	intel_pick.custom_minimum_size = Vector2(0, BTN_H)
	intel_row.add_child(intel_pick)
	var inv_btn := _btn("INVESTIGATE", func(): _investigate(); _refresh_intel())
	inv_btn.theme_type_variation = "Primary"
	inv_btn.icon = Art.icon("eye", 34, Style.INK)
	pg["foot"].add_child(inv_btn)

	# result: a mission report (stamp + stars + stats) above the debrief; the action row is pinned
	pg = _page(body, "result")
	var rep := HBoxContainer.new()
	rep.add_theme_constant_override("separation", 30)
	pg["content"].add_child(rep)
	var stamp_holder := Control.new()
	stamp_holder.custom_minimum_size = Vector2(700, 130)
	rep.add_child(stamp_holder)
	stamp = PanelContainer.new()
	stamp.position = Vector2(10, 14)
	stamp_holder.add_child(stamp)
	stamp_label = Label.new()
	Style.display(stamp_label, 92)
	stamp.add_child(stamp_label)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep.add_child(rv)
	star_row = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", 10)
	rv.add_child(star_row)
	for i in 3:
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(76, 76)
		tr.pivot_offset = Vector2(38, 38)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		star_row.add_child(tr)
	stats_label = Label.new()
	Style.display(stats_label, 40, Style.AMBER)
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.custom_minimum_size = Vector2(120, 0)
	rv.add_child(stats_label)
	obj_box = VBoxContainer.new()
	obj_box.add_theme_constant_override("separation", 6)
	pg["content"].add_child(obj_box)
	detail = RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.fit_content = true
	detail.scroll_active = false
	detail.custom_minimum_size = Vector2(0, 120)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg["content"].add_child(detail)
	var km := _label("KEY MOMENTS  (tap to watch)")
	Style.display(km, 30, Style.TEXT_DIM)
	pg["content"].add_child(km)
	event_list = ItemList.new()
	event_list.custom_minimum_size = Vector2(0, 130)
	event_list.item_selected.connect(_jump_to_event)
	pg["content"].add_child(event_list)
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 12)
	pg["foot"].add_child(rr)
	next_btn = _btn("NEXT CASE", func(): _close_sheet(); _next_mission(), 200)
	next_btn.theme_type_variation = "Primary"
	next_btn.icon = Art.icon("play", 34, Style.INK)
	rr.add_child(next_btn)
	rr.add_child(_cbtn("Edit plan", "undo", func(): _close_sheet(); _edit_plan(), 150))
	rr.add_child(_cbtn("Replay", "replay", func(): _close_sheet(); _execute(), 130))
	rr.add_child(_cbtn("Case files", "map", func(): _close_sheet(); show_menu(""), 160))
	for b in rr.get_children():   # on narrow screens the row shrinks instead of overflowing
		(b as Button).clip_text = true
		(b as Button).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	# how to play: goal, symbols, guards, stars, controls
	pg = _page(body, "help")
	var help := RichTextLabel.new()
	help.bbcode_enabled = true
	help.fit_content = true
	help.scroll_active = false
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.text = HELP_TEXT
	pg["content"].add_child(help)

	# settings
	pg = _page(body, "settings")
	var p5: VBoxContainer = pg["content"]
	p5.add_theme_constant_override("separation", 14)
	p5.add_child(_label("Interface size"))
	scale_slider = HSlider.new()
	scale_slider.min_value = 0.8
	scale_slider.max_value = 1.5
	scale_slider.step = 0.05
	scale_slider.custom_minimum_size = Vector2(0, 60)
	scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_slider.value_changed.connect(func(_x): _store_settings())
	p5.add_child(scale_slider)
	sound_check = CheckBox.new()
	sound_check.text = "Sound"
	sound_check.custom_minimum_size = Vector2(0, BTN_H)
	sound_check.toggled.connect(func(_x): _store_settings())
	p5.add_child(sound_check)
	music_check = CheckBox.new()
	music_check.text = "Music"
	music_check.custom_minimum_size = Vector2(0, BTN_H)
	music_check.toggled.connect(func(_x): _store_settings())
	p5.add_child(music_check)
	tutorial_check = CheckBox.new()
	tutorial_check.text = "Show tutorial hints (first mission)"
	tutorial_check.custom_minimum_size = Vector2(0, BTN_H)
	tutorial_check.toggled.connect(func(_x): _store_settings(); _update_tutorial())
	p5.add_child(tutorial_check)
	motion_check = CheckBox.new()
	motion_check.text = "Reduce motion (no gliding between steps)"
	motion_check.custom_minimum_size = Vector2(0, BTN_H)
	motion_check.toggled.connect(func(_x): _store_settings())
	p5.add_child(motion_check)
	p5.add_child(_label("Playback speed"))
	speed_pick = OptionButton.new()
	speed_pick.add_item("Slow", 0)
	speed_pick.add_item("Normal", 1)
	speed_pick.add_item("Fast", 2)
	speed_pick.custom_minimum_size = Vector2(0, BTN_H)
	speed_pick.item_selected.connect(func(_i): _store_settings())
	p5.add_child(speed_pick)
	p5.add_child(_btn("Reset all progress", func(): save_mgr.reset_progress(); _save_now(); _close_sheet(); show_menu(""), 300))
	sheet_layer.visible = false

## A sheet page = [scrolling content] + [pinned footer actions]. `scroll=false` lets a child (e.g. an ItemList) scroll itself.
func _page(body: Control, id: String, scroll := true) -> Dictionary:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	body.add_child(root)
	var content: VBoxContainer
	if scroll:
		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		root.add_child(sc)
		content = VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 10)
		sc.add_child(content)
	else:
		content = VBoxContainer.new()
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 10)
		root.add_child(content)
	var foot := VBoxContainer.new()
	root.add_child(foot)
	pages[id] = root
	root.visible = false
	return {"content": content, "foot": foot}

func _show_page(id: String, title: String) -> void:
	for k in pages:
		pages[k].visible = (k == id)
	sheet_title.text = title.to_upper()
	var was_open := sheet_layer.visible
	sheet_layer.visible = true
	if not was_open and not bool(save_mgr.data["settings"].get("reduce_motion", false)):   # the sheet rises into place instead of popping
		sheet.modulate.a = 0.0
		sheet.offset_top = 56
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(sheet, "offset_top", 16.0, 0.22)
		tw.tween_property(sheet, "modulate:a", 1.0, 0.18)
	else:
		sheet.modulate.a = 1.0
		sheet.offset_top = 16
	if id == "intel":
		_refresh_intel()

func _close_sheet() -> void:
	sheet_layer.visible = false
	_update_tutorial()

func sheet_open() -> bool:
	return sheet_layer != null and sheet_layer.visible

# ---------- saving (debounced writes + a banner that cannot be silently hidden) ----------
func _build_save_banner(parent: Control) -> void:
	save_banner = PanelContainer.new()
	save_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	save_banner.offset_top = TOP_H + 4
	save_banner.offset_left = 20
	save_banner.offset_right = -20
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BANNER
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	save_banner.add_theme_stylebox_override("panel", sb)
	parent.add_child(save_banner)
	var row := HBoxContainer.new()
	save_banner.add_child(row)
	save_banner_label = _label("")
	save_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(save_banner_label)
	save_retry_btn = _btn("Retry save", func(): _save_now(), 220)
	row.add_child(save_retry_btn)
	save_banner.visible = false

func _request_save() -> void:
	save_timer.start()
	_update_save_ui()

## Write now (results, pause, back, retry). Skips the write when nothing changed and nothing is failing.
func _save_now() -> bool:
	save_timer.stop()
	if not save_mgr.dirty and save_mgr.last_error.is_empty():
		_update_save_ui()
		return true
	var ok: bool = save_mgr.save()
	_update_save_ui()
	return ok

func _update_save_ui() -> void:
	if save_banner == null:
		return
	var err: Dictionary = save_mgr.last_error
	save_banner.visible = not err.is_empty()
	if not err.is_empty():
		save_banner_label.text = "NOT SAVED: %s" % err["message"]
		save_retry_btn.visible = not save_mgr.locked_future
	if save_status != null:
		save_status.text = "Progress not saved" if not err.is_empty() else ("Saving..." if save_mgr.dirty else "Progress saved")

# ---------- navigation / lifecycle ----------
func _go_back() -> void:
	if sheet_open():
		_close_sheet()
	elif mode == Mode.MENU and cases.visible:
		show_title()
	elif mode == Mode.MENU:
		_persist()
		get_tree().quit()
	else:
		show_menu("")

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:   # Android back button
			_go_back()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_persist()
			get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if music_player != null:
				music_player.stream_paused = true
			_persist()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if music_player != null:
				music_player.stream_paused = false

## Save the in-progress plan and settings (also done on every plan change; this covers pause/background/exit).
func _persist() -> void:
	if save_mgr == null:
		return
	if mission != null and planner != null and mode in [Mode.PLAN, Mode.RUN]:   # a finished (cleared) mission keeps no draft
		save_mgr.set_draft(mission.id, planner.to_draft())
	_save_now()

# ---------- menu ----------
static func star_text(n: int) -> String:   # plain ASCII: the bundled font has no star glyphs and phone fallbacks vary
	return "[*]".repeat(n) + "[ ]".repeat(3 - n)

func _enter_menu_mode() -> void:
	_persist()
	mode = Mode.MENU
	_close_sheet()
	menu.visible = true
	game.visible = false

## Title screen: the app's front door (shown at launch and when backing out of the case files).
func show_title(load_state := "") -> void:
	_enter_menu_mode()
	cases.visible = false
	title.visible = true
	Style.fade_in(title)
	title.reduce_motion = bool(save_mgr.data["settings"].get("reduce_motion", false))
	var target := continue_target()
	var first_time := true
	for sid in MISSIONS:
		if save_mgr.stars(sid) > 0 or save_mgr.best_ticks(sid) > 0 or not save_mgr.get_draft(sid).is_empty():
			first_time = false
	var idx := MISSIONS.find(target)
	title.set_continue("CONTINUE  CASE %02d" % (idx + 1), first_time)
	_refresh_menu_summary(load_state)

## Case files: pick a mission (this is where finishing or leaving a mission returns to).
func show_menu(load_state := "") -> void:
	show_cases(load_state)

func show_cases(load_state := "") -> void:
	_enter_menu_mode()
	title.visible = false
	cases.visible = true
	Style.fade_in(cases)
	var entries: Array = []
	for i in MISSIONS.size():
		var id: String = MISSIONS[i]
		var m = Mission.load_file("res://missions/%s.json" % id)
		var draft: Dictionary = save_mgr.get_draft(id)
		entries.append({
			"id": id, "index": i, "mission": m,
			"unlocked": save_mgr.is_unlocked(MISSIONS, id),
			"stars": save_mgr.stars(id), "best": save_mgr.best_ticks(id),
			"draft": not draft.is_empty() and not draft.get("actions", []).is_empty(),
			"cb": func(): play("click"); load_mission(id),
		})
	cases.populate(entries)
	_refresh_menu_summary(load_state)

func _refresh_menu_summary(load_state := "") -> void:
	var total := 0
	for sid in MISSIONS:
		total += save_mgr.stars(sid)
	var extra := "Your progress was restored from the backup save." if load_state == "backup" else ""
	cases.set_summary(total, 3 * MISSIONS.size(), extra)
	title.set_summary(total, 3 * MISSIONS.size(), "")
	_update_save_ui()

## The mission PLAY/CONTINUE opens: the first unlocked mission with no clear yet, else the last one.
func continue_target() -> String:
	for id in MISSIONS:
		if save_mgr.is_unlocked(MISSIONS, id) and save_mgr.best_ticks(id) == 0:
			return id
	return MISSIONS[MISSIONS.size() - 1]

func _store_settings() -> void:
	save_mgr.set_setting("ui_scale", scale_slider.value)
	save_mgr.set_setting("sound", sound_check.button_pressed)
	save_mgr.set_setting("music", music_check.button_pressed)
	save_mgr.set_setting("tutorial", tutorial_check.button_pressed)
	save_mgr.set_setting("reduce_motion", motion_check.button_pressed)
	save_mgr.set_setting("speed", [1.0, 2.0, 4.0][speed_pick.selected])
	_apply_settings(false)   # live visual/audio effect immediately...
	_request_save()          # ...but the disk write is debounced (slider drags fire dozens of events)

func _apply_settings(sync_controls := true) -> void:
	var s: Dictionary = save_mgr.data["settings"]
	if sync_controls:
		scale_slider.set_value_no_signal(float(s["ui_scale"]))
		sound_check.set_pressed_no_signal(bool(s["sound"]))
		music_check.set_pressed_no_signal(bool(s.get("music", true)))
		tutorial_check.set_pressed_no_signal(bool(s.get("tutorial", true)))
		motion_check.set_pressed_no_signal(bool(s.get("reduce_motion", false)))
		speed_pick.select([1.0, 2.0, 4.0].find(float(s["speed"])) if [1.0, 2.0, 4.0].has(float(s["speed"])) else 1)
	speed = float(s["speed"])
	Style.reduce_motion = bool(s.get("reduce_motion", false))
	if title != null:
		title.reduce_motion = bool(s.get("reduce_motion", false))
	if board != null:
		board.animate = not bool(s.get("reduce_motion", false)) and DisplayServer.get_name() != "headless"
	var w := get_window()
	if w != null:
		w.content_scale_factor = float(s["ui_scale"])
	_update_music()

## Shows the next tutorial step in the top band while it applies; clears it otherwise.
func _update_tutorial() -> void:
	var st := {}
	if planner != null and mission != null and mode == Mode.PLAN and not sheet_open():
		st = Tutorial.step(mission.id, planner.actions, tutorial_scrubbed, bool(save_mgr.data["settings"].get("tutorial", true)))
	if st.is_empty():
		if coach_text != "":
			coach_text = ""
			toast.visible = false
			_sync_chip()
		return
	coach_text = st["text"]
	message.text = coach_text
	_place_toast()
	toast.visible = true
	_sync_chip()
	toast_timer.stop()

## "Safe so far / seen / caught" for the plan as built. Text + symbol + colour, never colour alone.
func _update_route_chip() -> void:
	board.danger_cell = Vector2i(-1, -1)
	if planner == null or mission == null or mode != Mode.PLAN:
		route_chip.text = ""
		board.queue_redraw()
		return
	var p: Dictionary = planner.projection()
	var col := Color("b8c4d6")
	var txt := ""
	match p["status"]:
		"clear":
			txt = "OK  Unseen so far"
			col = Color("7CFC9A")
		"seen":
			txt = "!  Spotted at step %d by %s (not caught yet)" % [p["tick"], p["who"]]
			col = Color("ffd34d")
		"caught":
			txt = "X  Caught at step %d by %s" % [p["tick"], p["who"]]
			col = Color("ff8a8a")
			board.danger_cell = p["cell"]
		"done":
			txt = "OK  Complete: %d steps, %s (par %d)" % [p["steps"], _stars_text(p["stars"]), p["par"]]
			col = Color("7CFC9A")
	route_chip.text = PlainText.plain(txt)
	route_chip.add_theme_color_override("font_color", col)
	board.queue_redraw()

static func _stars_text(n: int) -> String:
	return "%d of 3 stars" % n

func _music_ready(stream: AudioStreamWAV) -> void:
	if music_thread != null:
		music_thread.wait_to_finish()
		music_thread = null
	music_stream = stream
	_update_music()

## Music plays when enabled and the app is in the foreground; the loop never restarts on a mode change.
func _update_music() -> void:
	if music_player == null or music_stream == null:
		return
	var want: bool = bool(save_mgr.data["settings"].get("music", true))
	music_player.stream = music_stream
	if want and not music_player.playing:
		music_player.play()
	elif not want and music_player.playing:
		music_player.stop()

func play(sound_name: String, pitch := 1.0) -> void:
	if sound_name == "" or not bool(save_mgr.data["settings"]["sound"]) or not sounds.has(sound_name):
		return
	sfx_log.append(sound_name)
	sfx_player.pitch_scale = pitch
	sfx_player.stream = sounds[sound_name]
	sfx_player.play()

# ---------- mission flow ----------
func _set_mode_ui() -> void:
	var plan := mode == Mode.PLAN
	plan_bar.visible = plan
	run_bar.visible = mode == Mode.RUN
	brief_btn.visible = plan
	steps_btn.visible = plan
	exec_btn.visible = plan
	edit_btn.visible = mode == Mode.RESULT or mode == Mode.RUN
	result_btn.visible = mode == Mode.RESULT
	board_holder.add_theme_constant_override("margin_top", TOP_H + 4)
	board_holder.add_theme_constant_override("margin_bottom", BOTTOM_PLAN if plan else BOTTOM_OTHER)
	_place_toast()
	if route_chip != null and mode != Mode.PLAN:
		route_chip.text = ""
		board.danger_cell = Vector2i(-1, -1)
	board_holder.add_theme_constant_override("margin_left", 8)
	board_holder.add_theme_constant_override("margin_right", 8)

func _title_width() -> float:
	return Style.font("display").get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x

## The toast occupies the top-bar band between the back button/title and the right-hand buttons that are visible in this mode.
func _place_toast() -> void:
	var reserve := 12.0
	for b in [brief_btn, steps_btn, exec_btn, edit_btn, result_btn]:
		if b != null and b.visible:
			reserve += b.custom_minimum_size.x + 10.0
	var left := float(EDGE) + 84.0 + 10.0 + _title_width() + 14.0   # after the back button AND the whole mission title...
	left = minf(left, maxf(game.size.x - reserve - 220.0, float(EDGE) + 94.0))   # ...but never so far right that the message has no room
	toast.offset_left = left
	toast.offset_right = -reserve

func load_mission(id: String) -> void:
	var loaded = Mission.load_file("res://missions/%s.json" % id)
	if loaded == null:
		show_menu("")
		_say("That mission could not be loaded (%s)." % (Mission.last_errors[0]["message"] if not Mission.last_errors.is_empty() else "invalid data"))
		return
	mission = loaded
	planner = Planner.new(mission)
	var draft: Dictionary = save_mgr.get_draft(id)
	var restored := false
	if not draft.is_empty() and not draft.get("actions", []).is_empty():
		restored = planner.restore_draft(draft)
		if not restored:
			save_mgr.clear_draft(id)   # stale draft (mission data changed): drop it rather than crash or mislead
	menu.visible = false
	game.visible = true
	Style.fade_in(game)
	board.set_mission(mission)   # also resets zoom/pan
	board.threshold = mission.suspicion_threshold
	title_label.text = "CASE %02d  %s" % [MISSIONS.find(id) + 1, str(mission.data["name"]).to_upper()]
	var par := int(mission.data.get("par_ticks", 0))
	briefing.text = "[color=#4fd8e6][font_size=26]CASE %02d[/font_size][/color]\n[font=res://assets/fonts/BebasNeue-Regular.ttf][font_size=72]%s[/font_size][/font]\n%s\n\n[b]You will learn:[/b] %s\n\n[i]Drag the slider to watch patrols, tap the map to route, use the toolbar for actions, then EXECUTE. Pinch (or scroll wheel) to zoom the map for precise taps; drag to pan.[/i]" % [
		MISSIONS.find(id) + 1, str(mission.data["name"]).to_upper(), mission.data["briefing"], mission.data.get("learning_outcome", "")]
	_fill_star_rules(par)
	hint_label.visible = false
	hint_label.text = ""
	hint_level = 0
	hint_btn.text = "Show hint (spoils part of the puzzle)"
	hint_btn.visible = str(mission.data.get("hint", "")) != ""
	fails_in_row = 0
	_rebuild_toolbar()
	tutorial_scrubbed = false
	_edit_plan()
	if restored:
		_say("Restored your unfinished plan.")
	else:
		_show_page("briefing", "Briefing")

func _fill_star_rules(par: int) -> void:
	for c in star_rules.get_children():
		star_rules.remove_child(c)
		c.queue_free()
	var rules := [["Extract with the target", 1], ["Never be seen", 2], ["Unseen in %d steps or fewer" % par, 3]]
	for r in rules:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var stars := HBoxContainer.new()
		v.add_child(stars)
		for i in int(r[1]):
			var tr := TextureRect.new()
			tr.texture = Art.icon("star_fill", 28, Style.AMBER)
			tr.custom_minimum_size = Vector2(28, 28)
			stars.add_child(tr)
		var l := _label(str(r[0]))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(100, 0)
		l.add_theme_font_size_override("font_size", 22)
		v.add_child(l)
		star_rules.add_child(card)

## Hints are opt-in: the briefing no longer gives the solution away before the player has tried.
func _reveal_hint() -> void:
	if mission == null:
		return
	var tiers := hint_tiers(str(mission.data.get("hint", "")))
	hint_level = mini(hint_level + 1, tiers.size())
	hint_label.text = "[color=#b8c4d6][b]Hint %d/%d:[/b] %s[/color]" % [hint_level, tiers.size(), tiers[hint_level - 1]]
	hint_label.visible = true
	hint_btn.text = "Show more of the hint"
	hint_btn.visible = hint_level < tiers.size()

## Hints are tiered: the first sentence is a nudge; the full text comes only on a second request (partial help before the solution).
static func hint_tiers(full: String) -> Array:
	var cut := full.find(". ")
	if cut < 0 or cut + 2 >= full.length():
		return [full]
	return [full.substr(0, cut + 1), full]

func _rebuild_toolbar() -> void:
	for c in toolbar.get_children():
		toolbar.remove_child(c)
		c.queue_free()
	toolbar.add_child(_tool("Wait 1", "wait", func(): _add({"type": "wait", "ticks": 1}), 112))
	toolbar.add_child(_tool("Wait 3", "wait", func(): _add({"type": "wait", "ticks": 3}), 112))
	toolbar.add_child(_tool("Take target", "gem", func(): _add({"type": "acquire"}), 150))
	toolbar.add_child(_tool("Keycard", "key", func(): _add({"type": "pickup"}), 126))
	for cd in mission.data.get("cameras", []):
		var cid: String = cd["id"]
		toolbar.add_child(_tool("Disable cam %s" % cid, "camera", func(): _add({"type": "disable", "camera": cid}), 190))
	if mission.noisemakers > 0:
		toolbar.add_child(_tool("Throw noise", "noise", _begin_throw, 160))
	if not mission.data.get("intel", {}).get("items", []).is_empty():
		toolbar.add_child(_tool("Intel", "eye", func(): _show_page("intel", "Intelligence"), 104))
	toolbar.add_child(_tool("Exit", "exit", func(): _add({"type": "exit"}), 104))
	toolbar.add_child(_tool("Undo", "undo", func(): planner.undo(); _say(""); _refresh_plan(), 104))

func _edit_plan() -> void:
	mode = Mode.PLAN
	result = {}
	pending_throw = false
	_set_mode_ui()
	detail.text = ""
	_say("Plan phase. Drag the slider to study patrols, then tap the map to route.")
	tick_slider.value = 0
	_refresh_intel()
	_refresh_plan()

func _refresh_intel() -> void:
	intel_row.visible = planner.has_intel()
	if not planner.has_intel():
		return
	intel_label.text = "Intelligence points left: %d" % planner.intel_left
	intel_pick.clear()
	for it in planner.intel_items():
		var tag := " (done)" if planner.revealed.has(it["id"]) else " (%d pt)" % it["cost"]
		intel_pick.add_item(it["label"] + tag)
		intel_pick.set_item_metadata(intel_pick.item_count - 1, it["id"])

func _investigate() -> void:
	if mode != Mode.PLAN or intel_pick.item_count == 0:
		return
	var err: String = planner.try_reveal(str(intel_pick.get_item_metadata(intel_pick.selected)))
	_say(err if err != "" else "Intelligence gathered. Scrub the slider to see it.")
	_refresh_intel()
	_refresh_preview()
	save_mgr.set_draft(mission.id, planner.to_draft())
	_request_save()

func _begin_throw() -> void:
	pending_throw = true
	_say("Tap a floor cell within %d tiles of where you will be standing." % mission.throw_range)

func _add(a: Dictionary) -> void:
	if mode != Mode.PLAN:
		return
	var err: String = planner.try_append(a)
	_say(err)
	_refresh_plan()

## While a finger is down in the plan phase, show the route a tap would add (or a red cross if it would be refused).
func _on_cell_pressed(cell: Vector2i) -> void:
	if mode != Mode.PLAN or sheet_open() or pending_throw:
		board.preview_path = []
		board.preview_blocked = false
		return
	var pv: Dictionary = planner.preview_move(cell)
	board.preview_path = pv["path"]
	board.preview_blocked = pv["error"] != ""
	board.queue_redraw()
	if pv["error"] != "":
		_say(pv["error"])

func _on_cell_clicked(cell: Vector2i) -> void:
	if mode == Mode.PLAN and not sheet_open():
		var kind := "throw" if pending_throw else "move_to"
		pending_throw = false
		_add({"type": kind, "cell": [cell.x, cell.y]})

func _remove_selected() -> void:
	var sel := plan_list.get_selected_items()
	if sel.is_empty():
		_say("Select a step first.")
		return
	_say(planner.try_remove(sel[0]))
	_refresh_plan()
	_refresh_steps()

func _refresh_steps() -> void:
	plan_list.clear()
	for i in planner.actions.size():
		plan_list.add_item("%d.  %s" % [i + 1, Planner.describe(planner.actions[i])])
	if plan_list.item_count == 0:
		plan_list.add_item("(no steps yet: tap the map)")
		plan_list.set_item_disabled(0, true)

func _refresh_plan() -> void:
	steps_btn.text = "Steps (%d)" % planner.actions.size()
	var rt: Dictionary = planner.route()   # the real walk (paths), not straight lines between tapped cells
	board.plan_cells = rt["cells"]
	board.plan_nodes = rt["nodes"]
	board.show_player = true
	_refresh_preview()
	_update_tutorial()
	_update_route_chip()
	var hint: String = planner.completion_hint()
	if message.text == "" and hint != "":
		_say("To finish: " + hint)
	elif message.text == "" and hint == "":
		_say("Plan is complete. Press EXECUTE.")
	save_mgr.set_draft(mission.id, planner.to_draft())
	_request_save()

func _refresh_preview() -> void:
	if mode != Mode.PLAN:
		return
	var t := int(tick_slider.value)
	tick_label.text = str(t)
	var snap: Dictionary = planner.filter_view(Preview.snapshot(mission, t))
	snap["player"] = planner.virtual_pos()
	board.view = snap
	board.queue_redraw()

func _execute() -> void:
	if planner == null or not planner.is_complete():
		_say(planner.completion_hint() if planner != null else "")
		return
	result = planner.run()
	if mission.id == Tutorial.MISSION_ID and bool(save_mgr.data["settings"].get("tutorial", true)):
		save_mgr.set_setting("tutorial", false)   # the first execution completes the tutorial (it can be switched back on in Settings)
		tutorial_check.set_pressed_no_signal(false)
	if not result["valid"]:
		_say("\n".join(result["errors"]))
		return
	mode = Mode.RUN
	_update_tutorial()
	_update_route_chip()
	_set_mode_ui()
	run_tick = 0.0
	next_event = 0
	paused = false
	detail.text = ""
	_say("")
	_show_trace(0)

func _skip_to_end() -> void:
	if mode == Mode.RUN:
		seek(1.0e9, true)

func _step_once() -> void:
	if mode == Mode.RUN or mode == Mode.RESULT:
		paused = true
		seek(run_tick + 1.0, true)

func _step_back() -> void:
	if mode == Mode.RUN or mode == Mode.RESULT:
		paused = true
		seek(run_tick - 1.0, false)

func _process(delta: float) -> void:
	if pause_btn != null and paused != _pause_shown:   # the pause key shows what pressing it will do
		_pause_shown = paused
		pause_btn.icon = Art.icon("play" if paused else "pause", 38, Style.AMBER)
	if mode == Mode.RUN and not paused:
		seek(run_tick + delta * speed * 4.0, true, true)

## Legacy name used by playback code and tests: forward, audible seek.
func _advance_to(t: float) -> void:
	seek(t, true)

## Number of resolved events already behind the playhead at trace index `i` (event tick t is visible at trace index t+1).
func events_behind(i: int) -> int:
	var n := 0
	for e in result["events"]:
		if int(e["tick"]) + 1 <= i:
			n += 1
		else:
			break   # events are recorded in tick order
	return n

## THE ONLY place the replay playhead moves. `audible` seeks play the sounds of events the playhead crosses going FORWARD;
## backward seeks and jumps are silent. next_event always equals events_behind(playhead), so audio stays in sync whichever
## way you seek.
func seek(t: float, audible: bool, smooth := false) -> void:
	if result.is_empty():
		return
	var last := float(result["trace"].size() - 1)
	run_tick = clampf(t, 0.0, last)
	var i := int(run_tick)
	run_label.text = "STEP %d / %d" % [i, int(last)]
	# Actors glide between ticks during continuous playback; jumps, steps and reduce-motion snap.
	var glide: bool = smooth and not bool(save_mgr.data["settings"].get("reduce_motion", false)) and i > 0
	board.prev_view = result["trace"][i - 1] if glide else {}
	board.blend = (run_tick - float(i)) if glide else 1.0
	_show_trace(i)
	var target := events_behind(i)
	if audible and target > next_event:
		for k in range(next_event, target):
			play(Sfx.sound_for(result["events"][k]["type"]))
	next_event = target
	if i >= int(last) and mode == Mode.RUN:
		_finish()

func _show_trace(i: int) -> void:
	board.alert_cells = _alert_cells_at(i)
	board.view = result["trace"][i]
	board.show_player = true
	board.queue_redraw()

## Cells to ring when the playhead sits on a detection / contact moment (the tick right after the event was resolved).
func _alert_cells_at(i: int) -> Array:
	var out: Array = []
	if result.is_empty():
		return out
	for e in result["events"]:
		if int(e["tick"]) + 1 == i and (e["type"] == "detected" or e["type"] == "contact"):
			out.append(e["player_pos"])
			if e.has("guard_pos"):
				out.append(e["guard_pos"])
	return out

func _jump_to_event(idx: int) -> void:
	if result.is_empty():
		return
	var tick: int = event_list.get_item_metadata(idx)
	paused = true
	seek(float(tick + 1), false)
	_close_sheet()   # show the board at that moment; the Result button brings the debrief back
	_say("step %d: %s" % [tick, event_list.get_item_text(idx)])

## A short colour wash on the board when a run ends. Purely cosmetic; reduce-motion users get none.
func _flash(col: Color) -> void:
	if bool(save_mgr.data["settings"].get("reduce_motion", false)):
		return
	flash.color = Color(col.r, col.g, col.b, 0.34)
	flash.visible = true
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.7)
	tw.tween_callback(func(): flash.visible = false)

func _finish() -> void:
	mode = Mode.RESULT
	_set_mode_ui()
	var d: Dictionary = result["debrief"]
	var ok: bool = result["outcome"] == "success"
	var rating: Dictionary = result["rating"]
	_say("MISSION SUCCESS" if ok else "MISSION FAILED")
	_flash(Color("3ddc84") if ok else Color("ff4d4d"))
	var t := ""
	for c in obj_box.get_children():
		obj_box.remove_child(c)
		c.queue_free()
	obj_box.visible = ok
	if ok:
		_objective_row("Extracted with the target", true)
		_objective_row("Never seen", bool(rating["unseen"]))
		_objective_row("Unseen within par (%d steps)" % int(rating["par"]), bool(rating["unseen"]) and bool(rating["within_par"]))
		save_mgr.record(mission.id, rating["stars"], result["ticks"])
		save_mgr.clear_draft(mission.id)
		_save_now()   # a result the player just earned is saved immediately, never debounced
	for s in d["succeeded"]:
		t += "[color=#7CFC9A]+ %s[/color]\n" % PlainText.plain(s)
	for f in d["failed"]:
		t += "[color=#ff8a8a]- %s[/color]\n" % PlainText.plain(f)
	if d["first_mistake"] != "":
		t += "[b]Where it went wrong:[/b] %s\n" % PlainText.plain(d["first_mistake"])
	if not d["timeline"].is_empty():
		t += "[b]What happened:[/b]\n  " + "\n  ".join(d["timeline"].map(func(x): return PlainText.plain(str(x)))) + "\n"
	if d["suggestion"] != "":
		t += "[i]%s[/i]\n" % PlainText.plain(d["suggestion"])
	if ok:
		fails_in_row = 0
	else:
		fails_in_row += 1
		if fails_in_row >= 2 and str(mission.data.get("hint", "")) != "":
			t += "[color=#b8c4d6]Stuck? Open Brief (top bar) and tap \"Show hint\".[/color]"
	detail.text = t
	event_list.clear()
	for e in result["events"]:
		if Sfx.sound_for(e["type"]) != "":
			event_list.add_item(PlainText.plain("tick %d: %s %s" % [e["tick"], str(e["type"]).replace("_", " "), e.get("guard", e.get("camera", ""))]))
			event_list.set_item_metadata(event_list.item_count - 1, int(e["tick"]))
	next_btn.visible = ok and MISSIONS.find(mission.id) < MISSIONS.size() - 1
	_show_page("result", "Mission report")
	_play_report(ok, int(rating["stars"]) if ok else 0)

func _objective_row(text: String, met: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var ic := TextureRect.new()
	ic.texture = Art.icon("check" if met else "close", 34, Style.GREEN if met else Style.TEXT_DIM)
	ic.custom_minimum_size = Vector2(34, 34)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := _label(text)
	l.add_theme_color_override("font_color", Style.TEXT if met else Style.TEXT_DIM)
	row.add_child(l)
	obj_box.add_child(row)

## Fills in the report header and plays its reveal: the stamp slams down, then each earned star pops in with a rising chime.
## Reduce motion shows the final state at once. One closing sound either way (the detection sting already played during the run).
func _play_report(ok: bool, stars: int) -> void:
	var compact := get_viewport_rect().size.y < 700.0   # short screens: a smaller report header so the debrief still fits
	stamp_label.add_theme_font_size_override("font_size", 58 if compact else 92)
	stats_label.add_theme_font_size_override("font_size", 28 if compact else 40)
	stamp.get_parent().custom_minimum_size = Vector2(430 if compact else 700, 84 if compact else 130)
	event_list.custom_minimum_size = Vector2(0, 84 if compact else 130)
	for i in 3:
		(star_row.get_child(i) as Control).custom_minimum_size = Vector2(52, 52) if compact else Vector2(76, 76)
		(star_row.get_child(i) as Control).pivot_offset = Vector2(26, 26) if compact else Vector2(38, 38)
	var col := Style.GREEN if ok else Style.RED
	stamp_label.text = "ESCAPED" if ok else "COMPROMISED"
	stamp_label.add_theme_color_override("font_color", col)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.10)
	sb.border_color = col
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	stamp.add_theme_stylebox_override("panel", sb)
	stamp.pivot_offset = stamp.get_combined_minimum_size() / 2.0
	stamp.rotation = deg_to_rad(-5.0)
	for i in 3:
		var tr: TextureRect = star_row.get_child(i)
		var earned := i < stars
		tr.texture = Art.icon("star_fill" if earned else "star", 64, Style.AMBER if earned else Style.LINE)
		tr.scale = Vector2.ONE
	stats_label.text = ("IN %d STEPS   PAR %d" % [int(result["ticks"]), int(result["rating"]["par"])]) if ok else ("SPOTTED AT STEP %d" % int(result["ticks"]))
	stamp.scale = Vector2.ONE
	stamp.modulate.a = 1.0
	if bool(save_mgr.data["settings"].get("reduce_motion", false)):
		play("success" if ok else "fail")
		return
	stamp.scale = Vector2(3.2, 3.2)
	stamp.modulate.a = 0.0
	for i in stars:
		(star_row.get_child(i) as Control).scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_interval(0.2)
	tw.tween_property(stamp, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(stamp, "modulate:a", 1.0, 0.12)
	tw.tween_callback(func():
		play("success" if ok else "fail")
		if not ok:
			_shake(sheet_layer)
			Input.vibrate_handheld(70)   # a felt thud on phones (no-op on desktop)
		elif stars >= 3:
			confetti.burst(stamp.get_global_rect().get_center()))
	for i in stars:
		tw.tween_interval(0.16)
		tw.tween_property(star_row.get_child(i), "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_callback(func(): play("item", 1.0 + 0.14 * float(i)))

## A short decaying shake of `node` (used when a mission fails). Never under Reduce motion.
func _shake(node: Control) -> void:
	if bool(save_mgr.data["settings"].get("reduce_motion", false)):
		return
	var home := node.position
	var tw := create_tween()
	for off in [Vector2(10, 0), Vector2(-9, 3), Vector2(6, -3), Vector2(-3, 1), Vector2.ZERO]:
		tw.tween_property(node, "position", home + off, 0.05)

func _next_mission() -> void:
	var i := MISSIONS.find(mission.id)
	if i >= 0 and i + 1 < MISSIONS.size():
		load_mission(MISSIONS[i + 1])
