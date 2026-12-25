extends RefCounted
## The relic catalogue: 51 artifacts (the weapons are in WEAPONS below). Edit the table to rebalance or add one (see relic.gd for what
## "on", "if" and "do" can be). Each row: {n: name, r: rarity (c, u, r), on: hook, if: condition,
## do: action, v: amount, pip: pip number for the "pip" condition, once: once per turn, breaks: true to crumble
## after doing its action once, text}.
## cats: what the artifact is about, from CATEGORIES. They only describe it: every class can find it.
## only: class ids ("only": ["ranger"]) for an artifact that is kept to those classes. Leave it out for everyone.
## (A weapon's categories are "aggressive" and its type; its type already decides which class can use it.)
## starter: true means you begin the run with it (it is never offered or sold). event_only: true means only an event gives it.
## WEAPONS (below) are relics that add dominoes; you have exactly one equipped.
## In text, :name: shows that icon (:energy: :shield: :fury: :power: :impair: :heal: :draw: ...).
## A relic's own picture is images/artifact_icons/<its name in lowercase with underscores>.png (a weapon: images/weapon_icons/), for example
## images/artifact_icons/iced_coffee.png (a gem is drawn when there is no file).

const Relic = preload("res://scripts/relics/relic.gd")
const Icons = preload("res://scripts/icons.gd")

const CATEGORIES := ["aggressive", "defensive", "energy", "draw", "recovery", "pips", "economy", "utility", "sword", "bow"]

const TABLE := [
	# ---- energy
	{"n": "Iced Coffee", "r": "r", "cats": ["energy"], "on": "turn", "do": "energy", "v": 1,
		"text": "Gain 1 extra :energy: at the start of every turn."},
	{"n": "Atropine", "r": "u", "cats": ["energy"], "on": "battle", "do": "energy", "v": 3,
		"text": "Gain 3 extra :energy: on the first turn of every battle."},
	{"n": "Reserve Tank", "r": "u", "cats": ["energy"], "on": "play", "if": "spentAll", "once": true, "do": "energy", "v": 2,
		"text": "Once per turn, if you use up all your :energy:, gain 2 :energy:."},
	{"n": "Equaliser", "r": "r", "cats": ["energy"], "on": "battle", "do": "equalisation", "v": 1,
		"text": "Start every battle with Equalisation: every domino costs 3 energy to play, however many of its pips match the board. Pips still have to match to place it, and Paralysis still applies."},
	{"n": "Dynamo", "r": "r", "cats": ["energy", "aggressive"], "on": "battle", "do": "induction", "v": 1,
		"text": "Start every battle with 1 Induction: gain 1 energy for every attack domino you play."},
	{"n": "Quiet Bell", "r": "u", "cats": ["energy"], "on": "turn", "if": "noAtkLast", "do": "energy", "v": 2,
		"text": "At the start of your turn, gain 2 :energy: if you played no attacks last turn."},
	{"n": "Empty Flask", "r": "u", "cats": ["energy"], "on": "passive", "do": "max_energy", "v": 2,
		"text": "Gain 2 max :energy: (you start every turn with 2 more)."},
	{"n": "Hidden Ace", "r": "u", "cats": ["energy", "draw"], "on": "turn", "if": "emptyLast", "do": "energy", "v": 3, "also": {"do": "draw", "v": 2},
		"text": "If you ended your last turn with no dominoes in hand, gain 3 :energy: and draw 2 extra dominoes at the start of this turn."},
	# ---- shield
	{"n": "Energy Shield", "r": "u", "cats": ["defensive"], "on": "turn_end", "if": "energy4", "do": "shield", "v": 10,
		"text": "If you end your turn with 4 or more :energy:, gain 10 :shield:."},
	{"n": "Safety Glasses", "r": "c", "cats": ["defensive"], "on": "battle", "do": "shield", "v": 6,
		"text": "Gain 6 :shield: at the start of every battle."},
	{"n": "Harness", "r": "c", "cats": ["defensive"], "on": "turn_end", "if": "n:sh:lt:1", "do": "shield", "v": 4,
		"text": "If you end your turn with no :shield:, gain 4 :shield:."},
	{"n": "Spirit Level", "r": "c", "cats": ["defensive", "draw"], "on": "turn", "if": "fullShield", "do": "draw", "v": 1,
		"text": "At the start of your turn, if your :shield: equals your max shield, draw 1 extra domino."},
	{"n": "Brigadine", "r": "r", "cats": ["defensive"], "on": "battle", "do": "max_shield", "v": 8,
		"text": "Gain 8 max :shield: at the start of every battle."},
	{"n": "Exposed Armour", "r": "u", "cats": ["defensive"], "on": "turn", "if": "n:sh:lt:1", "do": "max_shield", "v": 1,
		"text": "At the start of your turn, if you have no :shield:, gain 1 max :shield:."},
	{"n": "Adamantine", "r": "u", "cats": ["defensive", "draw"], "on": "turn", "if": "excessShield", "do": "draw", "v": 1,
		"text": "At the start of your turn, if your :shield: is above your max shield, draw 1 extra domino."},
	# ---- start of battle
	{"n": "Savage Bugle", "r": "u", "cats": ["aggressive"], "on": "battle", "do": "fury", "v": 3,
		"text": "Start every battle with 3 :fury:."},
	{"n": "Obsidian", "r": "c", "cats": ["aggressive"], "on": "battle", "do": "power", "v": 1,
		"text": "Start every battle with 1 :power:."},
	{"n": "Mark of Valour", "r": "r", "cats": ["aggressive"], "on": "battle", "do": "power", "v": 3, "event_only": true,
		"text": "Start every battle with 3 :power:. It was paid for with dominoes you will not see again."},
	{"n": "Spiked Pauldron", "r": "u", "cats": ["defensive"], "on": "battle", "do": "impE", "v": 3,
		"text": "Apply 3 :impair: to the enemy at the start of every battle."},
	{"n": "Talisman", "r": "u", "cats": ["economy"], "on": "passive", "do": "rewards", "v": 1,
		"text": "Battle rewards offer 1 extra domino."},
	{"n": "Ruby", "r": "c", "cats": ["recovery"], "on": "passive", "do": "max_hp", "v": 5,
		"text": "Gain 5 max HP (it does not heal you)."},
	{"n": "Whetstone", "r": "c", "cats": ["aggressive"], "on": "battle", "do": "boost", "v": 5,
		"text": "Start every battle with 5 :boost:."},
	{"n": "Phoenix Feather", "r": "r", "cats": ["recovery"], "on": "battle", "do": "endurance", "v": 1,
		"text": "Start every battle with 1 Endurance: when your HP or your lives run out, it is used up to leave you with 1 HP or give you 1 life instead."},
	# ---- when you play a domino
	{"n": "Ceramic Shield", "r": "c", "cats": ["defensive"], "on": "play", "do": "shield", "v": 1,
		"text": "Whenever you play a domino, gain 1 :shield:."},
	{"n": "Claw Machine", "r": "u", "cats": ["draw", "pips"], "on": "play", "if": "pip", "pip": 1, "do": "restack", "v": 1,
		"text": "Whenever you play a domino with a 1 pip (:light:), shuffle a random discarded domino back into your stack."},
	{"n": "Abrasive Sand", "r": "c", "cats": ["aggressive", "pips"], "on": "play", "if": "pip", "pip": 2, "do": "damage", "v": 1,
		"text": "Whenever you play a domino with a 2 pip (:earth:), deal 1 damage to the enemy."},
	{"n": "Ice Shield", "r": "c", "cats": ["defensive", "pips"], "on": "play", "if": "pip", "pip": 3, "do": "shield", "v": 1,
		"text": "Whenever you play a domino with a 3 pip (:water:), gain 1 :shield:."},
	{"n": "Pyrite", "r": "c", "cats": ["energy", "pips"], "on": "play", "if": "pip", "pip": 4, "do": "energy", "v": 1,
		"text": "Whenever you play a domino with a 4 pip (:fire:), gain 1 :energy:."},
	{"n": "Black Opal", "r": "c", "cats": ["aggressive", "pips"], "on": "play", "if": "pip", "pip": 5, "do": "fury", "v": 1,
		"text": "Whenever you play a domino with a 5 pip (:lightning:), gain 1 :fury:."},
	{"n": "Ambrosia", "r": "c", "cats": ["recovery", "pips"], "on": "play", "if": "pip", "pip": 6, "do": "heal", "v": 1,
		"text": "Whenever you play a domino with a 6 pip (:darkness:), heal 1 HP."},
	{"n": "Prism Glasses", "r": "u", "cats": ["draw", "pips"], "on": "play", "if": "double", "do": "draw", "v": 1,
		"text": "Whenever you play a double (the same pip on both halves), draw 1 domino."},
	{"n": "Blank Slate", "r": "c", "cats": ["defensive", "pips"], "on": "play", "if": "pip", "pip": 0, "do": "shield", "v": 2,
		"text": "Whenever you play a domino with a blank (0) half, gain 2 :shield:."},
	# ---- end of turn
	{"n": "Tourniquet", "r": "u", "cats": ["recovery"], "on": "victory", "if": "n:hpPct:le:50", "do": "heal", "v": 4,
		"text": "If you win a battle with half your HP or less, heal 4 HP."},
	# ---- lives, cards, gems and the shop
	{"n": "Piece of Time", "r": "r", "cats": ["utility"], "starter": true, "on": "passive", "do": "rewind", "v": 1,
		"text": "Adds a Rewind turn button: restart the current turn for the cost of 1 life (not with only 1 life left)."},
	{"n": "Second Heart", "r": "r", "cats": ["recovery"], "on": "victory", "if": "every3", "do": "life", "v": 1,
		"text": "Gain 1 life after every 3rd battle you win."},
	{"n": "Defibrillator", "r": "u", "cats": ["recovery"], "on": "victory", "if": "oneLife", "do": "life", "v": 1,
		"text": "If you win a battle with only 1 life, gain 1 life."},
	{"n": "Backpack", "r": "r", "cats": ["draw"], "on": "turn", "do": "draw", "v": 1,
		"text": "Draw 1 extra domino at the start of every turn."},
	{"n": "Jeweler's Loupe", "r": "r", "cats": ["economy"], "on": "passive", "do": "gems", "v": 1,
		"text": "Gain 1 more gem after every battle."},
	{"n": "Loyalty Card", "r": "u", "cats": ["economy"], "on": "passive", "do": "shop_discount", "v": 1,
		"text": "Everything in the shop costs 1 gem less (never below 1)."},
	# ---- boons (heal / max HP rewards and the bad events: see rewards.gd "tiers")
	{"n": "Panacea", "r": "u", "cats": ["recovery", "utility"], "on": "passive", "do": "boon_up", "v": 1,
		"text": "Boons that heal you or give max HP are one level stronger."},
	{"n": "Pendulum", "r": "r", "cats": ["utility"], "on": "passive", "do": "bargain", "v": 1,
		"text": "Boons are one level stronger, and so are the bad things that happen to you (lost HP, lost max HP)."},
	# ---- rule benders and doubled turns
	{"n": "Mysterious Box", "r": "r", "cats": ["pips", "utility"], "on": "passive", "do": "free_wild", "v": 1,
		"text": "Your ? dominoes no longer need their ? to touch another domino."},
	{"n": "Eye Patch", "r": "u", "cats": ["utility"], "on": "passive", "do": "ignore_hand", "v": 1,
		"text": "Ignore every \"you must hold N dominoes\" condition on your dominoes."},
	{"n": "Vambrace", "r": "u", "cats": ["defensive"], "on": "battle", "do": "stalwart", "v": 1,
		"text": "Start every battle with 1 Stalwart: every :shield: you gain is doubled until the end of your first turn."},
	# ---- artifacts that break: they do their job once and are gone
	{"n": "Jade Pendant", "r": "r", "cats": ["recovery"], "on": "death", "do": "revive", "v": 3, "breaks": true,
		"text": "Does nothing until you would lose the run. Then gain 3 lives, heal half your max HP, and the Jade Pendant crumbles."},
	{"n": "Peanut Butter", "r": "c", "cats": ["recovery"], "on": "turn", "if": "n:hpPct:le:50", "do": "heal", "v": 8, "breaks": true,
		"text": "At the start of your turn, if you have half your HP or less, heal 8 HP. Then it is eaten and gone."},
	{"n": "Umbrella", "r": "c", "cats": ["defensive"], "on": "battle", "do": "shield", "v": 5, "vc": true, "count": {"mode": "down", "start": 3},
		"text": "Start every battle with 5 :shield: for each point on its counter (15, then 10, then 5). The counter goes down by 1 every time and it breaks at 0."},
	{"n": "Incense Stick", "r": "u", "cats": ["aggressive"], "on": "battle", "do": "power", "v": 1, "vc": true, "count": {"mode": "down", "start": 3},
		"text": "Start every battle with :power: equal to its counter (3, then 2, then 1). The counter goes down by 1 every time and it breaks at 0."},
	{"n": "Charcoal", "r": "c", "cats": ["aggressive"], "on": "battle", "do": "fury", "v": 1, "vc": true, "count": {"mode": "down", "start": 4},
		"text": "Start every battle with :fury: equal to its counter (4, 3, 2, 1). The counter goes down by 1 every time and it breaks at 0."},
	{"n": "Tonic", "r": "c", "cats": ["recovery"], "on": "battle", "do": "heal", "v": 1, "vc": true, "count": {"mode": "down", "start": 5},
		"text": "Start every battle by healing HP equal to its counter (5, 4, 3, 2, 1). The counter goes down by 1 every time and it breaks at 0."},
	# ---- counters that count up and never break
	{"n": "War Gloves", "r": "c", "cats": ["aggressive", "defensive"], "on": "play", "do": "shield", "v": 3, "count": {"mode": "up", "every": 3, "event": "attack", "reset": "turn"},
		"text": "Every 3 attack dominoes you play, gain 3 :shield:. The counter starts again at 0 every turn."},
	{"n": "Enchanted Quill", "r": "u", "cats": ["draw"], "on": "play", "do": "draw", "v": 1, "count": {"mode": "up", "every": 3, "event": "skill", "reset": "turn"},
		"text": "Every 3 skill dominoes you play, draw 1 domino. The counter starts again at 0 every turn."},
]

## The weapons. You own as many as you find but only ONE is equipped: it adds its dominoes to the
## stack or your hand (see relic.gd). They are never unequipped, only replaced by another weapon.
const WEAPONS := [
	{"n": "Short Sword", "r": "c", "weapon": true, "starter": true,
		"adds": [{"t": "Slash", "n": 3, "when": "battle", "pos": "stack"},
				{"t": "Quick Strike", "n": 2, "when": "battle", "pos": "stack"}],
		"text": "Adds 3 Slash and 2 Quick Strike to your stack at the start of every battle."},
	{"n": "Wooden Bow", "r": "c", "weapon": true, "starter": true, "wtype": "bow",
		"adds": [{"t": "Wooden Arrow", "n": 3, "when": "battle", "pos": "stack"},
				{"t": "Shoot", "n": 2, "when": "battle", "pos": "stack"}],
		"text": "Adds 3 Wooden Arrow and 2 Shoot to your stack at the start of every battle."},
	{"n": "Long Sword", "r": "u", "weapon": true,
		"adds": [{"t": "Heavy Blade", "n": 2, "when": "battle", "pos": "bottom"}],
		"text": "Adds 2 Heavy Blade to the BOTTOM of your stack at the start of every battle."},
	{"n": "Rapier", "r": "c", "weapon": true,
		"adds": [{"t": "Piercing Strike", "n": 3, "when": "battle", "pos": "stack"}],
		"text": "Adds 3 Piercing Strike to your stack at the start of every battle. A Piercing Strike strips some of the enemy's shield, then hits."},
	{"n": "Machete", "r": "c", "weapon": true,
		"adds": [{"t": "Chop Chop", "n": 3, "when": "battle", "pos": "stack"}],
		"text": "Adds 3 Chop Chop to your stack at the start of every battle. Chop Chop hits twice, and its hits do double damage if the enemy has no shield."},
	{"n": "Swift Sword", "r": "c", "weapon": true,
		"adds": [{"t": "Swift Strike", "n": 1, "when": "battle", "pos": "top"}, {"t": "Quick Strike", "n": 2, "when": "battle", "pos": "stack"}],
		"text": "Adds a Swift Strike to the TOP of your stack and 2 Quick Strike to the stack at the start of every battle. Swift Strike hits hard, but deals less damage for every domino you played before it this turn."},
	{"n": "Killing Edge", "r": "u", "weapon": true,
		"adds": [{"t": "Death Blow", "n": 1, "when": "battle", "pos": "stack"}],
		"text": "Adds a Death Blow to the BOTTOM of your stack at the start of every battle. Death Blow kills the enemy instantly, but only if the enemy has less HP than you."},
	{"n": "Sawtooth Blade", "r": "u", "weapon": true,
		"adds": [{"t": "Rip and Shred", "n": 2, "when": "battle", "pos": "stack"}],
		"text": "Adds 2 Rip and Shred to your stack at the start of every battle."},
	{"n": "Shining Blade", "r": "r", "weapon": true,
		"adds": [{"t": "Cutting Edge", "n": 1, "when": "battle", "pos": "top"}],
		"text": "Adds a Cutting Edge to the TOP of your stack at the start of every battle."},
]


## Build the Relic for one row of TABLE or WEAPONS.
static func make(row: Dictionary):
	var r = Relic.new()
	r.setup(row, Icons)
	return r


## Every artifact in the catalogue (not the weapons).
static func build() -> Array:
	var out := []
	for row in TABLE:
		out.append(make(row))
	return out


## Every weapon.
static func build_weapons() -> Array:
	var out := []
	for row in WEAPONS:
		out.append(make(row))
	return out


## Artifacts that were renamed: old id -> new id. Saved runs (and anything else that stored an id) written before
## the rename still find their artifact.
const RENAMED := {
	"overcharged_core": "iced_coffee", "bulwark_seed": "brigadine", "corrupted_power": "mark_of_valour",
	"time_pendant": "piece_of_time", "spare_heart": "second_heart", "bottomless_satchel": "backpack",
	"devils_bargain": "pendulum", "starter_spark": "atropine",
	"lizard_tail": "jade_pendant",
	"quiet_mind": "quiet_bell",
	"deep_well": "empty_flask",
	"open_palm": "hidden_ace",
	"banked_charge": "energy_shield",
	"seedling_plate": "exposed_armour",
	"overflow_valve": "adamantine",
	"ember_heart": "savage_bugle",
	"venom_fang": "spiked_pauldron",
	"gamblers_purse": "talisman",
	"dawn_lantern": "claw_machine",
	"double_vision": "prism_glasses",
	"bandage_roll": "tourniquet",
	"warm_hearth": "defibrillator",
	"hagglers_tongue": "loyalty_card",
	"fortune_idol": "panacea",
	"loose_grip": "eye_patch",
	"stalwart_charm": "vambrace",
	"fragile_gauntlet": "incense_stick",
	"scribes_quill": "enchanted_quill",
	"iron_cloak": "safety_glasses",
	"safety_net": "harness",
	"brimming_cup": "spirit_level",
	"war_drum": "obsidian",
	"heartwood": "ruby",
	"tile_armor": "ceramic_shield",
	"pebble_sling": "abrasive_sand",
	"frost_shard": "ice_shield",
	"kindling": "pyrite",
	"storm_charm": "black_opal",
	"midnight_vial": "ambrosia",
	"hollow_bone": "blank_slate",
	"last_meal": "peanut_butter",
	"emergency_bulwark": "umbrella",
	"dwindling_flame": "charcoal",
	"waning_phial": "tonic",
	"spiked_buckler": "war_gloves",
	"duelists_blade": "killing_edge",
}


## One artifact or weapon by id ("iced_coffee", "short_sword") or null. An id from before a rename works too.
static func by_id(relic_id: String):
	relic_id = RENAMED.get(relic_id, relic_id)
	for row in TABLE + WEAPONS:
		if Icons.slug(row.n) == relic_id:
			return make(row)
	return null


## Up to n different artifacts you do not own yet: 60% common, 30% uncommon, 10% rare (a rarity that has
## run out is skipped). Starter artifacts and weapons are never rolled. Pass the game's
## RandomNumberGenerator to make it repeatable from the seed.
static func roll(owned_ids: Array, n: int, rng: RandomNumberGenerator = null, character: String = "") -> Array:
	var all: Array = build().filter(func(r): return character == "" or r.usable_by(character))
	return _roll_from(all, owned_ids, n, rng)


## The same for weapons.
static func roll_weapons(owned_ids: Array, n: int, rng: RandomNumberGenerator = null, wtype: String = "") -> Array:
	var all: Array = build_weapons().filter(func(w): return wtype == "" or w.wtype == wtype)
	return _roll_from(all, owned_ids, n, rng)


static func _roll_from(all: Array, owned_ids: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var pool := {"c": [], "u": [], "r": []}
	for r in all:
		if not owned_ids.has(r.id) and not r.starter and not r.event_only:
			pool[r.rarity].append(r)
	var out := []
	for i in n:
		var x: float = rng.randf() if rng != null else randf()
		var want := "c" if x < 0.6 else ("u" if x < 0.9 else "r")
		var order := [want] + ["c", "u", "r"].filter(func(k): return k != want)
		for k in order:
			if not pool[k].is_empty():
				var at: int = (rng.randi() if rng != null else randi()) % pool[k].size()
				out.append(pool[k].pop_at(at))
				break
	return out
