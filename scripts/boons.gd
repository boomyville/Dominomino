extends RefCounted
## The boons: at the start of a new run you choose 1 of 3 random boons, then you get 3 reward screens that only offer
## common dominoes. Each boon is a row of LIST with a reward SLOT (see rewards.gd) that says what it does: to add a boon,
## add a row. The boons are offered in the REWARD window, and you may skip it.

const Rewards = preload("res://scripts/rewards.gd")

const LIST := [
	{"id": "upgrade3", "name": "Upgrade 3 dominoes", "text": "Three random dominoes in your collection go up a level.",
		"slot": {"k": "upgrade_random", "n": 3}},
	{"id": "remove2", "name": "Remove 2 dominoes", "text": "Choose 2 dominoes to take out of your collection. You may skip.",
		"slot": {"k": "remove_pick", "n": 2}},
	{"id": "maxhp", "name": "+20 max HP", "text": "Your maximum HP goes up by 20 for the whole run.",
		"slot": {"k": "maxhp", "tiers": [10, 20, 30], "lv": 2}},
	{"id": "rare3", "name": "A rare domino", "text": "A reward screen with 3 rare dominoes. You may skip it.",
		"slot": {"k": "domino", "n": 1, "of": 3, "rarity": "r"}},
	{"id": "weapon2", "name": "A common weapon", "text": "A reward screen with 2 common weapons (not the one you have). The one you pick is equipped.",
		"slot": {"k": "equip", "n": 1, "of": 2, "rarity": "c",
			"sub": "Choose a weapon. It replaces your equipped one, which goes to your inventory."}},
	{"id": "artifact2", "name": "A common artifact", "text": "A reward screen with 2 common artifacts.",
		"slot": {"k": "relic", "n": 1, "of": 2, "rarity": "c"}},
	{"id": "weapon_u", "name": "An uncommon weapon", "text": "Gain a random uncommon weapon. It is equipped.",
		"slot": {"k": "equip", "n": 1, "of": 1, "rarity": "u"}},
	{"id": "artifact_u", "name": "An uncommon artifact", "text": "Gain a random uncommon artifact.",
		"slot": {"k": "relic", "n": 1, "of": 1, "rarity": "u"}},
	{"id": "luck", "name": "Beginner's Luck", "text": "Add the legendary domino Beginner's Luck to your stack: gain 6 energy (ephemeral).",
		"slot": {"k": "give_domino", "what": "Beginner's Luck"}},
]


## n different random boons.
## With a game, a weapon boon is left out when the class has no such weapon to find.
static func pick(rng: RandomNumberGenerator, n: int, g = null) -> Array:
	var pool := LIST.filter(func(b): return g == null or b.slot.k != "equip" or not Rewards._relic_pool(g, true, str(b.slot.get("rarity", "")), "").is_empty())
	var out := []
	for i in n:
		if pool.is_empty():
			break
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


## The reward slot of a boon (looked up by its id), with the boon's own name and words on its card. HP boons write their
## own words (the amount depends on your artifacts and your max HP), so they keep the slot's.
static func slot_of(boon: Dictionary) -> Dictionary:
	for row in LIST:
		if row.id == boon.id:
			var s: Dictionary = row.slot.duplicate()
			if not (s.k in Rewards.VITALS):
				s["name"] = row.name
				s["text"] = row.text
			return s
	return {}


## Do what the boon says (some of them ask you to choose something).
static func apply(g, boon: Dictionary) -> void:
	var s := slot_of(boon)
	if not s.is_empty():
		await Rewards.claim(g, s)
