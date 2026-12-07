extends "res://scripts/combatant.gd"
## The enemy: a Combatant with a level, a name and the intents it has planned for its next turn.

const NAMES := ["Gruff Hare", "Bone Rabbit", "Iron Hare", "Void Rabbit", "Warlord Hare"]
## Lives by enemy level (a level that is not listed has 1). With more than one the enemy comes back at full HP each time
## it is brought to 0, and is only defeated on its last life.
const LIVES_BY_LEVEL := {}

## How each enemy dies (a type of scripts/anim/death_fx.gd: fade, red_wipe, dust, burn, implode, pixelate, glitch or soul).
## An enemy that is not listed fades out.
const DEATH := {"Gruff Hare": "fade", "Bone Rabbit": "dust", "Iron Hare": "burn", "Void Rabbit": "soul", "Warlord Hare": "red_wipe"}
const DEFAULT_DEATH := "fade"

var lv := 1
var title := ""
var intent := []     # [{k: "atk" | "blk" | "lifeatk" | "discH" | "mill" | "junk", v}]


func _init(level: int = 1) -> void:
	var hit_points := 70 + (level - 1) * 10 + (level - 1) * (level - 1) * 5
	super(hit_points)
	lv = level
	lives = int(LIVES_BY_LEVEL.get(level, 1))
	title = NAMES[level - 1] if level <= NAMES.size() else "Hare Lord %d" % level


func death_type() -> String:
	return str(DEATH.get(title, DEFAULT_DEATH))


func get_state() -> Dictionary:
	var st := super()
	st["lv"] = lv
	st["title"] = title
	st["intent"] = intent.duplicate(true)
	return st


func set_state(s: Dictionary) -> void:
	super(s)
	lv = int(s.get("lv", lv))
	title = str(s.get("title", title))
	intent = s.get("intent", []).duplicate(true)
