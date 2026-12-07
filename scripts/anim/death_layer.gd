extends Node2D
## Draws a dying enemy through its death shader (death_fx.gd). main.gd has one as a child, so it is scaled and moved with the
## board and drawn on top of it. It draws the frame the enemy last showed (the enemy is not drawn by main.gd while it is here)
## and animates the shader's `progress`: only the material changes while it plays, nothing is redrawn.

const DeathFx = preload("res://scripts/anim/death_fx.gd")

var active := false            # an enemy is dying or dead: main.gd does not draw it (until clear())
var _snap := {}
var _rect := Rect2()
var _feet := Vector2.ZERO
var _squash := Vector2.ONE
var _mat: ShaderMaterial = null


func _ready() -> void:
	visible = false


## The enemy is back (a new battle): draw it again.
func clear() -> void:
	active = false
	visible = false
	_snap = {}
	material = null


## Play the death of the actor (an Actor that has been drawn, see actor.gd last_tex). type: a key of DeathFx.TYPES. speed: the
## animation speed scale (1.0 normal, bigger = slower). away: which way dust goes, in the world. Returns true if a death played
## (false: there was nothing to play, and the enemy is still drawn as usual).
func play(actor, type: String, speed: float, away: Vector2) -> bool:
	var kind := DeathFx.pick(type)
	var shader := DeathFx.shader(kind)
	var snap := DeathFx.snapshot(actor.last_tex, actor.last_rect)
	if shader == null or snap.is_empty():
		return false
	_snap = snap
	_rect = actor.last_rect
	_feet = actor.last_feet
	_squash = actor.last_squash
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("progress", 0.0)
	_mat.set_shader_parameter("body", snap.body)
	# the texture is mirrored when the enemy faces the other way, so the wind is too
	_mat.set_shader_parameter("wind", Vector2(away.x * signf(_squash.x), away.y))
	material = _mat
	active = true
	visible = true
	queue_redraw()
	var tw := create_tween()
	tw.tween_method(_set_progress, 0.0, 1.0, DeathFx.seconds(kind) * speed)
	await tw.finished
	visible = false
	return true


func _set_progress(v: float) -> void:
	_mat.set_shader_parameter("progress", v)


func _draw() -> void:
	if _snap.is_empty():
		return
	var k: Vector2 = _rect.size / _snap.src
	var r := Rect2(_rect.position - Vector2(DeathFx.PAD_X, DeathFx.PAD_TOP) * k, _snap.size * k)
	draw_set_transform(_feet, 0.0, _squash)
	draw_texture_rect(_snap.tex, r, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
