extends RefCounted
## One character's 2D animated sprite: the still image plus a strip of frames for every pose that has art
## (res://images/sprites/<player|enemy>/<pose>.png, see sprite_defs.gd). It only knows what a pose looks like and how long
## it lasts. Where the character stands and what it is doing now is the Actor's job (actor.gd).

const SpriteDefs = preload("res://scripts/anim/sprite_defs.gd")

var side := "p"                  # "p" the player, "c" the enemy
var still: Texture2D = null      # the single image the game always had
var strips := {}                 # pose -> Texture2D, only the poses that have a file
var frame := Vector2i.ZERO       # the size of one frame


func _init(who: String, still_tex: Texture2D) -> void:
	side = who
	still = still_tex
	var def: Dictionary = SpriteDefs.DEFS[who]
	var size: Vector2i = def.frame
	if size == Vector2i.ZERO:
		size = Vector2i(still.get_width(), still.get_height()) if still != null else SpriteDefs.DEFAULT_FRAME
	frame = size
	for pose in SpriteDefs.POSES:
		var path: String = SpriteDefs.strip_path(who, pose)
		if ResourceLoader.exists(path):
			var t = load(path)
			if t is Texture2D:
				strips[pose] = t


## Does this pose have art (a strip, or for idle the still image)?
func has_art(pose: String) -> bool:
	return strips.has(pose) or (pose == "idle" and still != null)


## May this side leave the pose out? (the enemy's lunge, summon, cast and jump)
func is_optional(pose: String) -> bool:
	return SpriteDefs.DEFS[side].optional.has(pose)


## Will a step that asks for this pose show something? Drawn art always; otherwise only a pose this side may not skip
## (those are acted out from the still image).
func playable(pose: String) -> bool:
	return strips.has(pose) or not is_optional(pose)


func frames(pose: String) -> int:
	if strips.has(pose):
		var tex: Texture2D = strips[pose]
		return maxi(1, int(float(tex.get_width()) / float(maxi(1, frame.x))))
	return 1


## Seconds one play of the pose takes at normal speed.
func length(pose: String) -> float:
	var spec: Dictionary = SpriteDefs.POSE[pose]
	if strips.has(pose):
		return float(frames(pose)) / float(spec.fps)
	return float(spec.sec)


func texture(pose: String) -> Texture2D:
	if strips.has(pose):
		return strips[pose]
	return still


## The part of the texture to draw t seconds into the pose: the frame, or the whole still image.
func region(pose: String, t: float) -> Rect2:
	if not strips.has(pose):
		return Rect2(0.0, 0.0, float(frame.x), float(frame.y))
	var n := frames(pose)
	var spec: Dictionary = SpriteDefs.POSE[pose]
	var i := int(maxf(0.0, t) * float(spec.fps))
	if spec.loop:
		i = i % n
	else:
		i = mini(i, n - 1)
	return Rect2(float(i * frame.x), 0.0, float(frame.x), float(frame.y))
