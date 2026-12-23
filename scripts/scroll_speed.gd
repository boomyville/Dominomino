extends Node
## Autoload. Scales how far a mouse wheel notch or a touchpad swipe scrolls (Settings.scroll_speed, 1.0 = Godot's own).
## It changes the event before the controls get it, so every list and text box follows. Dragging with a finger is left alone.

const Settings = preload("res://scripts/settings.gd")

const WHEEL := [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]


func _input(event: InputEvent) -> void:
	scale(event)


static func scale(event: InputEvent) -> void:
	if event is InputEventMouseButton and WHEEL.has(event.button_index):
		# (some platforms send 0 for "one notch")
		event.factor = (event.factor if event.factor > 0.0 else 1.0) * Settings.scroll_speed
	elif event is InputEventPanGesture:
		event.delta *= Settings.scroll_speed
