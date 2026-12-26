extends Control
## A small bar chart for the Library's Stats tab: a title, one bar per label and the number above it.

const HEIGHT := 130

var title := ""
var labels: Array = []
var values: Array = []


func setup(title_: String, labels_: Array, values_: Array) -> void:
	title = title_
	labels = labels_
	values = values_
	custom_minimum_size = Vector2(maxf(280, labels.size() * 40), HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var fs := get_theme_default_font_size()
	draw_string(font, Vector2(0, fs), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.5))
	if values.is_empty():
		return
	var top := fs * 2 + 8.0                    # under the title and the number of the tallest bar
	var base := size.y - fs - 10.0
	var slot := size.x / values.size()
	var most := maxf(1.0, values.max())
	for i in values.size():
		var h: float = (base - top) * values[i] / most
		var x := i * slot
		draw_rect(Rect2(x + 4, base - h, slot - 8, h), Color(0.45, 0.7, 0.95))
		draw_string(font, Vector2(x, base - h - 3), str(values[i]), HORIZONTAL_ALIGNMENT_CENTER, slot, fs)
		draw_string(font, Vector2(x, size.y - 8), str(labels[i]), HORIZONTAL_ALIGNMENT_CENTER, slot, fs)
	draw_line(Vector2(0, base), Vector2(size.x, base), Color(1, 1, 1, 0.4))
