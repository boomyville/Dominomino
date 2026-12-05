extends RefCounted
## A character on the board: its sprite, the pose it is in, and where it is standing right now.
## main.gd draws it every frame (draw). The Choreographer (choreographer.gd) changes it: it sets poses and tweens
## `offset` and `lift` for the movement steps of an action sequence.
##
## Everything is in board pixels (main.gd draws the board at 2x): offset is how far the character has moved from its
## starting spot, lift is how high it is above the ground.
## When a pose has no strip of frames the character is drawn from its still image with a little motion, so the game works
## before any art is drawn.

const AnimSprite = preload("res://scripts/anim/anim_sprite.gd")

var who := "p"
var sprite
var pose := "idle"
var pose_t0 := 0               # Time.get_ticks_msec() when the pose started
var pose_scale := 1.0          # animation speed scale when it started (slow 1.75 ... fast 0.5)
var react := ""                # a reaction ("damage") drawn over the pose until it is over, the pose carries on under it
var react_t0 := 0
var react_scale := 1.0
var offset := Vector2.ZERO     # tweened by the Choreographer
var lift := 0.0                # tweened by the Choreographer


func _init(side: String, still: Texture2D) -> void:
	who = side
	sprite = AnimSprite.new(side, still)


func set_pose(pn: String, scale: float) -> void:
	pose = pn
	pose_t0 = Time.get_ticks_msec()
	pose_scale = maxf(scale, 0.01)


func start_reaction(pn: String, scale: float) -> void:
	react = pn
	react_t0 = Time.get_ticks_msec()
	react_scale = maxf(scale, 0.01)


## Back to standing at the starting spot.
func reset() -> void:
	pose = "idle"
	react = ""
	offset = Vector2.ZERO
	lift = 0.0
	pose_t0 = Time.get_ticks_msec()
	pose_scale = 1.0


## Is it doing something (so it should not fade away while a domino is being chosen)?
func is_active() -> bool:
	return pose != "idle" or react != "" or offset != Vector2.ZERO or lift != 0.0


## Start a pose. Returns how many real seconds the step has to wait for it, or -1.0 if this side has no such pose and may
## skip it (the enemy's optional poses without art).
func begin(pn: String, scale: float) -> float:
	if not sprite.playable(pn):
		return -1.0
	set_pose(pn, scale)
	return sprite.length(pn) * scale


## Draw the character. centre: the middle of its footprint, toward: unit vector to the other character, alpha: 1 normal.
func draw(canvas: CanvasItem, centre: Vector2, toward: Vector2, alpha: float) -> void:
	var now := Time.get_ticks_msec()
	var pn := pose
	var t := float(now - pose_t0) / 1000.0 / pose_scale
	if react != "":
		var rt := float(now - react_t0) / 1000.0 / react_scale
		if rt >= sprite.length(react):
			react = ""
		else:
			pn = react
			t = rt
	var span: float = sprite.length(pn)
	var p := clampf(t / span, 0.0, 1.0) if span > 0.0 else 1.0
	var s := sin(PI * p)

	# a pose without a strip is acted out from the still image
	var jiggle := Vector2.ZERO
	var tilt := 0.0
	var squash := Vector2.ONE
	var tint := Color(1.0, 1.0, 1.0, alpha)
	var acted: bool = pn != "idle" and not sprite.strips.has(pn)
	if acted:
		match pn:
			"slash":
				jiggle = toward * 8.0 * s
				tilt = 0.45 * s * signf(toward.x)
			"lunge":
				jiggle = toward * 10.0 * s
			"summon":
				squash = Vector2(1.0 + 0.06 * s, 1.0 + 0.1 * s)
				jiggle = Vector2(0.0, -3.0 * s)
			"cast":
				jiggle = Vector2(0.0, -2.0 * s)
				tint = tint.lerp(Color(1.0, 1.0, 0.6, alpha), 0.6 * s)
			"jump":
				squash = Vector2(1.0 - 0.05 * s, 1.0 + 0.1 * s)
			"damage":
				jiggle = Vector2(sin(p * 40.0) * 3.0 * (1.0 - p), 0.0)
				tint = tint.lerp(Color(1.0, 0.3, 0.3, alpha), 0.7 * (1.0 - p))

	var feet: Vector2 = (centre + Vector2(0.0, 4.0) + offset + jiggle - Vector2(0.0, lift)).round()
	var fr := Vector2(sprite.frame)
	canvas.draw_set_transform(feet, tilt, squash)
	var tex: Texture2D = sprite.texture(pn)
	if tex != null:
		canvas.draw_texture_rect_region(tex, Rect2(Vector2(-fr.x / 2.0, -fr.y), fr), sprite.region(pn, t), tint)
	else:
		var r := Rect2(Vector2(-12.0, -40.0), Vector2(24.0, 40.0))
		canvas.draw_rect(r, Color(1.0, 1.0, 1.0, alpha))
		canvas.draw_rect(r, Color(0.0, 0.0, 0.0, alpha), false, 1.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if acted:
		_draw_extras(canvas, pn, feet, fr, toward, p, alpha)


## The marks that go with an acted-out pose: the swish of a slash, the ring of a summon or a cast.
func _draw_extras(canvas: CanvasItem, pn: String, feet: Vector2, fr: Vector2, toward: Vector2, p: float, alpha: float) -> void:
	var chest := feet - Vector2(0.0, fr.y * 0.55)
	match pn:
		"slash":
			if p > 0.3:
				var sweep := clampf((p - 0.3) / 0.5, 0.0, 1.0)
				var a0 := toward.angle() - 1.1
				var c := chest + toward * 14.0
				canvas.draw_arc(c, 16.0, a0, a0 + 2.2 * sweep, 12, Color(0.0, 0.0, 0.0, alpha), 3.0)
				canvas.draw_arc(c, 16.0, a0, a0 + 2.2 * sweep, 12, Color(1.0, 1.0, 1.0, alpha), 1.0)
		"summon":
			canvas.draw_arc(feet, 6.0 + 16.0 * p, 0.0, TAU, 24, Color(0.0, 0.0, 0.0, alpha * (1.0 - p)), 1.0)
		"cast":
			canvas.draw_arc(chest, 4.0 + 14.0 * p, 0.0, TAU, 20, Color(0.0, 0.0, 0.0, alpha * (1.0 - p)), 1.0)
