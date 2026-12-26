extends RefCounted
## Effect tiles: squares of the board that do something to you when one of your dominoes is put on them (they are used up).
## They are a layer of their own next to the conditional tiles (game.tiles): game.specials is cell -> kind.
## A kind is a row of KINDS: its name, the text of its tooltip, its colour on the board, a one or two letter mark and the number:
## "n" for a fixed one, or "lo" and "hi" when each tile has its own number in that range (Game.special_n).
## To add a kind: a row here and a branch in Game._trigger_special.

const KINDS := {
	"heal": {"name": "Heal tile", "text": "Heals %d HP", "n": 5, "color": Color(0.45, 0.78, 1.0), "mark": "+"},
	"fury": {"name": "Fury tile", "text": "Gain %d Fury", "lo": 2, "hi": 3, "color": Color(1.0, 0.62, 0.2), "mark": "F+"},
	"impair": {"name": "Impair tile", "text": "Apply %d Impair to yourself", "n": 1, "color": Color(0.68, 0.5, 0.92), "mark": "F-"},
	"hurt": {"name": "Spike tile", "text": "Deals %d%% of your max HP to you", "lo": 5, "hi": 10, "color": Color(0.85, 0.2, 0.2), "mark": "-"},
	"draw": {"name": "Draw tile", "text": "Draw %d domino", "n": 1, "color": Color(1.0, 0.9, 0.3), "mark": "D"},
	"enhance": {"name": "Enhance tile", "text": "Enhance %d for the domino put on it", "n": 1, "color": Color(0.45, 1.0, 0.9), "mark": "E"},
	"discard": {"name": "Discard tile", "text": "Discard %d random domino from your hand", "n": 1, "color": Color(0.58, 0.58, 0.64), "mark": "X"},
}
const ORDER := ["heal", "fury", "impair", "hurt", "draw", "discard", "enhance"]

## Some conditional tiles (Game.tiles) also give the domino put on them a bonus, a number of its own in this range:
## Boost on a pink (attack) tile, Fortitude for that one skill on a green (skill) tile. The others only restrict.
const BONUS_LO := 2
const BONUS_HI := 5
const BONUS_CHANCE := 20       # percent of the conditional tiles that have a bonus
## What rises from a tile with a bonus, by the tile's type: the name TileFx draws it by (art with that name replaces the
## dots) and the colour of the dots.
const BONUS_FX := {
	"attack": {"kind": "boost", "color": Color(1.0, 0.3, 0.4)},
	"skill": {"kind": "fortitude", "color": Color(0.55, 1.0, 0.45)},
}

const START_MIN := 2          # effect tiles at the start of a battle: START_MIN to START_MAX
const START_MAX := 5
const TURN_CHANCE := 0.25     # chance that a new one appears at the start of each turn
const MAX_ON_BOARD := 10
const MARGIN := 2             # they stay this many cells away from the characters


static func valid(kind: String) -> bool:
	return KINDS.has(kind)


## A number from lo to hi that belongs to one square of one battle. It is worked out, not stored, so it survives saving.
## salt: for a second number of the same square that does not follow the first.
static func roll(lo: int, hi: int, battle_seed: int, battle: int, cell: Vector2, salt: String = "tile_n") -> int:
	return lo + posmod(hash("%s:%d:%d:%d:%d" % [salt, battle_seed, battle, int(cell.x), int(cell.y)]), hi - lo + 1)


## "Heal tile: heals 5 HP" for the tooltip. n: the number of this tile.
static func tooltip(kind: String, n: int) -> String:
	if not KINDS.has(kind):
		return ""
	var k: Dictionary = KINDS[kind]
	return "%s: %s" % [k.name, (k.text as String) % n]
