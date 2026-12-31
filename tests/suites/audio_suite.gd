## Audio quality gates (desk-checkable properties only; how it SOUNDS to a person is not claimed by these tests).
extends RefCounted
const Synth = preload("res://src/app/synth.gd")
const Music = preload("res://src/app/music.gd")
const Sfx = preload("res://src/app/sfx.gd")
var t

func _rms(b: PackedFloat32Array, a: int, z: int) -> float:
	var s := 0.0
	for i in range(a, mini(z, b.size())):
		s += b[i] * b[i]
	return sqrt(s / maxf(1.0, float(z - a)))

func _finite(b: PackedFloat32Array) -> bool:
	for v in b:
		if is_nan(v) or is_inf(v):
			return false
	return true

func run(runner) -> void:
	t = runner
	print("audio (procedural SFX + music)")
	# --- synth determinism
	var a := Synth.buffer(0.2)
	Synth.add_noise(a, 0.0, 0.2, 0.5, 10.0, 0.5, 42)
	var b := Synth.buffer(0.2)
	Synth.add_noise(b, 0.0, 0.2, 0.5, 10.0, 0.5, 42)
	t.check(a == b and Synth.peak(a) > 0.01, "noise is deterministic for a seed (reproducible audio)")
	var v := Synth.buffer(0.3)
	Synth.add_voice(v, 0.0, 440.0, 0.3, 0.5, [[1, 1.0]], 0.005, 6.0)
	t.check(_finite(v) and Synth.peak(v) > 0.05 and absf(v[v.size() - 1]) < 0.01, "a voice is finite, audible and ends silent (no click)")
	# --- music: whole bars, seamless loop, audible, not clipped
	var full := Music.render()
	var bars_s := Music.BARS * 4.0 * 60.0 / Music.BPM
	t.check(full.size() == int(Synth.RATE * bars_s), "the loop is exactly %d whole bars (%.2f s)" % [Music.BARS, bars_s])
	t.check(_finite(full), "music has no NaN/inf samples")
	var ten_ms := int(Synth.RATE * 0.01)
	t.check(absf(full[full.size() - 1]) < 0.01 and _rms(full, full.size() - ten_ms * 5, full.size()) < 0.03, "the loop tail is silent, so the seam cannot click")
	t.check(_rms(full, 0, full.size()) > 0.03, "the loop is audible (RMS %.3f)" % _rms(full, 0, full.size()))
	var st := Synth.to_stream(full, 0.55, true)
	t.check(st.loop_mode == AudioStreamWAV.LOOP_FORWARD and st.loop_end == full.size() and st.data.size() == full.size() * 2, "music stream loops over its full length")
	var lo := 1.0
	var hi := 0.0
	for bar in Music.BARS:   # every bar has sound, and the melody enters after the intro bars
		var r := _rms(full, int(bar * Synth.RATE * 4.0 * 60.0 / Music.BPM), int((bar + 1) * Synth.RATE * 4.0 * 60.0 / Music.BPM))
		lo = minf(lo, r)
		hi = maxf(hi, r)
	t.check(lo > 0.02, "no bar is silent (quietest bar RMS %.3f, loudest %.3f)" % [lo, hi])
	var two := Music.render(2)
	t.check(two == full.slice(0, two.size()), "a bar's audio depends only on that bar (the 2-bar prefix equals the first 2 bars of the loop)")
	# --- effects: every sound exists, is finite-scaled, and has a sensible length
	var bank := Sfx.bank()
	for name in ["sighted", "detected", "item", "noise", "success", "fail", "click"]:
		var w: AudioStreamWAV = bank.get(name)
		t.check(w != null and w.data.size() > 200, "sound '%s' exists" % name)
		if w == null:
			continue
		var secs := float(w.data.size()) / 2.0 / Synth.RATE
		t.check(secs >= 0.03 and secs <= 2.0, "sound '%s' has a sensible length (%.2f s)" % [name, secs])
		var peak := 0
		for i in range(0, w.data.size() - 1, 2):
			var s := w.data[i] | (w.data[i + 1] << 8)
			if s >= 32768:
				s -= 65536
			peak = maxi(peak, absi(s))
		t.check(peak > 4000 and peak <= 32000, "sound '%s' is audible and never clips (peak %d / 32768)" % [name, peak])
	for ev in ["sighted", "detected", "contact", "key_acquired", "noise", "exited"]:
		t.check(bank.has(Sfx.sound_for(ev)), "event '%s' maps to a sound that exists" % ev)
