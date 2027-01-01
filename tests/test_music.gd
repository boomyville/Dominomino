extends SceneTree

const Song = preload("res://scripts/music/song.gd")

var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)


func _initialize() -> void:
	var song := Song.new()
	song.shuffle()
	var note := {"t": 0, "d": 2}
	check(song.midi_note(note) == 64, "major third")
	song.scale = "Minor"
	check(song.midi_note(note) == 63, "minor third")
	var copy := Song.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(song.to_dict())))
	check(copy.to_midi() == song.to_midi(), "save and load")
	var studio = load("res://scripts/music/music_studio.gd").open_over(self)
	await process_frame
	for i in 4:
		studio.show_track(i)
	for s in Song.SOUNDS:
		studio.player.song.sounds[0] = s
		studio.player.sound({"t": 0, "s": 0, "l": 4, "d": 0})
	for t in 4:
		for bar_name in Song.BARS[t]:
			studio.player.song.put_bar(t, 0, bar_name)
			check(studio.player.song.notes.all(func(n): return n.t != t or n.s >= 16 or n.s + n.l <= 16), bar_name + " fits its bar")
	for mood_name in Song.MOODS:
		studio.player.song.shuffle(mood_name)
		check(studio.player.song.notes.all(func(n): return n.d >= 0 and n.d < (3 if n.t == 3 else 15)), mood_name + " stays on the roll")
	studio.player.play()
	studio.player._process(1.0)
	check(studio.player.position > 0.0, "plays")
	print("CHECKS: %d  FAILURES: %d" % [checks, failures])
	quit(1 if failures else 0)
