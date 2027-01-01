extends RefCounted
## Default sounds for a domino's animation, set in the Sound studio ("Use for"). Kept as the knob values in
## data/sfx/defaults.json (user://sfx in an exported game, which wins). An event with no sound is silent.

const Synth = preload("res://scripts/sfx/sfx_synth.gd")
const EVENTS := ["damage", "heal", "spell", "guard", "buff", "debuff", "draw", "discard"]

static var _streams := {}
static var _last := {}


static func dir() -> String:
	return "res://data/sfx" if OS.has_feature("editor") else "user://sfx"


static func all() -> Dictionary:
	var out := {}
	for d in ["res://data/sfx", "user://sfx"]:
		var path: String = d + "/defaults.json"
		if FileAccess.file_exists(path):
			var data = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary:
				out.merge(data, true)
	return out


## Set (or with an empty sound, remove) the default of an event.
static func assign(event: String, sound: Dictionary) -> bool:
	var data := all()
	if sound.is_empty():
		data.erase(event)
	else:
		data[event] = sound.duplicate()
	DirAccess.make_dir_recursive_absolute(dir())
	var file := FileAccess.open(dir() + "/defaults.json", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	_streams.clear()
	return true


static func play(host: Node, event: String) -> void:
	# several at once (drawing five dominoes) sound once
	if event == "" or Time.get_ticks_msec() - int(_last.get(event, -1000)) < 80:
		return
	_last[event] = Time.get_ticks_msec()
	if not _streams.has(event):
		var data := all()
		_streams[event] = Synth.render(data[event]) if data.has(event) else null
	if _streams[event] == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = _streams[event]
	p.bus = "Effects"
	p.finished.connect(p.queue_free)
	host.add_child(p)
	p.play()
