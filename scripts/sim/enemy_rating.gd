extends RefCounted
## How hard an enemy is: the simulator's player (sim_bot.gd) fights it with the starters plus 0, 5, 10 and 20 random
## dominoes, over the same seeds for every enemy, so two ratings can be compared.
##
## score: 0 to 100, the average share of max HP one fight costs (after healing). A lost fight counts as 100.
## The stamp says what was rated: when the enemy or the dominoes change, the rating is old.

const SimStats = preload("res://scripts/sim/sim_stats.gd")

const ID := "_rating"             # the id the enemy under test is listed as while it is being rated
const EXTRAS := [0, 5, 10, 20]
const SEEDS := 20                 # fights with each of the decks
const FIRST_SEED := 500000
## What changes how a fight goes (a new name or sprite does not make a rating old).
const MATTERS := ["hp", "max_hp", "lives", "player_lives", "energy", "plays", "opening", "draw", "hand", "primary",
		"secondary", "pool", "relics"]


## The SimRunner config that rates this enemy.
static func config(def: Dictionary, seeds: int = SEEDS) -> Dictionary:
	var enemy := def.duplicate(true)
	enemy.erase("rating")
	return {"enemy": enemy, "extras": EXTRAS.duplicate(), "seq": ["battle"], "intro": false, "strategy": "adaptive",
			"policy": "explore", "effort": "fast", "horizon": 1, "seed": FIRST_SEED, "max_cycles": seeds * EXTRAS.size()}


static func stamp(def: Dictionary) -> String:
	var parts := []
	for key in MATTERS:
		parts.append([key, def.get(key)])
	return "%08x-%s" % [hash(var_to_str(parts)), str(SimStats.data_version())]


static func is_old(def: Dictionary) -> bool:
	return def.has("rating") and def.rating.get("stamp", "") != stamp(def)


## fights: [{extra, won, loss, turns}]. {} when there were none.
static func summary(def: Dictionary, fights: Array) -> Dictionary:
	if fights.is_empty():
		return {}
	var total := _average(fights)
	var by_deck := {}
	for extra in EXTRAS:
		var some := fights.filter(func(f): return f.extra == extra)
		if not some.is_empty():
			by_deck[str(extra)] = _average(some).score
	total.merge({"fights": fights.size(), "by_deck": by_deck, "stamp": stamp(def)})
	return total


static func _average(fights: Array) -> Dictionary:
	var cost := 0.0
	var wins := 0
	var turns := 0
	for f in fights:
		cost += 1.0 if not f.won else clampf(f.loss, 0.0, 1.0)
		wins += 1 if f.won else 0
		turns += int(f.turns)
	var n := float(fights.size())
	return {"score": roundi(100.0 * cost / n), "wins": roundi(100.0 * wins / n), "turns": snappedf(turns / n, 0.1)}


## The rating in words.
static func text(def: Dictionary) -> String:
	if not def.has("rating"):
		return "Difficulty: not rated"
	var r: Dictionary = def.rating
	var decks := PackedStringArray()
	for extra in r.get("by_deck", {}):
		decks.append("+%s: %d" % [extra, r.by_deck[extra]])
	return "Difficulty %d of 100%s\nBot wins %d%%, %s turns, %d fights\nBy extra dominoes  %s" % [r.score,
			" (OLD: something changed, rate again)" if is_old(def) else "", r.wins, r.turns, r.fights, "  ".join(decks)]
