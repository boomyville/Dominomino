extends RefCounted
## Action sequences: what a character does on screen while a domino (or an enemy action) happens.
##
## A sequence is a list of steps. A step is a name ("slash") or a list with a number (["jump", 60]).
## Distances are board pixels (the board is drawn at 2x) and time is counted in frames of 1/60 s.
##
##   MOVES    ["move_to_enemy", 24]   run at the other character and stop 24 px short of them ("move_to_target" is the same
##                                    step; for an enemy the other character is you)
##            ["advance", 24]         move 24 px toward the other character instead
##            ["jump", 60]            rise 60 px (the jump pose plays) and stay up until return_to_base
##            "return_to_base"        go back to the starting spot and height
##   MOVING THE TARGET (or the user: "on" says who. A character that is not at its base when the sequence ends goes back)
##            ["push", 24]            push the target back 24 px, away from the user ("knockback" is the same step)
##            ["push", 12, {"times": 3}]   three pushes of 12 px one after the other (36 px in all)
##            ["lift", 40]            put the target 40 px above the ground (0 is the ground, negative is below it)
##            ["move", [10, -6]]      put the user at [x, y] board pixels from its base ([0, 0] is the base)
##            "target_to_base"        the target goes back to its base and the ground (same as ["return_to_base", {"on": "target"}])
##            Every move takes these options (all optional):
##              "on":    "target" | "user" | "player" | "enemy". The default is the target for push, lift and target_to_base,
##                       and the user for the other moves ("on": "user" on a push is a recoil)
##              "sec":   how long it takes, in seconds          "speed": or how fast, in board pixels per second
##              "wait":  false: the next step starts at once (a push while the explosion plays). A new move of the same
##                       character replaces one that is still going; the sequence waits for them all before it ends
##   POSES    "slash" "lunge" "summon" "cast" "damage" "stab" "defend" "evade" "fall" "rise"
##                                    play that pose once and wait for it to finish; the sprite stays on its last frame
##            ["hold", 30]            wait 30 frames (1/60 s each) on that last frame. Does nothing if the pose before it
##                                    was skipped (the enemy has no art for a pose it may leave out)
##   EFFECTS  "damage_enemy"          the domino's effects happen NOW, up to and including the next attack, so the damage
##            ("damage_player" for    numbers pop out here: one per hit, so a triple hit shows damage, damage, damage
##            an enemy; "hit" is      (a multi-hit domino plays its last slash or cast pose again between the hits)
##            ["damage_enemy", {"then": ["slash"]}]  the next hits use these poses instead, taking turns with the first
##            the same step)
##            "effects"                everything that is left of the domino's effects happens now
##            any other name that is an animation of the character's SpriteFrames (made in the editor) plays that animation
##   EFFECT   ["fx", "slash_hit", {...}]   an effect animation (scenes/fx/slash_hit.tres, see scenes/fx/README.md) plays on the target
##            or the user, on top of the board, as part of the sequence. The options are all optional:
##              "on":       "target" (the default: the other character) | "user" | "player" | "enemy"
##              "at":       where on the character it plays: "top" | "center" | "bottom" (default: the effect's own)
##              "offset":   [x, y] board pixels from there
##              "scale":    1.0 bigger or smaller        "flip": true  mirrors it
##              "wait":     true (default) the next step waits until the animation is over | false: it does not wait | a number:
##                          the next step starts after that many frames (1/60 s), so the damage can pop out in the middle of it
##              "tint":     a color ("#ff6060" or "red") the character's sprite flashes with, fading out (RPG Maker's flash).
##                          Without a name ["fx", "", {"tint": "#6060ff"}] it only flashes.
##              "tint_sec": how long the flash lasts (default 0.25)
##            A sequence waits for its effect animations to finish before the next domino starts.
##   SOUND    ["sound", "sword_hit"]    a sound from the Sound studio. Does not wait; plays again at each hit of a multi-hit
##   SCREEN   ["shake", {"sec": 0.3, "power": 4, "dir": "both"}]        the whole screen shakes. power: board pixels at the
##                          start (it dies away). dir: "x" | "y" | "both" | degrees (0 = left-right, 90 = up-down)
##            ["shake_target", {"sec": 0.3, "power": 4, "dir": "x"}]   only a character ("on" as for fx, default "target")
##            ["flash_screen", {"color": "#ff0000a0", "sec": 0.25, "fade": "out"}]   the last two digits are the alpha;
##                          "color" may also be [r, g, b, a] in 0..1. fade: "out" | "in" (builds up, then ends) | "inout"
##            ["flash_target", {"color": "#ffffff", "sec": 0.25}]      the character's shape in that colour, fading out
##            All four take "wait" like fx, and "sec" follows the animation speed setting.
##   STAGE    "hide_board" / "show_board"   the board (not the characters) fades out / back in ({"sec": 0.3, "wait": true})
##            "camera_target" / "camera_reset"   the camera pans to the target, then back where it was
##            "wait_fx"                      wait until every effect animation and move started so far is over
##   WAIT     "wait" in an fx or screen step can also be a part of its length: "60%"
##   HITS     A multi-hit domino plays the effect and screen steps after its last strike pose again at every hit, except
##            those "on": "user". "each_hit": true or false on a step says otherwise.
##   Whatever the sequence did not run happens when it ends, so a domino can never lose an effect.
##
## A domino can write its own in its row in dominoes.json:
##     "anim":  [["move_to_enemy", 24], ["jump", 60], "slash", "damage_enemy", "return_to_base"]   (normal speeds)
##     "quick": ["slash"]                                                                          (animation speed Fast)
## "anim" can also name a template with its holes filled in (templates.gd, data/animation_templates.json):
##     "anim":  {"template": "melee", "hit": "Slash1"}
## Without them the sequence comes from what the domino does (ATTACK, SKILL, SUMMON below).
## Animation speed Instant plays no sequences at all, the effects just happen.

const Templates = preload("res://scripts/anim/templates.gd")

const ATTACK := [["move_to_enemy", 24], "slash", "damage_enemy", "return_to_base"]
const ATTACK_QUICK := ["slash"]
const SKILL := ["cast", "effects"]
const SKILL_QUICK := ["cast"]
## Dominoes that make dominoes: summon, hold the last frame for 30 frames, then cast.
const SUMMON := ["summon", ["hold", 30], "cast", "effects"]
const SUMMON_QUICK := ["summon"]
const SUMMONERS := ["gen", "addhand"]

const FOE_ATTACK := [["move_to_target", 24], "slash", "damage_player", "return_to_base"]
const FOE_ATTACK_QUICK := ["slash"]
const FOE_SUMMONERS := ["mill", "junk"]

## Every step name a sequence may use.
const STEPS := ["slash", "lunge", "summon", "cast", "damage", "stab", "defend", "evade", "fall", "rise", "jump", "move_to_enemy", "move_to_target", "advance",
		"return_to_base", "target_to_base", "push", "knockback", "lift", "move", "hold", "wait", "damage_enemy", "damage_player", "hit",
		"effects", "fx", "sound", "shake", "shake_target", "flash_screen", "flash_target",
		"hide_board", "show_board", "camera_target", "camera_reset", "wait_fx"]
## The shake and flash steps: how long each takes when it does not say ("sec"), and the colour of the flashes.
const SCREEN_SEC := {"shake": 0.3, "shake_target": 0.3, "flash_screen": 0.25, "flash_target": 0.25}
const SCREEN_COLOR := {"flash_screen": "#ffffffc0", "flash_target": "#ffffff"}


## The sequence of a domino kind (a DominoData). quick: animation speed Fast, or a domino played inside another one.
static func for_domino(data, quick: bool) -> Array:
	var row: Dictionary = data.row
	if quick and row.has("quick"):
		return row.quick
	var own = row.get("anim")
	if Templates.is_ref(own):
		return Templates.steps_of(own, quick)
	if own != null and not quick:
		return own
	if data.has_attack():
		return ATTACK_QUICK if quick else ATTACK
	for k in SUMMONERS:
		if data.has_effect(k):
			return SUMMON_QUICK if quick else SUMMON
	return SKILL_QUICK if quick else SKILL


## The sequence of one enemy intent ({k: "atk" | "blk" | ...}, see foe.gd).
static func for_foe(kind: String, quick: bool) -> Array:
	if kind == "atk" or kind == "lifeatk":
		return FOE_ATTACK_QUICK if quick else FOE_ATTACK
	if FOE_SUMMONERS.has(kind):
		return SUMMON_QUICK if quick else SUMMON
	return SKILL_QUICK if quick else SKILL


static func step_name(step) -> String:
	if step is Array:
		return str(step[0])
	return str(step)


static func step_arg(step):
	if step is Array and step.size() > 1 and not (step[1] is Dictionary):
		return step[1]
	return null


## The options of a step: ["fx", "slash_hit", {"wait": 6}] has {"wait": 6}. A step without a number can have them second:
## ["target_to_base", {"sec": 0.3}]. A step without any has {}.
static func step_opts(step) -> Dictionary:
	if step is Array and step.size() > 2 and step[2] is Dictionary:
		return step[2]
	if step is Array and step.size() > 1 and step[1] is Dictionary:
		return step[1]
	return {}


static func number(value, fallback: float) -> float:
	if value == null:
		return fallback
	return float(value)


## Without "each_hit": the screen's effects are played again at every hit of a multi-hit, a character's only on the target.
static func repeats_by_default(sname: String, on: String) -> bool:
	if sname == "shake" or sname == "flash_screen":
		return true
	return on != "user"


static func valid_step(step) -> bool:
	return STEPS.has(step_name(step))
