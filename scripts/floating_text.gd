extends Label
## A number or word that floats up from a character and fades ("+5 shield", "Blocked"), or (start_number) a damage / healing
## number in the big White font that pops up and is lobbed away from the other character, fading as it goes.

const Settings = preload("res://scripts/settings.gd")

const DAMAGE_TINT := Color(1.0, 0.3, 0.3)
const HEAL_TINT := Color(0.4, 1.0, 0.45)

const NUMBER_W := 90.0         # the number's box: it is centred in it, so the font does not have to be known yet
const NUMBER_H := 24.0
const LOB_SIDE := 64.0         # how far it is thrown sideways
const LOB_UP := 100.0          # the parabola: y = -LOB_UP * t + LOB_DROP * t * t  (t from 0 to 1): up first, then it falls
const LOB_DROP := 140.0


var follow := Callable()      # the screen position of the thing it is over (a character's head): it moves with it, see track()
var _follow0 := Vector2.ZERO
var _origin := Vector2.ZERO    # where it is without its animation
var _anim := Vector2.ZERO      # its animation (the rise, or the throw): tweened


## Stay where it is in the world: when the camera moves, so does the popup. f returns the screen position of the point that it
## is over; it is called now and every frame.
func track(f: Callable) -> void:
	follow = f
	_follow0 = f.call()


func _process(_delta: float) -> void:
	var cam := Vector2.ZERO
	if follow.is_valid():
		cam = follow.call() - _follow0
	position = _origin + _anim + cam


func start(txt: String, pos: Vector2) -> void:
	text = txt
	theme_type_variation = &"CounterText"
	add_theme_color_override("font_outline_color", Color.WHITE)
	add_theme_constant_override("outline_size", 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_origin = pos - Vector2(get_minimum_size().x / 2.0, 0)
	position = _origin
	var dur := 1.1 * clampf(Settings.speed_scale(), 0.5, 1.75)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_anim:y", -28.0, dur)
	tw.tween_property(self, "modulate:a", 0.0, dur).set_ease(Tween.EASE_IN)
	tw.finished.connect(queue_free)


## A damage (red) or healing (green) number. It pops up at pos, then flies in a parabola to the side `away` (-1 left, +1 right:
## away from the other character) and fades out while it moves.
func start_number(txt: String, pos: Vector2, tint: Color, away: float) -> void:
	text = txt
	theme_type_variation = &"HeadingText"
	add_theme_color_override("font_color", tint)
	add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	add_theme_constant_override("shadow_offset_x", 1)
	add_theme_constant_override("shadow_offset_y", 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	custom_minimum_size = Vector2(NUMBER_W, NUMBER_H)
	var box := Vector2(NUMBER_W, maxf(NUMBER_H, get_combined_minimum_size().y))  # a tall font makes the label taller
	size = box
	pivot_offset = box / 2.0
	var origin := pos - box / 2.0
	_origin = origin
	position = origin
	scale = Vector2(0.4, 0.4)
	var dur := 1.0 * clampf(Settings.speed_scale(), 0.5, 1.75)
	var pop := create_tween()
	pop.tween_property(self, "scale", Vector2(1.35, 1.35), 0.1 * dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(self, "scale", Vector2.ONE, 0.1 * dur)
	var fly := create_tween()
	fly.tween_method(_fly.bind(away), 0.0, 1.0, dur)
	fly.finished.connect(queue_free)


## One frame of the throw: t is 0 to 1. It fades from the moment it starts to move.
func _fly(t: float, away: float) -> void:
	_anim = Vector2(away * LOB_SIDE * t, -LOB_UP * t + LOB_DROP * t * t)
	modulate.a = 1.0 - clampf((t - 0.15) / 0.85, 0.0, 1.0)
