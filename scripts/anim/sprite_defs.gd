extends RefCounted
## Where the character sprites come from (see anim_sprite.gd and actor.gd).
##
## Each character is an AnimatedSprite2D SCENE that you make in the Godot editor:
##     scenes/sprites/player_sprite.tscn        scenes/sprites/enemy_sprite.tscn
## Select its AnimatedSprite2D, open the SpriteFrames panel at the bottom and make one ANIMATION per pose, named after the
## pose (idle, slash, lunge, summon, cast, jump, damage ... any name works as a step in an action sequence, see actions.gd).
## Cut the sprite sheet with "Add Frames from Sprite Sheet" and set each animation's speed (FPS) and loop. Nothing else
## is needed here: the game plays the animations of the scene's SpriteFrames.
##   Offset   the Inspector's Offset moves the sprite so that its FEET are at the node's origin (0, 0), the spot the character stands on
##   Flip H   mirrors a sheet that faces the wrong way
##   Metadata "height" (Inspector > Metadata, a float): how far the head is above the feet, where the HP tag sits. Without it
##            the top of the idle frame is used.
## A pose without an animation is not an error: it is acted out from the idle frame with a little motion, so the game works
## before any art is drawn. The enemy's OPTIONAL poses are skipped when it has no animation for them.
## No scene, or a scene with no SpriteFrames yet, is the still image (images/battler_sprites/player_still.png, enemy_still.png) as it always was.

const POSES := ["idle", "slash", "lunge", "summon", "cast", "jump", "damage", "stab", "defend", "evade", "fall", "rise"]

## shift: moves the drawn character, in board pixels (a tile is 32 x 16 px, the board is drawn at 2x), on top of the scene's Offset.
## + is right / down. It only lines the art up with the base (Game.CH), so it never changes where a run goes: that is always
## from base to base. player: 2 tiles up. enemy: 2 tiles down.
## scene: the AnimatedSprite2D scene.  needs: files the scene uses, it is only loaded when they all exist (the sheet), so a
## missing sheet is not an error.  still: the old single image.  optional: poses this side may leave out.
const DEFS := {
	"p": {"scene": "res://scenes/sprites/player_sprite.tscn", "needs": ["res://images/battler_sprites/player_sheet.png"],
			"still": "res://images/battler_sprites/player_still.png", "optional": [], "shift": Vector2(-4.0, -40.0)},
	"c": {"scene": "res://scenes/sprites/enemy_sprite.tscn", "needs": [],
			"still": "res://images/battler_sprites/enemy_still.png", "optional": ["lunge", "summon", "cast", "jump"], "shift": Vector2(8.0, 20.0)},
}

## Every enemy can have a scene of its own, named after it: "Gruff Hare" is scenes/sprites/enemies/gruff_hare.tscn. An enemy
## without one uses the "c" scene above, so every enemy shares one sprite until you make more.
const ENEMY_DIR := "res://scenes/sprites/enemies/"


## The scene path an enemy would have, whether it exists or not.
static func enemy_scene_path(title: String) -> String:
	return ENEMY_DIR + title.to_lower().replace(" ", "_") + ".tscn"


## The enemy's own scene, or "" if it has none.
static func enemy_scene(title: String) -> String:
	var path := enemy_scene_path(title)
	return path if ResourceLoader.exists(path) else ""

const STILL_DIR := "res://images/battler_sprites/"


## What an enemy's "sprite" may be: a scene in ENEMY_DIR, or a single picture in STILL_DIR.
static func enemy_art_names() -> Array:
	var out := []
	if DirAccess.dir_exists_absolute(ENEMY_DIR):
		for f in ResourceLoader.list_directory(ENEMY_DIR):
			if f.ends_with(".tscn"):
				out.append(f)
	for f in ResourceLoader.list_directory(STILL_DIR):
		if f.ends_with(".png") and not f.begins_with("player"):
			out.append(f)
	return out


static func enemy_art_path(art: String) -> String:
	return (ENEMY_DIR if art.ends_with(".tscn") else STILL_DIR) + art


## The sprite of an enemy: its chosen art, or (art "") the scene named after its title, or the shared one.
static func enemy_art(art: String, title: String):
	var Sprite = load("res://scripts/anim/anim_sprite.gd")
	var still: Texture2D = load(DEFS.c.still) if ResourceLoader.exists(DEFS.c.still) else null
	if art != "" and ResourceLoader.exists(enemy_art_path(art)):
		if art.ends_with(".tscn"):
			return Sprite.new("c", still, enemy_art_path(art))
		var sprite = Sprite.new("c", load(enemy_art_path(art)))
		sprite.use_frames(null, Vector2.ZERO, true, false, -1.0)      # the picture, not the shared scene
		return sprite
	return Sprite.new("c", still, enemy_scene(title))


## How long a pose lasts (seconds) when it is acted out because it has no animation.
const POSE := {
	"idle": {"sec": 1.0},
	"slash": {"sec": 0.32},
	"lunge": {"sec": 0.25},
	"summon": {"sec": 0.55},
	"cast": {"sec": 0.42},
	"jump": {"sec": 0.2},
	"damage": {"sec": 0.3},
	"stab": {"sec": 0.35},
	"defend": {"sec": 0.4},
	"evade": {"sec": 0.3},
	"fall": {"sec": 0.4},
	"rise": {"sec": 0.4},
}
const DEFAULT_POSE_SEC := 0.3

## Used when there is neither a scene nor a still image.
const DEFAULT_SIZE := Vector2(32.0, 48.0)

## An action sequence counts time in frames of 1/60 s ("hold the last frame for 30 frames").
const FRAME_SEC := 1.0 / 60.0
