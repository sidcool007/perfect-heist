## Confetti: a short celebratory burst (3-star results). Pure cosmetic, deterministic per burst, auto-stops.
extends Control
const Style = preload("res://src/ui/style.gd")

var active := false
var _t := 0.0
var _parts: Array = []
const LIFE := 1.9

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func burst(origin: Vector2, count := 70) -> void:
	_parts.clear()
	var cols := [Style.AMBER, Style.CYAN, Style.GREEN, Color("ff7ab8"), Style.TEXT]
	for i in count:
		var a := -PI / 2.0 + (float(i) / count - 0.5) * 2.6   # fan upward
		var sp := 260.0 + float((i * 37) % 260)
		_parts.append({"p": origin, "v": Vector2(cos(a), sin(a)) * sp, "c": cols[i % cols.size()], "r": float(i) * 0.7, "w": 6.0 + float(i % 5) * 2.0})
	_t = 0.0
	active = true
	visible = true
	queue_redraw()

func stop() -> void:
	active = false
	visible = false
	_parts.clear()

func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	for p in _parts:
		p["v"] = p["v"] + Vector2(0, 620.0) * delta   # gravity
		p["p"] = p["p"] + p["v"] * delta
		p["r"] = p["r"] + delta * 9.0
	if _t >= LIFE:
		stop()
	else:
		queue_redraw()

func _draw() -> void:
	var fade := clampf((LIFE - _t) / 0.5, 0.0, 1.0)
	for p in _parts:
		draw_set_transform(p["p"], p["r"], Vector2.ONE)
		var c: Color = p["c"]
		draw_rect(Rect2(Vector2(-p["w"], -p["w"] * 0.5), Vector2(p["w"] * 2.0, p["w"])), Color(c.r, c.g, c.b, fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
