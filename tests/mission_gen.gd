## Seeded generator of small valid missions for differential testing (small enough for exhaustive search).
extends RefCounted

const Mission = preload("res://src/sim/mission.gd")
const MapGrid = preload("res://src/sim/map_grid.gd")
const Pathfinding = preload("res://src/sim/pathfinding.gd")

## Deterministic Fisher-Yates using the SEEDED rng (Array.shuffle() uses the global RNG and would make seeds irreproducible).
static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp

## Returns a mission Dictionary (not yet a Mission) for `seed`. Features vary with the seed so all mechanics get coverage.
static func make(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for attempt in 200:
		var w := rng.randi_range(5, 7)
		var h := rng.randi_range(4, 5)
		var rows: Array = []
		for y in h:
			var row := ""
			for x in w:
				var border := x == 0 or y == 0 or x == w - 1 or y == h - 1
				row += "#" if border or rng.randf() < 0.14 else "."
			rows.append(row)
		var floor_cells: Array = []
		for y in h:
			for x in w:
				if rows[y][x] == ".":
					floor_cells.append(Vector2i(x, y))
		if floor_cells.size() < 8:
			continue
		_shuffle(floor_cells, rng)
		var want_door := rng.randf() < 0.35
		var specials := ["S", "T", "X"] + (["K", "L"] if want_door else [])
		var placed := {}
		var cells := floor_cells.duplicate()
		for s in specials:
			var c: Vector2i = cells.pop_back()
			placed[s] = c
		var grid_rows: Array = rows.duplicate()
		for s in placed:
			var c2: Vector2i = placed[s]
			grid_rows[c2.y] = grid_rows[c2.y].substr(0, c2.x) + s + grid_rows[c2.y].substr(c2.x + 1)
		var g = MapGrid.from_rows(grid_rows)
		if Pathfinding.path(g, g.entry, g.target, true) == null or Pathfinding.path(g, g.target, g.exit_cell, true) == null:
			continue
		if want_door and Pathfinding.path(g, g.entry, g.key_cell, false) == null:
			continue   # the key must be reachable before the door
		var data := {"id": "gen_%d" % seed_value, "name": "Generated", "briefing": "b", "learning_outcome": "l", "difficulty": 1, "map": grid_rows,
			"rules": {"suspicion_threshold": 3, "close_range": 2, "max_ticks": rng.randi_range(16, 22), "acquire_ticks": rng.randi_range(1, 2), "noise_radius": 5, "throw_range": 3}}
		var guards := []
		var walkable: Array = []
		for y in h:
			for x in w:
				if g.is_walkable(Vector2i(x, y), true) and Vector2i(x, y) != g.entry:
					walkable.append(Vector2i(x, y))
		for gi in rng.randi_range(0, 2):
			var a: Vector2i = walkable[rng.randi_range(0, walkable.size() - 1)]
			var b: Vector2i = walkable[rng.randi_range(0, walkable.size() - 1)]
			if Pathfinding.path(g, a, b, true) == null:
				continue
			guards.append({"id": "g%d" % gi, "vision_range": rng.randi_range(2, 5), "patrol": [[a.x, a.y], [b.x, b.y]]})
		data["guards"] = guards
		if rng.randf() < 0.4:
			var pw: Vector2i = walkable[rng.randi_range(0, walkable.size() - 1)]
			var cx := rng.randi_range(1, w - 2)
			var cam_facings := [[0, 1], [1, 0], [0, -1], [-1, 0]]
			_shuffle(cam_facings, rng)
			data["cameras"] = [{"id": "c0", "pos": [cx, 0], "facings": cam_facings.slice(0, rng.randi_range(1, 3)), "hold": rng.randi_range(1, 3), "range": rng.randi_range(2, 5), "panel": [pw.x, pw.y]}]
		if rng.randf() < 0.45:
			data["equipment"] = {"noisemaker": 1}
		return data
	return {}
