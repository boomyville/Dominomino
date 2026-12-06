extends Control
## Your energy as a number in a circle (under your info card).

const DIAMETER := 40.0
const FILL := Color(0.16, 0.18, 0.24, 0.95)
const EDGE := Color(0.78, 0.84, 0.95)

var value := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(DIAMETER, DIAMETER)
	size = custom_minimum_size


func set_value(n: int) -> void:
	if n == value:
		return
	value = n
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	draw_circle(c, DIAMETER / 2.0, FILL)
	draw_arc(c, DIAMETER / 2.0 - 1.0, 0.0, TAU, 48, EDGE, 2.0, true)
	var font := get_theme_default_font()
	var fs := get_theme_default_font_size()
	var text := str(value)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := (size.y - font.get_height(fs)) / 2.0 + font.get_ascent(fs)
	draw_string(font, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
