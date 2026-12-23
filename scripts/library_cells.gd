extends Control
## The tick boxes of one Library row in columns mode, drawn (not one node each: there are thousands).

signal box_clicked(index: int)

var _pressed_at := Vector2.INF
var ticks: Array = []       # one bool per column
var column := 80            # width of a column
var offset := 0.0:          # how far the columns are scrolled sideways
	set(v):
		offset = v
		queue_redraw()


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS     # (the row under it still gets the click and is highlighted)


## The column whose tick box is at this point, -1 for none. (A little room around the box counts.)
func box_at(at: Vector2) -> int:
	var i := floori((at.x + offset) / column)
	if i < 0 or i >= ticks.size():
		return -1
	var centre := Vector2((i + 0.5) * column - offset, size.y / 2.0)
	return i if absf(at.x - centre.x) <= 16 and absf(at.y - centre.y) <= 16 else -1


## A click is a press and a release on the same spot, so dragging the list over a box does nothing.
func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_pressed_at = get_global_transform() * event.position
	else:
		var i := box_at(event.position)
		if i >= 0 and _pressed_at.distance_to(get_global_transform() * event.position) < 8:
			box_clicked.emit(i)
		_pressed_at = Vector2.INF


func _draw() -> void:
	var on := get_theme_icon("checked", "CheckBox")
	var off := get_theme_icon("unchecked", "CheckBox")
	for i in ticks.size():
		var icon := on if ticks[i] else off
		var at := Vector2(i * column - offset + (column - icon.get_width()) / 2.0, (size.y - icon.get_height()) / 2.0)
		draw_texture(icon, at.round(), Color.WHITE if ticks[i] else Color(1, 1, 1, 0.35))
