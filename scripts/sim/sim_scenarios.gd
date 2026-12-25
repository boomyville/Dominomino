extends RefCounted
## Different situations for the add-one test, so that a domino is not only judged in the plain gauntlet (one that eats other dominoes
## is worth little in a small stack). Cycle n plays scenario n modulo the number of them: with 100 runs each is played 10 times, and the
## run with the added domino is in the same scenario, on the same seed, as the run it is compared with.
##   extra: random dominoes added to the starting stack (instead of the setting), artifacts: random artifacts worn from the start,
##   foe_dmg / foe_hp: the enemy's attacks and HP times this, hp: your max HP times this, start_hp: the part of it you start with,
##   lives: lives you start with. A key that is not there changes nothing.

const LIST := [
	{"id": "normal", "name": "as set up"},
	{"id": "boss", "name": "+30 dominoes, 8 artifacts, enemy 2x damage and HP", "extra": 30, "artifacts": 8, "foe_dmg": 2.0, "foe_hp": 2.0},
	{"id": "hurt", "name": "start at 25% HP", "start_hp": 0.25},
	{"id": "rich", "name": "+20 dominoes, 8 artifacts", "extra": 20, "artifacts": 8},
	{"id": "brutal", "name": "enemy 2x damage", "foe_dmg": 2.0},
	{"id": "halved", "name": "both max HP halved", "hp": 0.5, "foe_hp": 0.5},
	{"id": "long", "name": "enemy 2x HP", "foe_hp": 2.0},
	{"id": "bigstack", "name": "+20 dominoes", "extra": 20},
	{"id": "relics", "name": "8 artifacts", "artifacts": 8},
	{"id": "onelife", "name": "1 life", "lives": 1},
]


static func for_cycle(n: int) -> Dictionary:
	return LIST[posmod(n, LIST.size())]


static func by_id(id: String) -> Dictionary:
	for s in LIST:
		if s.id == id:
			return s
	return {}
