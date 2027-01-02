## Plan 12.2: colour-vision-deficiency check. The game's semantic colours are simulated for protanopia, deuteranopia and tritanopia
## (Machado et al. 2009, severity 1.0, applied in linear RGB) and compared pairwise (CIE76 dE in Lab). A pair that becomes hard to
## tell apart is allowed ONLY if it is in NON_COLOUR_CUE, i.e. the game also separates it by shape, icon, pattern or label (documented).
## This is a computation, not a test with colour-blind people.
extends RefCounted

const Style = preload("res://src/ui/style.gd")
var t

const THRESHOLD := 18.0
const NON_COLOUR_CUE := {
	"guard|exit": "deuteranopia: red and green converge. Exit is a static door glyph with an arrow; guards are moving figures with hatched cones",
	"target|warn": "deuteranopia: yellow and orange converge. The target is a gem icon; suspicion is a segmented meter with ! / ? badges and text",
	"player|camera": "tritanopia: cyan and blue converge. The player is a round disc; cameras are a camera glyph on a wall cell with a cone",
	"player|exit": "tritanopia: cyan and green converge. The player is a disc; the exit is a door glyph with an arrow",
}

const MATS := {
	"protan": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
	"deutan": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
	"tritan": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}

func run(runner) -> void:
	t = runner
	print("colour-vision deficiency check (plan 12.2)")
	var cols := {"player": Style.CYAN, "guard": Style.RED, "camera": Style.BLUE, "target": Style.AMBER, "exit": Style.GREEN, "warn": Style.WARN}
	var worst := []
	var unexplained := []
	var names: Array = cols.keys()
	for mode in MATS:
		for i in names.size():
			for j in range(i + 1, names.size()):
				var a: String = names[i]
				var b: String = names[j]
				var d := _de(_sim(cols[a], mode), _sim(cols[b], mode))
				if d < THRESHOLD:
					var key := "%s|%s" % [a, b]
					var key2 := "%s|%s" % [b, a]
					worst.append("%s %s~%s dE=%.1f" % [mode, a, b, d])
					if not (NON_COLOUR_CUE.has(key) or NON_COLOUR_CUE.has(key2)):
						unexplained.append("%s %s~%s dE=%.1f" % [mode, a, b, d])
	print("    pairs under dE %.0f (must have a non-colour cue): %s" % [THRESHOLD, worst])
	t.check(unexplained.is_empty(), "every colour pair that is hard to tell apart under protan/deutan/tritan simulation has a documented shape/label cue %s" % [unexplained])
	# sanity: the simulation itself works (a colour is unchanged for normal vision; red vs green collapse under deuteranopia)
	var rg := _de(_sim(Color("ff0000"), "deutan"), _sim(Color("00aa00"), "deutan"))
	var rg_normal := _de(Color("ff0000"), Color("00aa00"))
	t.check(rg < rg_normal * 0.6, "sanity: the deuteranopia simulation collapses pure red vs green (dE %.0f vs %.0f for normal vision)" % [rg, rg_normal])
	# the allow-list is not a blanket pass: every documented pair refers to known semantic names
	var known := true
	for k in NON_COLOUR_CUE:
		for n in k.split("|"):
			known = known and cols.has(n)
	t.check(known, "the non-colour cue list only names real semantic colours")

func _lin(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)

func _gam(v: float) -> float:
	v = clampf(v, 0.0, 1.0)
	return v * 12.92 if v <= 0.0031308 else 1.055 * pow(v, 1.0 / 2.4) - 0.055

func _sim(c: Color, mode: String) -> Color:
	var m: Array = MATS[mode]
	var r := _lin(c.r)
	var g := _lin(c.g)
	var b := _lin(c.b)
	return Color(_gam(m[0][0] * r + m[0][1] * g + m[0][2] * b), _gam(m[1][0] * r + m[1][1] * g + m[1][2] * b), _gam(m[2][0] * r + m[2][1] * g + m[2][2] * b))

func _lab(c: Color) -> Array:
	var r := _lin(c.r)
	var g := _lin(c.g)
	var b := _lin(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var f := func(v: float) -> float: return pow(v, 1.0 / 3.0) if v > 0.008856 else 7.787 * v + 16.0 / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	return [116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz)]

func _de(a: Color, b: Color) -> float:
	var la := _lab(a)
	var lb := _lab(b)
	return sqrt(pow(la[0] - lb[0], 2) + pow(la[1] - lb[1], 2) + pow(la[2] - lb[2], 2))
