extends RefCounted
## jsfxr-style sound effects made from a few numbers.

const RATE := 22050
const WAVES := ["Square", "Saw", "Sine", "Noise"]
## name: [lowest, highest, default]
const KNOBS := {"attack": [0.0, 0.5, 0.0], "hold": [0.0, 0.6, 0.1], "decay": [0.02, 1.0, 0.2],
	"pitch": [40.0, 2000.0, 440.0], "slide": [-4.0, 4.0, 0.0], "jump": [-1.0, 2.0, 0.0], "jump_at": [0.0, 0.5, 0.08],
	"wobble": [0.0, 1.0, 0.0], "wobble_speed": [1.0, 40.0, 8.0], "duty": [0.05, 0.5, 0.5], "muffle": [0.0, 0.98, 0.0], "volume": [0.0, 1.0, 0.5]}
## Each knob is a number or a [from, to] range to roll in.
const PRESETS := {
	"Coin": {"wave": 0, "hold": 0.06, "decay": [0.15, 0.35], "pitch": [800, 1200], "jump": [0.3, 0.6]},
	"Laser": {"wave": [0, 1], "decay": [0.1, 0.3], "pitch": [700, 1600], "slide": [-4, -2]},
	"Explosion": {"wave": 3, "hold": [0.1, 0.3], "decay": [0.4, 0.9], "pitch": [80, 400], "slide": [-2, 0], "muffle": [0.5, 0.9]},
	"Hit": {"wave": [1, 3], "hold": 0.02, "decay": [0.08, 0.2], "pitch": [150, 600], "slide": [-4, -2]},
	"Jump": {"wave": 0, "hold": [0.05, 0.15], "pitch": [250, 500], "slide": [1, 3]},
	"Power up": {"wave": [0, 2], "hold": 0.2, "decay": [0.2, 0.5], "pitch": [300, 600], "slide": [0.5, 2], "wobble": [0.1, 0.4], "wobble_speed": [8, 20]},
	"Blip": {"wave": [0, 2], "hold": 0.04, "decay": 0.05, "pitch": [400, 900]}}


static func roll(preset: String) -> Dictionary:
	var p := {"wave": 0}
	for k in KNOBS:
		p[k] = KNOBS[k][2]
	for k in PRESETS.get(preset, {}):
		var v = PRESETS[preset][k]
		if v is Array:
			p[k] = v.pick_random() if k == "wave" else randf_range(v[0], v[1])
		else:
			p[k] = v
	return p


static func render(p: Dictionary) -> AudioStreamWAV:
	var count := maxi(int(RATE * (p.attack + p.hold + p.decay)), 1)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var noise := 0.0
	var smooth := 0.0
	for i in count:
		var t := float(i) / RATE
		var octaves: float = p.slide * t + (p.jump if t >= p.jump_at else 0.0) + p.wobble * 0.2 * sin(TAU * p.wobble_speed * t)
		phase += clampf(p.pitch * pow(2.0, octaves), 20.0, 8000.0) / RATE
		if phase >= 1.0:
			phase = fmod(phase, 1.0)
			noise = randf_range(-1.0, 1.0)
		var x := 0.0
		match int(p.wave):
			0: x = 1.0 if phase < p.duty else -1.0
			1: x = 2.0 * phase - 1.0
			2: x = sin(TAU * phase)
			3: x = noise
		smooth = lerpf(x, smooth, p.muffle)
		var loud := 1.0
		if t < p.attack:
			loud = t / p.attack
		elif t > p.attack + p.hold:
			loud = maxf(1.0 - (t - p.attack - p.hold) / p.decay, 0.0)
		bytes.encode_s16(i * 2, int(clampf(smooth * loud * p.volume, -1.0, 1.0) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav
