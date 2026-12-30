extends RefCounted
## What an effect can be multiplied by. A row with "per": "<id>" does its effect once for every <id> (Fury you have, skills in your
## hand ...); a row with "from": <index> does it once for every point of what the effect at that index (earlier in the same
## domino) produced (dominoes it discarded, Fury it took away ...). Both end up as the number Effect.link_n, which Effect.value()
## multiplies by, so ANY effect with a number (damage, shield, draw, energy, a status ...) can be linked without knowing about it.
##   "Deal 2 damage for every skill in your hand":      {"type": "damage", "amount": 2, "per": "hand_skill"}
##   "Discard up to 3. Gain 4 shield for each":         {"type": "discard", "pick": "up_to", "count": 3}, {"type": "shield", "amount": 4, "from": 0}
## A new thing to count is one entry in READS and one branch in count().
## enhance: false = the Enhance status does not make the number of a row with this "per" bigger.

const READS := {
	"shield": {"phrase": "for each shield you have", "enhance": false, "expect": 8.0},
	"fury": {"phrase": "for each Fury you have", "enhance": true, "expect": 7.0},
	"hand": {"phrase": "for every domino in your hand", "enhance": true, "expect": 4.0},
	"hand_skill": {"phrase": "for every skill in your hand", "enhance": true, "expect": 2.5},
	"hand_attack": {"phrase": "for every attack in your hand", "enhance": true, "expect": 1.5},
	"played_attack": {"phrase": "for every attack you played this turn, this one included", "enhance": true, "expect": 1.6},
	"played_skill": {"phrase": "for every skill you played this turn, this one included", "enhance": true, "expect": 1.6},
	"hp_lost": {"phrase": "for each time you have lost HP this battle", "enhance": false, "expect": 2.0},
	"hp_lost_turn": {"phrase": "for each time you have lost HP this turn", "enhance": false, "expect": 2.0},
	"attacked_or_lost": {"phrase": "for each time you have been attacked or lost HP this battle", "enhance": false, "expect": 2.0},
	"pips": {"phrase": "", "enhance": true, "expect": 2.0},       # the phrase depends on the row (pip_number, where)
	"turn": {"phrase": "for each turn of this battle", "enhance": false, "expect": 3.0},
	"discard_pile": {"phrase": "for each domino in your discard pile", "enhance": false, "expect": 6.0},
	"discard_pair": {"phrase": "for every 2 dominoes in your discard pile", "enhance": false, "expect": 3.0},
	"energy": {"phrase": "for each energy you have left", "enhance": false, "expect": 2.0},
	"pip_dominoes": {"phrase": "", "enhance": true, "expect": 2.0},     # the phrase depends on the row (pip_number, where: hand, stack or discard, ty)
}

const Elements = preload("res://scripts/elements.gd")

## Two more ids carry their own number: "missing_X_hp" (once for every X HP you are missing) and "missing_X_percent_hp"
## (once for every X% of your max HP that is missing). Both round down.
const MISSING := "^missing_([1-9][0-9]*)(_percent)?_hp$"


static func _missing(id: String) -> RegExMatch:
	return RegEx.create_from_string(MISSING).search(id) if id.begins_with("missing_") else null


static func knows(id: String) -> bool:
	return READS.has(id) or _missing(id) != null


static func enhanced(id: String) -> bool:
	if _missing(id) != null:
		return false
	return id == "" or READS.get(id, {}).get("enhance", true)


## How many times balance.gd can expect it to count.
static func expect(id: String) -> float:
	var m := _missing(id)
	if m != null:              # about a third of your HP missing
		return (33.0 if m.get_string(2) != "" else 25.0) / int(m.get_string(1))
	return READS[id].expect


## "for every skill in your hand" (e is the effect, for the pips of a "pips" read).
static func phrase(id: String, e) -> String:
	if id == "pips":
		return "for every :%s: pip %s" % [Elements.icon(e.link_pip), "on the board" if e.link_where == "board" else "in your hand"]
	if id == "pip_dominoes":
		var kind: String = "%s domino" % e.link_ty if e.link_ty != "" else "domino"
		var pile: String = {"hand": "in your hand", "stack": "in your draw pile", "discard": "in your discard pile"}.get(e.link_where, "in your hand")
		return "for every %s with a :%s: pip %s" % [kind, Elements.icon(e.link_pip), pile]
	var m := _missing(id)
	if m != null:
		return "for every %s%s HP you are missing" % [m.get_string(1), "% of" if m.get_string(2) != "" else ""]
	return READS.get(id, {}).get("phrase", "")


## How many there are now. sim = the preview copies {pl, foe} or null; placed = the domino is already on the board (it is being played).
static func count(id: String, game, domino, sim, e, placed: bool = false) -> int:
	if game == null or not game.in_battle:
		return 0
	var pl = sim.pl if sim != null else game.pl
	var m := _missing(id)
	if m != null:
		var lost := maxi(0, pl.max_hp - pl.hp)
		var step := int(m.get_string(1))
		return (lost * 100) / (pl.max_hp * step) if m.get_string(2) != "" else lost / step      # whole numbers: rounds down
	match id:
		"shield":
			return pl.shield
		"fury":
			return maxi(0, pl.value("fury"))
		"hand":                    # (the domino being played does not count itself)
			return game.hand.filter(func(d): return d != domino).size()
		"hand_skill", "hand_attack":
			var ty := "skill" if id == "hand_skill" else "attack"
			var n := 0
			for d in game.hand:
				if d != domino and d.type() == ty:
					n += 1
			return n
		"played_attack", "played_skill":
			return maxi(1, game.history.count("domino_played", {"turn": game.history.turn, "attack": id == "played_attack"}))
		"hp_lost":
			return game.history.count("hp_lost", {"who": "p"})
		"hp_lost_turn":
			return game.history.count("hp_lost", {"who": "p", "turn": game.history.turn})
		"attacked_or_lost":
			var other: int = game.history.query("hp_lost", {"who": "p"}).filter(func(x): return x.get("kind", "") != "attack").size()
			return game.times_attacked() + other
		"pips":
			return _pips(e, game, domino, placed)
		"turn":
			return game.history.turn
		"discard_pile":
			return game.discard.size()
		"discard_pair":
			return int(game.discard.size() / 2)
		"energy":
			return maxi(0, game.energy)
		"pip_dominoes":
			return _pip_dominoes(e, game, domino)
	return 0


## The pips of one number on the board or in your hand, as if the domino were played now: a domino on the board counts its own
## pips, and a domino that leaves your hand does not count itself.
static func _pips(e, game, domino, placed: bool) -> int:
	var n: int = game.count_pips(e.link_pip, e.link_where)
	if domino == null or placed:
		return n
	var own := 0
	if domino.a == e.link_pip:
		own += 1
	if domino.b == e.link_pip:
		own += 1
	if e.link_where == "board":
		return n + own
	return n - own if game.hand.has(domino) else n


## How many dominoes of a pile have the pip (a domino with it on both halves counts once). The domino being played does not count
## itself, and "ty" ("attack" or "skill") leaves out the others.
static func _pip_dominoes(e, game, domino) -> int:
	var pile: Array = game.hand
	if e.link_where == "stack":
		pile = game.stack
	elif e.link_where == "discard":
		pile = game.discard
	var n := 0
	for d in pile:
		if d == domino or (e.link_ty != "" and d.type() != e.link_ty):
			continue
		if d.a == e.link_pip or d.b == e.link_pip:
			n += 1
	return n
