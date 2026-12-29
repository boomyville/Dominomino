extends Control
## One status on a combatant tag: its icon with its number as a small subscript (Nano font).

const Icons = preload("res://scripts/icons.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const FONT = preload("res://fonts/Nano.fnt")
const FONT_SIZE := 14

var kind := ""
var num := ""


func setup(icon_kind: String, number: String) -> void:
	kind = icon_kind
	num = number
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := 0.0
	if num != "":
		w = FONT.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x - 3.0
	custom_minimum_size = Vector2(Icons.SIZE + 2 + maxf(w, 0.0), Icons.SIZE + 5)


func _draw() -> void:
	var pill = UiThemes.pal().get("cap_bg")      # (the icons are black: dark themes put a light patch behind them)
	if pill != null:
		draw_rect(Rect2(0, 0, Icons.SIZE + 2, Icons.SIZE + 2), pill)
	draw_texture_rect(Icons.texture(kind), Rect2(1, 1, Icons.SIZE, Icons.SIZE), false)
	if num == "":
		return
	# (Nano's digits sit in rows 1 to 10 of its 14 px cell, and its base is 0: the position given is the cell's top)
	var at := Vector2(Icons.SIZE - 2, Icons.SIZE - 6)
	var w := FONT.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_rect(Rect2(at.x - 1, at.y, w + 1, 11), Color(0.08, 0.07, 0.07, 0.9))
	draw_string(FONT, at, num, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)
