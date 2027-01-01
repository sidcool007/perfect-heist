## Style: the design system. "Blueprint noir": a heist planned on a drafting table, in the dark.
## One dominant colour (blueprint cyan), one accent (amber = light, action, reward), red/green ONLY for danger/success
## (always paired with a shape or words). Two type families (both SIL OFL, bundled): Bebas Neue (display) + Barlow (body).
## Spacing grid 8 px; radii 10 (controls) / 16 (panels) only.
extends RefCounted
const Art = preload("res://src/ui/art.gd")

const INK := Color("0a1020")        # screen background
const INK_2 := Color("0e1830")      # deeper panels / insets
const PANEL := Color("121c33")
const PANEL_2 := Color("1a2847")    # raised controls
const LINE := Color("2c4270")       # borders, blueprint lines
const CYAN := Color("4fd8e6")
const CYAN_DIM := Color("2b7f8c")
const AMBER := Color("ffb938")
const AMBER_HI := Color("ffcf6e")
const AMBER_DK := Color("b87a0a")
const RED := Color("ff5468")
const GREEN := Color("3ddc97")
const TEXT := Color("eaf2ff")
const TEXT_DIM := Color("9db0cf")
const PAPER := Color("e9dfc8")      # manila case-file cards
const PAPER_INK := Color("1d1a14")
const PAPER_DIM := Color("5a5240")

const R_CTRL := 10
const R_PANEL := 16
const GAP := 8

static var _fonts := {}
static var reduce_motion := false   # set from the player's setting; every animation helper here honours it

## Tactile press feedback: a button squishes slightly while held and springs back. (No-op under Reduce motion.)
static func press_fx(b: Button) -> void:
	b.button_down.connect(func():
		if reduce_motion or b.disabled:
			return
		b.pivot_offset = b.size / 2.0
		b.create_tween().tween_property(b, "scale", Vector2(0.95, 0.95), 0.06))
	b.button_up.connect(func():
		if reduce_motion:
			b.scale = Vector2.ONE
			return
		b.pivot_offset = b.size / 2.0
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

## Fade a screen in (0.24 s). Under Reduce motion it simply appears.
static func fade_in(c: CanvasItem) -> void:
	if reduce_motion or not c.is_inside_tree():
		c.modulate.a = 1.0
		return
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.24)

## kind: "display" (Bebas Neue), "body" (Barlow Medium), "bold" (Barlow SemiBold). Falls back to the engine font if a file is missing.
static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var path: String = {"display": "res://assets/fonts/BebasNeue-Regular.ttf", "body": "res://assets/fonts/Barlow-Medium.ttf", "bold": "res://assets/fonts/Barlow-SemiBold.ttf"}.get(kind, "")
	var f: Font = load(path) if path != "" and ResourceLoader.exists(path) else null
	_fonts[kind] = f if f != null else ThemeDB.fallback_font
	return _fonts[kind]

static func display(ctrl: Control, size: int, color := TEXT) -> void:
	ctrl.add_theme_font_override("font", font("display"))
	ctrl.add_theme_font_size_override("font_size", size)
	ctrl.add_theme_color_override("font_color", color)

static func _box(bg: Color, radius := R_CTRL, border := Color(0, 0, 0, 0), bw := 0, lip := 0, lip_color := Color(0, 0, 0, 0.35), mx := 18, my := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if lip > 0:
		sb.border_width_bottom = maxi(bw, lip)   # a darker bottom edge makes buttons read as physical keys
		sb.border_color = border if bw > 0 else lip_color
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	sb.anti_aliasing = true
	return sb

static func _variation(t: Theme, name: String, states: Dictionary, font_kind: String, size: int, col: Color, col_hover := Color(0, 0, 0, 0)) -> void:
	t.set_type_variation(name, "Button")
	for st in states:
		t.set_stylebox(st, name, states[st])
	t.set_font("font", name, font(font_kind))
	t.set_font_size("font_size", name, size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, name, col if col_hover.a == 0 or c != "font_hover_color" else col_hover)
	t.set_color("icon_normal_color", name, col)
	t.set_color("icon_hover_color", name, col)
	t.set_color("icon_pressed_color", name, col)
	t.set_color("icon_focus_color", name, col)

static func build_theme(base_size := 26) -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = base_size
	for c in ["Label", "CheckBox", "OptionButton", "ItemList", "Button"]:
		t.set_color("font_color", c, TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", TEXT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("8f9bb3"))
	t.set_color("font_selected_color", "ItemList", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "Label", font("bold"))
	# default Button = secondary: raised slate key with a blueprint-blue edge
	var sec := {
		"normal": _box(PANEL_2, R_CTRL, LINE, 2, 5),
		"hover": _box(Color("22335a"), R_CTRL, CYAN_DIM, 2, 5),
		"pressed": _box(Color("16223f"), R_CTRL, CYAN, 2, 2, Color(0, 0, 0, 0), 18, 13),
		"focus": _box(PANEL_2, R_CTRL, CYAN, 2, 5),
		"disabled": _box(Color("121a2e"), R_CTRL, Color("1d2a47"), 2, 3),
	}
	for s in sec:
		t.set_stylebox(s, "Button", sec[s])
		t.set_stylebox(s, "OptionButton", sec[s])
	# Primary: amber key, dark ink label, display face (the ONE action per screen)
	_variation(t, "Primary", {
		"normal": _box(AMBER, 14, AMBER_DK, 5, 6),
		"hover": _box(AMBER_HI, 14, AMBER_DK, 5, 6),
		"pressed": _box(AMBER_DK, 14, AMBER_DK, 2, 2, Color(0, 0, 0, 0), 22, 14),
		"focus": _box(AMBER, 14, AMBER_HI, 5, 6),
		"disabled": _box(Color("5a4a25"), 14, Color("3d3218"), 5, 3),
	}, "display", 36, INK)
	# Tool: icon over a short label
	_variation(t, "Tool", {
		"normal": _box(PANEL_2, 12, LINE, 2, 4, Color(0, 0, 0, 0), 8, 6),
		"hover": _box(Color("22335a"), 12, CYAN_DIM, 2, 4, Color(0, 0, 0, 0), 8, 6),
		"pressed": _box(Color("16223f"), 12, CYAN, 2, 2, Color(0, 0, 0, 0), 8, 8),
		"focus": _box(PANEL_2, 12, CYAN, 2, 4, Color(0, 0, 0, 0), 8, 6),
		"disabled": _box(Color("121a2e"), 12, Color("1d2a47"), 2, 2, Color(0, 0, 0, 0), 8, 6),
	}, "bold", 19, TEXT)
	# Ghost: text-only (close, back)
	_variation(t, "Ghost", {
		"normal": _box(Color(0, 0, 0, 0), R_CTRL, Color(0, 0, 0, 0), 0, 0, Color(0, 0, 0, 0), 12, 8),
		"hover": _box(Color(1, 1, 1, 0.07), R_CTRL, Color(0, 0, 0, 0), 0, 0, Color(0, 0, 0, 0), 12, 8),
		"pressed": _box(Color(1, 1, 1, 0.13), R_CTRL, Color(0, 0, 0, 0), 0, 0, Color(0, 0, 0, 0), 12, 8),
		"focus": _box(Color(0, 0, 0, 0), R_CTRL, CYAN, 2, 0, Color(0, 0, 0, 0), 12, 8),
		"disabled": _box(Color(0, 0, 0, 0), R_CTRL, Color(0, 0, 0, 0), 0, 0, Color(0, 0, 0, 0), 12, 8),
	}, "bold", 24, TEXT_DIM, TEXT)
	# case-file cards: manila paper with a darker lip, like a folder on the desk
	_variation(t, "Card", {
		"normal": _box(PAPER, 14, Color("b9ad8e"), 2, 7, Color(0, 0, 0, 0), 14, 12),
		"hover": _box(Color("f3ead4"), 14, Color("b9ad8e"), 2, 7, Color(0, 0, 0, 0), 14, 12),
		"pressed": _box(Color("dccfae"), 14, Color("b9ad8e"), 2, 2, Color(0, 0, 0, 0), 14, 17),
		"focus": _box(PAPER, 14, CYAN, 4, 7, Color(0, 0, 0, 0), 14, 12),
		"disabled": _box(Color("101a30"), 14, Color("1f2f55"), 2, 4, Color(0, 0, 0, 0), 14, 12),
	}, "body", 20, PAPER_INK)
	# panels
	var panel := _box(PANEL, R_PANEL, LINE, 2, 0, Color(0, 0, 0, 0), 20, 18)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "ItemList", _box(INK_2, R_CTRL, LINE, 2, 0, Color(0, 0, 0, 0), 10, 8))
	t.set_stylebox("selected", "ItemList", _box(Color("1f3b63"), 8, CYAN_DIM, 2, 0, Color(0, 0, 0, 0), 8, 6))
	t.set_stylebox("selected_focus", "ItemList", _box(Color("1f3b63"), 8, CYAN, 2, 0, Color(0, 0, 0, 0), 8, 6))
	# timeline slider: filled track + amber thumb with a dark ring
	var track := _box(Color("18264a"), 8, LINE, 2, 0, Color(0, 0, 0, 0), 0, 6)
	t.set_stylebox("slider", "HSlider", track)
	var fill := _box(CYAN_DIM, 8, CYAN, 2, 0, Color(0, 0, 0, 0), 0, 6)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var thumb := Art._raster('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><circle cx="32" cy="32" r="28" fill="#ffb938" stroke="#0a1020" stroke-width="6"/><circle cx="32" cy="32" r="10" fill="#0a1020" fill-opacity="0.35"/></svg>', 60)
	for n in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(n, "HSlider", thumb)
	# toggles: rounded square with a check
	var off := Art._raster('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><rect x="5" y="5" width="54" height="54" rx="14" fill="#0e1830" stroke="#2c4270" stroke-width="5"/></svg>', 44)
	var on := Art._raster('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><rect x="5" y="5" width="54" height="54" rx="14" fill="#4fd8e6" stroke="#4fd8e6" stroke-width="5"/><path d="M18 33l10 10 19-21" fill="none" stroke="#0a1020" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>', 44)
	t.set_icon("unchecked", "CheckBox", off)
	t.set_icon("checked", "CheckBox", on)
	t.set_constant("h_separation", "CheckBox", 16)
	return t
