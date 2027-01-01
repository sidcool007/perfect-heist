## CaseBoard: mission select as a desk of case files (manila cards with a blueprint thumbnail, star stamps, locks).
extends Control
const Style = preload("res://src/ui/style.gd")
const Art = preload("res://src/ui/art.gd")
const MapThumb = preload("res://src/ui/map_thumb.gd")

signal back_pressed
signal open_mission(id: String)

var list: HBoxContainer
var stars_label: Label
var scroller: ScrollContainer
var back_btn: Button
var note: Label
var _card_h := 430.0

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
		m.add_theme_constant_override("margin_" + side, 24)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	back_btn = Button.new()
	back_btn.name = "CaseBack"
	back_btn.icon = Art.icon("back", 36, Style.CYAN)
	back_btn.tooltip_text = "Back to the title screen"
	back_btn.custom_minimum_size = Vector2(84, 84)
	back_btn.pressed.connect(func(): back_pressed.emit())
	Style.press_fx(back_btn)
	head.add_child(back_btn)
	var t := Label.new()
	t.text = "CASE FILES"
	Style.display(t, 64)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(t)
	var st := TextureRect.new()
	st.texture = Art.icon("star_fill", 34, Style.AMBER)
	st.custom_minimum_size = Vector2(34, 34)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(st)
	stars_label = Label.new()
	Style.display(stars_label, 44, Style.AMBER)
	head.add_child(stars_label)
	scroller = ScrollContainer.new()
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(scroller)
	list = HBoxContainer.new()
	list.add_theme_constant_override("separation", 20)
	scroller.add_child(list)
	note = Label.new()
	note.add_theme_color_override("font_color", Style.TEXT_DIM)
	v.add_child(note)

func _fit() -> void:
	_card_h = clampf(size.y - 150.0, 330.0, 470.0)

## entries: [{id, index, mission, unlocked, stars, best, draft, cb}] (mission == null means damaged content)
func populate(entries: Array) -> void:
	_fit()
	for c in list.get_children():
		list.remove_child(c)   # detach now so fresh cards keep their names
		c.queue_free()
	for e in entries:
		list.add_child(_card(e))

func _stars_row(n: int, locked: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var tr := TextureRect.new()
		var on := i < n
		tr.texture = Art.icon("star_fill" if on else "star", 38, Color("e08a00") if on else (Style.LINE if locked else Color("8a8068")))
		tr.custom_minimum_size = Vector2(38, 38)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tr)
	return row

func _card(e: Dictionary) -> Button:
	var b := Button.new()
	b.name = "Mission_" + str(e["id"])
	b.custom_minimum_size = Vector2(290, _card_h)
	b.clip_contents = true
	var unlocked: bool = e["unlocked"] and e["mission"] != null
	b.disabled = not unlocked
	b.theme_type_variation = "Card"
	if unlocked:
		b.pressed.connect(e["cb"])
		Style.press_fx(b)
	var inner := MarginContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, 14)
	b.add_child(inner)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(v)
	var ink := Style.PAPER_INK if unlocked else Style.TEXT_DIM
	var dim := Style.PAPER_DIM if unlocked else Style.LINE
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var num := Label.new()
	num.text = "CASE %02d" % (int(e["index"]) + 1)
	Style.display(num, 30, dim)
	num.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(num)
	var chip := Label.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		chip.text = "LOCKED"
	elif e["draft"]:
		chip.text = "PLAN SAVED"
	elif int(e["stars"]) == 0 and int(e["best"]) == 0:
		chip.text = "NEW"
	else:
		chip.text = "CLEARED" if int(e["best"]) > 0 else ""
	Style.display(chip, 22, Color("b3370f") if unlocked else Style.LINE)
	head.add_child(chip)
	var thumb := MapThumb.new()
	thumb.custom_minimum_size = Vector2(0, clampf(_card_h * 0.3, 96.0, 140.0))
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.dim = not unlocked
	thumb.set_mission(e["mission"])
	v.add_child(thumb)
	var title := Label.new()
	title.text = str(e["mission"].data["name"]).to_upper() if e["mission"] != null else "UNAVAILABLE"
	var nm: String = title.text
	Style.display(title, int(clampf(46.0 * 12.0 / maxf(float(nm.length()), 12.0), 30.0, 46.0)), ink)   # long names shrink instead of clipping
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(title)
	v.add_child(_stars_row(int(e["stars"]) if unlocked else 0, not unlocked))
	var outcome := Label.new()
	outcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outcome.add_theme_font_size_override("font_size", 19)
	outcome.add_theme_color_override("font_color", dim)
	outcome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outcome.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outcome.clip_text = true
	outcome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not unlocked:
		outcome.text = "Clear the previous case to unlock." if e["mission"] != null else "This case file is damaged."
	else:
		outcome.text = str(e["mission"].data.get("learning_outcome", ""))
	v.add_child(outcome)
	if unlocked and int(e["best"]) > 0:
		var best := Label.new()
		best.text = "BEST  %d STEPS" % int(e["best"])
		Style.display(best, 26, ink)
		best.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(best)
	if not unlocked:
		var lk := TextureRect.new()
		lk.texture = Art.icon("lock", 54, Style.LINE)
		lk.custom_minimum_size = Vector2(54, 54)
		lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lk.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(lk)
	return b

func set_summary(stars: int, total: int, extra: String) -> void:
	stars_label.text = "%d / %d" % [stars, total]
	note.text = extra
