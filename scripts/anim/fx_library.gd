extends RefCounted
## Where the effect animations come from (see fx.gd and the "fx" step in actions.gd).
##
## An effect animation is a SpriteFrames resource you make in the Godot editor, one file per effect:
##     scenes/fx/slash_hit.tres        scenes/fx/explosion.tres        scenes/fx/<any name you like>.tres
## It has ONE animation (the one called "play", else the first one that has frames). Cut a sprite sheet into it with
## "Add Frames from Sprite Sheet" in the SpriteFrames panel and set its speed (FPS), exactly like a character's poses.
## scenes/fx/README.md has the steps.
##
## An effect without frames yet (the templates, or a name with no file) is not an error: it is drawn with a plain shape so the
## game works before any art is made. A name that is in FALLBACK_KIND looks like that kind, any other name is a ring.

const DIR := "res://scenes/fx/"

## The shape drawn for an effect that has no frames: "slash" two crossing strokes, "burst" a flash that grows, "ring".
const FALLBACK_KIND := {"slash_hit": "slash", "explosion": "burst"}
const FALLBACK_SEC := {"slash": 0.3, "burst": 0.5, "ring": 0.35}


static func path(fx_name: String) -> String:
	return DIR + fx_name + ".tres"


## The effect's SpriteFrames, or null if there is no such file.
static func frames(fx_name: String) -> SpriteFrames:
	if fx_name == "":
		return null
	var p := path(fx_name)
	if not ResourceLoader.exists(p):
		push_warning("No effect animation at %s (a plain shape is drawn instead)" % p)
		return null
	var res = load(p)
	return res if res is SpriteFrames else null


## Where an effect plays, like the "position" of an RPG Maker MV animation.
const POSITIONS := ["top", "center", "bottom"]
const OLD_NAMES := {"head": "top", "chest": "center", "feet": "bottom"}


## An effect's own placing, kept as metadata in its file (the effect browser sets it): {"at": one of POSITIONS,
## "y": board pixels down from there, "flip": mirrored}. An "at", "offset" or "flip" on a step wins (y adds to offset).
static func placing(sf: SpriteFrames) -> Dictionary:
	if sf == null:
		return {"at": "center", "y": 0.0, "flip": false}
	return {"at": str(sf.get_meta("position", "center")), "y": float(sf.get_meta("y_offset", 0.0)),
			"flip": bool(sf.get_meta("flip", false))}


## The animation to play: "play" if it has frames, else the first one that has. "" if there is none (nothing drawn yet).
static func anim_name(sf: SpriteFrames) -> String:
	if sf == null:
		return ""
	if sf.has_animation("play") and sf.get_frame_count("play") > 0:
		return "play"
	for n in sf.get_animation_names():
		if sf.get_frame_count(n) > 0:
			return str(n)
	return ""


## Seconds one play takes at normal speed: the frames' durations at the animation's speed (FPS).
static func length(sf: SpriteFrames, anim: String) -> float:
	var units := 0.0
	for i in sf.get_frame_count(anim):
		units += sf.get_frame_duration(anim, i)
	return units / maxf(0.01, sf.get_animation_speed(anim))


## The frame to show t seconds into the animation (the last one after it is over, it never loops).
static func frame_at(sf: SpriteFrames, anim: String, t: float) -> Texture2D:
	var n: int = sf.get_frame_count(anim)
	var speed: float = maxf(0.01, sf.get_animation_speed(anim))
	var acc := 0.0
	for i in n:
		acc += sf.get_frame_duration(anim, i) / speed
		if t < acc:
			return sf.get_frame_texture(anim, i)
	return sf.get_frame_texture(anim, n - 1)


static func kind(fx_name: String) -> String:
	return str(FALLBACK_KIND.get(fx_name, "ring"))


static func fallback_sec(shape: String) -> float:
	return float(FALLBACK_SEC.get(shape, 0.35))


## A color from what a sequence says: a Color, "#ff6060", "red" or [r, g, b] / [r, g, b, a] in 0..1.
static func color_of(value) -> Color:
	if value is Color:
		return value
	if value is Array and value.size() >= 3:
		return Color(float(value[0]), float(value[1]), float(value[2]), float(value[3]) if value.size() > 3 else 1.0)
	return Color.from_string(str(value), Color.WHITE)


## A Vector2 from what a sequence says: a Vector2 or [x, y]. Anything else is zero.
static func vector_of(value) -> Vector2:
	if value is Vector2:
		return value
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return Vector2.ZERO
