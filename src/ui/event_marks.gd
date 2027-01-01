## EventMarks: a thin strip under the replay slider that marks where filtered events happen (spec A9 filter chips).
extends Control
const Style = preload("res://src/ui/style.gd")

var marks: Array = []   # [{tick, type}]
var last := 1

func setup(m: Array, last_tick: int) -> void:
	marks = m
	last = maxi(last_tick, 1)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2(0, 3), Vector2(size.x, 2)), Style.LINE)
	for m in marks:
		var x := clampf(float(m["tick"]) / float(last) * size.x, 2.0, size.x - 2.0)
		var c := Style.RED if str(m["type"]) in ["detected", "contact"] else (Style.AMBER if str(m["type"]) == "sighted" else Style.CYAN)
		draw_rect(Rect2(Vector2(x - 2.0, 0), Vector2(4, size.y)), c)   # a tall tick: the type is in the filter chip and the log, not the colour alone
