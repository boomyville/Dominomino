extends Control
## Shown during a battle sandbox fight (battle_sandbox.gd): Restart and Setup buttons, and the result at the end.
## It is part of the HUD, under its windows: Settings and the like cover it.

signal restart_pressed
signal setup_pressed

const UiThemes = preload("res://scripts/ui_themes.gd")

var bar := HBoxContainer.new()
var shade := ColorRect.new()
var result_l := Label.new()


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
	_button(box, "Back to setup", setup_pressed)

	bar.position = Vector2(370, 6)
	add_child(bar)
	_button(bar, "Restart fight", restart_pressed)
	_button(bar, "Setup", setup_pressed)


func update(game, intro: bool = false) -> void:
	shade.visible = game.ended
	bar.visible = not game.ended and not intro       # (nothing but the battlers during the opening)
	if game.ended:
		result_l.text = "You win" if game.foe.hp <= 0 else "You lose"


func _button(parent: Control, text: String, sig: Signal) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): sig.emit())
	parent.add_child(b)
