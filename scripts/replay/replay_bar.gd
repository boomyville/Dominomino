extends CanvasLayer
## The controls over a run that is being watched. It also covers the screen, so that nothing of the game can be clicked.

signal play_toggled(on: bool)
signal next_pressed
signal speed_chosen(scale: float)
signal exit_pressed

const SPEEDS := [["1x", 1.0], ["2x", 0.5], ["4x", 0.25]]

var play_b: Button
var next_b: Button
var speed_b: OptionButton
var text_l: Label


func _init() -> void:
	layer = 50
	var cover := Control.new()
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(cover)
	cover.add_to_group("keyboard_overlay")
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)        # between the two fighters' panels
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(540, 0)
	cover.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	play_b = _button(row, "Pause", func():
		var on := play_b.text == "Play"
		play_b.text = "Pause" if on else "Play"
		play_toggled.emit(on))
	next_b = _button(row, "Next", func(): next_pressed.emit())
	speed_b = OptionButton.new()
	for s in SPEEDS:
		speed_b.add_item(s[0])
	speed_b.item_selected.connect(func(i): speed_chosen.emit(SPEEDS[i][1]))
	row.add_child(speed_b)
	text_l = Label.new()
	text_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_l.clip_text = true
	row.add_child(text_l)
	_button(row, "Exit replay", func(): exit_pressed.emit())


func _button(row: Control, text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(70, 30)
	b.pressed.connect(act)
	row.add_child(b)
	return b


func say(text: String) -> void:
	text_l.text = text
