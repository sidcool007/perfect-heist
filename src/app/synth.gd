## Synth: tiny additive/noise synthesizer shared by Sfx and Music. Pure functions, deterministic, no assets (original sounds, no licensing).
extends RefCounted

const RATE := 22050

static func buffer(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * seconds))
	return b

## Adds a decaying partial stack: harmonics = [[ratio, amplitude], ...]; env = attack s, exponential decay rate k (1/s).
static func add_voice(buf: PackedFloat32Array, start_s: float, freq: float, dur_s: float, vol: float, harmonics: Array, attack := 0.005, decay := 6.0, vibrato := 0.0, glide_to := 0.0) -> void:
	var i0 := int(start_s * RATE)
	var n := int(dur_s * RATE)
	var phase := PackedFloat32Array()
	phase.resize(harmonics.size())
	for i in n:
		var idx := i0 + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		var f := freq if glide_to <= 0.0 else lerpf(freq, glide_to, float(i) / maxf(n, 1))
		if vibrato > 0.0:
			f *= 1.0 + 0.01 * sin(TAU * vibrato * t)
		var env := minf(1.0, t / maxf(attack, 0.0005)) * exp(-decay * t)
		env *= minf(1.0, float(n - i) / (RATE * 0.01))   # 10 ms release so a voice never ends on a click
		var v := 0.0
		for h in harmonics.size():
			phase[h] += TAU * f * float(harmonics[h][0]) / RATE
			v += sin(phase[h]) * float(harmonics[h][1])
		buf[idx] += v * env * vol

## Noise burst (deterministic LCG), optionally one-pole low-passed: cutoff in 0..1 (1 = white).
static func add_noise(buf: PackedFloat32Array, start_s: float, dur_s: float, vol: float, decay := 20.0, cutoff := 1.0, seed := 12345) -> void:
	var i0 := int(start_s * RATE)
	var n := int(dur_s * RATE)
	var state := seed
	var lp := 0.0
	for i in n:
		var idx := i0 + i
		if idx >= buf.size():
			break
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var white := float(state) / 1073741823.5 - 1.0
		lp += (white - lp) * cutoff
		var t := float(i) / RATE
		buf[idx] += lp * exp(-decay * t) * vol * minf(1.0, float(n - i) / (RATE * 0.005))

static func peak(buf: PackedFloat32Array) -> float:
	var p := 0.0
	for v in buf:
		p = maxf(p, absf(v))
	return p

## Scales so the loudest sample is `target`; returns the 16-bit mono stream.
static func to_stream(buf: PackedFloat32Array, target := 0.7, loop := false) -> AudioStreamWAV:
	var p := peak(buf)
	var g := target / p if p > 0.0001 else 1.0
	var pcm := PackedByteArray()
	pcm.resize(buf.size() * 2)
	for i in buf.size():
		var s := int(clampf(buf[i] * g, -1.0, 1.0) * 32000.0)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = pcm
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w

static func midi_hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)
