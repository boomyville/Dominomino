extends RefCounted
## The playable classes (scripts/classes/). A run keeps its class id in Game.character; Game.hero() is the class itself.
## Add a row for each new class: the character selection screen shows them in this order.

const DEFAULT := "swordmaster"
const DEFAULT_CATEGORIES := ["swordmaster", "melee", "blade",
		"aggressive", "defensive", "gambler", "draw", "discard", "self-harm", "fury", "thorn", "debuff"]      # the default class's (swordmaster.gd)
const LIST := {
	"swordmaster": preload("res://scripts/classes/swordmaster.gd"),
	"ranger": preload("res://scripts/classes/ranger.gd"),
}


## The class with this id. An unknown id (a save from when there was only the "fighter") gets the default one.
static func hero(id: String):
	return LIST.get(id, LIST[DEFAULT]).new()


static func categories(id: String) -> Array:
	return hero(id).categories
