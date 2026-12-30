## Sfx: tiny procedural sound effects (original, no assets, no licensing). Audio only reacts to already-resolved events.
extends RefCounted

const RATE := 22050

static func tone_seq(notes: Array, volume := 0.35) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	for n in notes:   # [freq_hz, seconds]
		var count := int(RATE * float(n[1]))
		for i in count:
			var env := minf(1.0, minf(i / 200.0, (count - i) / 400.0))
			var v := sin(TAU * float(n[0]) * i / RATE) * volume * env if float(n[0]) > 0.0 else 0.0
			var s := int(clampf(v, -1.0, 1.0) * 32000.0)
			pcm.append(s & 0xFF)
			pcm.append((s >> 8) & 0xFF)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = pcm
	return w

static func bank() -> Dictionary:
	return {
		"sighted": tone_seq([[330, 0.08], [440, 0.1]]),
		"detected": tone_seq([[300, 0.12], [220, 0.12], [150, 0.3]], 0.45),
		"item": tone_seq([[660, 0.07], [880, 0.09]]),
		"noise": tone_seq([[180, 0.05], [0, 0.03], [180, 0.05]]),
		"success": tone_seq([[523, 0.1], [659, 0.1], [784, 0.2]]),
		"click": tone_seq([[500, 0.03]], 0.2),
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
