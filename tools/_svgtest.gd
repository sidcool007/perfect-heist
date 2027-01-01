extends SceneTree
func _init() -> void:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24"><defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd27a"/><stop offset="1" stop-color="#ff8a00"/></linearGradient></defs><circle cx="12" cy="12" r="9" fill="url(#g)" stroke="#fff" stroke-width="2" stroke-linecap="round"/><path d="M7 12l3 3 7-7" fill="none" stroke="#000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>'
	var img := Image.new()
	var e := img.load_svg_from_string(svg, 4.0)
	print("SVG err=", e, " size=", img.get_size(), " px center=", img.get_pixel(48, 20))
	var f := load("res://assets/fonts/BebasNeue-Regular.ttf")
	print("FONT ", f)
	quit()
