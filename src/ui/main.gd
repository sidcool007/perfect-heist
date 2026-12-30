## Main screen: campaign -> plan -> watch execution -> debrief/stars. State changes go through Planner/Executor/SaveManager.
extends Control

const Mission = preload("res://src/sim/mission.gd")
const Planner = preload("res://src/app/planner.gd")
const Preview = preload("res://src/app/preview.gd")
const SaveManager = preload("res://src/app/save_manager.gd")
const Sfx = preload("res://src/app/sfx.gd")
const Board = preload("res://src/ui/board.gd")

const MISSIONS := ["m1_gallery", "m2_back_office", "m3_vault", "m4_loading_dock"]
const PREVIEW_MAX := 90
const BTN_H := 56   # touch-friendly minimum height

enum Mode { MENU, PLAN, RUN, RESULT }

var save_path := "user://perfect_heist_save.json"   # tests override before add_child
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

var menu: Control
var menu_list: VBoxContainer
var game: Control
var mission_pick_title: Label
var briefing: RichTextLabel
var tick_slider: HSlider
var tick_label: Label
var plan_list: ItemList
var message: Label
var detail: RichTextLabel
var event_list: ItemList
var plan_box: Control
var run_box: Control
var result_box: Control
var cam_pick: OptionButton
var intel_row: Control
var intel_label: Label
var intel_pick: OptionButton
var next_btn: Button
var scale_slider: HSlider
var sound_check: CheckBox
var speed_pick: OptionButton

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	save_mgr = SaveManager.new(save_path)
	var load_state: String = save_mgr.load_data()
	sounds = Sfx.bank()
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	_build_menu()
	_build_game()
	_apply_settings()
	show_menu(load_state)

# ---------- construction ----------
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

func _build_menu() -> void:
	menu = MarginContainer.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		menu.add_theme_constant_override("margin_" + side, 40)
	add_child(menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	menu.add_child(v)
	v.add_child(_label("PERFECT HEIST", 44))
	v.add_child(_label("Every move is planned. Nothing goes as planned."))
	menu_list = VBoxContainer.new()
	menu_list.add_theme_constant_override("separation", 8)
	v.add_child(menu_list)
	v.add_child(HSeparator.new())
	var st := HBoxContainer.new()
	st.add_theme_constant_override("separation", 14)
	v.add_child(st)
	st.add_child(_label("Interface size"))
	scale_slider = HSlider.new()
	scale_slider.min_value = 0.8
	scale_slider.max_value = 1.5
	scale_slider.step = 0.05
	scale_slider.custom_minimum_size = Vector2(200, BTN_H)
	scale_slider.value_changed.connect(func(_x): _store_settings())
	st.add_child(scale_slider)
	sound_check = CheckBox.new()
	sound_check.text = "Sound"
	sound_check.toggled.connect(func(_x): _store_settings())
	st.add_child(sound_check)
	st.add_child(_label("Playback"))
	speed_pick = OptionButton.new()
	speed_pick.add_item("Slow", 0)
	speed_pick.add_item("Normal", 1)
	speed_pick.add_item("Fast", 2)
	speed_pick.custom_minimum_size = Vector2(0, BTN_H)
	speed_pick.item_selected.connect(func(_i): _store_settings())
	st.add_child(speed_pick)
	st.add_child(_btn("Reset progress", func(): save_mgr.reset_progress(); save_mgr.save(); show_menu("")))

func _build_game() -> void:
	game = HBoxContainer.new()
	game.set_anchors_preset(Control.PRESET_FULL_RECT)
	game.add_theme_constant_override("separation", 8)
	add_child(game)
	board = Board.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size = Vector2(560, 360)
	board.cell_clicked.connect(_on_cell_clicked)
	game.add_child(board)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(450, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	game.add_child(scroll)
	var side := VBoxContainer.new()   # scrolls vertically so nothing is unreachable on short screens
	side.custom_minimum_size = Vector2(430, 0)
	side.add_theme_constant_override("separation", 6)
	scroll.add_child(side)

	var top := HBoxContainer.new()
	side.add_child(top)
	top.add_child(_btn("< Missions", func(): show_menu("")))
	mission_pick_title = _label("")
	top.add_child(mission_pick_title)
	briefing = RichTextLabel.new()
	briefing.fit_content = true
	briefing.bbcode_enabled = true
	briefing.add_theme_font_size_override("normal_font_size", 15)
	briefing.add_theme_font_size_override("bold_font_size", 15)
	side.add_child(briefing)

	plan_box = VBoxContainer.new()
	side.add_child(plan_box)
	var scrub := HBoxContainer.new()
	plan_box.add_child(scrub)
	scrub.add_child(_label("Study patrols: tick"))
	tick_slider = HSlider.new()
	tick_slider.min_value = 0
	tick_slider.max_value = PREVIEW_MAX
	tick_slider.step = 1
	tick_slider.custom_minimum_size = Vector2(0, BTN_H * 0.7)
	tick_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tick_slider.value_changed.connect(func(_v): _refresh_preview())
	scrub.add_child(tick_slider)
	tick_label = _label("0")
	scrub.add_child(tick_label)
	intel_row = HBoxContainer.new()
	plan_box.add_child(intel_row)
	intel_label = _label("")
	intel_row.add_child(intel_label)
	intel_pick = OptionButton.new()
	intel_pick.custom_minimum_size = Vector2(0, BTN_H)
	intel_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intel_row.add_child(intel_pick)
	intel_row.add_child(_btn("Investigate", _investigate))
	var row1 := HBoxContainer.new()
	plan_box.add_child(row1)
	row1.add_child(_btn("Wait 1", func(): _add({"type": "wait", "ticks": 1})))
	row1.add_child(_btn("Wait 3", func(): _add({"type": "wait", "ticks": 3})))
	row1.add_child(_btn("Take target", func(): _add({"type": "acquire"})))
	row1.add_child(_btn("Keycard", func(): _add({"type": "pickup"})))
	var row2 := HBoxContainer.new()
	plan_box.add_child(row2)
	cam_pick = OptionButton.new()
	cam_pick.custom_minimum_size = Vector2(0, BTN_H)
	row2.add_child(cam_pick)
	row2.add_child(_btn("Disable cam", _add_disable))
	row2.add_child(_btn("Throw noise", _begin_throw))
	row2.add_child(_btn("Exit", func(): _add({"type": "exit"})))
	var row3 := HBoxContainer.new()
	plan_box.add_child(row3)
	row3.add_child(_btn("Undo", func(): planner.undo(); message.text = ""; _refresh_plan()))
	row3.add_child(_btn("Clear", func(): planner.clear(); message.text = ""; _refresh_plan()))
	var go := _btn("EXECUTE PLAN", _execute)
	go.name = "ExecuteButton"
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row3.add_child(go)
	plan_list = ItemList.new()
	plan_list.custom_minimum_size = Vector2(0, 130)
	plan_box.add_child(plan_list)

	run_box = HBoxContainer.new()
	side.add_child(run_box)
	run_box.add_child(_btn("Pause/Play", func(): paused = not paused))
	run_box.add_child(_btn("Step", _step_once))
	run_box.add_child(_btn("1x", func(): speed = 1.0))
	run_box.add_child(_btn("4x", func(): speed = 4.0))

	result_box = VBoxContainer.new()
	side.add_child(result_box)
	var rr := HBoxContainer.new()
	result_box.add_child(rr)
	rr.add_child(_btn("Edit plan", _edit_plan))
	rr.add_child(_btn("Replay", _execute))
	next_btn = _btn("Next mission", _next_mission)
	rr.add_child(next_btn)
	result_box.add_child(_label("Key moments (tap to jump):"))
	event_list = ItemList.new()
	event_list.custom_minimum_size = Vector2(0, 90)
	event_list.item_selected.connect(_jump_to_event)
	result_box.add_child(event_list)

	var msg := _label("")
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(msg)
	message = msg   # in-game message line (the menu keeps its own via _menu_message)
	detail = RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.fit_content = true
	detail.custom_minimum_size = Vector2(0, 60)
	side.add_child(detail)

# Plain ASCII on purpose: the bundled font has no star/check glyphs and phones' fallback fonts vary.
static func star_text(n: int) -> String:
	return "[*]".repeat(n) + "[ ]".repeat(3 - n)

# ---------- menu ----------
func show_menu(load_state := "") -> void:
	mode = Mode.MENU
	menu.visible = true
	game.visible = false
	for c in menu_list.get_children():
		menu_list.remove_child(c)   # detach now so fresh buttons keep their names
		c.queue_free()
	for i in MISSIONS.size():
		var id: String = MISSIONS[i]
		var m = Mission.load_file("res://missions/%s.json" % id)
		var unlocked: bool = save_mgr.is_unlocked(MISSIONS, id)
		var st: int = save_mgr.stars(id)
		var stars_txt := star_text(st)
		var best: int = save_mgr.best_ticks(id)
		var t := "%d. %s    %s" % [i + 1, m.data["name"], stars_txt] if unlocked else "%d. %s    (locked: finish the previous mission)" % [i + 1, m.data["name"]]
		if unlocked and best > 0:
			t += "    best %d ticks" % best
		var b := _btn(t, func(): load_mission(id))
		b.disabled = not unlocked
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.name = "Mission_" + id
		menu_list.add_child(b)
	if load_state == "backup":
		_menu_note("Progress file was damaged; restored from backup.")
	elif load_state == "fresh":
		_menu_note("")

func _menu_note(t: String) -> void:
	if t != "":
		menu_list.add_child(_label(t))

func _store_settings() -> void:
	var s: Dictionary = save_mgr.data["settings"]
	s["ui_scale"] = scale_slider.value
	s["sound"] = sound_check.button_pressed
	s["speed"] = [1.0, 2.0, 4.0][speed_pick.selected]
	save_mgr.save()
	_apply_settings()

func _apply_settings() -> void:
	var s: Dictionary = save_mgr.data["settings"]
	scale_slider.set_value_no_signal(float(s["ui_scale"]))
	sound_check.set_pressed_no_signal(bool(s["sound"]))
	speed_pick.select([1.0, 2.0, 4.0].find(float(s["speed"])) if [1.0, 2.0, 4.0].has(float(s["speed"])) else 1)
	speed = float(s["speed"])
	var w := get_window()
	if w != null:
		w.content_scale_factor = float(s["ui_scale"])

func play(name: String) -> void:
	if name == "" or not bool(save_mgr.data["settings"]["sound"]) or not sounds.has(name):
		return
	sfx_player.stream = sounds[name]
	sfx_player.play()

# ---------- mission flow ----------
func load_mission(id: String) -> void:
	mission = Mission.load_file("res://missions/%s.json" % id)
	planner = Planner.new(mission)
	menu.visible = false
	game.visible = true
	board.set_mission(mission)
	board.threshold = mission.suspicion_threshold
	mission_pick_title.text = "  Mission %d" % (MISSIONS.find(id) + 1)
	var par := int(mission.data.get("par_ticks", 0))
	briefing.text = "[b]%s[/b]\n%s\n[color=#9aa]%s[/color]\n[b]1 star[/b] extract with the target   [b]2 stars[/b] never be seen   [b]3 stars[/b] unseen in %d ticks or fewer" % [
		mission.data["name"], mission.data["briefing"], mission.data.get("hint", ""), par]
	cam_pick.clear()
	for cd in mission.data.get("cameras", []):
		cam_pick.add_item(cd["id"])
	cam_pick.visible = cam_pick.item_count > 0
	_edit_plan()

func _edit_plan() -> void:
	mode = Mode.PLAN
	result = {}
	pending_throw = false
	plan_box.visible = true
	run_box.visible = false
	result_box.visible = false
	detail.text = ""
	message.text = "Plan phase. Drag the slider to study patrols, then tap the map to route."
	tick_slider.value = 0
	_refresh_intel()
	_refresh_plan()

func _refresh_intel() -> void:
	intel_row.visible = planner.has_intel()
	if not planner.has_intel():
		return
	intel_label.text = "Intel %d:" % planner.intel_left
	intel_pick.clear()
	for it in planner.intel_items():
		var tag := " (done)" if planner.revealed.has(it["id"]) else " (%d pt)" % it["cost"]
		intel_pick.add_item(it["label"] + tag)
		intel_pick.set_item_metadata(intel_pick.item_count - 1, it["id"])

func _investigate() -> void:
	if mode != Mode.PLAN or intel_pick.item_count == 0:
		return
	var err: String = planner.try_reveal(str(intel_pick.get_item_metadata(intel_pick.selected)))
	message.text = err if err != "" else "Intelligence gathered. Scrub the slider to see it."
	_refresh_intel()
	_refresh_preview()

func _begin_throw() -> void:
	if mission.noisemakers <= 0:
		message.text = "This mission gives you no noisemaker."
		return
	pending_throw = true
	message.text = "Tap a floor cell within %d tiles of where you will be standing." % mission.throw_range

func _add(a: Dictionary) -> void:
	if mode != Mode.PLAN:
		return
	var err: String = planner.try_append(a)
	message.text = err
	_refresh_plan()

func _add_disable() -> void:
	if cam_pick.item_count > 0:
		_add({"type": "disable", "camera": cam_pick.get_item_text(cam_pick.selected)})
	else:
		message.text = "There are no cameras in this mission."

func _on_cell_clicked(cell: Vector2i) -> void:
	if mode == Mode.PLAN:
		var kind := "throw" if pending_throw else "move_to"
		pending_throw = false
		_add({"type": kind, "cell": [cell.x, cell.y]})

func _refresh_plan() -> void:
	plan_list.clear()
	for i in planner.actions.size():
		plan_list.add_item("%d. %s" % [i + 1, Planner.describe(planner.actions[i])])
	if plan_list.item_count > 0:
		plan_list.ensure_current_is_visible()
		plan_list.select(plan_list.item_count - 1)
		plan_list.ensure_current_is_visible()
	var cells: Array = [mission.grid.entry]
	for a in planner.actions:
		if a["type"] == "move_to":
			cells.append(Vector2i(a["cell"][0], a["cell"][1]))
	board.plan_cells = cells
	board.show_player = true
	_refresh_preview()
	var hint: String = planner.completion_hint()
	if message.text == "" and hint != "":
		message.text = "To finish: " + hint
	elif message.text == "" and hint == "":
		message.text = "Plan is complete. Press EXECUTE PLAN."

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
		message.text = planner.completion_hint() if planner != null else ""
		return
	result = planner.run()
	if not result["valid"]:
		message.text = "\n".join(result["errors"])
		return
	mode = Mode.RUN
	plan_box.visible = false
	result_box.visible = false
	run_box.visible = true
	run_tick = 0.0
	next_event = 0
	paused = false
	detail.text = ""
	message.text = "Executing..."
	_show_trace(0)

func _step_once() -> void:
	if mode == Mode.RUN:
		paused = true
		_advance_to(minf(run_tick + 1.0, float(result["trace"].size() - 1)))

func _process(delta: float) -> void:
	if mode == Mode.RUN and not paused:
		_advance_to(run_tick + delta * speed * 4.0)

func _advance_to(t: float) -> void:
	run_tick = minf(t, float(result["trace"].size() - 1))
	var i := int(run_tick)
	_show_trace(i)
	# Sound is driven by already-resolved events as playback reaches them (event tick t is visible at trace index t+1).
	while next_event < result["events"].size() and int(result["events"][next_event]["tick"]) + 1 <= i:
		play(Sfx.sound_for(result["events"][next_event]["type"]))
		next_event += 1
	if i >= result["trace"].size() - 1 and mode == Mode.RUN:
		_finish()

func _show_trace(i: int) -> void:
	board.view = result["trace"][i]
	board.show_player = true
	board.queue_redraw()

func _jump_to_event(idx: int) -> void:
	if result.is_empty():
		return
	var tick: int = event_list.get_item_metadata(idx)
	paused = true
	run_tick = float(mini(tick + 1, result["trace"].size() - 1))
	_show_trace(int(run_tick))

func _finish() -> void:
	mode = Mode.RESULT
	run_box.visible = false
	result_box.visible = true
	var d: Dictionary = result["debrief"]
	var ok: bool = result["outcome"] == "success"
	var rating: Dictionary = result["rating"]
	message.text = "MISSION SUCCESS" if ok else "MISSION FAILED"
	var t := "[b]%s[/b] in %d ticks\n" % ["Success" if ok else "Failure", result["ticks"]]
	if ok:
		t += "[font_size=28]%s[/font_size]\n" % star_text(rating["stars"])
		t += "%s Extracted with the target\n%s Never seen\n%s Unseen within par (%d ticks)\n" % [
			"[OK]", "[OK]" if rating["unseen"] else "[--]", "[OK]" if rating["unseen"] and rating["within_par"] else "[--]", rating["par"]]
		save_mgr.record(mission.id, rating["stars"], result["ticks"])
		save_mgr.save()
	for s in d["succeeded"]:
		t += "[color=#7CFC9A]+ %s[/color]\n" % s
	for f in d["failed"]:
		t += "[color=#ff6b6b]- %s[/color]\n" % f
	if d["first_mistake"] != "":
		t += "[b]First critical mistake:[/b] %s\n" % d["first_mistake"]
	if not d["timeline"].is_empty():
		t += "[b]Detection timeline:[/b]\n  " + "\n  ".join(d["timeline"]) + "\n"
	if d["suggestion"] != "":
		t += "[i]%s[/i]" % d["suggestion"]
	detail.text = t
	event_list.clear()
	for e in result["events"]:
		if Sfx.sound_for(e["type"]) != "":
			event_list.add_item("tick %d: %s %s" % [e["tick"], e["type"], e.get("guard", e.get("camera", ""))])
			event_list.set_item_metadata(event_list.item_count - 1, int(e["tick"]))
	next_btn.visible = ok and MISSIONS.find(mission.id) < MISSIONS.size() - 1
	play("success" if ok else "detected")

func _next_mission() -> void:
	var i := MISSIONS.find(mission.id)
	if i >= 0 and i + 1 < MISSIONS.size():
		load_mission(MISSIONS[i + 1])
