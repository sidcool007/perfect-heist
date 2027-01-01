## Generates the app icon (icon.png, 512x512) and the mask art used by the boot splash, from the same vector mask as the logo.
## Run: godot --headless --path . -s res://tools/make_brand.gd -- <dir for mask.png>
extends SceneTree
const Art = preload("res://src/ui/art.gd")
func _init() -> void:
	var mask: String = Art.ICONS["mask"].replace("COL", "#ffb938")
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">'
	svg += '<defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#14265a"/><stop offset="1" stop-color="#060a18"/></linearGradient>'
	svg += '<linearGradient id="beam" x1="0.5" y1="0" x2="0.5" y2="1"><stop offset="0" stop-color="#ffcf6e" stop-opacity="0.6"/><stop offset="1" stop-color="#ffcf6e" stop-opacity="0"/></linearGradient></defs>'
	svg += '<rect width="512" height="512" fill="url(#bg)"/>'
	svg += '<path d="M0 128H512M0 256H512M0 384H512M128 0V512M256 0V512M384 0V512" stroke="#2c4270" stroke-width="2" opacity="0.7" fill="none"/>'
	svg += '<path d="M256 -10 L40 512 L472 512 Z" fill="url(#beam)"/>'
	svg += '<g transform="translate(66,118) scale(16.0)">' + mask + '</g>'
	svg += '<rect x="8" y="8" width="496" height="496" rx="0" fill="none" stroke="#4fd8e6" stroke-width="4" opacity="0.5"/></svg>'
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	img.save_png("res://icon.png")
	var m := Image.new()
	m.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">' + mask + '</svg>', 16.0)
	m.save_png(OS.get_cmdline_user_args()[0] + "/mask.png")
	print("icon + mask written")
	quit()
