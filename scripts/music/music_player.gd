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
var _tones := {}       # sound name: AudioStreamWAV, made when first used
var _drums: Array = []


func _ready() -> void:
	for i in 24:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append([p, 0])
	_drums = [_make("Kick", 0.25), _make("Snare", 0.2), _make("Hat", 0.06)]


func _make(kind: String, seconds: float) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	var count := int(RATE * seconds)
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var turns := t * 261.626
		var a := TAU * turns
		var tri := 4.0 * absf(fmod(turns, 1.0) - 0.5) - 1.0
		var x := 0.0
		match kind:
			"Flute": x = (sin(a + 0.9 * sin(TAU * 5.0 * t)) + 0.15 * sin(2.0 * a)) * 0.45 * minf(1.0, t * 20.0)
			"Soft": x = sin(a) * 0.5 * exp(-t * 0.6) * minf(1.0, t * 12.0)
			"Pluck": x = (tri + 0.4 * sin(2.0 * a)) * 0.5 * exp(-t * 5.0)
			"Bell": x = (sin(a) + 0.5 * sin(2.76 * a) * exp(-t * 4.0)) * 0.4 * exp(-t * 2.5)
			"Organ": x = (sin(a) + 0.5 * sin(2.0 * a) + 0.25 * sin(4.0 * a)) * 0.3
			"Bass": x = (tri + sin(a)) * 0.45 * exp(-t * 1.2)
			"Beep": x = (0.35 if fmod(turns, 1.0) < 0.5 else -0.35) * exp(-t * 1.5)
			"Pulse 25": x = (0.3 if fmod(turns, 1.0) < 0.25 else -0.1) * exp(-t * 0.8)
			"Pulse 12": x = (0.35 if fmod(turns, 1.0) < 0.125 else -0.05) * exp(-t * 0.8)
			"Chip tri": x = roundf(tri * 7.0) / 7.0 * 0.5          # stepped, like an old console
			"Saw": x = (2.0 * fmod(turns, 1.0) - 1.0) * 0.3 * exp(-t * 1.0)
			"Strings": x = (sin(a) + 0.5 * sin(2.01 * a) + 0.3 * sin(3.0 * a)) * 0.27 * minf(1.0, t * 5.0)
			"Marimba": x = (sin(a) + 0.35 * sin(4.0 * a) * exp(-t * 20.0)) * 0.55 * exp(-t * 7.0)
			"Brass": x = sin(a + 1.8 * minf(1.0, t * 10.0) * sin(a)) * 0.35 * minf(1.0, t * 25.0)
			"Kick": x = sin(TAU * (50.0 * t - 4.0 * exp(-t * 30.0))) * exp(-t * 14.0)
			"Snare": x = randf_range(-0.7, 0.7) * exp(-t * 20.0)
			"Hat": x = randf_range(-0.4, 0.4) * exp(-t * 70.0)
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
	if n.t == 3:
		p.stream = _drums[n.d]
	else:
		var name: String = song.sounds[n.t]
		if not _tones.has(name):
			_tones[name] = _make(name, 2.0)
		p.stream = _tones[name]
	p.volume_db = linear_to_db(song.volumes[n.t] / 100.0 * 0.3)
	p.pitch_scale = 1.0 if n.t == 3 else pow(2.0, (song.midi_note(n) - 60) / 12.0)
	v[1] = n.s + n.l if playing else 1000000
	if v.size() > 2 and v[2] != null:
		v[2].kill()
		v[2] = null
	p.play()


func _release(v: Array) -> void:
	v[1] = 1000000
	var fade := create_tween()
	fade.tween_property(v[0], "volume_db", -60.0, 0.12)
	fade.tween_callback(v[0].stop)
	if v.size() > 2:
		v[2] = fade
	else:
		v.append(fade)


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
	position += delta / maxf(Engine.time_scale, 0.01) * song.bpm / 60.0 * 4.0
	var total := song.bars * Song.STEPS
	if position >= total:
		position = fmod(position, total)
		_last = -1
		for v in _voices:
			v[0].stop()
	for step in range(_last + 1, int(position) + 1):
		for v in _voices:
			if v[1] <= step:
				_release(v)
		for n in song.notes:
			if n.s == step:
				sound(n)
	_last = int(position)
