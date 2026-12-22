extends RefCounted
## The playable characters. "categories" decides which class dominoes (domino_schema.gd CLASS_CATEGORIES) a character
## can be offered. Add a row for each new character.

const DEFAULT := "fighter"
const DEFAULT_CATEGORIES := ["melee", "blade", "sword"]
const LIST := {
	"fighter": {"name": "Fighter", "categories": DEFAULT_CATEGORIES},
}


static func categories(id: String) -> Array:
	return LIST.get(id, LIST[DEFAULT]).categories
