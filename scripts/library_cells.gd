extends Control
## The tick boxes of one Library row in columns mode, drawn (not one node each: there are thousands).

var ticks: Array = []       # one bool per column
var column := 80            # width of a column
var offset := 0.0:          # how far the columns are scrolled sideways
	set(v):
		offset = v
		queue_redraw()


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var on := get_theme_icon("checked", "CheckBox")
	var off := get_theme_icon("unchecked", "CheckBox")
	for i in ticks.size():
		var icon := on if ticks[i] else off
		var at := Vector2(i * column - offset + (column - icon.get_width()) / 2.0, (size.y - icon.get_height()) / 2.0)
		draw_texture(icon, at.round(), Color.WHITE if ticks[i] else Color(1, 1, 1, 0.35))
