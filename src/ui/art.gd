## Art: vector icons and board sprites, authored as SVG strings (original work, no external assets) and rasterised at the
## exact pixel size needed, so they stay crisp at any phone density. Results are cached per (kind, size, colour).
extends RefCounted

static var _cache := {}

## 24x24 line icons. `COL` is replaced by the requested colour.
const ICONS := {
	"back": '<path d="M15 5l-7 7 7 7" fill="none" stroke="COL" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>',
	"close": '<path d="M6 6l12 12M18 6L6 18" fill="none" stroke="COL" stroke-width="2.6" stroke-linecap="round"/>',
	"wait": '<circle cx="12" cy="12" r="9" fill="none" stroke="COL" stroke-width="2.2"/><path d="M12 7v5.3l3.4 2" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>',
	"key": '<circle cx="7.5" cy="12" r="3.6" fill="none" stroke="COL" stroke-width="2.2"/><path d="M11 12h10.5M17.5 12v3.2M20.7 12v2.2" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round"/>',
	"gem": '<path d="M7.5 3.5h9l4.5 5.5-9 12-9-12z" fill="none" stroke="COL" stroke-width="2" stroke-linejoin="round"/><path d="M3 9h18M9 3.5L7.5 9l4.5 12M15 3.5L16.5 9 12 21" fill="none" stroke="COL" stroke-width="1.5" stroke-linejoin="round"/>',
	"exit": '<path d="M3.5 3.5h8.5v17H3.5z" fill="none" stroke="COL" stroke-width="2.2" stroke-linejoin="round"/><path d="M13.5 12H21.5M17.8 8l4 4-4 4" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>',
	"undo": '<path d="M8.5 5L4 9.5 8.5 14" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/><path d="M4.5 9.5H14a6 6 0 010 12h-3" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round"/>',
	"camera": '<path d="M2.8 7h12.6v10H2.8z" fill="none" stroke="COL" stroke-width="2.2" stroke-linejoin="round"/><path d="M15.4 10.4l5.8-3v9.2l-5.8-3z" fill="none" stroke="COL" stroke-width="2.2" stroke-linejoin="round"/>',
	"noise": '<circle cx="5.5" cy="12" r="2.3" fill="COL"/><path d="M10 7.6a6.2 6.2 0 010 8.8M13.8 4.6a11 11 0 010 14.8M17.6 2a15 15 0 010 20" fill="none" stroke="COL" stroke-width="2.1" stroke-linecap="round"/>',
	"eye": '<path d="M2 12s3.8-7 10-7 10 7 10 7-3.8 7-10 7S2 12 2 12z" fill="none" stroke="COL" stroke-width="2.2" stroke-linejoin="round"/><circle cx="12" cy="12" r="3.2" fill="none" stroke="COL" stroke-width="2.2"/>',
	"play": '<path d="M7 4.5l13 7.5-13 7.5z" fill="COL" stroke="COL" stroke-width="1.6" stroke-linejoin="round"/>',
	"pause": '<path d="M8 5v14M16 5v14" fill="none" stroke="COL" stroke-width="3.2" stroke-linecap="round"/>',
	"sliders": '<path d="M3 7h10M17 7h4M3 17h4M11 17h10" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round"/><circle cx="15" cy="7" r="2.2" fill="none" stroke="COL" stroke-width="2.2"/><circle cx="9" cy="17" r="2.2" fill="none" stroke="COL" stroke-width="2.2"/>',
	"help": '<circle cx="12" cy="12" r="9.2" fill="none" stroke="COL" stroke-width="2.2"/><path d="M9.3 9.4a2.8 2.8 0 015.3 1.2c0 2-2.6 2.2-2.6 4.1" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round"/><circle cx="12" cy="17.6" r="1.2" fill="COL"/>',
	"star": '<path d="M12 2.4l2.9 6.2 6.7.8-5 4.6 1.4 6.7L12 17.3 6 20.7l1.4-6.7-5-4.6 6.7-.8z" fill="none" stroke="COL" stroke-width="2" stroke-linejoin="round"/>',
	"star_fill": '<path d="M12 2.4l2.9 6.2 6.7.8-5 4.6 1.4 6.7L12 17.3 6 20.7l1.4-6.7-5-4.6 6.7-.8z" fill="COL" stroke="COL" stroke-width="1.6" stroke-linejoin="round"/>',
	"lock": '<rect x="4.5" y="10.5" width="15" height="10.5" rx="2.4" fill="none" stroke="COL" stroke-width="2.2"/><path d="M8 10.5V7.4a4 4 0 018 0v3.1" fill="none" stroke="COL" stroke-width="2.2"/>',
	"list": '<path d="M8.5 6h12.5M8.5 12h12.5M8.5 18h12.5" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round"/><circle cx="3.8" cy="6" r="1.3" fill="COL"/><circle cx="3.8" cy="12" r="1.3" fill="COL"/><circle cx="3.8" cy="18" r="1.3" fill="COL"/>',
	"brief": '<path d="M6 2.8h8.6l4.4 4.4V21.2H6z" fill="none" stroke="COL" stroke-width="2.1" stroke-linejoin="round"/><path d="M14.4 2.8v4.6H19M9.4 13h6.4M9.4 17h6.4" fill="none" stroke="COL" stroke-width="2" stroke-linecap="round"/>',
	"replay": '<path d="M3.2 12a8.8 8.8 0 102.6-6.2" fill="none" stroke="COL" stroke-width="2.3" stroke-linecap="round"/><path d="M3 3.6v4.6h4.6" fill="none" stroke="COL" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"/>',
	"skip": '<path d="M5 5l10 7-10 7z" fill="COL" stroke="COL" stroke-width="1.4" stroke-linejoin="round"/><path d="M19 5v14" fill="none" stroke="COL" stroke-width="2.6" stroke-linecap="round"/>',
	"step_fwd": '<path d="M6 5l9.5 7L6 19z" fill="COL" stroke="COL" stroke-width="1.4" stroke-linejoin="round"/><path d="M19 6v12" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round"/>',
	"step_back": '<path d="M18 5l-9.5 7L18 19z" fill="COL" stroke="COL" stroke-width="1.4" stroke-linejoin="round"/><path d="M5 6v12" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round"/>',
	"map": '<path d="M3 6.2l6-2.4 6 2.4 6-2.4v13.6l-6 2.4-6-2.4-6 2.4z" fill="none" stroke="COL" stroke-width="2" stroke-linejoin="round"/><path d="M9 3.8v13.6M15 6.2v13.6" fill="none" stroke="COL" stroke-width="1.8"/>',
	"check": '<path d="M5 12.5l4.6 4.6L19.5 7" fill="none" stroke="COL" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>',
	"plus": '<path d="M12 5v14M5 12h14" fill="none" stroke="COL" stroke-width="2.6" stroke-linecap="round"/>',
	"minus": '<path d="M5 12h14" fill="none" stroke="COL" stroke-width="2.6" stroke-linecap="round"/>',
	"fit": '<path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>',
	"redo": '<path d="M15.5 5L20 9.5 15.5 14" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/><path d="M19.5 9.5H10a6 6 0 000 12h3" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round"/>',
	"trash": '<path d="M4 7h16M9 7V4.5h6V7M6.5 7l1 13h9l1-13M10 11v6M14 11v6" fill="none" stroke="COL" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>',
	"more": '<circle cx="5" cy="12" r="2" fill="COL"/><circle cx="12" cy="12" r="2" fill="COL"/><circle cx="19" cy="12" r="2" fill="COL"/>',
	"move": '<path d="M4 20l16-8L4 4l3 8z" fill="none" stroke="COL" stroke-width="2.2" stroke-linejoin="round"/><path d="M7 12h8" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round"/>',
	"chevron": '<path d="M9 5l7 7-7 7" fill="none" stroke="COL" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>',
	"chevron_up": '<path d="M5 15l7-7 7 7" fill="none" stroke="COL" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>',
	"trophy": '<path d="M7 4h10v5a5 5 0 01-10 0zM7 6H4v2a3 3 0 003 3M17 6h3v2a3 3 0 01-3 3M12 14v4M8 20h8" fill="none" stroke="COL" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/>',
	"warning": '<path d="M12 3.5l9.5 16.5h-19z" fill="none" stroke="COL" stroke-width="2.2" stroke-linejoin="round"/><path d="M12 10v5" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round"/><circle cx="12" cy="17.6" r="1.2" fill="COL"/>',
	"shield": '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z" fill="none" stroke="COL" stroke-width="2.1" stroke-linejoin="round"/>',
	"volume": '<path d="M4 9.5h3.5L12 6v12l-4.5-3.5H4z" fill="none" stroke="COL" stroke-width="2.1" stroke-linejoin="round"/><path d="M15.5 9a4 4 0 010 6M18 6.5a8 8 0 010 11" fill="none" stroke="COL" stroke-width="2.1" stroke-linecap="round"/>',
	"display": '<rect x="3" y="4.5" width="18" height="12" rx="2" fill="none" stroke="COL" stroke-width="2.1"/><path d="M9 20h6M12 16.5V20" fill="none" stroke="COL" stroke-width="2.1" stroke-linecap="round"/>',
	"person": '<circle cx="12" cy="8" r="3.6" fill="none" stroke="COL" stroke-width="2.1"/><path d="M5 20c.8-4 3.5-6 7-6s6.2 2 7 6" fill="none" stroke="COL" stroke-width="2.1" stroke-linecap="round"/>',
	"database": '<ellipse cx="12" cy="6" rx="7.5" ry="2.8" fill="none" stroke="COL" stroke-width="2"/><path d="M4.5 6v12c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8V6M4.5 12c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8" fill="none" stroke="COL" stroke-width="2"/>',
	"info": '<circle cx="12" cy="12" r="9.2" fill="none" stroke="COL" stroke-width="2.2"/><path d="M12 11v6" fill="none" stroke="COL" stroke-width="2.4" stroke-linecap="round"/><circle cx="12" cy="7.6" r="1.3" fill="COL"/>',
	"gamepad": '<rect x="2.5" y="7" width="19" height="10.5" rx="5" fill="none" stroke="COL" stroke-width="2.1"/><path d="M7.5 10v4.5M5.3 12.2h4.4" fill="none" stroke="COL" stroke-width="2" stroke-linecap="round"/><circle cx="15.5" cy="11" r="1.1" fill="COL"/><circle cx="18" cy="13.6" r="1.1" fill="COL"/>',
	"flag": '<path d="M5 21V3.5M5 4.5h12l-2.6 4 2.6 4H5" fill="none" stroke="COL" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>',
	"mask": '<path d="M3 8.5c3-2.5 6-3 9-3s6 .5 9 3v3.2c0 3.2-2.4 5.3-5 5.3-1.6 0-2.7-1-4-1s-2.4 1-4 1c-2.6 0-5-2.1-5-5.3z" fill="COL"/><ellipse cx="8" cy="11.2" rx="2.2" ry="1.5" fill="#0a1020"/><ellipse cx="16" cy="11.2" rx="2.2" ry="1.5" fill="#0a1020"/>',
}

## 64x64 board sprites, drawn facing +x (rotate in code). Gradients give them depth on the flat blueprint floor.
const SPRITES := {
	"player": '<defs><radialGradient id="b" cx="0.38" cy="0.32" r="0.85"><stop offset="0" stop-color="#b6f4ff"/><stop offset="1" stop-color="#2da6da"/></radialGradient></defs><circle cx="32" cy="32" r="21" fill="url(#b)" stroke="#eafcff" stroke-width="3"/><rect x="16" y="24" width="32" height="12" rx="6" fill="#0b1a26"/><circle cx="24.5" cy="30" r="2.8" fill="#fff"/><circle cx="39.5" cy="30" r="2.8" fill="#fff"/>',
	"guard": '<defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ff7a80"/><stop offset="1" stop-color="#d12a35"/></linearGradient></defs><ellipse cx="30" cy="32" rx="14.5" ry="23" fill="url(#g)" stroke="#3a0a10" stroke-width="3"/><circle cx="33" cy="32" r="11" fill="#1b0f18" stroke="#ffb0b4" stroke-width="3"/><path d="M36 22.5C50 25 50 39 36 41.5z" fill="#ffb0b4" stroke="#3a0a10" stroke-width="2"/><rect x="44" y="40" width="14" height="6" rx="3" fill="#fff0f0" stroke="#3a0a10" stroke-width="2"/>',
	"camera": '<defs><linearGradient id="c" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7cc8ff"/><stop offset="1" stop-color="#1f74c9"/></linearGradient></defs><rect x="9" y="14" width="46" height="36" rx="9" fill="url(#c)" stroke="#d6ecff" stroke-width="3"/><circle cx="32" cy="32" r="12" fill="#06111d" stroke="#9ed4ff" stroke-width="3"/><circle cx="32" cy="32" r="5.5" fill="#35a9ff"/><circle cx="29.4" cy="29.4" r="2" fill="#fff"/><circle cx="48" cy="20" r="2.8" fill="#ff4d55"/>',
	"camera_off": '<rect x="9" y="14" width="46" height="36" rx="9" fill="#4a5060" stroke="#8b93a6" stroke-width="3"/><circle cx="32" cy="32" r="12" fill="#1b1e26" stroke="#8b93a6" stroke-width="3"/><path d="M26 26l12 12M38 26L26 38" stroke="#aab3c8" stroke-width="3.5" stroke-linecap="round"/>',
	"gem": '<defs><linearGradient id="gg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0a8"/><stop offset="0.55" stop-color="#ffc62e"/><stop offset="1" stop-color="#e58f00"/></linearGradient></defs><path d="M20 11h24l13 15-25 29L7 26z" fill="url(#gg)" stroke="#fff6cf" stroke-width="3" stroke-linejoin="round"/><path d="M7 26h50M25 11l-5 15 12 29M39 11l5 15-12 29" fill="none" stroke="#fff6cf" stroke-opacity=".75" stroke-width="2"/><path d="M16 19l5-6" stroke="#fff" stroke-width="3.4" stroke-linecap="round"/>',
	"key": '<defs><linearGradient id="k" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffe98a"/><stop offset="1" stop-color="#e0a800"/></linearGradient></defs><circle cx="22" cy="32" r="13" fill="url(#k)" stroke="#fff3c0" stroke-width="3"/><circle cx="22" cy="32" r="5" fill="#06111d"/><path d="M34 32h24M50 32v11M57 32v8" fill="none" stroke="#ffd21f" stroke-width="6" stroke-linecap="round"/>',
	"door": '<defs><linearGradient id="d" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#9c6a2e"/><stop offset="1" stop-color="#6e4519"/></linearGradient></defs><rect x="19" y="5" width="26" height="54" rx="4" fill="url(#d)" stroke="#e8c27f" stroke-width="3"/><path d="M26 11v42M32 11v42M38 11v42" stroke="#3d240c" stroke-opacity=".55" stroke-width="1.6"/><circle cx="40" cy="32" r="3.2" fill="#ffe4a8"/>',
	"locked": '<defs><linearGradient id="l" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#8b94a8"/><stop offset="1" stop-color="#555d70"/></linearGradient></defs><rect x="17" y="5" width="30" height="54" rx="5" fill="url(#l)" stroke="#ff9aa8" stroke-width="3"/><rect x="23.5" y="30" width="17" height="14" rx="3.2" fill="#ff5468" stroke="#ffd6dc" stroke-width="2"/><path d="M27 30v-4.5a5 5 0 0110 0V30" fill="none" stroke="#ffd6dc" stroke-width="3.2" stroke-linecap="round"/>',
	"panel": '<rect x="13" y="9" width="38" height="46" rx="7" fill="#1f2c48" stroke="#7cc8ff" stroke-width="3"/><rect x="26" y="17" width="12" height="22" rx="6" fill="#0a1020" stroke="#56658a" stroke-width="2"/><circle cx="32" cy="24" r="5" fill="#35a9ff"/><circle cx="32" cy="47" r="3.4" fill="#48d66b"/>',
	"entry": '<path d="M14 18l14 14-14 14M30 18l14 14-14 14" fill="none" stroke="#27c8f4" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" stroke-opacity=".9"/>',
	"exit": '<path d="M14 9h22v46H14z" fill="#0d2a1e" stroke="#48d66b" stroke-width="3.6" stroke-linejoin="round"/><path d="M38 32h18M47 22l10 10-10 10" fill="none" stroke="#48d66b" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/>',
}

static func _hex(c: Color) -> String:
	return "#" + c.to_html(false)

static func _raster(svg: String, px: int) -> ImageTexture:
	var img := Image.new()
	var scale := float(px) / 24.0 if svg.contains('viewBox="0 0 24 24"') else float(px) / 64.0
	if img.load_svg_from_string(svg, scale) != OK or img.is_empty():
		img = Image.create(maxi(px, 1), maxi(px, 1), false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(img)

static func icon(kind: String, px: int, color: Color) -> ImageTexture:
	var key := "i|%s|%d|%s" % [kind, px, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var body: String = ICONS.get(kind, ICONS["help"]).replace("COL", _hex(color))
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">%s</svg>' % body
	_cache[key] = _raster(svg, px)
	return _cache[key]

static func sprite(kind: String, px: int) -> ImageTexture:
	var key := "s|%s|%d" % [kind, px]
	if _cache.has(key):
		return _cache[key]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">%s</svg>' % SPRITES.get(kind, SPRITES["gem"])
	_cache[key] = _raster(svg, px)
	return _cache[key]

static func kinds() -> Array:
	return ICONS.keys()

static func clear_cache() -> void:
	_cache.clear()
