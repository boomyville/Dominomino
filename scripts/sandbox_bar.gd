extends Control
## Shown during a battle sandbox fight (battle_sandbox.gd): Restart and Setup buttons, and the result at the end.
## It is part of the HUD, under its windows: Settings and the like cover it.

signal restart_pressed
signal setup_pressed

const UiThemes = preload("res://scripts/ui_themes.gd")

var bar := HBoxContainer.new()
var shade := ColorRect.new()
var result_l := Label.new()
var back_buttons: Array = []      # "Setup" on the bar and "Back to setup" on the result


func _ready() -> void:
	theme = UiThemes.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 220
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	result_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_l.theme_type_variation = &"DisplayHeading"
	box.add_child(result_l)
	_button(box, "Restart", restart_pressed)
	var again := _button(box, "Back to setup", setup_pressed)

	bar.position = Vector2(370, 6)
	add_child(bar)
	_button(bar, "Restart fight", restart_pressed)
	var small := _button(bar, "Setup", setup_pressed)
	back_buttons = [small, again]


## The fight was started from a creator: the way back goes there.
func name_back(from_creator: bool) -> void:
	back_buttons[0].text = "Back" if from_creator else "Setup"
	back_buttons[1].text = "Back to creator" if from_creator else "Back to setup"


func update(game, intro: bool = false) -> void:
	shade.visible = game.ended
	bar.visible = not game.ended and not intro       # (nothing but the battlers during the opening)
	if game.ended:
		result_l.text = "You win" if game.foe.hp <= 0 else "You lose"


func _button(parent: Control, text: String, sig: Signal) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): sig.emit())
	parent.add_child(b)
	return b
