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

const MISSIONS := ["m1_gallery", "m1b_archive", "m2_back_office", "m4_loading_dock", "m3_vault", "m5_penthouse", "m6_server_farm"]
const PREVIEW_MAX := 90
const BTN_H := 80          # touch target height (logical px at 1280x720, roughly 8 mm on a typical phone)
const FONT := 26
const TOP_H := 88
const BOTTOM_PLAN := 208
const BOTTOM_OTHER := 120
# Explicit palette (the accessibility suite measures contrast from these exact values).
const C_BG := Color("14161c")
const C_PANEL := Color("1b1d24")
const C_BTN := Color("2c313c")
const C_BTN_HOVER := Color("3a4150")
const C_BTN_DISABLED := Color("23262e")
const C_TEXT := Color("e8eaf0")
const C_TEXT_DIM := Color("b8c4d6")
const C_TEXT_DISABLED := Color("a3adbf")
const C_GOOD := Color("7CFC9A")
const C_BAD := Color("ff8a8a")
const C_BANNER := Color("7a1f1f")
const C_ACCENT := Color("1f6f46")         # primary action (EXECUTE)
const C_ACCENT_HOVER := Color("175a39")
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
var menu_list: VBoxContainer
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
# sheets
var sheet_layer: Control
var sheet: PanelContainer
var sheet_title: Label
var pages: Dictionary = {}
var briefing: RichTextLabel
var route_chip: Label   # live projection of the plan so far, in the top band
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
			toast.visible = false)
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
	show_menu(load_state)
	_update_save_ui()

# ---------- theme & helpers ----------
func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", C_TEXT)
	t.set_color("font_pressed_color", "Button", C_TEXT)
	t.set_color("font_focus_color", "Button", C_TEXT)
	t.set_color("font_disabled_color", "Button", C_TEXT_DISABLED)
	t.set_color("font_color", "CheckBox", C_TEXT)
	t.set_color("font_color", "OptionButton", C_TEXT)
	t.set_color("default_color", "RichTextLabel", C_TEXT)
	t.set_color("font_color", "ItemList", C_TEXT)
	t.set_color("font_selected_color", "ItemList", C_TEXT)
	for state in [["normal", C_BTN], ["hover", C_BTN_HOVER], ["pressed", C_BTN_HOVER], ["focus", C_BTN], ["disabled", C_BTN_DISABLED]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = state[1]
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		t.set_stylebox(state[0], "Button", sb)
		t.set_stylebox(state[0], "OptionButton", sb)
	var circle := Image.create(56, 56, false, Image.FORMAT_RGBA8)   # big slider grabber you can actually hit with a thumb
	for y in 56:
		for x in 56:
			var d := Vector2(x - 27.5, y - 27.5).length()
			circle.set_pixel(x, y, Color("5ad1ff") if d < 26 else Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(circle)
	t.set_icon("grabber", "HSlider", tex)
	t.set_icon("grabber_highlight", "HSlider", tex)
	t.set_icon("grabber_disabled", "HSlider", tex)
	var track := StyleBoxFlat.new()
	track.bg_color = Color("3a3f4b")
	track.content_margin_top = 8
	track.content_margin_bottom = 8
	t.set_stylebox("slider", "HSlider", track)
	var panel := StyleBoxFlat.new()   # opaque: sheets must fully cover the board behind them
	panel.bg_color = C_PANEL
	panel.set_corner_radius_all(14)
	panel.set_content_margin_all(18)
	t.set_stylebox("panel", "PanelContainer", panel)
	return t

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
	return b

func _say(t: String) -> void:
	if t == "" and coach_text != "":   # clearing a message must not wipe the tutorial line
		t = coach_text
	message.text = t
	_place_toast()
	toast.visible = t != ""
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
	menu = MarginContainer.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		menu.add_theme_constant_override("margin_" + side, 28)
	parent.add_child(menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	menu.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(_label("PERFECT HEIST", 44))
	var tagline := _label("Every move is planned. Nothing goes as planned.")
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # wraps instead of widening the header on narrow screens
	tagline.custom_minimum_size = Vector2(120, 0)
	titles.add_child(tagline)
	save_status = _label("")
	save_status.add_theme_color_override("font_color", C_TEXT_DIM)
	titles.add_child(save_status)
	stars_summary = _label("")
	titles.add_child(stars_summary)
	var help_btn := _btn("How to play", func(): _show_page("help", "How to play"), 220)
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(help_btn)
	var settings_btn := _btn("Settings", func(): _show_page("settings", "Settings"), 170)
	settings_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(settings_btn)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	menu_list = VBoxContainer.new()
	menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_list.add_theme_constant_override("separation", 12)
	scroll.add_child(menu_list)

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
	back_btn = _btn("<", func(): _go_back(), 84)
	top_bar.add_child(back_btn)
	title_label = _label("")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.clip_text = true   # a long mission title ellipsizes instead of pushing the buttons off-screen
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.custom_minimum_size = Vector2(60, 0)
	top_bar.add_child(title_label)
	route_chip = _label("")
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
	brief_btn = _btn("Brief", func(): _show_page("briefing", "Briefing"), 120)
	top_bar.add_child(brief_btn)
	steps_btn = _btn("Steps", func(): _refresh_steps(); _show_page("steps", "Your plan"), 150)
	top_bar.add_child(steps_btn)
	exec_btn = _btn("EXECUTE", _execute, 200)
	exec_btn.name = "ExecuteButton"
	for state in [["normal", C_ACCENT], ["hover", C_ACCENT_HOVER], ["pressed", C_ACCENT_HOVER], ["focus", C_ACCENT]]:   # the one primary action stands out
		var asb := StyleBoxFlat.new()
		asb.bg_color = state[1]
		asb.set_corner_radius_all(12)
		asb.content_margin_left = 16
		asb.content_margin_right = 16
		asb.content_margin_top = 8
		asb.content_margin_bottom = 8
		exec_btn.add_theme_stylebox_override(state[0], asb)
	top_bar.add_child(exec_btn)
	edit_btn = _btn("Edit plan", _edit_plan, 190)
	top_bar.add_child(edit_btn)
	result_btn = _btn("Result", func(): _show_page("result", "Debrief"), 150)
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
	scrub.add_child(_label("Study patrols  step"))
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
	tick_label.custom_minimum_size = Vector2(56, 0)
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
	rb.add_child(_btn("Pause / Play", func(): paused = not paused, 200))
	rb.add_child(_btn("< Back", _step_back, 110))
	rb.add_child(_btn("Step >", _step_once, 110))
	rb.add_child(_btn("1x", func(): speed = 1.0, 76))
	rb.add_child(_btn("4x", func(): speed = 4.0, 76))
	rb.add_child(_btn("Skip", func(): _skip_to_end(), 100))
	run_label = _label("")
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
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sheet.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	sheet_title = _label("", 32)
	sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sheet_title)
	head.add_child(_btn("Close", _close_sheet, 150))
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
	pg["foot"].add_child(_btn("Start planning", _close_sheet))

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
	pg["foot"].add_child(_btn("Investigate", func(): _investigate(); _refresh_intel()))

	# result: debrief + moments scroll, the action row is pinned
	pg = _page(body, "result")
	detail = RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.fit_content = true
	detail.scroll_active = false
	detail.custom_minimum_size = Vector2(0, 120)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg["content"].add_child(detail)
	pg["content"].add_child(_label("Key moments (tap to watch):"))
	event_list = ItemList.new()
	event_list.custom_minimum_size = Vector2(0, 130)
	event_list.item_selected.connect(_jump_to_event)
	pg["content"].add_child(event_list)
	var rr := HBoxContainer.new()
	pg["foot"].add_child(rr)
	rr.add_child(_btn("Edit plan", func(): _close_sheet(); _edit_plan(), 170))
	rr.add_child(_btn("Replay", func(): _close_sheet(); _execute(), 140))
	next_btn = _btn("Next mission", func(): _close_sheet(); _next_mission(), 220)
	rr.add_child(next_btn)
	rr.add_child(_btn("Missions", func(): _close_sheet(); show_menu(""), 160))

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
	sheet_title.text = title
	sheet_layer.visible = true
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

func show_menu(load_state := "") -> void:
	_persist()
	mode = Mode.MENU
	_close_sheet()
	menu.visible = true
	game.visible = false
	for c in menu_list.get_children():
		menu_list.remove_child(c)   # detach now so fresh buttons keep their names
		c.queue_free()
	var total_stars := 0
	for sid in MISSIONS:
		total_stars += save_mgr.stars(sid)
	stars_summary.text = "Stars: %d / %d" % [total_stars, 3 * MISSIONS.size()]
	for i in MISSIONS.size():
		var id: String = MISSIONS[i]
		var m = Mission.load_file("res://missions/%s.json" % id)
		if m == null:   # damaged / invalid mission content: show it as unavailable instead of crashing the whole menu
			var bad := _btn("%d.  (mission unavailable: %s)" % [i + 1, Mission.last_errors[0]["message"] if not Mission.last_errors.is_empty() else "invalid"], func(): pass)
			bad.disabled = true
			bad.custom_minimum_size = Vector2(0, 108)
			bad.name = "Mission_" + id
			menu_list.add_child(bad)
			continue
		var unlocked: bool = save_mgr.is_unlocked(MISSIONS, id)
		var best: int = save_mgr.best_ticks(id)
		var draft: Dictionary = save_mgr.get_draft(id)
		var has_draft: bool = not draft.is_empty() and not draft.get("actions", []).is_empty()
		var t := "%d.  %s" % [i + 1, m.data["name"]]
		if unlocked:
			t += "\n%s" % star_text(save_mgr.stars(id))
			if best > 0:
				t += "    best %d steps" % best
			if has_draft:
				t += "    (plan in progress)"
			t += "\n" + str(m.data.get("learning_outcome", ""))
		else:
			t += "\nLocked: clear the previous mission first"
		var b := _btn(t, func(): load_mission(id))
		b.custom_minimum_size = Vector2(0, 132 if unlocked else 108)
		b.clip_text = true   # a long outcome ellipsizes instead of widening the card
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.disabled = not unlocked
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.name = "Mission_" + id
		menu_list.add_child(b)
	if load_state == "backup":
		menu_list.add_child(_label("Your progress was restored from the backup save."))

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
		return
	coach_text = st["text"]
	message.text = coach_text
	_place_toast()
	toast.visible = true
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

func play(sound_name: String) -> void:
	if sound_name == "" or not bool(save_mgr.data["settings"]["sound"]) or not sounds.has(sound_name):
		return
	sfx_log.append(sound_name)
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
	var f := title_label.get_theme_default_font()
	return f.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_label.get_theme_default_font_size()).x if f != null else 200.0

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
	board.set_mission(mission)   # also resets zoom/pan
	board.threshold = mission.suspicion_threshold
	title_label.text = "%d. %s" % [MISSIONS.find(id) + 1, mission.data["name"]]
	var par := int(mission.data.get("par_ticks", 0))
	briefing.text = "[font_size=30][b]%s[/b][/font_size]\n%s\n\n[b]You will learn:[/b] %s\n\n[b]1 star[/b] extract with the target\n[b]2 stars[/b] never be seen\n[b]3 stars[/b] unseen in %d steps or fewer\n\n[i]Drag the slider to watch patrols, tap the map to route, use the toolbar for actions, then EXECUTE. Pinch (or scroll wheel) to zoom the map for precise taps; drag to pan.[/i]" % [
		mission.data["name"], mission.data["briefing"], mission.data.get("learning_outcome", ""), par]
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
	toolbar.add_child(_btn("Wait 1", func(): _add({"type": "wait", "ticks": 1}), 140))
	toolbar.add_child(_btn("Wait 3", func(): _add({"type": "wait", "ticks": 3}), 140))
	toolbar.add_child(_btn("Take target", func(): _add({"type": "acquire"}), 200))
	toolbar.add_child(_btn("Keycard", func(): _add({"type": "pickup"}), 160))
	for cd in mission.data.get("cameras", []):
		var cid: String = cd["id"]
		toolbar.add_child(_btn("Disable cam %s" % cid, func(): _add({"type": "disable", "camera": cid}), 260))
	if mission.noisemakers > 0:
		toolbar.add_child(_btn("Throw noise", _begin_throw, 210))
	if not mission.data.get("intel", {}).get("items", []).is_empty():
		toolbar.add_child(_btn("Intel", func(): _show_page("intel", "Intelligence"), 140))
	toolbar.add_child(_btn("Exit", func(): _add({"type": "exit"}), 120))
	toolbar.add_child(_btn("Undo", func(): planner.undo(); _say(""); _refresh_plan(), 130))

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
	var cells: Array = [mission.grid.entry]
	for a in planner.actions:
		if a["type"] == "move_to":
			cells.append(Vector2i(a["cell"][0], a["cell"][1]))
	board.plan_cells = cells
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
	run_label.text = "step %d / %d" % [i, int(last)]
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
	var t := "[font_size=32][b]%s[/b][/font_size] in %d steps\n" % ["Success" if ok else "Failure", result["ticks"]]
	if ok:
		t += "[font_size=36]%s[/font_size]\n" % star_text(rating["stars"])
		t += "%s Extracted with the target\n%s Never seen\n%s Unseen within par (%d steps)\n" % [
			"[OK]", "[OK]" if rating["unseen"] else "[--]", "[OK]" if rating["unseen"] and rating["within_par"] else "[--]", rating["par"]]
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
	play("success" if ok else "fail")   # one closing sound: the detection sting already played during the run
	_show_page("result", "Debrief")

func _next_mission() -> void:
	var i := MISSIONS.find(mission.id)
	if i >= 0 and i + 1 < MISSIONS.size():
		load_mission(MISSIONS[i + 1])
