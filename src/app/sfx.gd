## Sfx: procedural sound effects (original, no assets, no licensing). Audio only reacts to already-resolved events.
extends RefCounted
const Synth = preload("res://src/app/synth.gd")

const BELL := [[1, 1.0], [2.76, 0.45], [5.4, 0.2]]
const SOFT := [[1, 1.0], [2, 0.25]]

static func _sting(notes: Array, vol: float, harm: Array, dur := 0.16, decay := 7.0) -> AudioStreamWAV:
	var total := 0.0
	for n in notes:
		total = maxf(total, float(n[1]) + dur + 0.1)
	var b := Synth.buffer(total)
	for n in notes:   # [freq_hz, start_s]
		Synth.add_voice(b, float(n[1]), float(n[0]), dur + 0.1, vol, harm, 0.004, decay)
	return Synth.to_stream(b, 0.7)

static func bank() -> Dictionary:
	var noise := Synth.buffer(0.45)   # noisemaker: a low thud with a rattle
	Synth.add_voice(noise, 0.0, 110.0, 0.3, 0.9, [[1, 1.0], [2, 0.3]], 0.002, 9.0, 0.0, 55.0)
	Synth.add_noise(noise, 0.0, 0.25, 0.5, 14.0, 0.35, 99)
	Synth.add_noise(noise, 0.16, 0.2, 0.3, 18.0, 0.5, 101)
	var detected := Synth.buffer(0.8)   # alarm sting: falling minor second with a harsh edge
	Synth.add_voice(detected, 0.0, 392.0, 0.45, 0.6, [[1, 1.0], [2, 0.6], [3, 0.4], [4, 0.3]], 0.003, 4.0, 0.0, 330.0)
	Synth.add_voice(detected, 0.16, 370.0, 0.55, 0.55, [[1, 1.0], [2, 0.6], [3, 0.4], [4, 0.3]], 0.003, 3.5, 0.0, 247.0)
	Synth.add_noise(detected, 0.0, 0.12, 0.25, 30.0, 0.9, 5)
	var fail := Synth.buffer(1.1)   # mission failed: slow descending minor figure
	for i in 4:
		Synth.add_voice(fail, i * 0.22, Synth.midi_hz([69, 65, 62, 57][i]), 0.6, 0.55, SOFT, 0.01, 4.0)
	var success := Synth.buffer(1.4)   # escaped: rising major arpeggio with a bell on top
	for i in 4:
		Synth.add_voice(success, i * 0.12, Synth.midi_hz([69, 73, 76, 81][i]), 0.7, 0.5, BELL, 0.004, 3.5)
	Synth.add_voice(success, 0.5, Synth.midi_hz(57), 0.9, 0.35, SOFT, 0.01, 2.5)
	var click := Synth.buffer(0.05)
	Synth.add_voice(click, 0.0, 900.0, 0.03, 0.6, [[1, 1.0]], 0.001, 90.0)
	return {
		"sighted": _sting([[330, 0.0], [440, 0.09]], 0.5, SOFT, 0.1, 9.0),
		"detected": Synth.to_stream(detected, 0.8),
		"item": _sting([[1319, 0.0], [1760, 0.07]], 0.5, BELL, 0.3, 6.0),
		"noise": Synth.to_stream(noise, 0.8),
		"success": Synth.to_stream(success, 0.75),
		"fail": Synth.to_stream(fail, 0.7),
		"click": Synth.to_stream(click, 0.5),
	}

## Map a simulation event type to a sound name ("" = silent).
static func sound_for(event_type: String) -> String:
	match event_type:
		"sighted", "investigating": return "sighted"
		"detected", "contact": return "detected"
		"key_acquired", "target_acquired", "camera_disabled": return "item"
		"noise": return "noise"
		"exited": return "success"
	return ""
