extends RefCounted
## A character on the board: its sprite, the pose it is in, and where it is standing right now.
## main.gd draws it every frame (draw). The Choreographer (choreographer.gd) changes it: it sets poses and tweens
## `offset` and `lift` for the movement steps of an action sequence.
##
## Everything is in board pixels (main.gd draws the board at 2x): offset is how far the character has moved from its
## starting spot, lift is how high it is above the ground.
## When a pose has no animation the character is drawn from its idle frame (or still image) with a little motion, so the game
## works before any art is drawn.

const AnimSprite = preload("res://scripts/anim/anim_sprite.gd")
const Shake = preload("res://scripts/anim/shake.gd")

static var _shapes := {}       # frame texture -> the same shape in plain white, for start_cover()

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
var last_feet := Vector2.ZERO  # where its feet were drawn last (board pixels): effect animations (fx.gd) follow it
var last_tex: Texture2D = null # the frame it drew last, where it was drawn and how (for the death shader, death_layer.gd)
var last_rect := Rect2()
var last_squash := Vector2.ONE
var flash_color := Color.WHITE # a tint that fades out (the `tint` of an fx step), see start_flash()
var flash_t0 := 0
var flash_len := 0.0           # real seconds, 0 = none
var cover_color := Color.WHITE # a solid colour over the sprite's shape that fades out (the flash_target step), see start_cover()
var cover_t0 := 0
var cover_len := 0.0
var shake = null               # the Shake of the shake_target step, or null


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


## Tint the sprite with a color that fades out over `seconds` (real seconds). It multiplies the sprite, so a red flash reddens it;
## white changes nothing. The color's alpha is how strong it starts.
func start_flash(color: Color, seconds: float) -> void:
	flash_color = color
	flash_t0 = Time.get_ticks_msec()
	flash_len = maxf(seconds, 0.0)


## Paint the sprite's shape in a color that fades out over `seconds`. Unlike start_flash it covers the art, so white works.
func start_cover(color: Color, seconds: float) -> void:
	cover_color = color
	cover_t0 = Time.get_ticks_msec()
	cover_len = maxf(seconds, 0.0)


## How opaque the cover is now, 0 = none.
func cover_alpha() -> float:
	var t := float(Time.get_ticks_msec() - cover_t0) / 1000.0
	return cover_color.a * (1.0 - t / cover_len) if cover_len > 0.0 and t < cover_len else 0.0


static func shape_of(tex: Texture2D) -> Texture2D:
	if not _shapes.has(tex):
		var img: Image = tex.get_image()
		if img == null:
			return null
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var data := img.get_data()
		for i in range(0, data.size(), 4):
			data[i] = 255
			data[i + 1] = 255
			data[i + 2] = 255
		_shapes[tex] = ImageTexture.create_from_image(Image.create_from_data(img.get_width(), img.get_height(), false,
				Image.FORMAT_RGBA8, data))
	return _shapes[tex]


func _flashing() -> bool:
	return flash_len > 0.0 and float(Time.get_ticks_msec() - flash_t0) / 1000.0 < flash_len


## Back to standing at the starting spot.
func reset() -> void:
	pose = "idle"
	react = ""
	flash_len = 0.0
	cover_len = 0.0
	shake = null
	offset = Vector2.ZERO
	lift = 0.0
	pose_t0 = Time.get_ticks_msec()
	pose_scale = 1.0


## Is it doing something (so it should not fade away while a domino is being chosen)?
func is_active() -> bool:
	return pose != "idle" or react != "" or offset != Vector2.ZERO or lift != 0.0 or _flashing() \
			or cover_alpha() > 0.0 or (shake != null and not shake.done())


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

	# a pose without frames is acted out from the idle frame: a little motion, no tilt
	var jiggle := Vector2.ZERO
	var squash := Vector2.ONE
	var tint := Color(1.0, 1.0, 1.0, alpha)
	var acted: bool = pn != "idle" and not sprite.has_frames(pn)
	if acted:
		match pn:
			"slash":
				jiggle = toward * 8.0 * s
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

	if _flashing():
		var k := 1.0 - float(now - flash_t0) / 1000.0 / flash_len
		tint = tint.lerp(Color(flash_color.r, flash_color.g, flash_color.b, alpha), clampf(flash_color.a * k, 0.0, 1.0))

	var feet: Vector2 = (centre + Vector2(0.0, 4.0) + sprite.shift + offset + jiggle - Vector2(0.0, lift)).round()
	if shake != null:
		feet += shake.offset()
	last_feet = feet
	if sprite.flip:
		squash.x = -squash.x
	canvas.draw_set_transform(feet, 0.0, squash)
	var tex: Texture2D = sprite.frame_texture(pn, t)
	last_tex = tex
	last_squash = squash
	if tex != null:
		last_rect = sprite.frame_rect(tex)
		canvas.draw_texture_rect(tex, last_rect, false, tint)
		var cover := cover_alpha()
		var shape: Texture2D = shape_of(tex) if cover > 0.0 else null
		if shape != null:
			canvas.draw_texture_rect(shape, last_rect, false, Color(cover_color, cover * alpha))
	else:
		var r := Rect2(Vector2(-12.0, -40.0), Vector2(24.0, 40.0))
		last_rect = r
		canvas.draw_rect(r, Color(1.0, 1.0, 1.0, alpha))
		canvas.draw_rect(r, Color(0.0, 0.0, 0.0, alpha), false, 1.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if acted:
		_draw_extras(canvas, pn, feet, toward, p, alpha)


## The marks that go with an acted-out pose: the swish of a slash, the ring of a summon or a cast.
func _draw_extras(canvas: CanvasItem, pn: String, feet: Vector2, toward: Vector2, p: float, alpha: float) -> void:
	var body: Vector2 = sprite.body()
	var chest := feet + Vector2(0.0, lerpf(body.y, body.x, 0.55))
	match pn:
		"slash":
			if p > 0.3:
				var sweep := clampf((p - 0.3) / 0.5, 0.0, 1.0)
				var a0 := toward.angle() - 1.1
				var c := chest + toward * 14.0
				canvas.draw_arc(c, 16.0, a0, a0 + 2.2 * sweep, 12, Color(0.0, 0.0, 0.0, alpha), 3.0)
				canvas.draw_arc(c, 16.0, a0, a0 + 2.2 * sweep, 12, Color(1.0, 1.0, 1.0, alpha), 1.0)
		"summon":
			canvas.draw_arc(feet + Vector2(0.0, body.y), 6.0 + 16.0 * p, 0.0, TAU, 24, Color(0.0, 0.0, 0.0, alpha * (1.0 - p)), 1.0)
		"cast":
			canvas.draw_arc(chest, 4.0 + 14.0 * p, 0.0, TAU, 20, Color(0.0, 0.0, 0.0, alpha * (1.0 - p)), 1.0)
