extends RefCounted
## Effect tiles: squares of the board that do something to you when one of your dominoes is put on them (they are used up).
## They are a layer of their own next to the conditional tiles (game.tiles): game.specials is cell -> kind.
## A kind is a row of KINDS: its name, the text of its tooltip, its colour on the board, a one or two letter mark and the number.
## To add a kind: a row here and a branch in Game._trigger_special.

const KINDS := {
	"heal": {"name": "Heal tile", "text": "Heals %d HP", "n": 5, "color": Color(0.45, 0.78, 1.0), "mark": "+"},
	"fury": {"name": "Fury tile", "text": "Gain %d Fury", "n": 1, "color": Color(1.0, 0.62, 0.2), "mark": "F+"},
	"impair": {"name": "Impair tile", "text": "Apply %d Impair to yourself", "n": 1, "color": Color(0.68, 0.5, 0.92), "mark": "F-"},
	"hurt": {"name": "Spike tile", "text": "Deals %d damage to you", "n": 4, "color": Color(0.85, 0.2, 0.2), "mark": "-"},
	"draw": {"name": "Draw tile", "text": "Draw %d domino", "n": 1, "color": Color(1.0, 0.9, 0.3), "mark": "D"},
	"discard": {"name": "Discard tile", "text": "Discard %d random domino from your hand", "n": 1, "color": Color(0.58, 0.58, 0.64), "mark": "X"},
}
const ORDER := ["heal", "fury", "impair", "hurt", "draw", "discard"]

const START_MIN := 2          # effect tiles at the start of a battle: START_MIN to START_MAX
const START_MAX := 5
const TURN_CHANCE := 0.25     # chance that a new one appears at the start of each turn
const MAX_ON_BOARD := 10
const MARGIN := 2             # they stay this many cells away from the characters


static func valid(kind: String) -> bool:
	return KINDS.has(kind)


## "Heal tile: heals 5 HP" for the tooltip.
static func tooltip(kind: String) -> String:
	if not KINDS.has(kind):
		return ""
	var k: Dictionary = KINDS[kind]
	return "%s: %s" % [k.name, (k.text as String) % int(k.n)]
