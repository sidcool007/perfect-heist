## Main screen controller (portrait-first, spec Addendum A). Owns navigation and wires the UI to the UI-independent
## Planner and the authoritative Executor; it never simulates anything itself.
extends Control

const Strings = preload("res://src/app/strings.gd")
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
const CampaignScreen = preload("res://src/ui/campaign_screen.gd")
const MapThumb = preload("res://src/ui/map_thumb.gd")
const Challenges = preload("res://src/sim/challenges.gd")
const EventMarks = preload("res://src/ui/event_marks.gd")

const VERSION_NAME := "0.11.1"
const MISSIONS := ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m8_night_gallery", "m9_control_room", "m5_penthouse", "m10_loading_bay", "m6_server_farm", "m7_rooftop", "m11_finale"]
const CHAPTERS := [
	{"n": 1, "name_key": "chapter.1.name", "theme_key": "chapter.1.theme"},
	{"n": 2, "name_key": "chapter.2.name", "theme_key": "chapter.2.theme"},
	{"n": 3, "name_key": "chapter.3.name", "theme_key": "chapter.3.theme"},
]
const PREVIEW_MAX := 90
const BTN_H := 52          # touch height in dp (floor 48; primary controls 52-56)
const FONT := 16
const TOP_H := 52
const C_BG := Style.INK
const C_PANEL := Style.PANEL
const C_BTN := Style.PANEL_2
const C_BTN_HOVER := Color("17334d")
const C_BTN_DISABLED := Color("0a1824")
const C_TEXT := Style.TEXT
const C_TEXT_DIM := Style.TEXT_DIM
const C_TEXT_DISABLED := Color("7f93a6")
const C_GOOD := Style.GREEN
const C_BAD := Color("ff8a90")
const C_BANNER := Color("6b1d26")
const C_ACCENT := Style.AMBER
const C_ACCENT_HOVER := Style.AMBER_HI
const MAX_SCALE := 1.2
const EDGE := 8            # minimum screen-edge margin (safe-area insets are added on top)

static func help_text() -> String:
	return Strings.t("help.body")

enum Mode { MENU, PLAN, RUN, RESULT }
const PAGE_PARENT := {"settings_gameplay": "settings", "settings_display": "settings", "settings_audio": "settings", "settings_access": "settings", "settings_data": "settings", "settings_about": "settings"}

var save_path := "user://perfect_heist_save.json"   # tests override before add_child
var save_fs = null                                    # tests inject a fault-injecting filesystem
var save_mgr
var mission
var planner
var board
var mode := Mode.MENU
var menu_view := "title"          # "title" | "chapters" | "missions" (while mode == MENU)
var cur_chapter := 1
var selected_mission := ""
var brief_is_screen := false      # the briefing was opened from the mission list (Back leaves the mission)
var brief_tab := "briefing"
var current_page := ""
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
var save_dismiss_btn: Button
var recovery_dismissed := false
var load_state_seen := ""
var _mission_cache := {}

# containers
var safe_margin: MarginContainer
var menu: Control
var cases: Control      # CampaignScreen
var title: Control      # TitleScreen
var menu_list: BoxContainer
var game: Control
var top_bar: HBoxContainer
var title_label: Label
var tick_chip: Label
var back_btn: Button
var brief_btn: Button
var coach_panel: PanelContainer
var coach_label: Label
var map_region: Control
var zoom_box: HBoxContainer
var toast: PanelContainer
var message: Label
var route_chip: Label
var legend_btn: Button
var scrub_row: Control
var tick_slider: HSlider
var tick_label: Label
var dock: VBoxContainer
var dock_ctx: HBoxContainer
var dock_main: HBoxContainer
var move_btn: Button
var wait_btn: Button
var noise_btn: Button
var more_btn: Button
var plan_strip: HBoxContainer
var actions_btn: Button
var undo_btn: Button
var redo_btn: Button
var clear_btn: Button
var exec_btn: Button
var run_panel: VBoxContainer
var pause_btn: Button
var speed_btn: Button
var seek_slider: HSlider
var run_label: Label
var event_marks: Control
var filter_row: HFlowContainer
var log_btn: Button
var result_btn: Button
var event_filters := {"sighted": true, "detected": true, "noise": true, "camera": true, "objective": true}
var _seek_guard := false
var _pause_shown := false
var toolbar: Control   # the contextual dock row (legacy name used by tests)
# sheets (pages)
var sheet_layer: Control
var sheet: PanelContainer
var sheet_title: Label
var sheet_back: Button
var pages: Dictionary = {}
var briefing: Label
var brief_hero: Control
var brief_info: VBoxContainer
var brief_tab_btns: Dictionary = {}
var brief_panes: Dictionary = {}
var brief_cta: Button
var star_rules: HBoxContainer
var hint_btn: Button
var hint_label: Label
var hint_level := 0
var fails_in_row := 0
var plan_list: VBoxContainer
var plan_est: Label
var selected_action := -1
var intel_row: Control
var intel_label: Label
var intel_pick: OptionButton
var intel_status: VBoxContainer
var challenge_list: VBoxContainer
var deb_status: PanelContainer
var deb_status_label: Label
var deb_status_sub: Label
var deb_map: Control
var deb_stats: VBoxContainer
var deb_head: Label
var detail: RichTextLabel
var deb_suggest: PanelContainer
var deb_suggest_label: Label
var deb_btns: HFlowContainer
var next_btn: Button
var obj_box: VBoxContainer
var event_list: VBoxContainer
var log_filter := "all"
var log_chip_row: HFlowContainer
# bottom sheet (one modal at a time)
var bsheet_layer: Control
var bsheet: PanelContainer
var bsheet_title: Label
var bsheet_body: VBoxContainer
# settings controls
var scale_slider: HSlider
var volume_slider: HSlider
var sound_check: CheckBox
var music_check: CheckBox
var tutorial_check: CheckBox
var motion_check: CheckBox
var vision_check: CheckBox
var paths_check: CheckBox
var ticks_check: CheckBox
var contrast_check: CheckBox
var markers_check: CheckBox
var haptics_check: CheckBox
var speed_pick: OptionButton
var data_status: Label
var data_retry: Button
var coach_text := ""
var tutorial_scrubbed := false
var music_player: AudioStreamPlayer
var music_thread: Thread
var music_stream: AudioStreamWAV
var build_music := true   # tests switch this off: rendering the loop takes seconds of CPU

# ---------- lifecycle ----------
func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(C_BG)
	get_tree().set_auto_accept_quit(false)   # we handle back button / close so drafts are saved first
	theme = _make_theme()
	save_mgr = SaveManager.new(save_path, save_fs)
	var load_state: String = save_mgr.load_data()
	load_state_seen = load_state
	sounds = Sfx.bank()
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	if build_music and DisplayServer.get_name() != "headless":
		music_thread = Thread.new()   # the loop is synthesized off the main thread so the menu appears immediately
		music_thread.start(func(): call_deferred("_music_ready", Music.stream()))
	save_timer = Timer.new()   # debounce: bursts of plan edits become ONE write
	save_timer.one_shot = true
	save_timer.wait_time = 0.7
	save_timer.timeout.connect(_save_now)
	add_child(save_timer)
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.wait_time = 3.0   # non-critical messages fade after 3 s (spec A5)
	toast_timer.timeout.connect(func():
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
	_build_bottom_sheet(stack)
	_build_save_banner(self)   # a root child: it pushes the content down (safe_margin) instead of covering the header
	_apply_settings()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	show_title(load_state)
	_update_save_ui()

func _make_theme() -> Theme:
	return Style.build_theme(FONT)

# ---------- helpers ----------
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

## Icon-only button. `tip` is its accessible name. Minimum 48 x 48 dp.
func _ibtn(kind: String, tip: String, cb: Callable, px := 48, col := Style.TEXT) -> Button:
	var b := Button.new()
	b.icon = Art.icon(kind, 24, col)
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(px, 48)
	b.pressed.connect(func(): play("click"); cb.call())
	Style.press_fx(b)
	return b

## Labelled button with a leading icon.
func _cbtn(t: String, kind: String, cb: Callable, w := 0, primary := false) -> Button:
	var b := _btn(t, cb, w)
	b.icon = Art.icon(kind, 22, Style.INK if primary else Style.CYAN)
	if primary:
		b.theme_type_variation = "Primary"
	return b

## Dock button: icon and a 13 sp text label, equal width.
func _tool(t: String, kind: String, cb: Callable, on := false) -> Button:
	var b := _btn(t, cb, 0)
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.theme_type_variation = "ToolOn" if on else "Tool"
	b.icon = Art.icon(kind, 22, Style.INK if on else Style.CYAN)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT   # icon beside the label keeps the dock 52 dp tall (short screens)
	b.expand_icon = false
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b

static func star_text(n: int) -> String:   # plain ASCII fallback used in logs/tests
	return "[*]".repeat(n) + "[ ]".repeat(3 - n)

func _say(t: String) -> void:
	message.text = t
	toast.visible = t != ""
	_sync_chip()
	if t != "":
		toast_timer.start()

## The route chip and the toast share the bottom of the map; only one is shown at a time.
func _sync_chip() -> void:
	if route_chip != null and toast != null:
		route_chip.modulate.a = 0.0 if toast.visible else 1.0

## Phones (tall, narrow) keep a 393 dp wide layout and gain height; tablets and wide windows expand both ways.
func _apply_aspect() -> void:
	var w := get_window()
	if w == null or w.size.y <= 0:
		return
	var ratio := float(w.size.x) / float(w.size.y)
	w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH if ratio < 0.6 else Window.CONTENT_SCALE_ASPECT_EXPAND

func _apply_safe_area() -> void:
	_apply_aspect()
	# Notches / status bar / gesture bar: keep controls inside DisplayServer's safe area (no-op on desktop).
	var inset := [EDGE, EDGE, EDGE, EDGE]   # left, top, right, bottom
	var win := DisplayServer.window_get_size()
	var vp := get_viewport_rect().size
	var r := DisplayServer.get_display_safe_area()
	if win.x > 0 and vp.x > 0 and r.size.x > 0 and r.size.y > 0:
		var k := vp.x / float(win.x)
		inset = [maxf(EDGE, r.position.x * k), maxf(EDGE, r.position.y * k), maxf(EDGE, (win.x - r.end.x) * k), maxf(EDGE, (win.y - r.end.y) * k)]
	var banner_h := 0.0
	if save_banner != null:
		save_banner.offset_top = float(inset[1])
		if save_banner.visible:
			banner_h = maxf(save_banner.size.y, save_banner.get_combined_minimum_size().y) + 6.0
	for i in 4:
		var v: float = float(inset[i]) + (banner_h if i == 1 else 0.0)
		safe_margin.add_theme_constant_override(["margin_left", "margin_top", "margin_right", "margin_bottom"][i], int(v))

# ---------- construction: menus ----------
func _build_menu(parent: Control) -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(menu)
	cases = CampaignScreen.new()
	cases.visible = false
	cases.back_pressed.connect(func(): play("click"); _go_back())
	cases.chapter_opened.connect(func(n): play("click"); show_missions(n))
	cases.mission_opened.connect(func(id): play("click"); load_mission(id))
	menu.add_child(cases)
	title = TitleScreen.new()
	title.play_pressed.connect(func(): play("click"); _on_play())
	title.campaign_pressed.connect(func(): play("click"); show_campaign())
	title.challenges_pressed.connect(func(): play("click"); _show_page("challenges", Strings.t("ui.challenges")))
	title.settings_pressed.connect(func(): play("click"); _show_page("settings", Strings.t("ui.settings")))
	menu.add_child(title)
	menu_list = cases.list

# ---------- construction: game screen ----------
func _build_game(parent: Control) -> void:
	var g := VBoxContainer.new()
	game = g
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.add_theme_constant_override("separation", 4)
	parent.add_child(g)
	# header: back, mission, tick counter, briefing
	top_bar = HBoxContainer.new()
	top_bar.custom_minimum_size = Vector2(0, TOP_H)
	top_bar.add_theme_constant_override("separation", 4)
	g.add_child(top_bar)
	back_btn = _ibtn("back", Strings.t("ui.back"), func(): _go_back())
	back_btn.theme_type_variation = "Ghost"
	top_bar.add_child(back_btn)
	title_label = _label("")
	Style.display(title_label, 18)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.custom_minimum_size = Vector2(60, 0)
	top_bar.add_child(title_label)
	tick_chip = _label("")
	tick_chip.add_theme_font_size_override("font_size", 14)
	tick_chip.add_theme_color_override("font_color", Style.TEXT_DIM)
	tick_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_bar.add_child(tick_chip)
	brief_btn = _ibtn("brief", Strings.t("ui.briefing_intel_and_challenges"), func(): _show_page("briefing", Strings.t("ui.briefing")))
	brief_btn.theme_type_variation = "Ghost"
	top_bar.add_child(brief_btn)
	# tutorial coaching row (persistent while a step applies)
	coach_panel = PanelContainer.new()
	coach_panel.visible = false
	g.add_child(coach_panel)
	coach_label = _label("")
	coach_label.add_theme_font_size_override("font_size", 14)
	coach_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coach_label.custom_minimum_size = Vector2(120, 0)
	coach_panel.add_child(coach_label)
	# map region: the board fills it; zoom controls and the transient toast float over it
	map_region = Control.new()
	map_region.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_region.custom_minimum_size = Vector2(0, 100)
	map_region.clip_contents = true
	g.add_child(map_region)
	board = Board.new()
	board.allow_transpose = true   # wide maps turn 90 degrees on the tall portrait board when that makes cells clearly larger
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.cell_clicked.connect(_on_cell_clicked)
	board.cell_pressed.connect(_on_cell_pressed)
	board.press_ended.connect(func(): board.preview_path = []; board.preview_blocked = false; board.queue_redraw())
	map_region.add_child(board)
	zoom_box = HBoxContainer.new()   # a row, so it also fits a very short map region
	zoom_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zoom_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	zoom_box.offset_top = 4
	zoom_box.offset_right = -4
	zoom_box.add_theme_constant_override("separation", 4)
	map_region.add_child(zoom_box)
	zoom_box.add_child(_ibtn("plus", Strings.t("ui.zoom_in"), func(): board.zoom_at(board.size / 2.0, 1.35)))
	zoom_box.add_child(_ibtn("minus", Strings.t("ui.zoom_out"), func(): board.zoom_at(board.size / 2.0, 1.0 / 1.35)))
	zoom_box.add_child(_ibtn("fit", Strings.t("ui.reset_view_fit_the"), func(): board.reset_view()))
	toast = PanelContainer.new()
	toast.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	toast.offset_left = 8
	toast.offset_right = -8
	toast.offset_bottom = -6
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_region.add_child(toast)
	message = _label("")
	message.add_theme_font_size_override("font_size", 14)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.max_lines_visible = 3
	message.custom_minimum_size = Vector2(120, 0)
	message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(message)
	toast.visible = false
	# status strip: live projection of the plan + legend
	var strip := HBoxContainer.new()
	strip.custom_minimum_size = Vector2(0, 40)
	g.add_child(strip)
	route_chip = _label("")
	route_chip.add_theme_font_size_override("font_size", 14)
	route_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route_chip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	route_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	route_chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	route_chip.max_lines_visible = 2
	route_chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	route_chip.custom_minimum_size = Vector2(60, 0)
	route_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(route_chip)
	legend_btn = _cbtn(Strings.t("ui.legend"), "help", func(): _show_page("legend", Strings.t("ui.legend")), 0)
	legend_btn.theme_type_variation = "Ghost"
	legend_btn.custom_minimum_size = Vector2(96, 48)
	strip.add_child(legend_btn)
	# timeline (study patrols)
	var sr := HBoxContainer.new()
	scrub_row = sr
	g.add_child(sr)
	var tl := _label(Strings.t("ui.timeline"))
	tl.add_theme_font_size_override("font_size", 13)
	tl.add_theme_color_override("font_color", Style.TEXT_DIM)
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sr.add_child(tl)
	tick_slider = HSlider.new()
	tick_slider.min_value = 0
	tick_slider.max_value = PREVIEW_MAX
	tick_slider.step = 1
	tick_slider.custom_minimum_size = Vector2(0, 40)
	tick_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tick_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick_slider.value_changed.connect(func(_v):
		if mode == Mode.PLAN and mission != null:
			tutorial_scrubbed = true
		_refresh_preview()
		_update_tutorial())
	sr.add_child(tick_slider)
	tick_label = _label("0")
	Style.display(tick_label, 16, Style.AMBER)
	tick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tick_label.custom_minimum_size = Vector2(32, 0)
	sr.add_child(tick_label)
	# action dock: contextual row + primary row
	dock = VBoxContainer.new()
	dock.add_theme_constant_override("separation", 6)
	g.add_child(dock)
	dock_ctx = HBoxContainer.new()   # one row only: the buttons share the width (long labels trim) so the dock never grows taller
	dock_ctx.add_theme_constant_override("separation", 6)
	dock.add_child(dock_ctx)
	toolbar = dock_ctx
	dock_main = HBoxContainer.new()
	dock_main.add_theme_constant_override("separation", 6)
	dock.add_child(dock_main)
	# plan management strip + execute
	plan_strip = HBoxContainer.new()
	plan_strip.add_theme_constant_override("separation", 6)
	g.add_child(plan_strip)
	actions_btn = _cbtn(Strings.t("ui.actions_0"), "list", func(): _refresh_steps(); _show_page("actions", Strings.t("ui.action_list")), 0)
	actions_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plan_strip.add_child(actions_btn)
	undo_btn = _ibtn("undo", Strings.t("ui.undo"), func(): _do_undo())
	plan_strip.add_child(undo_btn)
	redo_btn = _ibtn("redo", Strings.t("ui.redo"), func(): _do_redo())
	plan_strip.add_child(redo_btn)
	clear_btn = _ibtn("trash", Strings.t("ui.clear_plan"), func(): _confirm_clear(), 48, Color("ff8a90"))
	plan_strip.add_child(clear_btn)
	exec_btn = _cbtn(Strings.t("ui.execute"), "play", func(): _execute(), 0, true)
	exec_btn.name = "ExecuteButton"
	exec_btn.custom_minimum_size = Vector2(0, 52)
	g.add_child(exec_btn)
	# run panel (execution / replay)
	run_panel = VBoxContainer.new()
	run_panel.add_theme_constant_override("separation", 6)
	g.add_child(run_panel)
	var rrow := HFlowContainer.new()   # wraps instead of overflowing on a narrow screen or a large interface size
	rrow.add_theme_constant_override("h_separation", 6)
	rrow.add_theme_constant_override("v_separation", 6)
	run_panel.add_child(rrow)
	rrow.add_child(_ibtn("step_back", Strings.t("ui.step_back_one_tick"), _step_back))
	pause_btn = _ibtn("pause", Strings.t("ui.pause_or_resume"), func(): paused = not paused, 56, Style.AMBER)
	rrow.add_child(pause_btn)
	rrow.add_child(_ibtn("step_fwd", Strings.t("ui.step_forward_one_tick"), _step_once))
	speed_btn = _btn("2x", func(): _cycle_speed(), 56)
	speed_btn.add_theme_font_override("font", Style.font("bold"))
	rrow.add_child(speed_btn)
	log_btn = _cbtn(Strings.t("ui.event_log"), "list", func(): _show_page("event_log", Strings.t("ui.event_log2")), 0)
	rrow.add_child(log_btn)
	var srow := HBoxContainer.new()
	run_panel.add_child(srow)
	seek_slider = HSlider.new()
	seek_slider.min_value = 0
	seek_slider.max_value = 1
	seek_slider.step = 1
	seek_slider.custom_minimum_size = Vector2(0, 40)
	seek_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seek_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seek_slider.value_changed.connect(func(v):
		if not _seek_guard and mode in [Mode.RUN, Mode.RESULT]:
			paused = true
			seek(float(v), false))
	srow.add_child(seek_slider)
	run_label = _label("")
	Style.display(run_label, 16, Style.AMBER)
	run_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	run_label.custom_minimum_size = Vector2(84, 0)
	srow.add_child(run_label)
	event_marks = EventMarks.new()
	event_marks.custom_minimum_size = Vector2(0, 8)
	run_panel.add_child(event_marks)
	filter_row = HFlowContainer.new()
	filter_row.add_theme_constant_override("h_separation", 6)
	filter_row.add_theme_constant_override("v_separation", 6)
	run_panel.add_child(filter_row)
	for f in [["sighted", Strings.t("ui.sighted"), "eye"], ["detected", Strings.t("ui.detected"), "warning"], ["noise", Strings.t("ui.noise"), "noise"], ["camera", Strings.t("ui.camera"), "camera"], ["objective", Strings.t("ui.objective"), "flag"]]:
		filter_row.add_child(_filter_chip(f[0], f[1], f[2]))
	result_btn = _cbtn(Strings.t("ui.debrief"), "flag", func(): _show_page("debrief", Strings.t("ui.debrief")), 0)
	result_btn.visible = false
	run_panel.add_child(result_btn)

func _filter_chip(key: String, text: String, icon: String) -> Button:
	var b := _btn(text, func(): pass, 0)
	b.toggle_mode = true
	b.button_pressed = true
	b.custom_minimum_size = Vector2(0, 48)
	b.icon = Art.icon(icon, 16, Style.TEXT)
	b.add_theme_font_size_override("font_size", 13)
	b.name = "Filter_" + key
	b.toggled.connect(func(on): event_filters[key] = on; _refresh_event_marks())
	return b

# ---------- construction: pages (full-screen sheets), bottom sheet, banner ----------
func _build_sheets(parent: Control) -> void:
	sheet_layer = Control.new()
	sheet_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under an open page can be tapped
	parent.add_child(sheet_layer)
	sheet = PanelContainer.new()
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BG
	sb.set_content_margin_all(0)
	sb.set_expand_margin_all(80)   # the page covers the whole screen, including the safe-area margin and anything under it
	sheet.add_theme_stylebox_override("panel", sb)
	sheet_layer.add_child(sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sheet.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	v.add_child(head)
	sheet_back = _ibtn("back", Strings.t("ui.back"), func(): _go_back())
	sheet_back.theme_type_variation = "Ghost"
	head.add_child(sheet_back)
	sheet_title = _label("")
	Style.display(sheet_title, 21)
	sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet_title.clip_text = true
	sheet_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(sheet_title)
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	_build_briefing_page(body)
	_build_actions_page(body)
	_build_debrief_page(body)
	_build_log_page(body)
	_build_challenges_page(body)
	_build_legend_page(body)
	_build_help_page(body)
	_build_settings_pages(body)
	sheet_layer.visible = false

## A page = [scrolling content] + [pinned footer]. `scroll=false` lets a child scroll itself.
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
	foot.add_theme_constant_override("separation", 8)
	root.add_child(foot)
	pages[id] = root
	root.visible = false
	return {"content": content, "foot": foot}

func _build_briefing_page(body: Control) -> void:
	var pg := _page(body, "briefing")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for tdef in [["briefing", Strings.t("ui.briefing2")], ["intel", Strings.t("ui.intel")], ["challenges", Strings.t("ui.challenges2")]]:
		var key: String = tdef[0]
		var tb := _btn(tdef[1], func(): _set_brief_tab(key), 0)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 48)
		brief_tab_btns[key] = tb
		tabs.add_child(tb)
	pg["content"].add_child(tabs)
	brief_hero = MapThumb.new()
	brief_hero.custom_minimum_size = Vector2(0, 120)
	pg["content"].add_child(brief_hero)
	# --- briefing pane
	var p1 := VBoxContainer.new()
	p1.add_theme_constant_override("separation", 10)
	pg["content"].add_child(p1)
	brief_panes["briefing"] = p1
	briefing = _label("")
	briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	briefing.custom_minimum_size = Vector2(120, 0)
	p1.add_child(briefing)
	brief_info = VBoxContainer.new()
	brief_info.add_theme_constant_override("separation", 6)
	p1.add_child(brief_info)
	star_rules = HBoxContainer.new()
	star_rules.add_theme_constant_override("separation", 6)
	p1.add_child(star_rules)
	hint_btn = _btn(Strings.t("ui.show_hint_spoils_part"), func(): _reveal_hint(), 0)
	p1.add_child(hint_btn)
	hint_label = _label("")
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(120, 0)
	hint_label.add_theme_color_override("font_color", Style.TEXT_DIM)
	hint_label.visible = false
	p1.add_child(hint_label)
	# --- intel pane
	var p2 := VBoxContainer.new()
	p2.add_theme_constant_override("separation", 10)
	p2.visible = false
	pg["content"].add_child(p2)
	brief_panes["intel"] = p2
	intel_status = VBoxContainer.new()
	intel_status.add_theme_constant_override("separation", 6)
	p2.add_child(intel_status)
	intel_row = VBoxContainer.new()
	intel_row.add_theme_constant_override("separation", 8)
	p2.add_child(intel_row)
	intel_label = _label("")
	intel_row.add_child(intel_label)
	intel_pick = OptionButton.new()
	intel_pick.custom_minimum_size = Vector2(0, BTN_H)
	intel_row.add_child(intel_pick)
	intel_row.add_child(_cbtn(Strings.t("ui.investigate"), "eye", func(): _investigate(); _refresh_intel(), 0, true))
	# --- challenges pane
	var p3 := VBoxContainer.new()
	p3.add_theme_constant_override("separation", 8)
	p3.visible = false
	pg["content"].add_child(p3)
	brief_panes["challenges"] = p3
	challenge_list = p3
	brief_cta = _cbtn(Strings.t("ui.plan_heist"), "play", func(): _close_sheet(), 0, true)
	pg["foot"].add_child(brief_cta)

func _build_actions_page(body: Control) -> void:
	var pg := _page(body, "actions", false)
	plan_list = VBoxContainer.new()
	plan_list.add_theme_constant_override("separation", 6)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	plan_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(plan_list)
	pg["content"].add_child(sc)
	plan_est = _label("")
	plan_est.add_theme_color_override("font_color", Style.TEXT_DIM)
	plan_est.add_theme_font_size_override("font_size", 14)
	pg["foot"].add_child(plan_est)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	pg["foot"].add_child(r1)
	r1.add_child(_cbtn(Strings.t("ui.undo"), "undo", func(): _do_undo(); _refresh_steps(), 0))
	r1.add_child(_cbtn(Strings.t("ui.redo"), "redo", func(): _do_redo(); _refresh_steps(), 0))
	r1.add_child(_cbtn(Strings.t("ui.remove"), "close", func(): _remove_selected(), 0))
	for b in r1.get_children():
		(b as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var clr := _btn(Strings.t("ui.clear_plan"), func(): _confirm_clear(), 0)
	clr.theme_type_variation = "Danger"
	pg["foot"].add_child(clr)
	pg["foot"].add_child(_cbtn(Strings.t("ui.execute_plan"), "play", func(): _close_sheet(); _execute(), 0, true))

func _build_debrief_page(body: Control) -> void:
	var pg := _page(body, "debrief")
	deb_status = PanelContainer.new()
	pg["content"].add_child(deb_status)
	var sv := VBoxContainer.new()
	deb_status.add_child(sv)
	deb_status_label = _label("")
	Style.display(deb_status_label, 22)
	deb_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # never widen the page on a narrow screen
	deb_status_label.custom_minimum_size = Vector2(60, 0)
	sv.add_child(deb_status_label)
	deb_status_sub = _label("")
	deb_status_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deb_status_sub.custom_minimum_size = Vector2(120, 0)
	deb_status_sub.add_theme_color_override("font_color", Style.TEXT_DIM)
	sv.add_child(deb_status_sub)
	deb_map = Board.new()
	deb_map.custom_minimum_size = Vector2(0, 230)
	deb_map.allow_transpose = false   # a wide strip reads best here; the planning board turns wide maps, the snapshot does not
	deb_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg["content"].add_child(deb_map)
	deb_stats = VBoxContainer.new()
	deb_stats.add_theme_constant_override("separation", 6)
	deb_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg["content"].add_child(deb_stats)
	obj_box = deb_stats
	deb_head = _label(Strings.t("ui.what_happened"))
	Style.display(deb_head, 17, Style.TEXT)
	pg["content"].add_child(deb_head)
	detail = RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.fit_content = true
	detail.scroll_active = false
	detail.custom_minimum_size = Vector2(0, 60)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg["content"].add_child(detail)
	deb_suggest = PanelContainer.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(1.0, 0.82, 0.12, 0.08)
	ssb.border_color = Style.AMBER
	ssb.set_border_width_all(2)
	ssb.set_corner_radius_all(Style.R_PANEL)
	ssb.set_content_margin_all(12)
	deb_suggest.add_theme_stylebox_override("panel", ssb)
	pg["content"].add_child(deb_suggest)
	var sgv := VBoxContainer.new()
	deb_suggest.add_child(sgv)
	var sgh := _label(Strings.t("ui.suggestion"))
	Style.display(sgh, 15, Style.AMBER)
	sgv.add_child(sgh)
	deb_suggest_label = _label("")
	deb_suggest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deb_suggest_label.custom_minimum_size = Vector2(120, 0)
	sgv.add_child(deb_suggest_label)
	deb_btns = HFlowContainer.new()
	deb_btns.add_theme_constant_override("h_separation", 6)
	deb_btns.add_theme_constant_override("v_separation", 6)
	pg["foot"].add_child(deb_btns)
	next_btn = _cbtn(Strings.t("ui.next_mission"), "play", func(): _close_sheet(); _next_mission(), 0, true)
	next_btn.name = "NextButton"

func _build_log_page(body: Control) -> void:
	var pg := _page(body, "event_log", false)
	log_chip_row = HFlowContainer.new()
	log_chip_row.add_theme_constant_override("h_separation", 6)
	log_chip_row.add_theme_constant_override("v_separation", 6)
	pg["content"].add_child(log_chip_row)
	for f in [["all", Strings.t("ui.all")], ["player", Strings.t("ui.player_actions")], ["guards", Strings.t("ui.guards")], ["cameras", Strings.t("ui.cameras")], ["detection", Strings.t("ui.detection")], ["objectives", Strings.t("ui.objectives")]]:
		var key: String = f[0]
		var c := _btn(f[1], func(): log_filter = key; _refresh_event_log(), 0)
		c.custom_minimum_size = Vector2(56, 48)
		c.add_theme_font_size_override("font_size", 13)
		c.name = "Log_" + key
		log_chip_row.add_child(c)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pg["content"].add_child(sc)
	event_list = VBoxContainer.new()
	event_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_list.add_theme_constant_override("separation", 6)
	sc.add_child(event_list)

func _build_challenges_page(body: Control) -> void:
	var pg := _page(body, "challenges")
	var h := _label(Strings.t("ui.mastery_challenges"))
	Style.display(h, 16, Style.TEXT_DIM)
	pg["content"].add_child(h)
	var info := _label(Strings.t("ui.optional_goals_with_their"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(120, 0)
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Style.TEXT_DIM)
	pg["content"].add_child(info)
	var box := VBoxContainer.new()
	box.name = "ChallengeCards"
	box.add_theme_constant_override("separation", 8)
	pg["content"].add_child(box)

func _build_legend_page(body: Control) -> void:
	var pg := _page(body, "legend")
	for r in [["player", Strings.t("ui.you_the_burglar")], ["guard", Strings.t("ui.guard_the_red_cone")], ["camera", Strings.t("ui.camera_blue_cone_turns")], ["panel", Strings.t("ui.camera_panel_stand_here")],
			["gem", Strings.t("ui.target_take_target_when")], ["key", Strings.t("ui.keycard_pick_it_up")], ["door", Strings.t("ui.door_blocks_sight_always")], ["locked", Strings.t("ui.locked_door_needs_the")],
			["exit", Strings.t("ui.exit_leave_here_once")], ["entry", Strings.t("ui.entry_where_you_start")]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var tr := TextureRect.new()
		tr.texture = Art.sprite(r[0], 40)
		tr.custom_minimum_size = Vector2(40, 40)
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tr)
		var l := _label(r[1])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(100, 0)
		row.add_child(l)
		pg["content"].add_child(row)
	var more := _label(Strings.t("ui.route_a_dashed_cyan"))
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.custom_minimum_size = Vector2(120, 0)
	more.add_theme_color_override("font_color", Style.TEXT_DIM)
	pg["content"].add_child(more)

func _build_help_page(body: Control) -> void:
	var pg := _page(body, "help")
	var help := RichTextLabel.new()
	help.bbcode_enabled = true
	help.fit_content = true
	help.scroll_active = false
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.text = help_text()
	pg["content"].add_child(help)

func _check(text: String, handler: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.custom_minimum_size = Vector2(0, 52)
	c.toggled.connect(func(_x): handler.call())   # a toggle IS a completed interaction: persist now
	return c

func _settings_entry(pg_content: Control, key: String, text: String, icon: String) -> void:
	var b := _btn(text, func(): _show_page(key, text), 0)
	b.theme_type_variation = "Card"
	b.icon = Art.icon(icon, 24, Style.CYAN)
	b.custom_minimum_size = Vector2(0, 56)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pg_content.add_child(b)

func _build_settings_pages(body: Control) -> void:
	var pg := _page(body, "settings")
	for e in [["settings_gameplay", Strings.t("ui.gameplay"), "gamepad"], ["settings_display", Strings.t("ui.display"), "display"], ["settings_audio", Strings.t("ui.audio"), "volume"], ["settings_access", Strings.t("ui.accessibility"), "person"], ["settings_data", Strings.t("ui.data_save"), "database"], ["settings_about", Strings.t("ui.about"), "info"]]:
		_settings_entry(pg["content"], e[0], e[1], e[2])
	# gameplay
	pg = _page(body, "settings_gameplay")
	var c: VBoxContainer = pg["content"]
	vision_check = _check(Strings.t("ui.show_vision_cones"), func(): _store_settings())
	c.add_child(vision_check)
	paths_check = _check(Strings.t("ui.show_guard_patrol_paths"), func(): _store_settings())
	c.add_child(paths_check)
	ticks_check = _check(Strings.t("ui.show_route_tick_numbers"), func(): _store_settings())
	c.add_child(ticks_check)
	tutorial_check = _check(Strings.t("ui.tutorial_hints"), func(): _store_settings(); _update_tutorial())
	c.add_child(tutorial_check)
	c.add_child(_label(Strings.t("ui.default_playback_speed")))
	speed_pick = OptionButton.new()
	speed_pick.add_item("1x", 0)
	speed_pick.add_item("2x", 1)
	speed_pick.add_item("4x", 2)
	speed_pick.custom_minimum_size = Vector2(0, BTN_H)
	speed_pick.item_selected.connect(func(_i): _store_settings())
	c.add_child(speed_pick)
	c.add_child(_cbtn(Strings.t("ui.how_to_play"), "help", func(): _show_page("help", Strings.t("ui.how_to_play")), 0))
	# display
	pg = _page(body, "settings_display")
	c = pg["content"]
	c.add_child(_label(Strings.t("ui.interface_size_80_120")))
	scale_slider = HSlider.new()
	scale_slider.min_value = 0.8
	scale_slider.max_value = 1.2
	scale_slider.step = 0.05
	scale_slider.custom_minimum_size = Vector2(0, 48)
	scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_slider.value_changed.connect(func(v): _apply_scale(float(v)))        # live preview only
	scale_slider.drag_ended.connect(func(_changed): _store_settings())         # saved when the drag ends
	c.add_child(scale_slider)
	motion_check = _check(Strings.t("ui.reduce_motion"), func(): _store_settings())
	c.add_child(motion_check)
	# audio
	pg = _page(body, "settings_audio")
	c = pg["content"]
	sound_check = _check(Strings.t("ui.sound_effects"), func(): _store_settings())
	c.add_child(sound_check)
	music_check = _check(Strings.t("ui.music"), func(): _store_settings())
	c.add_child(music_check)
	c.add_child(_label(Strings.t("ui.master_volume")))
	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.custom_minimum_size = Vector2(0, 48)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.value_changed.connect(func(v): _apply_volume(float(v)))
	volume_slider.drag_ended.connect(func(_changed): _store_settings())
	c.add_child(volume_slider)
	haptics_check = _check(Strings.t("ui.haptics"), func(): _store_settings())
	c.add_child(haptics_check)
	# accessibility
	pg = _page(body, "settings_access")
	c = pg["content"]
	contrast_check = _check(Strings.t("ui.high_contrast"), func(): _store_settings())
	c.add_child(contrast_check)
	markers_check = _check(Strings.t("ui.letter_markers_g1_c1"), func(): _store_settings())
	c.add_child(markers_check)
	var ai := _label(Strings.t("ui.guards_and_cameras_always"))
	ai.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ai.custom_minimum_size = Vector2(120, 0)
	ai.add_theme_font_size_override("font_size", 14)
	ai.add_theme_color_override("font_color", Style.TEXT_DIM)
	c.add_child(ai)
	# data & save
	pg = _page(body, "settings_data")
	c = pg["content"]
	data_status = _label("")
	data_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	data_status.custom_minimum_size = Vector2(120, 0)
	c.add_child(data_status)
	data_retry = _cbtn(Strings.t("ui.retry_save"), "replay", func(): _save_now(); _update_save_ui(), 0)
	c.add_child(data_retry)
	var rs := _btn(Strings.t("ui.reset_settings"), func(): _confirm(Strings.t("ui.reset_settings2"), Strings.t("ui.all_settings_return_to"), Strings.t("ui.reset_settings"), func(): save_mgr.data["settings"] = SaveManager.default_settings(); save_mgr.dirty = true; _save_now(); _apply_settings(true)), 0)
	rs.theme_type_variation = "Danger"
	c.add_child(rs)
	var rp := _btn(Strings.t("ui.reset_all_progress"), func(): _confirm(Strings.t("ui.reset_all_progress2"), Strings.t("ui.stars_best_times_challenges"), Strings.t("ui.delete_progress"), func(): save_mgr.reset_progress(); _save_now(); _close_sheet(); show_title("")), 0)
	rp.theme_type_variation = "Danger"
	c.add_child(rp)
	# about
	pg = _page(body, "settings_about")
	c = pg["content"]
	var about := RichTextLabel.new()
	about.bbcode_enabled = true
	about.fit_content = true
	about.scroll_active = false
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about.text = Strings.t("ui.perfect_heist_version_s") % VERSION_NAME
	c.add_child(about)

func _build_bottom_sheet(parent: Control) -> void:
	bsheet_layer = Control.new()
	bsheet_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	bsheet_layer.mouse_filter = Control.MOUSE_FILTER_STOP   # taps never pass through to the board
	bsheet_layer.visible = false
	parent.add_child(bsheet_layer)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = -80
	dim.offset_top = -80
	dim.offset_right = 80
	dim.offset_bottom = 80
	dim.color = Color(0, 0, 0, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bsheet_layer.add_child(dim)
	var closer := Button.new()   # tapping the dimmed area dismisses the sheet
	closer.name = "Scrim"   # the dimmed area: tapping it dismisses the sheet (not a normal control: the layout audit skips it)
	closer.set_anchors_preset(Control.PRESET_FULL_RECT)
	closer.flat = true
	closer.focus_mode = Control.FOCUS_NONE
	closer.pressed.connect(func(): _close_bottom())
	bsheet_layer.add_child(closer)
	bsheet = PanelContainer.new()
	bsheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bsheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bsheet_layer.add_child(bsheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	bsheet.add_child(v)
	bsheet_title = _label("")
	Style.display(bsheet_title, 18)
	v.add_child(bsheet_title)
	bsheet_body = VBoxContainer.new()
	bsheet_body.add_theme_constant_override("separation", 8)
	v.add_child(bsheet_body)

func _build_save_banner(parent: Control) -> void:
	save_banner = PanelContainer.new()
	save_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	save_banner.offset_left = 8
	save_banner.offset_right = -8
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BANNER
	sb.border_color = Style.RED
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(6)
	save_banner.add_theme_stylebox_override("panel", sb)
	parent.add_child(save_banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	save_banner.add_child(row)
	save_banner_label = _label("")
	save_banner_label.add_theme_font_size_override("font_size", 14)
	save_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	save_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_banner_label.custom_minimum_size = Vector2(80, 0)
	save_banner.custom_minimum_size = Vector2(0, 60)   # room for a wrapped two-line message and the 52 px Retry / Dismiss button
	row.add_child(save_banner_label)
	save_retry_btn = _btn(Strings.t("ui.retry"), func(): _save_now(), 72)
	save_retry_btn.custom_minimum_size.y = 48
	save_retry_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(save_retry_btn)
	save_dismiss_btn = _btn(Strings.t("ui.dismiss"), func(): recovery_dismissed = true; _update_save_ui(), 88)
	save_dismiss_btn.custom_minimum_size.y = 48
	save_dismiss_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(save_dismiss_btn)
	save_banner.visible = false
	save_banner.resized.connect(func(): _apply_safe_area.call_deferred())   # its wrapped height decides how far the content moves down

# ---------- pages ----------
func _show_page(id: String, title_text: String) -> void:
	_close_bottom()   # one modal at a time
	for k in pages:
		pages[k].visible = (k == id)
	current_page = id
	sheet_title.text = title_text
	var was_open := sheet_layer.visible
	sheet_layer.visible = true
	match id:
		"briefing": _fill_briefing_page()
		"actions": _refresh_steps()
		"event_log": _refresh_event_log()
		"challenges": _fill_challenges_page()
		"settings_data": _update_save_ui()
	if not was_open and not bool(save_mgr.data["settings"].get("reduce_motion", false)):   # the page fades in
		sheet.modulate.a = 0.0
		create_tween().tween_property(sheet, "modulate:a", 1.0, 0.16)
	else:
		sheet.modulate.a = 1.0

func _close_sheet() -> void:
	sheet_layer.visible = false
	current_page = ""
	_update_tutorial()

func sheet_open() -> bool:
	return sheet_layer != null and sheet_layer.visible

func bottom_open() -> bool:
	return bsheet_layer != null and bsheet_layer.visible

## Any modal surface: taps must not reach the board underneath.
func modal_open() -> bool:
	return sheet_open() or bottom_open()

func _open_bottom(title_text: String) -> VBoxContainer:
	for c in bsheet_body.get_children():
		bsheet_body.remove_child(c)
		c.queue_free()
	bsheet_title.text = title_text
	bsheet_layer.visible = true
	return bsheet_body

func _close_bottom() -> void:
	if bsheet_layer != null:
		bsheet_layer.visible = false

func _confirm(heading: String, text: String, yes_label: String, on_yes: Callable) -> void:
	var body := _open_bottom(heading)
	var l := _label(text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(120, 0)
	l.add_theme_color_override("font_color", Style.TEXT_DIM)
	body.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	var no := _btn(Strings.t("ui.cancel"), func(): _close_bottom(), 0)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(no)
	var yes := _btn(yes_label, func(): _close_bottom(); on_yes.call(), 0)
	yes.theme_type_variation = "Danger"
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(yes)

func _confirm_clear() -> void:
	if planner == null or planner.actions.is_empty():
		_say(Strings.t("ui.the_plan_is_already"))
		return
	_confirm(Strings.t("ui.clear_the_plan"), Strings.t("ui.all_d_steps_are") % planner.actions.size(), Strings.t("ui.clear_plan"), func():
		var removed: Array = planner.actions.duplicate(true)
		planner.clear()
		removed.reverse()
		planner.redo_stack = removed   # the cleared steps stay available to Redo, oldest last
		_say(Strings.t("ui.plan_cleared"))
		_refresh_plan())

# ---------- saving (debounced writes + a banner that cannot be silently hidden) ----------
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
	var msg := ""
	var can_retry := false
	var can_dismiss := false
	if save_mgr.locked_future:
		msg = Strings.t("ui.this_save_was_created")
	elif not err.is_empty():
		msg = Strings.t("ui.not_saved_s") % err["message"]
		can_retry = true
	elif load_state_seen == "backup" and not recovery_dismissed:
		msg = Strings.t("ui.save_recovered_from_backup")
		can_dismiss = true
	save_banner.visible = msg != ""
	save_banner_label.text = msg
	save_banner.size = Vector2(save_banner.size.x, 0.0)   # re-fit the height to the content (a Retry button is taller than a one-line label); the width stays anchored
	save_retry_btn.visible = can_retry
	save_dismiss_btn.visible = can_dismiss
	_apply_safe_area.call_deferred()   # the banner's height (it wraps) decides how far the content moves down
	if title != null:
		title.status_label.text = Strings.t("ui.progress_not_saved") if not err.is_empty() else ("Saving..." if save_mgr.dirty else Strings.t("ui.progress_saved"))
	if data_status != null:
		data_status.text = msg if msg != "" else ("Saving..." if save_mgr.dirty else Strings.t("ui.your_progress_is_saved"))
		data_retry.visible = can_retry

# ---------- navigation / lifecycle ----------
## Back always returns to the previous logical screen (spec A15): page -> its parent or the screen under it; planning -> briefing;
## replay/debrief -> planning; missions -> chapters -> title; title -> leave the app.
func _go_back() -> void:
	if bottom_open():
		_close_bottom()
		return
	if sheet_open():
		if PAGE_PARENT.has(current_page):
			_show_page(PAGE_PARENT[current_page], Strings.t("ui.settings"))
			return
		if current_page == "briefing" and brief_is_screen:
			brief_is_screen = false
			show_missions(int(mission.data.get("chapter", cur_chapter)) if mission != null else cur_chapter)
			return
		_close_sheet()
		return
	match mode:
		Mode.PLAN:
			brief_is_screen = true   # the briefing is the screen before planning
			_show_page("briefing", Strings.t("ui.briefing"))
		Mode.RUN, Mode.RESULT:
			_edit_plan()
		Mode.MENU:
			match menu_view:
				"missions": show_campaign()
				"chapters": show_title()
				_:
					_persist()
					get_tree().quit()

func _exit_tree() -> void:
	if next_btn != null and next_btn.get_parent() == null:   # created once, only parented while a success debrief shows it
		next_btn.free()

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
			if mode == Mode.RUN:
				paused = true   # pause freezes playback and its audio progression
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

# ---------- menu flows ----------
func _mission_data(id: String):
	if not _mission_cache.has(id):
		_mission_cache[id] = Mission.load_file("res://missions/%s.json" % id)
	return _mission_cache[id]

func chapter_missions(n: int) -> Array:
	var out: Array = []
	for id in MISSIONS:
		var m = _mission_data(id)
		if m != null and int(m.data.get("chapter", 1)) == n:
			out.append(id)
	return out

func _enter_menu_mode() -> void:
	_persist()
	mode = Mode.MENU
	_close_sheet()
	_close_bottom()
	menu.visible = true
	game.visible = false

## Main menu (spec A3).
func show_title(load_state := "") -> void:
	_enter_menu_mode()
	menu_view = "title"
	cases.visible = false
	title.visible = true
	Style.fade_in(title)
	title.reduce_motion = bool(save_mgr.data["settings"].get("reduce_motion", false))
	var progress := false
	for sid in MISSIONS:
		if save_mgr.stars(sid) > 0 or save_mgr.best_ticks(sid) > 0 or not save_mgr.get_draft(sid).is_empty():
			progress = true
	title.set_continue(progress, Strings.t("ui.continue"))
	title.set_summary("", "v%s" % VERSION_NAME)
	_update_save_ui()

## Chapter list (spec A4), derived from the save.
func show_campaign() -> void:
	_enter_menu_mode()
	menu_view = "chapters"
	title.visible = false
	cases.visible = true
	Style.fade_in(cases)
	var total := 0
	var total_max := 0
	var chapters: Array = []
	for ch in CHAPTERS:
		var ids := chapter_missions(int(ch["n"]))
		if ids.is_empty():
			continue
		var done := 0
		var stars := 0
		for id in ids:
			if save_mgr.best_ticks(id) > 0:
				done += 1
			stars += save_mgr.stars(id)
		total += stars
		total_max += 3 * ids.size()
		var unlocked: bool = save_mgr.is_unlocked(MISSIONS, ids[0])
		var req := ""
		if not unlocked:
			var pi := MISSIONS.find(ids[0]) - 1
			var pm = _mission_data(MISSIONS[pi]) if pi >= 0 else null
			req = Strings.t("ui.unlock_by_clearing_m") % [pi + 1, str(pm.data["name"]) if pm != null else ""]
		chapters.append({"n": ch["n"], "name": Strings.t(ch["name_key"]), "theme": Strings.t(ch["theme_key"]), "done": done, "total": ids.size(), "stars": stars, "stars_total": 3 * ids.size(),
			"unlocked": unlocked, "requirement": req, "thumb_mission": _mission_data(ids[0])})
	cases.show_chapters(chapters)
	cases.set_summary(total, total_max, "")
	_update_save_ui()

## Mission list of one chapter (spec A5): vertical cards, never a grid.
func show_missions(n: int) -> void:
	_enter_menu_mode()
	menu_view = "missions"
	cur_chapter = n
	title.visible = false
	cases.visible = true
	Style.fade_in(cases)
	if selected_mission == "":
		selected_mission = continue_target()
	var entries: Array = []
	for id in chapter_missions(n):
		var idx := MISSIONS.find(id)
		var draft: Dictionary = save_mgr.get_draft(id)
		var unlocked: bool = save_mgr.is_unlocked(MISSIONS, id)
		var req := ""
		if not unlocked and idx > 0:
			var pm = _mission_data(MISSIONS[idx - 1])
			req = Strings.t("ui.clear_m_d_s") % [idx, str(pm.data["name"]) if pm != null else ""]
		entries.append({"id": id, "number": idx + 1, "mission": _mission_data(id), "unlocked": unlocked, "stars": save_mgr.stars(id), "best": save_mgr.best_ticks(id),
			"draft": not draft.is_empty() and not draft.get("actions", []).is_empty(), "selected": id == selected_mission, "requirement": req})
	var cname := ""
	for ch in CHAPTERS:
		if int(ch["n"]) == n:
			cname = Strings.t(ch["name_key"])
	cases.show_missions({"n": n, "name": cname}, entries)
	var total := 0
	for sid in MISSIONS:
		total += save_mgr.stars(sid)
	cases.set_summary(total, 3 * MISSIONS.size(), "")
	_update_save_ui()

## Leaving a mission returns to its chapter's mission list.
func show_menu(_load_state := "") -> void:
	show_missions(int(mission.data.get("chapter", cur_chapter)) if mission != null else cur_chapter)

func show_cases(_load_state := "") -> void:
	show_missions(cur_chapter)

## The mission CONTINUE opens: the first unlocked mission with no clear yet, else the last one.
func continue_target() -> String:
	for id in MISSIONS:
		if save_mgr.is_unlocked(MISSIONS, id) and save_mgr.best_ticks(id) == 0:
			return id
	return MISSIONS[MISSIONS.size() - 1]

func _on_play() -> void:
	var target := continue_target()
	var has_draft: bool = not save_mgr.get_draft(target).is_empty()
	load_mission(target, has_draft)   # a saved plan resumes straight into planning

# ---------- settings ----------
func _apply_scale(v: float) -> void:
	var w := get_window()
	if w != null:
		w.content_scale_factor = clampf(v, 0.8, MAX_SCALE)   # MAX_SCALE keeps the logical width >= 320 dp (393 / 1.2 = 327)

func _apply_volume(v: float) -> void:
	var db := linear_to_db(maxf(v, 0.0001))
	sfx_player.volume_db = db
	music_player.volume_db = -9.0 + db

func _store_settings() -> void:
	save_mgr.set_setting("ui_scale", scale_slider.value)
	save_mgr.set_setting("sound", sound_check.button_pressed)
	save_mgr.set_setting("music", music_check.button_pressed)
	save_mgr.set_setting("tutorial", tutorial_check.button_pressed)
	save_mgr.set_setting("reduce_motion", motion_check.button_pressed)
	save_mgr.set_setting("volume", volume_slider.value)
	save_mgr.set_setting("vision_cones", vision_check.button_pressed)
	save_mgr.set_setting("guard_paths", paths_check.button_pressed)
	save_mgr.set_setting("tick_labels", ticks_check.button_pressed)
	save_mgr.set_setting("high_contrast", contrast_check.button_pressed)
	save_mgr.set_setting("marker_labels", markers_check.button_pressed)
	save_mgr.set_setting("haptics", haptics_check.button_pressed)
	save_mgr.set_setting("speed", [1.0, 2.0, 4.0][clampi(speed_pick.selected, 0, 2)])
	_apply_settings(false)
	_request_save()

func _apply_settings(sync_controls := true) -> void:
	var s: Dictionary = save_mgr.data["settings"]
	if sync_controls:
		scale_slider.set_value_no_signal(float(s["ui_scale"]))
		sound_check.set_pressed_no_signal(bool(s["sound"]))
		music_check.set_pressed_no_signal(bool(s.get("music", true)))
		tutorial_check.set_pressed_no_signal(bool(s.get("tutorial", true)))
		motion_check.set_pressed_no_signal(bool(s.get("reduce_motion", false)))
		volume_slider.set_value_no_signal(float(s.get("volume", 0.8)))
		vision_check.set_pressed_no_signal(bool(s.get("vision_cones", true)))
		paths_check.set_pressed_no_signal(bool(s.get("guard_paths", false)))
		ticks_check.set_pressed_no_signal(bool(s.get("tick_labels", false)))
		contrast_check.set_pressed_no_signal(bool(s.get("high_contrast", false)))
		markers_check.set_pressed_no_signal(bool(s.get("marker_labels", false)))
		haptics_check.set_pressed_no_signal(bool(s.get("haptics", true)))
		speed_pick.select([1.0, 2.0, 4.0].find(float(s["speed"])) if [1.0, 2.0, 4.0].has(float(s["speed"])) else 1)
	speed = float(s["speed"])
	if speed_btn != null:
		speed_btn.text = "%dx" % int(speed)
	Style.reduce_motion = bool(s.get("reduce_motion", false))
	if title != null:
		title.reduce_motion = Style.reduce_motion
	if board != null:
		board.animate = not Style.reduce_motion and DisplayServer.get_name() != "headless"
		board.show_cones = bool(s.get("vision_cones", true))
		board.show_guard_paths = bool(s.get("guard_paths", false))
		board.show_tick_labels = bool(s.get("tick_labels", false))
		board.high_contrast = bool(s.get("high_contrast", false))
		board.marker_labels = bool(s.get("marker_labels", false))
		board.queue_redraw()
	_apply_scale(float(s["ui_scale"]))
	_apply_volume(float(s.get("volume", 0.8)))
	_update_music()

func _vibrate(ms: int) -> void:
	if bool(save_mgr.data["settings"].get("haptics", true)):
		Input.vibrate_handheld(ms)

# ---------- tutorial / route chip ----------
## Shows the next tutorial step in the coaching row while it applies; clears it otherwise.
func _update_tutorial() -> void:
	var st := {}
	if planner != null and mission != null and mode == Mode.PLAN and not modal_open():
		st = Tutorial.step(mission.id, planner.actions, tutorial_scrubbed, bool(save_mgr.data["settings"].get("tutorial", true)))
	if st.is_empty():
		coach_text = ""
		coach_panel.visible = false
		return
	coach_text = st["text"]
	coach_label.text = coach_text
	coach_panel.visible = true

## "Unseen so far / spotted / caught" for the plan as built. Text + symbol + colour, never colour alone.
func _update_route_chip() -> void:
	board.danger_cell = Vector2i(-1, -1)
	if planner == null or mission == null or mode != Mode.PLAN:
		route_chip.text = ""
		board.queue_redraw()
		return
	var p: Dictionary = planner.projection()
	var col := Style.TEXT_DIM
	var txt := Strings.t("ui.tap_the_map_to")
	match p["status"]:
		"clear":
			txt = Strings.t("ui.ok_unseen_so_far")
			col = Style.GREEN
		"seen":
			txt = Strings.t("ui.spotted_at_tick_d") % [p["tick"], p["who"]]
			col = Style.WARN
		"caught":
			txt = Strings.t("ui.x_caught_at_tick") % [p["tick"], p["who"]]
			col = Color("ff8a90")
			board.danger_cell = p["cell"]
		"done":
			txt = Strings.t("ui.ok_complete_d_ticks") % [p["steps"], p["stars"], p["par"]]
			col = Style.GREEN
	route_chip.text = PlainText.plain(txt)
	route_chip.add_theme_color_override("font_color", col)
	board.queue_redraw()

# ---------- music / sound ----------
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
	var run := mode == Mode.RUN or mode == Mode.RESULT
	brief_btn.visible = plan
	scrub_row.visible = plan
	dock.visible = plan
	plan_strip.visible = plan
	exec_btn.visible = plan
	run_panel.visible = run
	result_btn.visible = mode == Mode.RESULT
	if not run:
		pause_btn.icon = Art.icon("pause", 24, Style.AMBER)
	_update_tick_chip()
	if route_chip != null and mode != Mode.PLAN:
		route_chip.text = ""
		board.danger_cell = Vector2i(-1, -1)

func _update_tick_chip() -> void:
	if mission == null or planner == null:
		tick_chip.text = ""
	elif mode == Mode.PLAN:
		tick_chip.text = Strings.t("ui.tick_d_d") % [int(tick_slider.value), maxi(planner.estimate_ticks(), int(mission.data.get("par_ticks", 0)))]
	else:
		tick_chip.text = Strings.t("ui.tick_d_d") % [int(run_tick), maxi(result.get("trace", []).size() - 1, 0)]

func load_mission(id: String, skip_brief := false) -> void:
	var loaded = Mission.load_file("res://missions/%s.json" % id)
	if loaded == null:
		show_title()
		_say(Strings.t("ui.that_mission_could_not") % (Mission.last_errors[0]["message"] if not Mission.last_errors.is_empty() else Strings.t("ui.invalid_data")))
		return
	mission = loaded
	selected_mission = id
	cur_chapter = int(mission.data.get("chapter", 1))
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
	title_label.text = Strings.t("ui.mission_heading", {"n": MISSIONS.find(id) + 1, "name": mission.data["name"]})
	brief_tab = "briefing"
	hint_level = 0
	fails_in_row = 0
	tutorial_scrubbed = false
	pending_throw = false
	_rebuild_dock()
	_edit_plan()
	brief_is_screen = false
	if restored:   # an unfinished plan resumes straight into planning
		_say(Strings.t("ui.restored_your_unfinished_plan"))
	else:
		brief_is_screen = true
		_show_page("briefing", Strings.t("ui.briefing"))

func _edit_plan() -> void:
	mode = Mode.PLAN
	result = {}
	pending_throw = false
	_set_mode_ui()
	detail.text = ""
	_say("")
	tick_slider.value = 0
	_rebuild_dock()
	_refresh_intel()
	_refresh_plan()

# ---------- briefing / intel / challenges pages ----------
func _set_brief_tab(key: String) -> void:
	brief_tab = key
	for k in brief_panes:
		brief_panes[k].visible = (k == key)
	for k in brief_tab_btns:
		brief_tab_btns[k].theme_type_variation = "TabOn" if k == key else "Tab"
	brief_hero.visible = key == "briefing"

func _info_row(icon: String, head: String, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var ic := TextureRect.new()
	ic.texture = Art.icon(icon, 22, Style.AMBER)
	ic.custom_minimum_size = Vector2(22, 22)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(ic)
	var l := _label("%s  %s" % [head, text])
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(100, 0)
	row.add_child(l)
	return row

func _fill_briefing_page() -> void:
	if mission == null:
		return
	brief_hero.set_mission(mission)
	briefing.text = str(mission.data["briefing"])
	for c in brief_info.get_children():
		brief_info.remove_child(c)
		c.queue_free()
	brief_info.add_child(_info_row("brief", "Learning:", str(mission.data.get("learning_outcome", ""))))
	brief_info.add_child(_info_row("gem", "Objective:", Strings.t("ui.take_the_target_and")))
	brief_info.add_child(_info_row("wait", Strings.t("ui.par_time"), "%d ticks" % int(mission.data.get("par_ticks", 0))))
	var eq := "none"
	if mission.noisemakers > 0:
		eq = Strings.t("ui.noisemaker_x_d") % mission.noisemakers
	brief_info.add_child(_info_row("noise", "Equipment:", eq))
	_fill_star_rules(int(mission.data.get("par_ticks", 0)))
	hint_btn.visible = str(mission.data.get("hint", "")) != "" and hint_level < hint_tiers(str(mission.data.get("hint", ""))).size()
	hint_label.visible = hint_level > 0
	_refresh_intel()
	_fill_intel_status()
	_fill_mission_challenges()
	brief_cta.text = Strings.t("ui.plan_heist") if brief_is_screen else Strings.t("ui.back_to_plan")
	_set_brief_tab(brief_tab)

func _fill_star_rules(par: int) -> void:
	for c in star_rules.get_children():
		star_rules.remove_child(c)
		c.queue_free()
	for r in [[Strings.t("ui.extract_with_the_target"), 1], [Strings.t("ui.never_be_seen"), 2], [Strings.t("ui.unseen_in_d_ticks") % par, 3]]:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)
		var stars := HBoxContainer.new()
		v.add_child(stars)
		for i in int(r[1]):
			var tr := TextureRect.new()
			tr.texture = Art.icon("star_fill", 16, Style.AMBER)
			tr.custom_minimum_size = Vector2(16, 16)
			stars.add_child(tr)
		var l := _label(str(r[0]))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(60, 0)
		l.add_theme_font_size_override("font_size", 13)
		v.add_child(l)
		star_rules.add_child(card)

## Every watcher is listed with an explicit state: known, unknown, or revealed by intel. Hidden patrols are never described.
func _fill_intel_status() -> void:
	for c in intel_status.get_children():
		intel_status.remove_child(c)
		c.queue_free()
	var any := false
	for key in ["guards", "cameras"]:
		for w in mission.data.get(key, []):
			any = true
			var wid := str(w["id"])
			var known: bool = planner.is_known(wid)
			var state := Strings.t("ui.known")
			var icon := "eye"
			if not known:
				state = Strings.t("ui.unknown_spend_intel_to")
				icon = "help"
			elif _revealed_target(wid):
				state = Strings.t("ui.revealed_with_intel")
			intel_status.add_child(_info_row(icon, (Strings.t("ui.guard_s") if key == "guards" else Strings.t("ui.camera_s")) % wid, state))
	if not any:
		intel_status.add_child(_label(Strings.t("ui.this_mission_has_no")))

func _revealed_target(wid: String) -> bool:
	for it in planner.intel_items():
		if str(it.get("target", "")) == wid and planner.revealed.has(it["id"]):
			return true
	return false

func _fill_mission_challenges() -> void:
	for c in challenge_list.get_children():
		challenge_list.remove_child(c)
		c.queue_free()
	var done: Array = save_mgr.challenges_done(mission.id)
	var list: Array = mission.data.get("challenges", [])
	if list.is_empty():
		challenge_list.add_child(_label(Strings.t("ui.this_mission_has_no2")))
	for c in list:
		challenge_list.add_child(_challenge_row(c, done.has(str(c["id"]))))

func _challenge_row(c: Dictionary, completed: bool) -> PanelContainer:
	var card := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var n := _label(str(c["name"]))
	Style.display(n, 16)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	var st := _label(Strings.t("ui.completed") if completed else Strings.t("ui.not_yet"))
	st.add_theme_font_size_override("font_size", 13)
	st.add_theme_color_override("font_color", Style.GREEN if completed else Style.TEXT_DIM)
	h.add_child(st)
	var d := _label(str(c["description"]))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(100, 0)
	d.add_theme_font_size_override("font_size", 14)
	d.add_theme_color_override("font_color", Style.TEXT_DIM)
	v.add_child(d)
	return card

func _fill_challenges_page() -> void:
	var box: VBoxContainer = pages["challenges"].find_child("ChallengeCards", true, false)
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var any := false
	for id in MISSIONS:
		var m = _mission_data(id)
		if m == null or m.data.get("challenges", []).is_empty():
			continue
		var unlocked: bool = save_mgr.is_unlocked(MISSIONS, id)
		var done: Array = save_mgr.challenges_done(id)
		for c in m.data["challenges"]:
			any = true
			var card := PanelContainer.new()
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 4)
			card.add_child(v)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			v.add_child(row)
			var th := MapThumb.new()
			th.custom_minimum_size = Vector2(72, 54)
			th.dim = not unlocked
			th.set_mission(m)
			row.add_child(th)
			var tv := VBoxContainer.new()
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(tv)
			var nm := _label(str(c["name"]))
			Style.display(nm, 16)
			nm.clip_text = true
			tv.add_child(nm)
			var ms := _label(Strings.t("ui.mission_heading", {"n": MISSIONS.find(id) + 1, "name": m.data["name"]}))
			ms.add_theme_font_size_override("font_size", 13)
			ms.add_theme_color_override("font_color", Style.TEXT_DIM)
			tv.add_child(ms)
			var d := _label(str(c["description"]))
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size = Vector2(100, 0)
			d.add_theme_font_size_override("font_size", 14)
			v.add_child(d)
			var foot := HBoxContainer.new()
			v.add_child(foot)
			var is_done: bool = done.has(str(c["id"]))
			var state := _label(Strings.t("ui.completed") if is_done else (Strings.t("ui.not_yet") if unlocked else Strings.t("ui.locked")))
			state.add_theme_font_size_override("font_size", 13)
			state.add_theme_color_override("font_color", Style.GREEN if is_done else Style.TEXT_DIM)
			state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			foot.add_child(state)
			if unlocked:
				var mid: String = id
				foot.add_child(_cbtn(Strings.t("ui.play"), "play", func(): _close_sheet(); load_mission(mid), 0, true))
			box.add_child(card)
	if not any:
		box.add_child(_label(Strings.t("ui.no_challenges_yet")))

# ---------- hints ----------
static func hint_tiers(full: String) -> Array:
	var cut := full.find(". ")
	if cut < 0 or cut + 2 >= full.length():
		return [full]
	return [full.substr(0, cut + 1), full]

## Hints are opt-in: the briefing never gives the solution away before the player has tried.
func _reveal_hint() -> void:
	if mission == null:
		return
	var tiers := hint_tiers(str(mission.data.get("hint", "")))
	hint_level = mini(hint_level + 1, tiers.size())
	hint_label.text = Strings.t("ui.hint_d_d_s") % [hint_level, tiers.size(), tiers[hint_level - 1]]
	hint_label.visible = true
	hint_btn.text = Strings.t("ui.show_more_of_the")
	hint_btn.visible = hint_level < tiers.size()

# ---------- planning: dock, actions, undo/redo ----------
func _rebuild_dock() -> void:
	for c in dock_main.get_children():
		dock_main.remove_child(c)
		c.queue_free()
	move_btn = _tool(Strings.t("ui.move"), "move", func(): pending_throw = false; _say(Strings.t("ui.tap_a_floor_cell")); _rebuild_dock(), not pending_throw)
	dock_main.add_child(move_btn)
	wait_btn = _tool(Strings.t("ui.wait"), "wait", func(): _wait_sheet())
	dock_main.add_child(wait_btn)
	noise_btn = null
	if mission != null and mission.noisemakers > 0:
		noise_btn = _tool(Strings.t("ui.noise2"), "noise", func(): _begin_throw(), pending_throw)
		dock_main.add_child(noise_btn)
	more_btn = _tool(Strings.t("ui.more"), "more", func(): _more_sheet())
	dock_main.add_child(more_btn)
	_refresh_dock_ctx()

## The contextual row: only actions that work where the plan leaves the player standing.
func _refresh_dock_ctx() -> void:
	for c in dock_ctx.get_children():
		dock_ctx.remove_child(c)
		c.queue_free()
	if planner == null:
		dock_ctx.visible = false
		return
	for a in planner.available_actions():
		var act: Dictionary = a["action"]
		var b := _tool(str(a["label"]), str(a["icon"]), func(): _add(act))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 52)
		b.name = "Ctx_" + str(a["id"])
		dock_ctx.add_child(b)
	dock_ctx.visible = dock_ctx.get_child_count() > 0

func _wait_sheet() -> void:
	var body := _open_bottom(Strings.t("ui.wait_how_many_ticks"))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	body.add_child(row)
	for n in [1, 2, 3, 5, 10]:
		var ticks: int = n
		var b := _btn("%d" % ticks, func(): _close_bottom(); _add({"type": "wait", "ticks": ticks}), 72)
		b.add_theme_font_size_override("font_size", 20)
		row.add_child(b)

func _more_sheet() -> void:
	var body := _open_bottom(Strings.t("ui.more2"))
	if mission != null and not mission.data.get("intel", {}).get("items", []).is_empty():
		body.add_child(_cbtn(Strings.t("ui.intel2"), "eye", func(): _close_bottom(); brief_tab = "intel"; brief_is_screen = false; _show_page("briefing", Strings.t("ui.briefing")), 0))
	body.add_child(_cbtn(Strings.t("ui.legend"), "help", func(): _close_bottom(); _show_page("legend", Strings.t("ui.legend")), 0))
	body.add_child(_cbtn(Strings.t("ui.how_to_play"), "info", func(): _close_bottom(); _show_page("help", Strings.t("ui.how_to_play")), 0))
	body.add_child(_cbtn(Strings.t("ui.reset_map_view"), "fit", func(): _close_bottom(); board.reset_view(), 0))

func _do_undo() -> void:
	if mode != Mode.PLAN or planner == null:
		return
	if not planner.can_undo():
		_say(Strings.t("ui.nothing_to_undo"))
		return
	planner.undo()
	_say("")
	_refresh_plan()

func _do_redo() -> void:
	if mode != Mode.PLAN or planner == null:
		return
	var err: String = planner.redo()
	_say(err)
	_refresh_plan()

func _investigate() -> void:
	if mode != Mode.PLAN or intel_pick.item_count == 0:
		return
	var err: String = planner.try_reveal(str(intel_pick.get_item_metadata(intel_pick.selected)))
	_say(err if err != "" else Strings.t("ui.intelligence_gathered_scrub_the"))
	_refresh_intel()
	_fill_intel_status()
	_refresh_preview()
	save_mgr.set_draft(mission.id, planner.to_draft())
	_request_save()

func _refresh_intel() -> void:
	if intel_row == null or planner == null:
		return
	intel_row.visible = planner.has_intel()
	if not planner.has_intel():
		return
	intel_label.text = Strings.t("ui.intelligence_points_left_d") % planner.intel_left
	intel_pick.clear()
	for it in planner.intel_items():
		var done: bool = planner.revealed.has(it["id"])
		intel_pick.add_item(Strings.t("ui.intel_item_done", {"label": it["label"]}) if done else Strings.t("ui.intel_item_cost", {"label": it["label"], "cost": it["cost"]}))
		intel_pick.set_item_metadata(intel_pick.item_count - 1, it["id"])

func _begin_throw() -> void:
	pending_throw = true
	_rebuild_dock()
	_say(Strings.t("ui.tap_a_floor_cell2") % mission.throw_range)

func _add(a: Dictionary) -> void:
	if mode != Mode.PLAN or modal_open():
		return
	var err: String = planner.try_append(a)
	_say(err)
	_refresh_plan()

## While a finger is down in the plan phase, show the route a tap would add (or a red cross if it would be refused).
func _on_cell_pressed(cell: Vector2i) -> void:
	if mode != Mode.PLAN or modal_open() or pending_throw:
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
	if mode == Mode.PLAN and not modal_open():
		var kind := "throw" if pending_throw else "move_to"
		var was_throw := pending_throw
		pending_throw = false
		_add({"type": kind, "cell": [cell.x, cell.y]})
		if was_throw:
			_rebuild_dock()

func _remove_selected() -> void:
	if selected_action < 0:
		_say(Strings.t("ui.select_a_step_first"))
		return
	_say(planner.try_remove(selected_action))
	selected_action = -1
	_refresh_plan()
	_refresh_steps()

const ACTION_ICONS := {"move_to": "move", "wait": "wait", "pickup": "key", "acquire": "gem", "disable": "camera", "throw": "noise", "exit": "exit", "reveal": "eye"}

## The action list page: rows are in exactly the order the simulation runs them.
func _refresh_steps() -> void:
	if plan_list == null or planner == null:
		return
	for c in plan_list.get_children():
		plan_list.remove_child(c)
		c.queue_free()
	var starts: Array = planner.action_start_ticks()
	for i in planner.actions.size():
		var a: Dictionary = planner.actions[i]
		var b := Button.new()
		b.theme_type_variation = "CardSel" if i == selected_action else "Card"
		b.custom_minimum_size = Vector2(0, 52)
		b.text = Strings.t("ui.tick_row", {"tick": int(starts[i]), "text": Planner.describe(a)})
		b.icon = Art.icon(ACTION_ICONS.get(str(a.get("type", "")), "move"), 22, Style.CYAN)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx: int = i
		b.pressed.connect(func(): selected_action = idx if selected_action != idx else -1; _refresh_steps())
		plan_list.add_child(b)
	if planner.actions.is_empty():
		var e := _label(Strings.t("ui.no_steps_yet_tap"))
		e.add_theme_color_override("font_color", Style.TEXT_DIM)
		plan_list.add_child(e)
	var proj: Dictionary = planner.projection()
	if proj.get("status", "") == "invalid":
		var bad := _label(Strings.t("ui.this_plan_contains_a"))
		bad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bad.custom_minimum_size = Vector2(100, 0)
		bad.add_theme_color_override("font_color", Style.WARN)
		plan_list.add_child(bad)
	plan_est.text = Strings.t("ui.est_time_d_ticks") % [planner.estimate_ticks(), int(mission.data.get("par_ticks", 0))]

func _refresh_plan() -> void:
	actions_btn.text = Strings.t("ui.actions_d") % planner.actions.size()
	var rt: Dictionary = planner.route()   # the real walk (paths), not straight lines between tapped cells
	board.plan_cells = rt["cells"]
	board.plan_nodes = rt["nodes"]
	board.show_player = true
	undo_btn.disabled = not planner.can_undo()
	redo_btn.disabled = not planner.can_redo()
	clear_btn.disabled = planner.actions.is_empty()
	_refresh_dock_ctx()
	_refresh_preview()
	_update_tutorial()
	_update_route_chip()
	_update_tick_chip()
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
	_update_tick_chip()

# ---------- execution / replay ----------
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
	_seek_guard = true
	seek_slider.max_value = maxi(result["trace"].size() - 1, 1)
	seek_slider.value = 0
	_seek_guard = false
	_refresh_event_marks()
	_show_trace(0)

func _cycle_speed() -> void:
	speed = 4.0 if speed == 2.0 else (1.0 if speed == 4.0 else 2.0)
	speed_btn.text = "%dx" % int(speed)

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
		pause_btn.icon = Art.icon("play" if paused else "pause", 24, Style.AMBER)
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
	run_label.text = Strings.t("ui.tick_d_d") % [i, int(last)]
	_seek_guard = true
	seek_slider.value = i
	_seek_guard = false
	_update_tick_chip()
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

## Which replay filter chip an event belongs to.
static func event_filter_key(type: String) -> String:
	match type:
		"sighted", "investigating": return "sighted"
		"detected", "contact": return "detected"
		"noise": return "noise"
		"camera_disabled": return "camera"
		"key_acquired", "target_acquired", "exited": return "objective"
	return ""

func _refresh_event_marks() -> void:
	if event_marks == null:
		return
	var marks: Array = []
	if not result.is_empty():
		for e in result["events"]:
			var k := event_filter_key(str(e["type"]))
			if k != "" and event_filters.get(k, true):
				marks.append({"tick": int(e["tick"]) + 1, "type": str(e["type"])})
	event_marks.setup(marks, maxi(result.get("trace", []).size() - 1, 1))

# ---------- event log ----------
## Log category of an event (spec A10 filters).
static func log_category(type: String) -> String:
	match type:
		"sighted", "detected", "contact": return "detection"
		"investigating": return "guards"
		"camera_disabled": return "cameras"
		"noise": return "player"
		"key_acquired", "target_acquired", "exited": return "objectives"
	return "player"

const LOG_ICONS := {"sighted": "eye", "detected": "warning", "contact": "warning", "investigating": "eye", "camera_disabled": "camera", "noise": "noise", "key_acquired": "key", "target_acquired": "gem", "exited": "exit"}

func _refresh_event_log() -> void:
	if event_list == null:
		return
	for c in event_list.get_children():
		event_list.remove_child(c)
		c.queue_free()
	for k in ["all", "player", "guards", "cameras", "detection", "objectives"]:
		var chip: Button = log_chip_row.find_child("Log_" + k, true, false)
		if chip != null:
			chip.theme_type_variation = "TabOn" if k == log_filter else "Tab"
	if result.is_empty():
		var l := _label(Strings.t("ui.run_a_plan_to"))
		l.add_theme_color_override("font_color", Style.TEXT_DIM)
		event_list.add_child(l)
		return
	var shown := 0
	for idx in result["events"].size():
		var e: Dictionary = result["events"][idx]
		var cat := log_category(str(e["type"]))
		if log_filter != "all" and cat != log_filter:
			continue
		shown += 1
		var who: String = str(e.get("guard", e.get("camera", "")))
		var txt := PlainText.plain(Strings.t("ui.log_row", {"tick": int(e["tick"]), "what": _event_word(str(e["type"])), "who": who}))
		if e.has("player_pos"):
			txt += "   (%d, %d)" % [e["player_pos"].x, e["player_pos"].y]
		var sev := "!  " if str(e["type"]) in ["detected", "contact"] else ""
		var b := Button.new()
		b.theme_type_variation = "Card"
		b.custom_minimum_size = Vector2(0, 52)
		b.text = sev + txt
		b.icon = Art.icon(LOG_ICONS.get(str(e["type"]), "flag"), 22, Style.RED if sev != "" else Style.CYAN)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var tick: int = int(e["tick"])
		b.pressed.connect(func(): _jump_to_event(tick))
		event_list.add_child(b)
	if shown == 0:
		var l2 := _label(Strings.t("ui.no_events_in_this"))
		l2.add_theme_color_override("font_color", Style.TEXT_DIM)
		event_list.add_child(l2)

## Player-facing word for an event type (catalog key event.<type>; unknown types fall back to the type with spaces).
static func _event_word(type: String) -> String:
	return Strings.t("event." + type) if Strings.has("event." + type) else type.replace("_", " ")

func _jump_to_event(tick: int) -> void:
	if result.is_empty():
		return
	paused = true
	seek(float(tick + 1), false)
	_close_sheet()   # show the board at that moment; the Debrief button brings the report back

# ---------- debrief ----------
func _stat_row(icon: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var ic := TextureRect.new()
	ic.texture = Art.icon(icon, 20, Style.AMBER)
	ic.custom_minimum_size = Vector2(20, 20)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := _label(text)
	l.add_theme_font_size_override("font_size", 14)
	row.add_child(l)
	deb_stats.add_child(row)

func _finish() -> void:
	mode = Mode.RESULT
	_set_mode_ui()
	var d: Dictionary = result["debrief"]
	var ok: bool = result["outcome"] == "success"
	var rating: Dictionary = result["rating"]
	_say("")
	for c in deb_stats.get_children():
		deb_stats.remove_child(c)
		c.queue_free()
	var col := Style.GREEN if ok else Style.RED
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.14)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(Style.R_PANEL)
	sb.set_content_margin_all(12)
	deb_status.add_theme_stylebox_override("panel", sb)
	deb_status_label.add_theme_color_override("font_color", col)
	var challenges_done: Array = []
	if ok:
		deb_status_label.text = Strings.t("ui.mission_complete_d_of") % int(rating["stars"])
		deb_status_sub.text = Strings.t("ui.tick_count_d_par") % [int(result["ticks"]), int(rating["par"])]
		save_mgr.record(mission.id, rating["stars"], result["ticks"])
		var ev: Dictionary = Challenges.evaluate(mission, planner.actions, result)
		for k in ev:
			if ev[k]:
				challenges_done.append(k)
		save_mgr.record_challenges(mission.id, challenges_done)
		save_mgr.clear_draft(mission.id)
		_save_now()   # a result the player just earned is saved immediately, never debounced
		fails_in_row = 0
		_stat_row("wait", Strings.t("ui.time_d_d_ticks") % [int(result["ticks"]), int(rating["par"])])
		_stat_row("eye", Strings.t("ui.seen_s") % (Strings.t("ui.no") if rating["unseen"] else Strings.t("ui.yes")))
		_stat_row("list", Strings.t("ui.actions_d2") % planner.actions.size())
		_stat_row("trophy", Strings.t("ui.challenges_d_d") % [challenges_done.size(), mission.data.get("challenges", []).size()])
		deb_head.text = Strings.t("ui.what_worked")
		var t := ""
		t += Strings.t("ui.1_star_extract_with")
		t += Strings.t("ui.2_stars_never_be") % (Strings.t("ui.earned") if rating["unseen"] else Strings.t("ui.not_earned"))
		t += Strings.t("ui.3_stars_unseen_within") % [int(rating["par"]), Strings.t("ui.earned") if rating["unseen"] and rating["within_par"] else Strings.t("ui.not_earned")]
		for s in d["succeeded"]:
			t += Strings.t("ui.s") % PlainText.plain(s)
		detail.text = t
		deb_suggest.visible = false
	else:
		deb_status_label.text = Strings.t("ui.mission_failed")
		var reason := ""
		for f in d["failed"]:
			reason = PlainText.plain(f)
		deb_status_sub.text = reason if reason != "" else Strings.t("ui.the_plan_ended_before")
		fails_in_row += 1
		_stat_row("wait", Strings.t("ui.failed_at_tick_d") % int(result["ticks"]))
		deb_head.text = Strings.t("ui.what_happened")
		var t2 := ""
		if d["first_mistake"] != "":
			t2 += Strings.t("ui.trigger_s") % PlainText.plain(d["first_mistake"])
		if not d["timeline"].is_empty():
			t2 += Strings.t("ui.timeline2") + "\n  " + "\n  ".join(d["timeline"].map(func(x): return PlainText.plain(str(x)))) + "\n"
		for s2 in d["succeeded"]:
			t2 += Strings.t("ui.s") % PlainText.plain(s2)
		if fails_in_row >= 2 and str(mission.data.get("hint", "")) != "":
			t2 += Strings.t("ui.stuck_open_the_briefing")
		detail.text = t2
		deb_suggest.visible = d["suggestion"] != ""
		deb_suggest_label.text = PlainText.plain(str(d["suggestion"]))
	# map snapshot at the decisive event
	var snap_i: int = result["trace"].size() - 1
	for e in result["events"]:
		if (not ok and (e["type"] == "detected" or e["type"] == "contact")) or (ok and e["type"] == "exited"):
			snap_i = mini(int(e["tick"]) + 1, result["trace"].size() - 1)
	deb_map.set_mission(mission)
	deb_map.view = result["trace"][snap_i]
	deb_map.show_player = true
	deb_map.alert_cells = _alert_cells_at(snap_i)
	deb_map.animate = false
	deb_map.queue_redraw()
	_refresh_event_log()
	# buttons
	for b in deb_btns.get_children():
		deb_btns.remove_child(b)
		if b != next_btn:   # next_btn is reused between debriefs; the others are rebuilt every time
			b.queue_free()
	next_btn.visible = ok and MISSIONS.find(mission.id) < MISSIONS.size() - 1
	var replay_b := _cbtn(Strings.t("ui.replay"), "replay", func(): _close_sheet(); _replay(), 0)
	replay_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if ok:
		deb_btns.add_child(replay_b)
		deb_btns.add_child(next_btn)
		next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var edit_b := _cbtn(Strings.t("ui.edit_plan"), "undo", func(): _close_sheet(); _edit_plan(), 0)
		edit_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var retry_b := _cbtn(Strings.t("ui.retry2"), "replay", func(): _close_sheet(); _edit_plan(); planner.clear(); _refresh_plan(), 0, true)
		retry_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deb_btns.add_child(edit_b)
		deb_btns.add_child(retry_b)
		deb_btns.add_child(replay_b)
	play("success" if ok else "fail")
	if not ok:
		_vibrate(70)
	_show_page("debrief", Strings.t("ui.debrief"))

func _replay() -> void:
	_execute()

func _next_mission() -> void:
	var i := MISSIONS.find(mission.id)
	if i >= 0 and i + 1 < MISSIONS.size():
		load_mission(MISSIONS[i + 1])
	else:
		show_menu("")
