extends Control
## The outline around a domino in the hand, drawn by a shader behind it. It follows the shape of the picture, flat or
## slanted: solid red when selected, a glowing yellow line when it can be played, green when it can be played for free.

const SELECTED := {"color": Color(0.95, 0.1, 0.1), "width": 4.0, "glow": 0.0}
const PLAYABLE := {"color": Color(1.0, 0.85, 0.1), "width": 2.0, "glow": 5.0}
const FREE := {"color": Color(0.2, 0.95, 0.3), "width": 2.0, "glow": 5.0}
const SHADER := preload("res://shaders/domino_outline.gdshader")

var style: Dictionary = {}      # one of the three above, {} = no outline
var _points := PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	material = ShaderMaterial.new()
	material.shader = SHADER


## points: the corners of the domino's picture, in order round it (4 to 6 of them), in the parent's pixels.
func show_outline(points: PackedVector2Array, new_style: Dictionary) -> void:
	if points == _points and new_style == style:
		return
	_points = points
	style = new_style
	visible = not style.is_empty()
	if not visible:
		return
	var six := points.duplicate()
	while six.size() < 6:
		six.append(six[six.size() - 1])
	material.set_shader_parameter("points", six)
	material.set_shader_parameter("count", points.size())
	material.set_shader_parameter("line_color", style.color)
	material.set_shader_parameter("width", style.width)
	material.set_shader_parameter("glow", style.glow)
	material.set_shader_parameter("hollow", style.get("hollow", false))
	# Godot skips drawing a Control whose own rectangle is off the screen: reach from its corner to past the shape
	var reach := Vector2.ZERO
	for p in points:
		reach = Vector2(maxf(reach.x, p.x), maxf(reach.y, p.y))
	size = reach + Vector2.ONE * (style.width + style.glow)
	queue_redraw()


func _draw() -> void:
	if style.is_empty() or _points.is_empty():
		return
	var box := Rect2(_points[0], Vector2.ZERO)
	for p in _points:
		box = box.expand(p)
	draw_rect(box.grow(style.width + style.glow), Color.WHITE)
