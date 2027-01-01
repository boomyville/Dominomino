extends RefCounted
## The sounds saved in the Sound studio (data/sfx, or user://sfx in an exported game), by name. A name that is no saved
## sound but an event ("damage", "heal" ...) plays that event's default.

const EventSounds = preload("res://scripts/sfx/event_sounds.gd")

const DIRS := ["user://sfx", "res://data/sfx"]


static func names() -> Array:
	var out := []
	for dir in DIRS:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			var n := f.trim_suffix(".import")     # an exported game lists only the .import of a sound
			if n.ends_with(".wav") and not out.has(n.get_basename()):
				out.append(n.get_basename())
	out.sort()
	return out


static func stream(name: String) -> AudioStream:
	for dir in DIRS:
		var path := "%s/%s.wav" % [dir, name]
		if dir.begins_with("res:") and ResourceLoader.exists(path):
			return load(path)
		if FileAccess.file_exists(path):
			return AudioStreamWAV.load_from_file(path)     # saved just now, not imported yet
	return null


## Play once on the Effects volume; the player removes itself.
static func play(host: Node, name: String) -> void:
	var s := stream(name)
	if s == null and name in EventSounds.EVENTS:
		EventSounds.play(host, name)      # silent until a default is set
		return
	if s == null:
		push_warning("No sound called: %s" % name)
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "Effects"
	p.finished.connect(p.queue_free)
	host.add_child(p)
	p.play()
