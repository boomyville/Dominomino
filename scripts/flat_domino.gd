extends Control
## A flat domino picture (pick window cards, and the "ghost" that follows the pointer while dragging).

const DominoArt = preload("res://scripts/domino_art.gd")

var a := 0
var b := 0
var ang := 0.0
var inverted := false
var dot_tex: Texture2D = null
var look: Dictionary = {}   # DominoArt.sides(): ranges, unstable / volatile marks and the level tag
## How big it is drawn (1 = the 48 x 24 of the hand, 2.5 = the picture of the info panel).
@export var zoom := 1.0:
	set(v):
		zoom = v
		custom_minimum_size = Vector2(60, 42) * zoom
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(60, 42) * zoom     # room above the domino for the level tag
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_domino(pips_a: int, pips_b: int, turn: float = 0.0, black: bool = false, sides: Dictionary = {}) -> void:
	a = pips_a
	b = pips_b
	look = sides
	ang = turn
	inverted = black
	queue_redraw()


func _draw() -> void:
	DominoArt.draw_flat(self, size / 2.0 + Vector2(0, 8) * zoom, ang, a, b, inverted, dot_tex, look, zoom)
