extends Node
## Plays a Song with sounds made in code (no sample files). Usable by the game: add as child, set song, play().

const Song = preload("res://scripts/music/song.gd")
const RATE := 22050

var song := Song.new()
var playing := false
var position := 0.0       # in steps
var _last := -1
var _voices: Array = []   # [player, end step]
var _next := 0
var _tones: Array = []
var _drums: Array = []


func _ready() -> void:
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.volume_db = -12.0
		add_child(p)
		_voices.append([p, 0])
	_tones = [_make(0, 2.0), _make(1, 2.0), _make(2, 2.0)]
	_drums = [_make(3, 0.25), _make(4, 0.2), _make(5, 0.06)]


func _make(kind: int, seconds: float) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	var count := int(RATE * seconds)
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var phase := fmod(t * 261.626, 1.0)
		var tri := 4.0 * absf(phase - 0.5) - 1.0
		var x := 0.0
		match kind:
			0: x = (0.35 if phase < 0.5 else -0.35) * exp(-t * 1.5)
			1: x = tri * 0.5 * exp(-t * 0.8)
			2: x = (tri + sin(TAU * phase)) * 0.45 * exp(-t * 1.2)
			3: x = sin(TAU * (50.0 * t - 4.0 * exp(-t * 30.0))) * exp(-t * 14.0)
			4: x = randf_range(-0.7, 0.7) * exp(-t * 20.0)
			5: x = randf_range(-0.4, 0.4) * exp(-t * 70.0)
		x *= minf(1.0, minf(i / 60.0, (count - i) / 200.0))
		bytes.encode_s16(i * 2, int(clampf(x, -1.0, 1.0) * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav


func sound(n: Dictionary) -> void:
	var v: Array = _voices[_next]
	_next = (_next + 1) % _voices.size()
	var p: AudioStreamPlayer = v[0]
	p.stream = _drums[n.d] if n.t == 3 else _tones[n.t]
	p.pitch_scale = 1.0 if n.t == 3 else pow(2.0, (song.midi_note(n) - 60) / 12.0)
	v[1] = n.s + n.l if playing else 1000000
	p.play()


func play() -> void:
	position = 0.0
	_last = -1
	playing = true


func stop() -> void:
	playing = false
	for v in _voices:
		v[0].stop()


func _process(delta: float) -> void:
	if not playing:
		return
	position += delta * song.bpm / 60.0 * 4.0
	var total := song.bars * Song.STEPS
	if position >= total:
		position = fmod(position, total)
		_last = -1
		for v in _voices:
			v[0].stop()
	for step in range(_last + 1, int(position) + 1):
		for v in _voices:
			if v[1] <= step:
				v[0].stop()
		for n in song.notes:
			if n.s == step:
				sound(n)
	_last = int(position)
