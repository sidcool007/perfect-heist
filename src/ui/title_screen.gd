## TitleScreen: the portrait main menu (spec A3). Logo, tagline, hero art (~1/3 of the height), one primary CTA
## (CONTINUE / NEW GAME) and Campaign / Challenges / Settings. No shop, energy, daily gate or ads.
extends Control
const Strings = preload("res://src/app/strings.gd")
const Style = preload("res://src/ui/style.gd")
const Art = preload("res://src/ui/art.gd")

signal play_pressed
signal campaign_pressed
signal challenges_pressed
signal settings_pressed

var reduce_motion := false
var play_btn: Button
var campaign_btn: Button
var challenges_btn: Button
var settings_btn: Button
var version_label: Label
var logo: RichTextLabel
var status_label: Label
var hero: Control
var _t := 0.0

## The hero scene: night sky, moon, a lit skyline and a fedora silhouette. Purely decorative and deterministic.
class Hero extends Control:
	var t := 0.0
	func _draw() -> void:
		var s := size
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), PackedColorArray([Color("08223a"), Color("08223a"), Color("06111d"), Color("06111d")]))
		var mc := Vector2(s.x * 0.80, s.y * 0.2)
		var mr := minf(s.x, s.y) * 0.09
		for i in 4:   # soft moon glow
			draw_circle(mc, mr * (2.6 - i * 0.55), Color(0.75, 0.88, 1.0, 0.035 + 0.02 * i))
		draw_circle(mc, mr, Color("dcecff"))
		draw_circle(mc + Vector2(mr * 0.3, -mr * 0.15), mr * 0.82, Color("c7dcf3"))
		var seed := 7
		var x := -6.0
		var base := s.y
		while x < s.x:
			seed = (seed * 1103515245 + 12345) & 0x7fffffff
			var w := 26.0 + float(seed % 30)
			seed = (seed * 1103515245 + 12345) & 0x7fffffff
			var h := s.y * (0.28 + float(seed % 100) / 100.0 * 0.5)
			var shade := 0.10 + float(seed % 7) * 0.008
			draw_rect(Rect2(x, base - h, w, h), Color(0.03, 0.10 + shade, 0.17 + shade, 1.0))
			var wy := base - h + 8.0
			var k := 0
			while wy < base - 10.0:
				var wx := x + 5.0
				while wx < x + w - 6.0:
					seed = (seed * 1103515245 + 12345) & 0x7fffffff
					if seed % 5 < 2:
						draw_rect(Rect2(wx, wy, 4.0, 6.0), Color(1.0, 0.82, 0.3, 0.75 if seed % 3 != 0 else 0.4))
					wx += 9.0
				wy += 13.0
				k += 1
			x += w + 3.0
		# the detective: dark silhouette with a cyan rim light
		var H := s.y * 0.82
		var c := Vector2(s.x * 0.36, s.y)
		var top := c.y - H
		var dark := Color("02060c")
		var coat := PackedVector2Array([c + Vector2(-0.17 * H, top - c.y + 0.27 * H), c + Vector2(0.17 * H, top - c.y + 0.27 * H), c + Vector2(0.33 * H, 0), c + Vector2(-0.33 * H, 0)])
		draw_colored_polygon(coat, dark)
		draw_polyline(PackedVector2Array([coat[1], coat[2]]), Color(0.15, 0.78, 0.96, 0.7), 2.0)
		draw_circle(c + Vector2(0, top - c.y + 0.19 * H), 0.075 * H, dark)
		var brim := PackedVector2Array()
		for i in 24:
			var a := TAU * float(i) / 24.0
			brim.append(c + Vector2(cos(a) * 0.21 * H, top - c.y + 0.125 * H + sin(a) * 0.028 * H))
		draw_colored_polygon(brim, dark)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-0.12 * H, top - c.y + 0.125 * H), c + Vector2(-0.10 * H, top - c.y + 0.03 * H), c + Vector2(0.10 * H, top - c.y + 0.03 * H), c + Vector2(0.12 * H, top - c.y + 0.125 * H)]), dark)
		draw_polyline(PackedVector2Array([c + Vector2(0.10 * H, top - c.y + 0.03 * H), c + Vector2(0.12 * H, top - c.y + 0.125 * H)]), Color(0.15, 0.78, 0.96, 0.7), 2.0)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, 14), Vector2(0, 14)]), PackedColorArray([Color("06111d"), Color("06111d"), Color(0.02, 0.07, 0.11, 0), Color(0.02, 0.07, 0.11, 0)]))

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
		m.add_theme_constant_override("margin_" + side, 16)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	logo = RichTextLabel.new()
	logo.bbcode_enabled = true
	logo.fit_content = true
	logo.scroll_active = false
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_theme_font_override("normal_font", Style.font("logo"))
	logo.add_theme_constant_override("line_separation", -14)
	v.add_child(logo)
	var tag := Label.new()
	tag.text = Strings.t("title.plan_outsmart_execute")
	tag.add_theme_color_override("font_color", Style.TEXT_DIM)
	v.add_child(tag)
	hero = Hero.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.custom_minimum_size = Vector2(0, 150)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.clip_contents = true
	v.add_child(hero)
	play_btn = _btn(Strings.t("ui.continue"), "play", "Primary", 56)
	play_btn.name = "PlayButton"
	play_btn.pressed.connect(func(): play_pressed.emit())
	v.add_child(play_btn)
	campaign_btn = _btn(Strings.t("campaign.campaign"), "map", "", 52)
	campaign_btn.name = "CampaignButton"
	campaign_btn.pressed.connect(func(): campaign_pressed.emit())
	v.add_child(campaign_btn)
	challenges_btn = _btn(Strings.t("ui.challenges"), "trophy", "", 52)
	challenges_btn.name = "ChallengesButton"
	challenges_btn.pressed.connect(func(): challenges_pressed.emit())
	v.add_child(challenges_btn)
	settings_btn = _btn(Strings.t("ui.settings"), "sliders", "", 52)
	settings_btn.name = "SettingsButton"
	settings_btn.pressed.connect(func(): settings_pressed.emit())
	v.add_child(settings_btn)
	var foot := HBoxContainer.new()
	v.add_child(foot)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Style.TEXT_DIM)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(status_label)
	version_label = Label.new()
	version_label.add_theme_font_size_override("font_size", 12)
	version_label.add_theme_color_override("font_color", Style.TEXT_DIM)
	foot.add_child(version_label)
	_fit()

func _btn(text: String, icon: String, variation: String, h: int) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = Art.icon(icon, 22, Style.INK if variation == "Primary" else Style.CYAN)
	if variation != "":
		b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 17)
	Style.press_fx(b)
	return b

## Scale the wordmark to the screen height so short phones (360 x 640) keep room for the buttons.
func _fit() -> void:
	if logo == null:
		return
	var f := clampf(size.y / 852.0, 0.66, 1.0)
	logo.text = "[color=#f4f7fa][font_size=%d]PERFECT[/font_size][/color]\n[color=#ffd21f][font_size=%d]HEIST[/font_size][/color]" % [int(58.0 * f), int(76.0 * f)]
	hero.custom_minimum_size = Vector2(0, 90.0 + 60.0 * f)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit()

func set_continue(has_progress: bool, label: String) -> void:
	play_btn.text = label if has_progress else Strings.t("title.new_game")

func set_summary(text: String, version: String) -> void:
	status_label.text = text
	version_label.text = version

func _process(delta: float) -> void:
	if visible and not reduce_motion:
		_t += delta
		hero.t = _t
