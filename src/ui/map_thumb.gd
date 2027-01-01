## MapThumb: a miniature blueprint of a mission (walls, doors, key, target, patrols, cameras) for the case-file cards.
extends Control
const Style = preload("res://src/ui/style.gd")

var mission
var dim := false   # locked cards draw muted

func set_mission(m) -> void:
	mission = m
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Style.INK, true)
	draw_rect(Rect2(Vector2.ZERO, size), Style.LINE, false, 2.0)
	if mission == null:
		return
	var g = mission.grid
	var pad := 10.0
	var k := minf((size.x - pad * 2.0) / g.width, (size.y - pad * 2.0) / g.height)
	var org := (size - Vector2(g.width, g.height) * k) / 2.0
	var a := 0.45 if dim else 1.0
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var r := Rect2(org + Vector2(x, y) * k, Vector2(k, k))
			var t: String = g.tile(c)
			if t == "#":
				draw_rect(r, Color(Style.LINE.r, Style.LINE.g, Style.LINE.b, 0.85 * a))
			else:
				draw_rect(r, Color(Style.INK_2.r, Style.INK_2.g, Style.INK_2.b, a))
				match t:
					"D": draw_rect(r.grow(-k * 0.22), Color("c89a52", a))
					"L": draw_rect(r.grow(-k * 0.15), Color(Style.RED.r, Style.RED.g, Style.RED.b, a))
					"K": draw_circle(r.get_center(), k * 0.3, Color("b08cf0", a))
					"T":
						var cc := r.get_center()
						var d := k * 0.42
						draw_colored_polygon(PackedVector2Array([cc + Vector2(0, -d), cc + Vector2(d, 0), cc + Vector2(0, d), cc + Vector2(-d, 0)]), Color(Style.AMBER.r, Style.AMBER.g, Style.AMBER.b, a))
					"S": draw_circle(r.get_center(), k * 0.36, Color(Style.CYAN.r, Style.CYAN.g, Style.CYAN.b, a))
					"X": draw_rect(r.grow(-k * 0.2), Color(Style.GREEN.r, Style.GREEN.g, Style.GREEN.b, a), false, maxf(1.5, k * 0.16))
	for gd in mission.data.get("guards", []):   # patrol routes as dashed amber loops
		var pts := PackedVector2Array()
		for p in gd["patrol"]:
			pts.append(org + (Vector2(float(p[0]), float(p[1])) + Vector2(0.5, 0.5)) * k)
		if pts.size() >= 2:
			pts.append(pts[0])
			draw_polyline(pts, Color(Style.AMBER.r, Style.AMBER.g, Style.AMBER.b, 0.65 * a), maxf(1.5, k * 0.12))
		if pts.size() >= 1:
			draw_circle(pts[0], maxf(2.5, k * 0.3), Color(Style.AMBER.r, Style.AMBER.g, Style.AMBER.b, a))
	for cd in mission.data.get("cameras", []):
		var cp: Array = cd["pos"]
		var cr := Rect2(org + Vector2(float(cp[0]), float(cp[1])) * k, Vector2(k, k)).grow(-k * 0.1)
		draw_rect(cr, Color(Style.RED.r, Style.RED.g, Style.RED.b, a))
