extends RefCounted
## One character's 2D animated sprite. It reads the SpriteFrames of the character's AnimatedSprite2D scene (sprite_defs.gd),
## made in the Godot editor: every animation is a pose. It only knows what a pose looks like and how long it lasts. Where
## the character stands and what it is doing now is the Actor's job (actor.gd).

const SpriteDefs = preload("res://scripts/anim/sprite_defs.gd")

var side := "p"                  # "p" the player, "c" the enemy
var frames_res: SpriteFrames = null     # the animations (poses) from the scene, if there is one
var still: Texture2D = null      # the single image the game always had
var offset := Vector2.ZERO       # the AnimatedSprite2D's Offset: where the frames are drawn from the feet
var centered := true             # the AnimatedSprite2D's Centered
var flip := false                # the AnimatedSprite2D's Flip H
var height := 40.0               # how tall the character is above its feet
var shift := Vector2.ZERO        # moves the character on the board (sprite_defs.gd)
var _body := Vector2.ZERO        # cache of body()


## scene_path: a scene of its own (an enemy's), "" for the one in sprite_defs.gd.
func _init(who: String, still_tex: Texture2D, scene_path: String = "") -> void:
	side = who
	still = still_tex
	var def: Dictionary = SpriteDefs.DEFS[who]
	shift = def.shift
	var scene: String = scene_path if scene_path != "" else def.scene
	var usable: bool = ResourceLoader.exists(scene)
	for f in def.needs:
		if not ResourceLoader.exists(f):
			usable = false
	var override := -1.0
	if usable:
		var packed = load(scene)
		if packed is PackedScene:
			var node = packed.instantiate()
			if node is AnimatedSprite2D:
				if node.has_meta("height"):
					override = float(node.get_meta("height"))
				use_frames(node.sprite_frames, node.offset, node.centered, node.flip_h, override)
			node.free()
	if frames_res == null:
		use_frames(null, Vector2.ZERO, true, false, -1.0)


## Use these animations (the scene does this, tests do it with a SpriteFrames they build). height_override < 0: the top of the idle frame.
func use_frames(sf: SpriteFrames, off: Vector2, is_centered: bool, mirrored: bool, height_override: float) -> void:
	frames_res = sf
	offset = off
	centered = is_centered
	flip = mirrored
	_body = Vector2.ZERO
	if height_override > 0.0:
		height = height_override
	elif frames_res != null:
		var tex: Texture2D = frame_texture("idle", 0.0)
		height = maxf(8.0, -frame_rect(tex).position.y) if tex != null else 40.0
	elif still != null:
		height = float(still.get_height())
	else:
		height = 40.0


## Does this pose have an animation with frames?
func has_frames(pose: String) -> bool:
	return frames_res != null and frames_res.has_animation(pose) and frames_res.get_frame_count(pose) > 0


## May this side leave the pose out? (the enemy's lunge, summon, cast and jump)
func is_optional(pose: String) -> bool:
	return SpriteDefs.DEFS[side].optional.has(pose)


## Will a step that asks for this pose show something? An animation always; otherwise only a pose this side may not skip
## (those are acted out from the idle frame).
func playable(pose: String) -> bool:
	return has_frames(pose) or not is_optional(pose)


## Seconds one play of the pose takes at normal speed: its frames' durations at the animation's speed (FPS).
func length(pose: String) -> float:
	if has_frames(pose):
		var units := 0.0
		for i in frames_res.get_frame_count(pose):
			units += frames_res.get_frame_duration(pose, i)
		return units / maxf(0.01, frames_res.get_animation_speed(pose))
	return float(SpriteDefs.POSE.get(pose, {"sec": SpriteDefs.DEFAULT_POSE_SEC}).sec)


## The animation to draw for a pose: itself, else idle, else the first animation there is, else "" (the still image).
func _base(pose: String) -> String:
	if has_frames(pose):
		return pose
	if has_frames("idle"):
		return "idle"
	if frames_res != null:
		for n in frames_res.get_animation_names():
			if frames_res.get_frame_count(n) > 0:
				return n
	return ""


## The frame to draw t seconds into the pose. A pose without an animation shows an idle frame. A looping animation repeats,
## the others stay on their last frame.
func frame_texture(pose: String, t: float) -> Texture2D:
	var pn := _base(pose)
	if pn == "":
		return still
	var n: int = frames_res.get_frame_count(pn)
	var speed: float = maxf(0.01, frames_res.get_animation_speed(pn))
	var tt := maxf(0.0, t)
	if frames_res.get_animation_loop(pn):
		var total := length(pn)
		tt = fmod(tt, total) if total > 0.0 else 0.0
	var acc := 0.0
	for i in n:
		acc += frames_res.get_frame_duration(pn, i) / speed
		if tt < acc:
			return frames_res.get_frame_texture(pn, i)
	return frames_res.get_frame_texture(pn, n - 1)


## Where the picture of the character really is: (top, bottom) of what is drawn in the first idle frame, as y relative to
## the point the frame is placed on (+ is down). A frame has empty space around the art and the scene's Offset need not put
## the feet on that point, so effects (fx.gd) go by this and not by the frame or `height`.
func body() -> Vector2:
	if _body == Vector2.ZERO:
		_body = Vector2(-height, 0.0)
		var tex: Texture2D = frame_texture("idle", 0.0)
		var img: Image = tex.get_image() if tex != null else null
		if img != null:
			if img.is_compressed():
				img.decompress()
			var used := img.get_used_rect()
			if used.has_area():
				var top := frame_rect(tex).position.y
				_body = Vector2(top + used.position.y, top + used.end.y)
	return _body


## Where to draw a frame, relative to the character's feet.
func frame_rect(tex: Texture2D) -> Rect2:
	var size := tex.get_size()
	if frames_res == null:
		return Rect2(Vector2(-size.x / 2.0, -size.y), size)
	return Rect2(offset - (size / 2.0 if centered else Vector2.ZERO), size)
