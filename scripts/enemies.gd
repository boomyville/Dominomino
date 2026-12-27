extends RefCounted
## The custom enemies. Each one has the acts it can turn up in (its difficulty), a hit-point total, its own pool of
## dominoes (what it plays instead of random plans), upgrades on those dominoes and gear that boosts them.
##
## An enemy domino is an action card of the enemy's own (see DOMINOES). The enemy shuffles its pool into a stack, draws a
## hand, plans the first "plays" dominoes of its hand (dumb and deterministic: no choices), and plays them after you,
## each going to its discard pile. If a planned domino has left its hand (you made it discard it) it does nothing.
## An act with no enemy listed here uses the plain random Hare (foe.gd).
##
## An enemy with "energy" plays real dominoes (dominoes.gd): "opening" are drawn when the battle starts, "draw" more every
## turn (up to "hand"), and it plans at most "plays" of them that fit in its energy, matching the board like you do.
## It picks defensive dominoes first, then ephemeral ones, then buffs, then the rest; it plays defence, buffs, attacks.
## "relics": artifact and weapon ids of relics/relics.gd. "primary" and "secondary": see enemy_behaviours.gd.
## Every enemy gives: "hp" (starting) and "max_hp", used as written and then varied a little each fight (Foe.HP_SPREAD),
## "lives", "opening" (drawn when the battle starts), "draw" (per turn), "hand" (most it holds) and "plays".
## "player_lives": its lives work like yours: a turn in which it plays nothing costs one, and at 0 HP or 0 lives it is dead.
## The enemy's dominoes: k is the kind of action (atk, blk, lifeatk, discH, mill, junk, see Game._run_enemy_effect), v its number,
## up the number each upgrade level adds.
const DOMINOES := {
	"Jab": {"k": "atk", "v": 3, "up": 1},
	"Slam": {"k": "atk", "v": 7, "up": 2},
	"Gouge": {"k": "lifeatk", "v": 5, "up": 2},
	"Brace": {"k": "blk", "v": 5, "up": 2},
	"Trip": {"k": "discH", "v": 0, "up": 0},
	"Clutter": {"k": "mill", "v": 0, "up": 0},
	"Rubbish Heap": {"k": "junk", "v": 0, "up": 0},
	"Venom Dart": {"k": "poisonE", "v": 2, "up": 1},
}

## "acts": [first, last] act it can appear in. "hand": dominoes it holds, "plays": how many it plays per turn.
## "pool": [domino name, upgrade level, copies]. "gear": [{name, atk, blk}] added to the numbers of its attacks and blocks.
const LIST := {
	"injured_zycorian_spearfighter": {
		"primary": "top_first", "secondary": "attack_first", "player_lives": true,
		"name": "Injured Zycorian Spearfighter", "acts": [1, 3], "hp": 40, "max_hp": 80, "lives": 5, "death": "dust",
		"energy": 8, "plays": 2, "opening": 2, "draw": 2, "hand": 8,
		"pool": [["Strike", 1, 6], ["Block", 1, 6], ["Enrage", 0, 4]],
		"relics": ["wooden_spear", "unique_armour", "iron_shackles"],
	},
	"duelist_hare": {
		"name": "Duelist Hare", "acts": [1, 3], "hp": 35, "max_hp": 35, "lives": 1,
		"opening": 0, "draw": 3, "hand": 3, "plays": 2, "death": "dust",
		"pool": [["Jab", 0, 3], ["Brace", 0, 2], ["Slam", 0, 1], ["Venom Dart", 0, 1]],
		"gear": [{"name": "Iron Claw", "atk": 1, "blk": 0}],
	},
	"brawler_hare": {
		"name": "Brawler Hare", "acts": [1, 2], "hp": 32, "max_hp": 32, "lives": 1,
		"opening": 0, "draw": 3, "hand": 3, "plays": 1, "death": "dust",
		"pool": [["Slam", 0, 3], ["Jab", 0, 2], ["Brace", 0, 1]],
		"gear": [{"name": "Spiked Gauntlet", "atk": 2, "blk": 0}],
	},
	"bulwark_hare": {
		"name": "Bulwark Hare", "acts": [1, 3], "hp": 39, "max_hp": 39, "lives": 1,
		"opening": 0, "draw": 3, "hand": 3, "plays": 2, "death": "red_wipe",
		"pool": [["Brace", 1, 3], ["Jab", 0, 3], ["Slam", 0, 1]],
		"gear": [{"name": "Tower Shield", "atk": 0, "blk": 2}],
	},
	"hexer_hare": {
		"name": "Hexer Hare", "acts": [2, 3], "hp": 35, "max_hp": 35, "lives": 1,
		"opening": 0, "draw": 3, "hand": 3, "plays": 1, "death": "soul",
		"pool": [["Trip", 0, 2], ["Clutter", 0, 2], ["Rubbish Heap", 0, 1], ["Jab", 0, 2], ["Gouge", 1, 1]],
		"gear": [{"name": "Hex Charm", "atk": 1, "blk": 0}],
	},
}


static func by_id(id: String) -> Dictionary:
	return LIST.get(id, {})


## Intent kinds whose effect (effect_factory.gd) has another name. Any other kind, e.g. a status such as "poisonE",
## is the effect of that name. "E" means the other side, so for an enemy it lands on you.
const EFFECTS := {"atk": "dmg", "blk": "shield", "lifeatk": "lifedmg"}


static func effect_kind(k: String) -> String:
	return str(EFFECTS.get(k, k))


## The other way round: the intent kind of a real domino's effect.
static func intent_kind(effect: String) -> String:
	for k in EFFECTS:
		if EFFECTS[k] == effect:
			return k
	return effect


## The ids of the enemies that can appear in this act.
static func for_act(act: int) -> Array:
	var out := []
	for id in LIST:
		var r: Array = LIST[id].acts
		if act >= int(r[0]) and act <= int(r[1]):
			out.append(id)
	return out


## The number of an enemy domino at an upgrade level.
static func value_of(name: String, lv: int) -> int:
	var row: Dictionary = DOMINOES[name]
	return int(row.v) + int(row.up) * lv
