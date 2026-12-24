extends CanvasLayer
## Frames per second at the top of the screen, over everything, when Settings.show_fps is on.

const Settings = preload("res://scripts/settings.gd")

var label := Label.new()


func _init() -> void:
	layer = 100
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.visible = false
	add_child(label)


func _ready() -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 2)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _process(_delta: float) -> void:
	label.visible = Settings.show_fps
	if label.visible:
		label.text = "%d FPS" % Engine.get_frames_per_second()
