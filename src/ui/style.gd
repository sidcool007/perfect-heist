## Style: the design system. "Blueprint noir": a heist planned on a drafting table, in the dark.
## One dominant colour (blueprint cyan), one accent (amber = light, action, reward), red/green ONLY for danger/success
## (always paired with a shape or words). One UI family (Barlow, SIL OFL, bundled); Bebas Neue is used only for the logo wordmark.
## Spacing grid 8 px; radii 10 (controls) / 14 (panels).
extends RefCounted
const Art = preload("res://src/ui/art.gd")

const INK := Color("06111d")        # BG_BASE: main background
const INK_2 := Color("08182a")      # deeper inset (map background)
const PANEL := Color("0b1b2a")      # BG_PANEL: cards and panels
const PANEL_2 := Color("10263a")    # BG_RAISED: raised controls
const LINE := Color("29445a")       # BORDER: dividers, card outlines
const CYAN := Color("27c8f4")       # PLAYER_CYAN: player, planned route, links
const CYAN_DIM := Color("1d8fae")
const AMBER := Color("ffd21f")      # ACCENT_YELLOW: primary CTA, target, selection
const AMBER_HI := Color("ffe067")
const AMBER_DK := Color("b8960a")
const RED := Color("ff4d55")        # GUARD_RED: guards, detection, danger
const BLUE := Color("35a9ff")       # CAMERA_BLUE: cameras and their vision
const GREEN := Color("48d66b")      # SUCCESS_GREEN: exit, success
const WARN := Color("ffaa35")       # WARNING_AMBER: suspicion, caution
const TEXT := Color("f4f7fa")       # TEXT_PRIMARY
const TEXT_DIM := Color("a9bac8")   # TEXT_SECONDARY
const PAPER := Color("e9dfc8")      # (legacy) light cards
const PAPER_INK := Color("1d1a14")
const PAPER_DIM := Color("5a5240")

const R_CTRL := 10   # buttons 10-12 dp
const R_PANEL := 14   # cards 12-16 dp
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
	# ONE sans family (Barlow) for everything readable. "display" is now Barlow SemiBold; Bebas Neue survives only as the logo wordmark ("logo").
	var path: String = {"display": "res://assets/fonts/Barlow-SemiBold.ttf", "body": "res://assets/fonts/Barlow-Medium.ttf", "bold": "res://assets/fonts/Barlow-SemiBold.ttf", "logo": "res://assets/fonts/BebasNeue-Regular.ttf"}.get(kind, "")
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

static func build_theme(base_size := 16) -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = base_size
	for c in ["Label", "CheckBox", "OptionButton", "ItemList", "Button"]:
		t.set_color("font_color", c, TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", TEXT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color("7f93a6"))
	t.set_color("font_selected_color", "ItemList", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font_size("normal_font_size", "RichTextLabel", base_size)
	t.set_font("bold_font", "Label", font("bold"))
	var none := Color(0, 0, 0, 0)
	# default Button = secondary: raised navy fill, thin blue-grey border, light text
	var sec := {
		"normal": _box(PANEL_2, R_CTRL, LINE, 1, 0, none, 14, 8),
		"hover": _box(Color("17334d"), R_CTRL, CYAN_DIM, 1, 0, none, 14, 8),
		"pressed": _box(Color("0c1d2e"), R_CTRL, CYAN, 1, 0, none, 14, 8),
		"focus": _box(PANEL_2, R_CTRL, CYAN, 2, 0, none, 14, 8),
		"disabled": _box(Color("0a1824"), R_CTRL, Color("1a2f42"), 1, 0, none, 14, 8),
	}
	for st in sec:
		t.set_stylebox(st, "Button", sec[st])
		t.set_stylebox(st, "OptionButton", sec[st])
	# Primary: yellow fill, dark text (the ONE main action per screen)
	_variation(t, "Primary", {
		"normal": _box(AMBER, R_CTRL, AMBER_DK, 3, 3, none, 16, 8),
		"hover": _box(AMBER_HI, R_CTRL, AMBER_DK, 3, 3, none, 16, 8),
		"pressed": _box(AMBER_DK, R_CTRL, AMBER_DK, 1, 1, none, 16, 10),
		"focus": _box(AMBER, R_CTRL, TEXT, 2, 3, none, 16, 8),
		"disabled": _box(Color("4d4310"), R_CTRL, Color("332d0b"), 3, 2, none, 16, 8),
	}, "bold", 17, INK)
	# Tool: action dock button, icon over a 12-13 sp label
	_variation(t, "Tool", {
		"normal": _box(PANEL_2, R_CTRL, LINE, 1, 0, none, 4, 4),
		"hover": _box(Color("17334d"), R_CTRL, CYAN_DIM, 1, 0, none, 4, 4),
		"pressed": _box(Color("0c1d2e"), R_CTRL, CYAN, 2, 0, none, 4, 4),
		"focus": _box(PANEL_2, R_CTRL, CYAN, 2, 0, none, 4, 4),
		"disabled": _box(Color("0a1824"), R_CTRL, Color("1a2f42"), 1, 0, none, 4, 4),
	}, "bold", 13, TEXT)
	# ToolOn: the selected tool (e.g. MOVE): yellow fill, dark label
	_variation(t, "ToolOn", {
		"normal": _box(AMBER, R_CTRL, AMBER, 1, 0, none, 4, 4),
		"hover": _box(AMBER_HI, R_CTRL, AMBER, 1, 0, none, 4, 4),
		"pressed": _box(AMBER, R_CTRL, AMBER, 1, 0, none, 4, 4),
		"focus": _box(AMBER, R_CTRL, TEXT, 2, 0, none, 4, 4),
		"disabled": _box(AMBER, R_CTRL, AMBER, 1, 0, none, 4, 4),
	}, "bold", 13, INK)
	# Ghost: text-only
	_variation(t, "Ghost", {
		"normal": _box(none, R_CTRL, none, 0, 0, none, 10, 6),
		"hover": _box(Color(1, 1, 1, 0.07), R_CTRL, none, 0, 0, none, 10, 6),
		"pressed": _box(Color(1, 1, 1, 0.13), R_CTRL, none, 0, 0, none, 10, 6),
		"focus": _box(none, R_CTRL, CYAN, 2, 0, none, 10, 6),
		"disabled": _box(none, R_CTRL, none, 0, 0, none, 10, 6),
	}, "bold", 15, TEXT_DIM, TEXT)
	# Danger: red outline (destructive actions; always confirmed)
	_variation(t, "Danger", {
		"normal": _box(Color(1.0, 0.30, 0.33, 0.10), R_CTRL, RED, 2, 0, none, 14, 8),
		"hover": _box(Color(1.0, 0.30, 0.33, 0.18), R_CTRL, RED, 2, 0, none, 14, 8),
		"pressed": _box(Color(1.0, 0.30, 0.33, 0.28), R_CTRL, RED, 2, 0, none, 14, 8),
		"focus": _box(Color(1.0, 0.30, 0.33, 0.10), R_CTRL, TEXT, 2, 0, none, 14, 8),
		"disabled": _box(none, R_CTRL, Color("5a2a30"), 1, 0, none, 14, 8),
	}, "bold", 16, Color("ff8a90"))
	# Tabs: selected = yellow fill + dark text; unselected = dark fill + light text
	_variation(t, "Tab", {
		"normal": _box(PANEL, R_CTRL, LINE, 1, 0, none, 10, 6),
		"hover": _box(PANEL_2, R_CTRL, CYAN_DIM, 1, 0, none, 10, 6),
		"pressed": _box(PANEL_2, R_CTRL, CYAN, 1, 0, none, 10, 6),
		"focus": _box(PANEL, R_CTRL, CYAN, 2, 0, none, 10, 6),
		"disabled": _box(PANEL, R_CTRL, LINE, 1, 0, none, 10, 6),
	}, "bold", 15, TEXT)
	_variation(t, "TabOn", {
		"normal": _box(AMBER, R_CTRL, AMBER, 1, 0, none, 10, 6),
		"hover": _box(AMBER_HI, R_CTRL, AMBER, 1, 0, none, 10, 6),
		"pressed": _box(AMBER, R_CTRL, AMBER, 1, 0, none, 10, 6),
		"focus": _box(AMBER, R_CTRL, TEXT, 2, 0, none, 10, 6),
		"disabled": _box(AMBER, R_CTRL, AMBER, 1, 0, none, 10, 6),
	}, "bold", 15, INK)
	# Cards (chapters, missions, events): dark panel with an outline; CardSel adds the yellow selection outline
	_variation(t, "Card", {
		"normal": _box(PANEL, R_PANEL, LINE, 1, 0, none, 10, 10),
		"hover": _box(Color("0f2336"), R_PANEL, CYAN_DIM, 1, 0, none, 10, 10),
		"pressed": _box(Color("0a1725"), R_PANEL, CYAN, 1, 0, none, 10, 10),
		"focus": _box(PANEL, R_PANEL, CYAN, 2, 0, none, 10, 10),
		"disabled": _box(Color("081420"), R_PANEL, Color("15283a"), 1, 0, none, 10, 10),
	}, "body", 15, TEXT)
	_variation(t, "CardSel", {
		"normal": _box(PANEL, R_PANEL, AMBER, 2, 0, none, 10, 10),
		"hover": _box(Color("0f2336"), R_PANEL, AMBER, 2, 0, none, 10, 10),
		"pressed": _box(Color("0a1725"), R_PANEL, AMBER, 2, 0, none, 10, 10),
		"focus": _box(PANEL, R_PANEL, AMBER, 2, 0, none, 10, 10),
		"disabled": _box(Color("081420"), R_PANEL, AMBER, 2, 0, none, 10, 10),
	}, "body", 15, TEXT)
	# panels
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, R_PANEL, LINE, 1, 0, none, 14, 12))
	t.set_stylebox("panel", "ItemList", _box(INK_2, R_CTRL, LINE, 1, 0, none, 8, 6))
	t.set_stylebox("selected", "ItemList", _box(Color("12304a"), 8, CYAN_DIM, 1, 0, none, 8, 6))
	t.set_stylebox("selected_focus", "ItemList", _box(Color("12304a"), 8, CYAN, 1, 0, none, 8, 6))
	# timeline slider: filled track + yellow thumb with a dark ring (thumb 32 px: a comfortable touch target)
	t.set_stylebox("slider", "HSlider", _box(Color("10263a"), 6, LINE, 1, 0, none, 0, 4))
	var fill := _box(CYAN_DIM, 6, CYAN, 1, 0, none, 0, 4)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var thumb := Art._raster('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><circle cx="32" cy="32" r="28" fill="#ffd21f" stroke="#06111d" stroke-width="6"/><circle cx="32" cy="32" r="9" fill="#06111d" fill-opacity="0.35"/></svg>', 32)
	for n in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(n, "HSlider", thumb)
	# toggles
	var off := Art._raster('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><rect x="5" y="5" width="54" height="54" rx="14" fill="#08182a" stroke="#29445a" stroke-width="5"/></svg>', 28)
	var on := Art._raster('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64"><rect x="5" y="5" width="54" height="54" rx="14" fill="#ffd21f" stroke="#ffd21f" stroke-width="5"/><path d="M18 33l10 10 19-21" fill="none" stroke="#06111d" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>', 28)
	t.set_icon("unchecked", "CheckBox", off)
	t.set_icon("checked", "CheckBox", on)
	t.set_constant("h_separation", "CheckBox", 12)
	return t
