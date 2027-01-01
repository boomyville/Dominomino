extends Control
## Music studio (dev tool): title screen > Developer > Music studio. Songs are saved in user://songs.

const Song = preload("res://scripts/music/song.gd")
const MusicPlayer = preload("res://scripts/music/music_player.gd")
const GameMusic = preload("res://scripts/music/game_music.gd")
const PianoRoll = preload("res://scripts/music/piano_roll.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const DIR := "user://songs"

var player := MusicPlayer.new()
var roll := PianoRoll.new()
var title := LineEdit.new()
var saved := OptionButton.new()
var theme_slot := OptionButton.new()
var bpm := SpinBox.new()
var length := SpinBox.new()
var key := OptionButton.new()
var scales := OptionButton.new()
var mood := OptionButton.new()
var target := SpinBox.new()
var sound := OptionButton.new()
var volume := HSlider.new()
var bar_row := HFlowContainer.new()
var status := Label.new()


static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var studio: Control = load("res://scripts/music/music_studio.gd").new()
	layer.add_child(studio)
	tree.root.add_child(layer)
	return studio


func _ready() -> void:
	add_to_group("music_studio")
	theme = UiThemes.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiThemes.pal().clear
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(player)
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	add_child(page)

	var files := _row(page)
	title.placeholder_text = "Song name"
	title.custom_minimum_size.x = 180
	files.add_child(title)
	_button(files, "Save", save_song)
	files.add_child(saved)
	_button(files, "Load", func(): load_song(saved.get_item_text(saved.selected) if saved.selected >= 0 else ""))
	_button(files, "Export MIDI", export_midi)
	_button(files, "Close", func(): get_parent().queue_free())

	var themes := _row(page)
	for id in GameMusic.SLOTS:
		theme_slot.add_item(GameMusic.SLOTS[id])
	themes.add_child(theme_slot)
	_button(themes, "Use this song", use_as_theme)
	_button(themes, "Remove theme", remove_theme)

	var controls := _row(page)
	_button(controls, "Play", player.play)
	_button(controls, "Stop", func(): player.stop(); roll.queue_redraw())
	_spin(controls, "BPM", bpm, 50, 220, func(v): player.song.bpm = int(v))
	_spin(controls, "Bars", length, 1, 32, func(v): player.song.bars = int(v); target.max_value = v; roll.refresh())
	for k in Song.KEYS:
		key.add_item(k)
	key.item_selected.connect(func(i): player.song.key = i; roll.refresh())
	controls.add_child(key)
	for s in Song.SCALES:
		scales.add_item(s)
	scales.item_selected.connect(func(i): player.song.scale = scales.get_item_text(i); roll.refresh())
	controls.add_child(scales)
	for name in Song.MOODS:
		mood.add_item(name)
	controls.add_child(mood)
	_button(controls, "Shuffle", func():
		player.stop()
		player.song.shuffle(mood.get_item_text(mood.selected))
		_sync()
		roll.refresh())
	_button(controls, "Clear", func(): player.song.notes = []; roll.refresh())

	var tracks := _row(page)
	var group := ButtonGroup.new()
	for i in Song.TRACKS.size():
		var b := _button(tracks, Song.TRACKS[i], show_track.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == 0
	for name in Song.SOUNDS:
		sound.add_item(name)
	sound.item_selected.connect(func(i):
		player.song.sounds[roll.track] = sound.get_item_text(i)
		_hear())
	tracks.add_child(sound)
	var loud := Label.new()
	loud.text = "Volume"
	tracks.add_child(loud)
	volume.max_value = 100
	volume.custom_minimum_size = Vector2(100, 24)
	volume.value_changed.connect(func(v): player.song.volumes[roll.track] = int(v))
	volume.drag_ended.connect(func(_changed): _hear())
	tracks.add_child(volume)
	_spin(tracks, "Put premade in bar", target, 1, 4, func(_v): pass)
	page.add_child(bar_row)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	roll.player = player
	scroll.add_child(roll)
	page.add_child(status)
	status.text = "Drag to draw a note. Right click deletes."
	_sync()
	_list_songs()
	show_track(0)


func show_track(i: int) -> void:
	roll.track = i
	_sync_sound()
	for c in bar_row.get_children():
		c.queue_free()
	for bar_name in Song.BARS[i]:
		_button(bar_row, bar_name, func():
			player.song.put_bar(i, int(target.value) - 1, bar_name)
			roll.refresh())
	roll.refresh()


## One note, to try the track's sound (not while the song plays).
func _hear() -> void:
	if not player.playing:
		player.sound({"t": roll.track, "s": 0, "l": 4, "d": 0})


func _sync_sound() -> void:
	sound.disabled = roll.track == 3
	if roll.track < 3:
		sound.select(Song.SOUNDS.keys().find(player.song.sounds[roll.track]))
	volume.set_value_no_signal(player.song.volumes[roll.track])


func save_song() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(_path("json"), FileAccess.WRITE)
	if file == null:
		status.text = "Could not save."
		return
	file.store_string(JSON.stringify(player.song.to_dict()))
	file.close()
	status.text = "Saved " + ProjectSettings.globalize_path(_path("json"))
	_list_songs()


func load_song(song_name: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [DIR, song_name]))
	if not data is Dictionary:
		status.text = "Nothing to load."
		return
	player.stop()
	player.song.from_dict(data)
	title.text = song_name
	_sync()
	roll.refresh()


## The song as it is now (saved or not) becomes the theme of the picked slot.
func use_as_theme() -> void:
	var id: String = GameMusic.SLOTS.keys()[theme_slot.selected]
	var ok := GameMusic.assign(id, player.song.to_dict())
	status.text = ("%s theme set." if ok else "Could not set the %s theme.") % GameMusic.SLOTS[id]


func remove_theme() -> void:
	var id: String = GameMusic.SLOTS.keys()[theme_slot.selected]
	GameMusic.clear(id)
	status.text = "%s theme removed." % GameMusic.SLOTS[id]


func export_midi() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(_path("mid"), FileAccess.WRITE)
	if file == null:
		status.text = "Could not export."
		return
	file.store_buffer(player.song.to_midi())
	status.text = "Exported " + ProjectSettings.globalize_path(_path("mid"))


func _path(ext: String) -> String:
	var n := title.text.strip_edges().validate_filename()
	return "%s/%s.%s" % [DIR, n if n != "" else "untitled", ext]


func _list_songs() -> void:
	saved.clear()
	if not DirAccess.dir_exists_absolute(DIR):
		return
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			saved.add_item(f.get_basename())


func _sync() -> void:
	_sync_sound()
	var song: Song = player.song
	bpm.value = song.bpm
	length.value = song.bars
	target.max_value = song.bars
	key.select(song.key)
	scales.select(Song.SCALES.keys().find(song.scale))


func _row(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	parent.add_child(row)
	return row


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _spin(parent: Control, text: String, spin: SpinBox, low: int, high: int, changed: Callable) -> void:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	spin.min_value = low
	spin.max_value = high
	spin.value_changed.connect(changed)
	parent.add_child(spin)
