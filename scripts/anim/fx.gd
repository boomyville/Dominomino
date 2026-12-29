extends RefCounted
## One effect animation playing on a character (made by Choreographer.start_fx, drawn by main.gd on top of the board).
## It follows the character it is on, so it stays with them if they are still moving.

const FxLibrary = preload("res://scripts/anim/fx_library.gd")

var actor                      # the Actor it plays on
var frames: SpriteFrames = null
var anim := ""                 # which animation of the frames, "" = drawn as a plain shape (fallback)
var shape := "ring"            # the plain shape
var anchor := "center"         # FxLibrary.POSITIONS: "top" | "center" | "bottom"
var offset := Vector2.ZERO     # board pixels from the anchor (the effect's own y and the step's offset)
var zoom := 1.0
var mirror := false
var t0 := 0                    # Time.get_ticks_msec() when it started
var speed := 1.0               # animation speed scale (slow 1.75 ... fast 0.5)
var length := 0.3              # seconds one play takes at normal speed


## on_actor: the Actor. fx_name: scenes/fx/<fx_name>.tres. opts: the options of the step (actions.gd). anim_scale: Choreographer.scale_now().
func _init(on_actor, fx_name: String, opts: Dictionary, anim_scale: float) -> void:
	actor = on_actor
	speed = maxf(anim_scale, 0.01)
	t0 = Time.get_ticks_msec()
	frames = FxLibrary.frames(fx_name)
	var own := FxLibrary.placing(frames)
	anchor = str(opts.get("at", own.at))
	anchor = str(FxLibrary.OLD_NAMES.get(anchor, anchor))
	zoom = float(opts.get("scale", 1.0))
	offset = Vector2(0.0, own.y) * zoom + FxLibrary.vector_of(opts.get("offset", null))
	mirror = bool(opts.get("flip", own.flip))
	anim = FxLibrary.anim_name(frames)
	if anim != "":
		length = FxLibrary.length(frames, anim)
	else:
		shape = FxLibrary.kind(fx_name)
		length = FxLibrary.fallback_sec(shape)


## Real seconds one play takes.
func length_real() -> float:
	return length * speed


func _t() -> float:
	return float(Time.get_ticks_msec() - t0) / 1000.0 / speed


func done() -> bool:
	return _t() >= length


## Where it is drawn: the top, middle or bottom of the character's picture, plus the offset.
func position() -> Vector2:
	var body: Vector2 = actor.sprite.body()
	var y := (body.x + body.y) / 2.0
	if anchor == "bottom":
		y = body.y
	elif anchor == "top":
		y = body.x
	return actor.last_feet + Vector2(0.0, y) + offset


func draw(canvas: CanvasItem) -> void:
	var t := _t()
	var pos := position().round()
	if anim == "":
		_draw_shape(canvas, pos, clampf(t / maxf(length, 0.001), 0.0, 1.0))
		return
	var tex: Texture2D = FxLibrary.frame_at(frames, anim, t)
	if tex == null:
		return
	var size := tex.get_size() * zoom
	canvas.draw_set_transform(pos, 0.0, Vector2(-1.0 if mirror else 1.0, 1.0))
	canvas.draw_texture_rect(tex, Rect2(-size / 2.0, size), false)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The plain shape of an effect without frames: black outline and white fill like the rest of the board, p is 0..1 through it.
func _draw_shape(canvas: CanvasItem, pos: Vector2, p: float) -> void:
	var fade := 1.0 - clampf((p - 0.55) / 0.45, 0.0, 1.0)
	match shape:
		"slash":
			var strokes := [[Vector2(-14.0, -12.0), Vector2(14.0, 12.0), 0.0], [Vector2(14.0, -12.0), Vector2(-14.0, 12.0), 0.25]]
			for s in strokes:
				var grow := clampf((p - float(s[2])) / 0.4, 0.0, 1.0)
				var a: Vector2 = pos + s[0] * zoom
				var b: Vector2 = a + (s[1] - s[0]) * zoom * grow
				canvas.draw_line(a, b, Color(0.0, 0.0, 0.0, fade), 4.0)
				canvas.draw_line(a, b, Color(1.0, 1.0, 1.0, fade), 2.0)
		"burst":
			var r := (6.0 + 24.0 * p) * zoom
			canvas.draw_circle(pos, r, Color(1.0, 0.85, 0.3, 0.85 * fade))
			canvas.draw_arc(pos, r, 0.0, TAU, 24, Color(0.0, 0.0, 0.0, fade), 2.0)
			for i in 8:
				var dir := Vector2.from_angle(TAU * float(i) / 8.0)
				canvas.draw_line(pos + dir * r, pos + dir * (r + 8.0 * zoom * p), Color(0.0, 0.0, 0.0, fade), 2.0)
		_:
			var r2 := (4.0 + 16.0 * p) * zoom
			canvas.draw_arc(pos, r2, 0.0, TAU, 20, Color(0.0, 0.0, 0.0, fade), 3.0)
			canvas.draw_arc(pos, r2, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, fade), 1.0)
