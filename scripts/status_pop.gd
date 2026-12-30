extends Control
## The flash over a status icon when the status is gained or lost. Art, if present: a strip of square frames in one row,
## images/effects/status_add.png and status_remove.png (no remove strip: the add one plays backwards). Without art a
## ring grows (gained) or shrinks (lost).

const ADD_PATH := "res://images/effects/status_add.png"
const REMOVE_PATH := "res://images/effects/status_remove.png"
const TIME := 0.45

var gained := true
var _t := 0.0
var _strip: Texture2D = null
var _backwards := false


func setup(is_gain: bool) -> void:
	gained = is_gain
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := ADD_PATH if gained else REMOVE_PATH
	if not gained and not ResourceLoader.exists(path):
		path = ADD_PATH
		_backwards = true
	if ResourceLoader.exists(path):
		_strip = load(path)


func _process(delta: float) -> void:
	_t += delta / TIME
	if _t >= 1.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _strip != null:
		var side := _strip.get_height()
		var frames := maxi(_strip.get_width() / side, 1)
		var i := mini(int(_t * frames), frames - 1)
		if _backwards:
			i = frames - 1 - i
		draw_texture_rect_region(_strip, Rect2(-side / 2.0, -side / 2.0, side, side), Rect2(i * side, 0, side, side))
		return
	var p := _t if gained else 1.0 - _t
	var color := Color(1.0, 0.86, 0.3) if gained else Color(0.75, 0.78, 0.85)
	color.a = 1.0 - _t
	draw_arc(Vector2.ZERO, 4.0 + 16.0 * p, 0.0, TAU, 32, color, 2.0)
