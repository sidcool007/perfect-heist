## Music: an original 8-bar stealth loop (A minor, 96 BPM: bass pulse + soft pad + sparse pluck melody + brushed hats).
## Rendered procedurally (no samples, no licensing). Whole bars only, every note decays before the bar ends, so the loop seam is silent.
extends RefCounted
const Synth = preload("res://src/app/synth.gd")

const BPM := 96.0
const BARS := 8
# chord roots (MIDI) per bar: Am F C E Am F Dm E
const ROOTS := [45, 41, 48, 40, 45, 41, 38, 40]
const THIRD := [3, 4, 4, 4, 3, 4, 3, 4]    # minor/major third above the root
# melody: scale-degree MIDI notes per half-beat slot (0 = rest); 16 slots per 2 bars, repeated. Pentatonic A minor.
const MELODY := [
	[69, 0, 0, 72, 0, 0, 76, 0, 0, 72, 0, 74, 0, 0, 0, 0],
	[76, 0, 0, 74, 0, 72, 0, 0, 69, 0, 0, 0, 67, 0, 0, 0],
	[72, 0, 0, 76, 0, 0, 79, 0, 0, 76, 0, 74, 0, 0, 72, 0],
	[71, 0, 0, 74, 0, 0, 76, 0, 0, 0, 0, 0, 0, 0, 0, 0],
]

static func seconds() -> float:
	return BARS * 4.0 * 60.0 / BPM

## max_bars < BARS renders a shorter prefix (for fast tests); the shipped loop always uses BARS.
static func render(max_bars := BARS) -> PackedFloat32Array:
	var beat := 60.0 / BPM
	var bar_s := 4.0 * beat
	var buf := Synth.buffer(bar_s * max_bars)
	for bar in max_bars:
		var t0 := bar * bar_s
		var root: int = ROOTS[bar]
		var third: int = THIRD[bar]
		# bass: root on beat 1 and the "and" of 2, fifth-octave answer on 3
		Synth.add_voice(buf, t0, Synth.midi_hz(root), beat * 1.4, 0.55, [[1, 1.0], [2, 0.35]], 0.01, 3.2)
		Synth.add_voice(buf, t0 + beat * 1.5, Synth.midi_hz(root), beat * 0.9, 0.40, [[1, 1.0], [2, 0.3]], 0.01, 4.5)
		Synth.add_voice(buf, t0 + beat * 2.0, Synth.midi_hz(root + 7), beat * 1.4, 0.42, [[1, 1.0], [2, 0.3]], 0.01, 3.5)
		# pad: root-third-fifth an octave+ up, slow attack, fades before the bar ends
		for iv in [12, 12 + third, 12 + 7]:
			Synth.add_voice(buf, t0, Synth.midi_hz(root + iv), bar_s * 0.96, 0.16, [[1, 1.0], [2.005, 0.25], [3, 0.08]], 0.35, 1.1)
		# brushed hats on the off-beats (soft, filtered noise)
		for h in 8:
			var amp := 0.10 if h % 2 == 1 else 0.05
			Synth.add_noise(buf, t0 + beat * 0.5 * h, 0.07, amp, 40.0, 0.7, 777 + bar * 16 + h)
		# soft kick on 1 and 3
		for k in [0.0, 2.0]:
			Synth.add_voice(buf, t0 + beat * k, 60.0, 0.16, 0.35, [[1, 1.0]], 0.002, 18.0, 0.0, 38.0)
		# pluck melody: six bars of the 4-row phrase table, eight half-beat slots per bar
		if bar >= 2:   # the first two bars are bass+pad only: a calm intro every loop
			var k := bar - 2
			var phrase: Array = MELODY[(k / 2) % MELODY.size()]
			for s in 8:
				var note: int = phrase[(k % 2) * 8 + s]
				if note > 0:
					Synth.add_voice(buf, t0 + beat * 0.5 * s, Synth.midi_hz(note), beat * 1.2, 0.30, [[1, 1.0], [2, 0.5], [3, 0.18]], 0.004, 5.0)
	return buf

static func stream() -> AudioStreamWAV:
	return Synth.to_stream(render(), 0.55, true)
