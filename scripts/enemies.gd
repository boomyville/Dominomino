extends RefCounted
## The custom enemies. To add one, copy an entry of LIST and give it a new id: every battle picks one of the enemies
## whose "acts" include the current act (an act with none uses the plain random Hare of foe.gd).
##
## An enemy plays real dominoes (dominoes.gd): "opening" are drawn when the battle starts, "draw" more every turn (up to
## "hand"), and it plans at most "plays" of them that fit in its "energy", matching the board like you do. They are
## played in this order: defence, then buffs, then attacks.
## "acts": [first, last]. "hp" (starting) and "max_hp": used as written, then varied a little each fight (Foe.HP_SPREAD).
## "player_lives": its "lives" work like yours: a turn in which it plays nothing costs one, and at 0 HP or 0 lives it is
## dead. "pool": [domino name, upgrade level, copies]. "relics": artifact and weapon ids of relics/relics.gd.
## "primary" and "secondary" (may be left out): see enemy_behaviours.gd. "death": the death animation.
const LIST := {
	"injured_zycorian_spearfighter": {
		"primary": "top_first", "secondary": "attack_first", "player_lives": true,
		"name": "Injured Zycorian Spearfighter", "acts": [1, 3], "hp": 40, "max_hp": 80, "lives": 5, "death": "dust",
		"energy": 8, "plays": 2, "opening": 2, "draw": 2, "hand": 8,
		"pool": [["Strike", 1, 6], ["Block", 1, 6], ["Enrage", 0, 4]],
		"relics": ["wooden_spear", "unique_armour", "iron_shackles"],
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
