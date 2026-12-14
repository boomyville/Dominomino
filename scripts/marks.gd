extends RefCounted
## Marks: a negative status on ONE domino (not on you or the enemy). A domino has at most one mark and a number with it, and
## the number goes down by 1 at the start of each of your turns (in your hand and on the board). At 0 the mark is gone.
## A domino made in a battle belongs to that battle: marks never reach the collection.
##   burned       playing it costs that much HP (shield blocks it, Invincibility is used up). Every domino you play
##                next to burned dominoes costs the sum of their numbers in HP too, and catches that much Burned
##   electrified  playing it costs that much extra energy. Every domino you play next to electrified dominoes loses you
##                the sum of their numbers in energy afterwards (never below 0)
##   frostbite    it can only touch 1 other domino when it is played, and no domino can be played next to it
##   petrified    it cannot be played

const KINDS := ["burned", "electrified", "frostbite", "petrified"]

const NAMES := {"burned": "Burned", "electrified": "Electrified", "frostbite": "Frostbite", "petrified": "Petrified"}

## The tint of the domino and of its number badge.
const COLORS := {
	"burned": Color(1.0, 0.55, 0.5),
	"electrified": Color(1.0, 0.92, 0.4),
	"frostbite": Color(0.6, 0.92, 1.0),
	"petrified": Color(0.62, 0.58, 0.52),
}
const BADGE := {
	"burned": Color(0.8, 0.12, 0.1),
	"electrified": Color(0.85, 0.7, 0.0),
	"frostbite": Color(0.1, 0.65, 0.85),
	"petrified": Color(0.42, 0.38, 0.33),
}

const RULES := {
	"burned": "Costs %d HP to play (shield blocks it). Dominoes played next to it cost its number in HP too, and catch it.",
	"electrified": "Costs %d extra energy to play. Dominoes played next to it lose its number in energy afterwards.",
	"frostbite": "Can only touch 1 other domino when played, and no domino can be played next to it.",
	"petrified": "Cannot be played.",
}


const SHORT := {
	"burned": "%d HP, spreads",
	"electrified": "+%d energy, taxes",
	"frostbite": "touches 1, nothing next",
	"petrified": "cannot be played",
}


## One short line for the board: "Burned 3: 3 HP to play, spreads".
static func short(kind: String, n: int) -> String:
	if not valid(kind) or n <= 0:
		return ""
	var rule: String = SHORT[kind]
	return "%s %d: %s" % [NAMES[kind], n, rule % n if "%d" in rule else rule]


static func valid(kind: String) -> bool:
	return KINDS.has(kind)


## The words for a tooltip: "Burned 3: Costs 3 HP to play ... Wears off by 1 each turn."
static func tooltip(kind: String, n: int) -> String:
	if not valid(kind) or n <= 0:
		return ""
	return "%s %d: %s Goes down by 1 at the start of each turn." % [NAMES[kind], n, RULES[kind] % n if "%d" in RULES[kind] else RULES[kind]]


## The same for a domino (a Domino or a placed-domino dictionary).
static func tooltip_of(item) -> String:
	if item is Dictionary:
		return tooltip(str(item.get("mark", "")), int(item.get("mark_n", 0)))
	return tooltip(item.mark, item.mark_n)


static func short_of(item) -> String:
	if item is Dictionary:
		return short(str(item.get("mark", "")), int(item.get("mark_n", 0)))
	return short(item.mark, item.mark_n)
