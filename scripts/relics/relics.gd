extends RefCounted
## The relic catalogue: the artifacts (TABLE) and the weapons (WEAPONS), read from data/relics.json. Edit that file to
## rebalance or add one (its keys are listed in relic_schema.gd; what "when", "condition" and "action" can be is in relic.gd).
## categories: who can find it, with the same names and rules as dominoes (CATEGORIES in domino_schema.gd), such as
## ["swordmaster"], ["ranger"] or ["bow"]. Leave it out for everyone. A weapon's type ("weapon_type") is one of its
## categories by itself, so only a class with that category finds it.
## starter: true means you begin the run with it (it is never offered or sold). event_only: true means only an event gives it.
## WEAPONS are relics that add dominoes; you have exactly one equipped. You own as many as you find but only ONE is equipped:
## they are never unequipped, only replaced by another weapon.
## In text, :name: shows that icon (:energy: :shield: :fury: :power: :impair: :heal: :draw: ...).
## A relic's own picture is images/artifact_icons/<its name in lowercase with underscores>.png (a weapon: images/weapon_icons/), for example
## images/artifact_icons/iced_coffee.png (a gem is drawn when there is no file).

const Relic = preload("res://scripts/relics/relic.gd")
const Icons = preload("res://scripts/icons.gd")
const RelicSchema = preload("res://scripts/relics/relic_schema.gd")

static var _file: Dictionary = RelicSchema.load_file()      # (declared first: the two lists are made from it)
## The rows in the engine's short keys (n, r, on, if, do, v ...).
static var TABLE: Array = RelicSchema.rows(_file, "artifacts")
static var WEAPONS: Array = RelicSchema.rows(_file, "weapons")


## Read the file again (the Artifact creator has written it).
static func reload() -> void:
	_file = RelicSchema.load_file()
	TABLE = RelicSchema.rows(_file, "artifacts")
	WEAPONS = RelicSchema.rows(_file, "weapons")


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
static func roll_weapons(owned_ids: Array, n: int, rng: RandomNumberGenerator = null, wtype: String = "",
		character: String = "") -> Array:
	var all: Array = build_weapons().filter(func(w): return (wtype == "" or w.wtype == wtype) and (character == "" or w.usable_by(character)))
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
