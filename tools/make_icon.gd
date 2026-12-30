## Generates the original app icon (icon.png, 512x512) with no external assets. Run headless.
extends SceneTree
func _init() -> void:
	var n := 512
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color("14161c"))
	# floor grid
	for y in range(0, n, 64):
		for x in range(n):
			img.set_pixel(x, y, Color("2a2e38"))
			img.set_pixel(y, x, Color("2a2e38"))
	# guard vision cone (amber, translucent) pointing right
	var gx := 150.0
	var gy := 256.0
	for y in n:
		for x in n:
			var dx := x - gx
			var dy := y - gy
			if dx > 20 and dx < 330 and absf(dy) <= dx * 0.55:
				var c := img.get_pixel(x, y).lerp(Color("ffb347"), 0.28)
				img.set_pixel(x, y, c)
	# guard (amber triangle)
	for y in n:
		for x in n:
			var dx := x - gx
			var dy := y - gy
			if dx > -40 and dx < 44 and absf(dy) < (44 - dx) * 0.9 and absf(dy) < 50:
				img.set_pixel(x, y, Color("ffb347"))
	# player (cyan disc with white ring) tucked outside the cone
	for y in n:
		for x in n:
			var d := Vector2(x - 380, y - 120).length()
			if d < 52:
				img.set_pixel(x, y, Color.WHITE if d > 44 else Color("5ad1ff"))
	# gold target diamond
	for y in n:
		for x in n:
			if absf(x - 400.0) + absf(y - 400.0) < 56:
				img.set_pixel(x, y, Color("ffd34d"))
	img.save_png("res://icon.png")
	print("icon written")
	quit()
