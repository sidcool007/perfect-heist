## CampaignScreen: chapter list (spec A4) and vertical mission list (spec A5). Everything shown is derived from the save data
## and the real mission files: no placeholder missions, no fabricated progress.
extends Control
const Strings = preload("res://src/app/strings.gd")
const Style = preload("res://src/ui/style.gd")
const Art = preload("res://src/ui/art.gd")
const MapThumb = preload("res://src/ui/map_thumb.gd")

signal back_pressed
signal chapter_opened(n: int)
signal mission_opened(id: String)

var title_label: Label
var stars_label: Label
var back_btn: Button
var list: VBoxContainer          # the mission cards (tests and the main screen use this)
var chapters_box: VBoxContainer
var scroll_chapters: ScrollContainer
var scroll_missions: ScrollContainer
var note: Label
var view := "chapters"           # "chapters" | "missions"

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Style.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	back_btn = Button.new()
	back_btn.name = "CampaignBack"
	back_btn.icon = Art.icon("back", 24, Style.TEXT)
	back_btn.theme_type_variation = "Ghost"
	back_btn.tooltip_text = Strings.t("ui.back")
	back_btn.custom_minimum_size = Vector2(48, 48)
	back_btn.pressed.connect(func(): back_pressed.emit())
	Style.press_fx(back_btn)
	head.add_child(back_btn)
	title_label = Label.new()
	Style.display(title_label, 21)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.clip_text = true
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title_label)
	var st := TextureRect.new()
	st.texture = Art.icon("star_fill", 20, Style.AMBER)
	st.custom_minimum_size = Vector2(20, 20)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(st)
	stars_label = Label.new()
	Style.display(stars_label, 16, Style.AMBER)
	head.add_child(stars_label)
	scroll_chapters = ScrollContainer.new()
	scroll_chapters.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_chapters.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED   # never scroll sideways (spec A1.5)
	v.add_child(scroll_chapters)
	chapters_box = VBoxContainer.new()
	chapters_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapters_box.add_theme_constant_override("separation", 10)
	scroll_chapters.add_child(chapters_box)
	scroll_missions = ScrollContainer.new()
	scroll_missions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_missions.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_missions.visible = false
	v.add_child(scroll_missions)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll_missions.add_child(list)
	note = Label.new()
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Style.TEXT_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)

func set_summary(stars: int, total: int, extra: String) -> void:
	stars_label.text = "%d / %d" % [stars, total]
	note.text = extra

func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)   # detach now so fresh cards keep their names
		c.queue_free()

func _stars_text(n: int, total: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := TextureRect.new()
	ic.texture = Art.icon("star_fill", 16, Style.AMBER)
	ic.custom_minimum_size = Vector2(16, 16)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var l := Label.new()
	l.text = "%d / %d" % [n, total]
	l.add_theme_font_size_override("font_size", 14)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return row

func _thumb(m, w: float, h: float, dim: bool) -> Control:
	var t := MapThumb.new()
	t.custom_minimum_size = Vector2(w, h)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.dim = dim
	t.set_mission(m)
	return t

## chapters: [{n, name, theme, done, total, stars, stars_total, unlocked, requirement, thumb_mission}]
func show_chapters(chapters: Array) -> void:
	view = "chapters"
	title_label.text = Strings.t("campaign.campaign")
	scroll_chapters.visible = true
	scroll_missions.visible = false
	_clear(chapters_box)
	for c in chapters:
		chapters_box.add_child(_chapter_card(c))

func _chapter_card(c: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Chapter_%d" % int(c["n"])
	b.theme_type_variation = "Card"
	b.custom_minimum_size = Vector2(0, 132)
	b.disabled = not c["unlocked"]
	b.clip_contents = true
	if c["unlocked"]:
		b.pressed.connect(func(): chapter_opened.emit(int(c["n"])))
		Style.press_fx(b)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.offset_top = 8
	row.offset_bottom = -8
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(_thumb(c["thumb_mission"], 96, 72, not c["unlocked"]))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var k := Label.new()
	k.text = Strings.t("campaign.chapter_d") % int(c["n"])
	k.add_theme_font_size_override("font_size", 13)
	k.add_theme_color_override("font_color", Style.TEXT_DIM)
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(k)
	var n := Label.new()
	n.text = str(c["name"])
	Style.display(n, 20)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var th := Label.new()
	th.text = str(c["theme"]) if c["unlocked"] else str(c["requirement"])
	th.add_theme_font_size_override("font_size", 13)
	th.add_theme_color_override("font_color", Style.TEXT_DIM if c["unlocked"] else Style.WARN)
	th.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	th.custom_minimum_size = Vector2(60, 0)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(th)
	if c["unlocked"]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(_stars_text(int(c["stars"]), int(c["stars_total"])))
		var mc := Label.new()
		mc.text = Strings.n("campaign.missions_done", int(c["total"]), {"done": int(c["done"])})
		mc.add_theme_font_size_override("font_size", 13)
		mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(mc)
		v.add_child(line)
	var side := TextureRect.new()
	side.texture = Art.icon("chevron" if c["unlocked"] else "lock", 22, Style.TEXT_DIM)
	side.custom_minimum_size = Vector2(22, 22)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(side)
	return b

## chapter: {n, name}; entries: [{id, number, mission, unlocked, stars, best, draft, selected, requirement}]
func show_missions(chapter: Dictionary, entries: Array) -> void:
	view = "missions"
	title_label.text = Strings.t("campaign.chapter_d_s") % [int(chapter["n"]), chapter["name"]]
	scroll_chapters.visible = false
	scroll_missions.visible = true
	_clear(list)
	for e in entries:
		list.add_child(_mission_card(e))

const DIFF_KEYS := ["", "diff.easy", "diff.moderate", "diff.hard", "diff.very_hard", "diff.expert"]

func _mission_card(e: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Mission_" + str(e["id"])
	b.theme_type_variation = "CardSel" if e["selected"] and e["unlocked"] else "Card"
	b.custom_minimum_size = Vector2(0, 112)
	var unlocked: bool = e["unlocked"] and e["mission"] != null
	b.disabled = not unlocked
	b.clip_contents = true
	if unlocked:
		b.pressed.connect(func(): mission_opened.emit(str(e["id"])))
		Style.press_fx(b)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.offset_top = 8
	row.offset_bottom = -8
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(_thumb(e["mission"], 88, 72, not unlocked))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var mname: String = str(e["mission"].data["name"]) if e["mission"] != null else Strings.t("campaign.unavailable")
	var t := Label.new()
	t.text = Strings.t("ui.mission_heading", {"n": int(e["number"]), "name": mname})
	Style.display(t, 16)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var sk := Label.new()
	sk.text = str(e["mission"].data.get("skill", "")) if e["mission"] != null else Strings.t("campaign.this_mission_file_is")
	if not unlocked and e["mission"] != null:
		sk.text = str(e["requirement"])
	sk.add_theme_font_size_override("font_size", 13)
	sk.add_theme_color_override("font_color", Style.TEXT_DIM if unlocked else Style.WARN)
	sk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sk.custom_minimum_size = Vector2(60, 0)
	sk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sk)
	if e["mission"] != null:
		var d := int(e["mission"].data.get("difficulty", 1))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var diff := Label.new()
		diff.text = "%s %s" % ["●".repeat(d) + "○".repeat(5 - d), Strings.t(DIFF_KEYS[clampi(d, 0, 5)])]   # symbol AND words (never colour alone)
		diff.add_theme_font_size_override("font_size", 12)
		diff.add_theme_color_override("font_color", Style.TEXT_DIM)
		diff.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(diff)
		if unlocked:
			line.add_child(_stars_text(int(e["stars"]), 3))
		v.add_child(line)
	var side := VBoxContainer.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(side)
	if not unlocked:
		var lk := TextureRect.new()
		lk.texture = Art.icon("lock", 22, Style.TEXT_DIM)
		lk.custom_minimum_size = Vector2(22, 22)
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(lk)
	elif e["selected"]:
		var sl := Label.new()
		sl.text = Strings.t("campaign.selected")
		sl.add_theme_font_size_override("font_size", 12)
		sl.add_theme_color_override("font_color", Style.AMBER)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side.add_child(sl)
	return b
