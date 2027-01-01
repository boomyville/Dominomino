extends Control
## The title screen: New game, Load game, Achievements (later), Library, Developer, Settings, Quit game
## (Developer swaps the list for the dev tools and a Back button). It covers the whole screen
## (the HUD shows it with show_title) and only says which button was pressed.

signal new_game_pressed
signal load_game_pressed
signal achievements_pressed
signal library_pressed
signal simulator_pressed
signal settings_pressed
signal create_domino_pressed
signal domino_chat_pressed
signal anim_studio_pressed
signal fx_viewer_pressed
signal music_studio_pressed
signal sound_studio_pressed
signal enemy_creator_pressed
signal relic_creator_pressed
signal event_editor_pressed
signal battle_sandbox_pressed
signal quit_pressed

const UiThemes = preload("res://scripts/ui_themes.gd")

var load_b: Button
var seed_edit: LineEdit
var achievements_b: Button
var bg: ColorRect
var main_box: VBoxContainer
var dev_box: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = ColorRect.new()
	bg.color = UiThemes.pal().clear
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)
	var title := Label.new()
	title.text = "DOMINO DOMINION"
	title.theme_type_variation = &"DisplayHeading"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "a domino deckbuilder"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	box.add_child(gap)
	main_box = _column(box)
	dev_box = _column(box)
	dev_box.visible = false
	var tools := GridContainer.new()       # two columns: one is too tall
	tools.columns = 2
	tools.add_theme_constant_override("h_separation", 10)
	tools.add_theme_constant_override("v_separation", 10)
	dev_box.add_child(tools)
	_button(tools, "Battle sandbox", battle_sandbox_pressed)
	_button(tools, "Simulator", simulator_pressed)
	_button(tools, "Animation studio", anim_studio_pressed)
	_button(tools, "Effect viewer", fx_viewer_pressed)
	_button(tools, "Music studio", music_studio_pressed)
	_button(tools, "Sound studio", sound_studio_pressed)
	_button(tools, "Create a domino", create_domino_pressed)
	_button(tools, "Domino chatbot", domino_chat_pressed)
	_button(tools, "Enemy creator", enemy_creator_pressed)
	_button(tools, "Artifact creator", relic_creator_pressed)
	_button(tools, "Event editor", event_editor_pressed)
	var back := _plain_button(dev_box, "Back")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(show_developer.bind(false))
	visibility_changed.connect(func(): if not visible: show_developer(false))
	box = main_box
	_button(box, "New game", new_game_pressed)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "Seed (optional)"
	seed_edit.tooltip_text = "Leave empty for a random seed. Numbers or any text: the same seed gives the same map, events, shops and rewards."
	seed_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_edit.max_length = 18
	seed_edit.custom_minimum_size = Vector2(240, 32)
	seed_edit.text_submitted.connect(func(_t): new_game_pressed.emit())
	box.add_child(seed_edit)
	load_b = _button(box, "Load game", load_game_pressed)
	achievements_b = _button(box, "Achievements", achievements_pressed)
	achievements_b.disabled = true
	achievements_b.tooltip_text = "Coming soon"
	_button(box, "Library", library_pressed)
	_plain_button(box, "Developer").pressed.connect(show_developer.bind(true))
	_button(box, "Settings", settings_pressed)
	var quit_b := _button(box, "Quit game", quit_pressed)
	quit_b.visible = not OS.has_feature("web")       # a web page cannot close itself


## The seed typed in the box: a number is used as it is, any other text is turned into one. -1 when the box is empty.
func chosen_seed() -> int:
	var s := seed_edit.text.strip_edges()
	if s.is_empty():
		return -1
	if s.is_valid_int():
		return absi(int(s))
	return absi(hash(s)) % 1000000000


## The developer tools in place of the main list, or back.
func show_developer(on: bool) -> void:
	main_box.visible = not on
	dev_box.visible = on


func _column(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	parent.add_child(v)
	return v


func _button(parent: Control, text: String, sig: Signal) -> Button:
	var b := _plain_button(parent, text)
	b.pressed.connect(func(): sig.emit())
	return b


func _plain_button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 38)
	parent.add_child(b)
	return b


## Load game only works when there is a saved run.
func set_has_save(value: bool) -> void:
	if load_b != null:
		load_b.disabled = not value


## The theme was changed.
func restyle() -> void:
	if bg != null:
		bg.color = UiThemes.pal().clear
