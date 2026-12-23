extends Control
## A flat domino picture (pick window cards, and the "ghost" that follows the pointer while dragging).

const DominoArt = preload("res://scripts/domino_art.gd")
const Settings = preload("res://scripts/settings.gd")

var a := 0
var b := 0
var ang := 0.0
var inverted := false
var dot_tex: Texture2D = null
var look: Dictionary = {}   # DominoArt.sides(): ranges, unstable / volatile marks and the level tag
## Use the pixel art even at zoom 1 (the dragged domino of a very long hand). Small pictures stay as they are.
var in_hand := false
## How big it is drawn (1 = the 48 x 24 of the hand, with room above it for the level tag; 2.5 = the picture of the info
## panel, which has no room above it: its level badge sits on the bottom-right corner).
@export var zoom := 1.0:
	set(v):
		zoom = v
		_fit()
		queue_redraw()


func _ready() -> void:
	_fit()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _fit() -> void:
	custom_minimum_size = Vector2(60, 42) if zoom == 1.0 else Vector2(56, 30) * zoom


func set_domino(pips_a: int, pips_b: int, turn: float = 0.0, black: bool = false, sides: Dictionary = {}) -> void:
	a = pips_a
	b = pips_b
	look = sides
	ang = turn
	inverted = black
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0 + Vector2(0, 8) if zoom == 1.0 else size / 2.0
	if in_hand and Settings.slant_hand:      # the dragged domino looks like the ones in the hand
		DominoArt.draw_slant(self, c, ang, a, b, inverted, look, zoom)
	else:
		DominoArt.draw_flat(self, c, ang, a, b, inverted, dot_tex, look, zoom, in_hand or zoom > 1.0)
