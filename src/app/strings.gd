## Strings: the single place player-facing text comes from. English lives in assets/i18n/en.json (key -> text).
##  * Strings.t("ui.settings")                       plain text
##  * Strings.t("ui.plan_cleared_n", {"n": 3})        named placeholders written {n} in the catalog (no sentence concatenation)
##  * Strings.n("ui.steps", 3, {})                    plural: looks up "<key>.one" / "<key>.other" (English rule; other languages add rules in _plural)
##  * Strings.set_pseudo(true)                        pseudo-locale for layout testing: accents + ~35% longer text + brackets
## A missing key is never silent: it shows as "[[key]]" and is recorded in Strings.missing (tests require it to stay empty).
extends RefCounted

const CATALOG_DIR := "res://assets/i18n/"

static var lang := "en"
static var pseudo := false
static var pseudo_pad := 0.35   # fraction of extra length added in pseudo-locale (tests raise it as a negative control)
static var missing: Array = []
static var _tbl: Dictionary = {}
static var _loaded := ""

static func load_lang(code: String) -> bool:
	var f := FileAccess.open("%s%s.json" % [CATALOG_DIR, code], FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	_tbl = parsed
	_loaded = code
	lang = code
	return true

static func _ensure() -> void:
	if _loaded == "":
		if not load_lang("en"):
			_tbl = {}
			_loaded = "none"

static func has(key: String) -> bool:
	_ensure()
	return _tbl.has(key)

static func keys() -> Array:
	_ensure()
	return _tbl.keys()

static func t(key: String, args: Dictionary = {}) -> String:
	_ensure()
	var s: String
	if _tbl.has(key):
		s = str(_tbl[key])
	else:
		if not missing.has(key):
			missing.append(key)
		return "[[%s]]" % key
	for k in args:
		s = s.replace("{%s}" % str(k), str(args[k]))
	return _pseudo(s) if pseudo else s

## Plural: "<key>.one" when the language's rule says so, else "<key>.other". `count` is also available as {count}.
static func n(key: String, count: int, args: Dictionary = {}) -> String:
	var a := args.duplicate()
	a["count"] = count
	return t("%s.%s" % [key, _plural(count)], a)

static func _plural(count: int) -> String:
	return "one" if count == 1 else "other"   # English; add per-language rules here (Hindi: 0 and 1 are 'one', etc.)

static func set_pseudo(on: bool) -> void:
	pseudo = on

const _ACCENT := {"a": "à", "e": "é", "i": "ï", "o": "ö", "u": "ü", "A": "Â", "E": "Ê", "I": "Î", "O": "Ô", "U": "Û", "c": "ç", "n": "ñ", "y": "ý"}

## Pseudo-locale: keeps {placeholders}, %-formats and [bbcode] intact, accents vowels, pads ~35 % and wraps in ⟦ ⟧.
static func _pseudo(s: String) -> String:
	var out := ""
	var depth := 0
	var i := 0
	while i < s.length():
		var ch := s[i]
		if ch == "{" or ch == "[":
			depth += 1
		elif ch == "}" or ch == "]":
			depth = maxi(0, depth - 1)
			out += ch
			i += 1
			continue
		if ch == "%" and i + 1 < s.length():
			out += s.substr(i, 2)
			i += 2
			continue
		out += ch if depth > 0 else _ACCENT.get(ch, ch)
		i += 1
	var pad := int(ceil(float(s.length()) * pseudo_pad))
	return "⟦" + out + " " + "·".repeat(pad) + "⟧"
