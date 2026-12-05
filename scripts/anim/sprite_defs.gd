extends RefCounted
## Where the character sprites come from and how each pose plays (see anim_sprite.gd and actor.gd).
##
## A POSE is a horizontal strip of equally sized frames in its own PNG:
##     res://images/sprites/player/<pose>.png        res://images/sprites/enemy/<pose>.png
## The poses are idle, slash, lunge, summon, cast, jump and damage. The size of one frame is the size of the still image
## (res://images/player.png, enemy.png) unless a side sets "frame" below, and the number of frames is the strip's width
## divided by the frame width. Draw a 6 frame slash on a strip 6 frames wide and it just plays.
##
## A pose without a file is not an error. The player's poses (and the enemy's idle, slash and damage) are acted out
## from the still image with a little motion, so the game works with no art at all. The enemy's OPTIONAL poses are
## skipped when there is no strip for them: the enemy has no art for lunge, summon, cast or jump until you draw it.

const POSES := ["idle", "slash", "lunge", "summon", "cast", "jump", "damage"]

## dir: folder name under images/sprites.  still: the single image used for idle until idle.png exists.
## frame: size of one frame, Vector2i.ZERO = the size of the still image.  optional: poses this side may leave out.
const DEFS := {
	"p": {"dir": "player", "still": "res://images/player.png", "frame": Vector2i.ZERO, "optional": []},
	"c": {"dir": "enemy", "still": "res://images/enemy.png", "frame": Vector2i.ZERO,
			"optional": ["lunge", "summon", "cast", "jump"]},
}

## Used when there is neither a still image nor a frame size.
const DEFAULT_FRAME := Vector2i(32, 48)

## fps: frames per second of a strip.  loop: keeps repeating (idle, lunge) or stops on its last frame.
## sec: how long the pose lasts when it is acted out from the still image (no strip).
const POSE := {
	"idle": {"fps": 6.0, "loop": true, "sec": 1.0},
	"slash": {"fps": 20.0, "loop": false, "sec": 0.32},
	"lunge": {"fps": 12.0, "loop": true, "sec": 0.25},
	"summon": {"fps": 10.0, "loop": false, "sec": 0.55},
	"cast": {"fps": 12.0, "loop": false, "sec": 0.42},
	"jump": {"fps": 10.0, "loop": false, "sec": 0.2},
	"damage": {"fps": 12.0, "loop": false, "sec": 0.3},
}

## An action sequence counts time in frames of 1/60 s ("hold the last frame for 30 frames").
const FRAME_SEC := 1.0 / 60.0

static func strip_path(side: String, pose: String) -> String:
	return "res://images/sprites/%s/%s.png" % [DEFS[side].dir, pose]
