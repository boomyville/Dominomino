extends Control
## Sound studio (dev tool): title screen > Developer > Sound studio. Saves a .wav to play and a .json to edit again.

const Synth = preload("res://scripts/sfx/sfx_synth.gd")
const EventSounds = preload("res://scripts/sfx/event_sounds.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")

var sound := Synth.roll("Coin")
var speaker := AudioStreamPlayer.new()
var wave := OptionButton.new()
var title := LineEdit.new()
var saved := OptionButton.new()
var event_o := OptionButton.new()
var status := Label.new()
var sliders := {}


static func dir() -> String:
	return "res://data/sfx" if OS.has_feature("editor") else "user://sfx"


static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var studio: Control = load("res://scripts/sfx/sound_studio.gd").new()
	layer.add_child(studio)
	tree.root.add_child(layer)
	return studio


func _ready() -> void:
	add_to_group("music_studio")     # hushes the game's music
	theme = UiThemes.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiThemes.pal().clear
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(speaker)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(page)

	var presets := HFlowContainer.new()
	page.add_child(presets)
	for name in Synth.PRESETS:
		_button(presets, name, func():
			sound = Synth.roll(name)
			_show()
			play())
	var actions := HFlowContainer.new()
	page.add_child(actions)
	_button(actions, "Play", play)
	_button(actions, "Mutate", mutate)
	for w in Synth.WAVES:
		wave.add_item(w)
	wave.item_selected.connect(func(i): sound.wave = i; play())
	actions.add_child(wave)
	title.placeholder_text = "Sound name"
	title.custom_minimum_size.x = 160
	actions.add_child(title)
	_button(actions, "Save", save_sound)
	actions.add_child(saved)
	_button(actions, "Load", load_sound)
	_button(actions, "Close", func(): get_parent().queue_free())

	var defaults := HFlowContainer.new()
	page.add_child(defaults)
	var label_for := Label.new()
	label_for.text = "Default for"
	defaults.add_child(label_for)
	for e in EventSounds.EVENTS:
		event_o.add_item(e.capitalize())
	defaults.add_child(event_o)
	_button(defaults, "Use this sound", func(): _assign(sound))
	_button(defaults, "Hear default", func():
		var data: Dictionary = EventSounds.all()
		var e: String = EventSounds.EVENTS[event_o.selected]
		if data.has(e):
			sound.merge(data[e], true)
			_show()
			play()
		else:
			status.text = "No default set for %s." % e)
	_button(defaults, "Remove", func(): _assign({}))

	for k in Synth.KNOBS:
		var row := HBoxContainer.new()
		page.add_child(row)
		var label := Label.new()
		label.text = k.capitalize()
		label.custom_minimum_size.x = 130
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = Synth.KNOBS[k][0]
		slider.max_value = Synth.KNOBS[k][1]
		slider.step = 0.001
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(v): sound[k] = v)
		slider.drag_ended.connect(func(_c): play())
		row.add_child(slider)
		sliders[k] = slider
	page.add_child(status)
	_show()
	_list()


func _assign(what: Dictionary) -> void:
	var e: String = EventSounds.EVENTS[event_o.selected]
	var ok := EventSounds.assign(e, what)
	status.text = ("Default %s sound %s." % [e, "removed" if what.is_empty() else "set"]) if ok else "Could not save."


func play() -> void:
	speaker.stream = Synth.render(sound)
	speaker.play()


## Nudge every knob a little.
func mutate() -> void:
	for k in Synth.KNOBS:
		if k != "volume" and randf() < 0.5:
			var k_range: float = Synth.KNOBS[k][1] - Synth.KNOBS[k][0]
			sound[k] = clampf(sound[k] + randf_range(-0.05, 0.05) * k_range, Synth.KNOBS[k][0], Synth.KNOBS[k][1])
	_show()
	play()


func save_sound() -> void:
	var name := title.text.strip_edges().validate_filename()
	if name == "":
		status.text = "Give it a name first."
		return
	DirAccess.make_dir_recursive_absolute(dir())
	var base := "%s/%s" % [dir(), name]
	var file := FileAccess.open(base + ".json", FileAccess.WRITE)
	if file == null or Synth.render(sound).save_to_wav(base + ".wav") != OK:
		status.text = "Could not save."
		return
	file.store_string(JSON.stringify(sound))
	file.close()
	status.text = "Saved " + ProjectSettings.globalize_path(base + ".wav")
	_list()


func load_sound() -> void:
	if saved.selected < 0:
		return
	var name := saved.get_item_text(saved.selected)
	var data = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [dir(), name]))
	if data is Dictionary:
		sound.merge(data, true)
		title.text = name
		_show()
		play()


func _list() -> void:
	saved.clear()
	if DirAccess.dir_exists_absolute(dir()):
		for f in DirAccess.get_files_at(dir()):
			if f.ends_with(".json") and f != "defaults.json":
				saved.add_item(f.get_basename())


func _show() -> void:
	wave.select(int(sound.wave))
	for k in sliders:
		sliders[k].set_value_no_signal(sound[k])


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
