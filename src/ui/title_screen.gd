## TitleScreen: the first thing a player sees. An animated blueprint heist (a guard patrols, a searchlight sweeps, dust drifts)
## behind the logo, one dominant PLAY action, and quiet secondary buttons. Motion stops under Reduce motion.
extends Control
const Style = preload("res://src/ui/style.gd")
const Art = preload("res://src/ui/art.gd")

signal play_pressed
signal cases_pressed
signal settings_pressed
signal help_pressed

var reduce_motion := false
var play_btn: Button
var cases_btn: Button
var settings_btn: Button
var help_btn: Button
var stars_label: Label
var status_label: Label
var backdrop: Control
var logo: RichTextLabel
var kicker_label: Label
var mask_rect: TextureRect
var _t := 0.0

## The animated scene. Plan coordinates are 20 x 12 units.
class Backdrop extends Control:
	var t := 0.0
	const PLAN := Vector2(20, 12)
	const GUARD_PATH := [Vector2(9, 2.5), Vector2(12.5, 2.5), Vector2(12.5, 9.5), Vector2(9, 9.5)]
	const PLAYER_PATH := [Vector2(1.5, 10), Vector2(5, 10), Vector2(5, 6), Vector2(7, 6), Vector2(11, 6), Vector2(15.5, 6), Vector2(15.5, 3)]

	func _plan_xf() -> Array:
		var avail := Vector2(size.x * 0.5 - 70.0, size.y * 0.62)
		var k := minf(avail.x / PLAN.x, avail.y / PLAN.y)
		var org := Vector2(size.x * 0.5 + 20.0 + (avail.x - PLAN.x * k) * 0.5, size.y * 0.2 + (avail.y - PLAN.y * k) * 0.5)
		return [org, k]

	static func _along(path: Array, dist: float, loop: bool) -> Array:   # position + heading at `dist` units along a polyline
		var total := 0.0
		var n: int = path.size()
		var segs := n if loop else n - 1
		for i in segs:
			total += path[i].distance_to(path[(i + 1) % n])
		var d := fmod(dist, total)
		for i in segs:
			var a: Vector2 = path[i]
			var b: Vector2 = path[(i + 1) % n]
			var l := a.distance_to(b)
			if d <= l:
				return [a.lerp(b, d / maxf(l, 0.001)), (b - a).normalized()]
			d -= l
		return [path[0], Vector2.RIGHT]

	func _draw() -> void:
		var s := size
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), PackedColorArray([Style.INK_2, Style.INK_2, Style.INK, Style.INK]))
		var step := 56.0
		var off := fmod(t * 7.0, step)
		var gcol := Color(Style.LINE.r, Style.LINE.g, Style.LINE.b, 0.28)
		for i in int(s.x / step) + 3:
			var x := i * step - off
			draw_line(Vector2(x, 0), Vector2(x, s.y), gcol if i % 4 != 0 else Color(gcol.r, gcol.g, gcol.b, 0.5), 1.0)
		for j in int(s.y / step) + 3:
			var y := j * step - off
			draw_line(Vector2(0, y), Vector2(s.x, y), gcol if j % 4 != 0 else Color(gcol.r, gcol.g, gcol.b, 0.5), 1.0)
		var xf := _plan_xf()
		var o: Vector2 = xf[0]
		var k: float = xf[1]
		var wall := Color(Style.CYAN.r, Style.CYAN.g, Style.CYAN.b, 0.7)
		draw_rect(Rect2(o, PLAN * k), Color(Style.INK.r, Style.INK.g, Style.INK.b, 0.55))
		var lw := maxf(3.0, k * 0.16)
		draw_rect(Rect2(o, PLAN * k), wall, false, lw)
		for seg in [[Vector2(7, 0), Vector2(7, 5)], [Vector2(7, 7), Vector2(7, 12)], [Vector2(14, 0), Vector2(14, 2)], [Vector2(14, 4), Vector2(14, 12)], [Vector2(14, 6), Vector2(17, 6)], [Vector2(18.2, 6), Vector2(20, 6)]]:
			draw_line(o + seg[0] * k, o + seg[1] * k, wall, lw)
		draw_texture_rect(Art.sprite("door", int(k * 1.1)), Rect2(o + Vector2(6.45, 5) * k, Vector2(1.1, 2) * k), false)
		draw_texture_rect(Art.sprite("entry", int(k * 1.3)), Rect2(o + Vector2(0.25, 9.3) * k, Vector2(1.3, 1.3) * k), false)
		var pulse := 1.0 + 0.08 * sin(t * 3.0)
		var gs := k * 1.5 * pulse
		draw_texture_rect(Art.sprite("gem", int(k * 1.7)), Rect2(o + Vector2(16.6, 2.8) * k - Vector2(gs, gs) * 0.5, Vector2(gs, gs)), false)
		# searchlight cone from the patrolling guard
		var gp: Array = _along(GUARD_PATH, t * 1.9, true)
		var gpos: Vector2 = o + (gp[0] as Vector2) * k
		var heading: Vector2 = gp[1]
		var reach := k * 5.0
		var a0 := heading.angle()
		var cone := PackedVector2Array([gpos, gpos + Vector2.from_angle(a0 - 0.6) * reach, gpos + Vector2.from_angle(a0 + 0.6) * reach])
		draw_polygon(cone, PackedColorArray([Color(1.0, 0.72, 0.22, 0.42), Color(1.0, 0.72, 0.22, 0.0), Color(1.0, 0.72, 0.22, 0.0)]))
		draw_set_transform(gpos + Vector2(0, k * 0.35), 0.0, Vector2.ONE)
		draw_circle(Vector2.ZERO, k * 0.5, Color(0, 0, 0, 0.35))
		draw_set_transform(gpos, a0, Vector2.ONE)
		var gsz := k * 1.5
		draw_texture_rect(Art.sprite("guard", int(gsz)), Rect2(Vector2(-gsz, -gsz) * 0.5, Vector2(gsz, gsz)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var pp: Array = _along(PLAYER_PATH, t * 1.25, false)
		var ppos: Vector2 = o + (pp[0] as Vector2) * k
		var psz := k * 1.35
		draw_circle(ppos + Vector2(0, k * 0.3), k * 0.42, Color(0, 0, 0, 0.35))
		draw_texture_rect(Art.sprite("player", int(psz)), Rect2(ppos - Vector2(psz, psz) * 0.5, Vector2(psz, psz)), false)
		# a slow wide searchlight sweeping the sky-side of the screen
		var sweep := 1.25 + 0.35 * sin(t * 0.45)
		var apex := Vector2(s.x * 0.04, -30.0)
		draw_polygon(PackedVector2Array([apex, apex + Vector2.from_angle(sweep - 0.17) * s.x * 1.2, apex + Vector2.from_angle(sweep + 0.17) * s.x * 1.2]),
			PackedColorArray([Color(1.0, 0.85, 0.5, 0.16), Color(1.0, 0.85, 0.5, 0.0), Color(1.0, 0.85, 0.5, 0.0)]))
		for i in 30:   # dust in the light
			var px := fmod(float(i) * 97.3 + t * (5.0 + float(i % 5) * 2.0), s.x)
			var py := fposmod(float(i) * 53.7 - t * (3.0 + float(i % 4)), s.y)
			draw_circle(Vector2(px, py), 1.2 + float(i % 3) * 0.7, Color(1.0, 0.82, 0.45, 0.22))
		var edge := 150.0   # vignette keeps the eye on the centre and the text legible
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(edge, 0), Vector2(edge, s.y), Vector2(0, s.y)]), PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.6)]))
		draw_polygon(PackedVector2Array([Vector2(s.x - edge, 0), Vector2(s.x, 0), s, Vector2(s.x - edge, s.y)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.6), Color(0, 0, 0, 0)]))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop = Backdrop.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	help_btn = _icon_btn("help", "How to play", func(): help_pressed.emit())
	top.add_child(help_btn)
	settings_btn = _icon_btn("sliders", "Settings", func(): settings_pressed.emit())
	top.add_child(settings_btn)
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 14)
	brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(brand)
	var mask := TextureRect.new()
	mask_rect = mask
	mask.texture = Art.icon("mask", 72, Style.AMBER)
	mask.custom_minimum_size = Vector2(72, 72)
	mask.size_flags_vertical = Control.SIZE_SHRINK_END
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand.add_child(mask)
	var kicker := Label.new()
	kicker_label = kicker
	kicker.text = "A TACTICAL HEIST PLANNER"
	Style.display(kicker, 30, Style.CYAN)
	kicker.size_flags_vertical = Control.SIZE_SHRINK_END
	brand.add_child(kicker)
	logo = RichTextLabel.new()
	logo.bbcode_enabled = true
	logo.fit_content = true
	logo.scroll_active = false
	logo.autowrap_mode = TextServer.AUTOWRAP_OFF
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_theme_font_override("normal_font", Style.font("display"))
	logo.add_theme_constant_override("line_separation", -30)
	col.add_child(logo)
	var tag := Label.new()
	tag.text = "Plan every move. Vanish without a trace."
	tag.add_theme_color_override("font_color", Style.TEXT_DIM)
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.custom_minimum_size = Vector2(120, 0)
	col.add_child(tag)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(fill)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(actions)
	play_btn = Button.new()
	play_btn.name = "PlayButton"
	play_btn.theme_type_variation = "Primary"
	play_btn.icon = Art.icon("play", 44, Style.INK)
	play_btn.add_theme_font_size_override("font_size", 44)
	play_btn.custom_minimum_size = Vector2(330, 100)
	play_btn.pressed.connect(func(): play_pressed.emit())
	Style.press_fx(play_btn)
	actions.add_child(play_btn)
	cases_btn = Button.new()
	cases_btn.name = "CasesButton"
	cases_btn.text = "CASE FILES"
	cases_btn.icon = Art.icon("map", 34, Style.CYAN)
	cases_btn.add_theme_font_override("font", Style.font("bold"))
	cases_btn.custom_minimum_size = Vector2(250, 100)
	cases_btn.pressed.connect(func(): cases_pressed.emit())
	Style.press_fx(cases_btn)
	actions.add_child(cases_btn)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(foot)
	var star := TextureRect.new()
	star.texture = Art.icon("star_fill", 30, Style.AMBER)
	star.custom_minimum_size = Vector2(30, 30)
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(star)
	stars_label = Label.new()
	stars_label.add_theme_color_override("font_color", Style.TEXT)
	foot.add_child(stars_label)
	status_label = Label.new()
	status_label.add_theme_color_override("font_color", Style.TEXT_DIM)
	foot.add_child(status_label)
	_fit()

## Scale the lockup to the screen height so nothing overflows on short landscape phones (touch targets keep their floor).
func _fit() -> void:
	if logo == null:
		return
	var f := clampf(size.y / 720.0, 0.6, 1.0)
	logo.text = "[color=#eaf2ff][font_size=%d]PERFECT[/font_size][/color]\n[color=#ffb938][font_size=%d]HEIST[/font_size][/color]" % [int(120.0 * f), int(156.0 * f)]
	kicker_label.add_theme_font_size_override("font_size", int(30.0 * f))
	mask_rect.custom_minimum_size = Vector2(72.0 * f, 72.0 * f)
	play_btn.custom_minimum_size = Vector2(330.0, maxf(76.0, 100.0 * f))
	cases_btn.custom_minimum_size = Vector2(250.0, maxf(76.0, 100.0 * f))

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()

func _icon_btn(kind: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.icon = Art.icon(kind, 38, Style.CYAN)
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(84, 84)
	b.pressed.connect(cb)
	Style.press_fx(b)
	return b

func set_continue(label: String, first_time: bool) -> void:
	play_btn.text = ("  PLAY" if first_time else "  " + label)

func set_summary(stars: int, total: int, saved_text: String) -> void:
	stars_label.text = "%d / %d" % [stars, total]
	status_label.text = saved_text

func _process(delta: float) -> void:
	if visible and not reduce_motion:
		_t += delta
		backdrop.t = _t
		backdrop.queue_redraw()
