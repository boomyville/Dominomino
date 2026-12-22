extends "res://tests/harness.gd"
## Enfeeble, Vulnerable, Thorns, Regen, Invincibility, Haste, Encumbered, Stun, Echo and the contact property. Run:
##   godot --headless -s tests/test_more_statuses.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const CreatureCmd = preload("res://scripts/cmd/creature_cmd.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	g.pl.hp = 50
	g.pl.max_hp = 50
	g.pl.shield = 0
	g.bat = {"extra_draw": 0}
	return g


func _initialize() -> void:
	var g := fresh()
	# Vulnerable: +50% rounded up
	expect(DamageCmd.attack_value(g, g.pl, g.foe, 5) == 5, "no Vulnerable")
	g.foe.add("vulnerable", 1)
	expect(DamageCmd.attack_value(g, g.pl, g.foe, 5) == 8 and DamageCmd.attack_value(g, g.pl, g.foe, 4) == 6, "Vulnerable: 5 -> 8, 4 -> 6")
	expect(DamageCmd.attack_value(g, g.foe, g.pl, 5) == 5, "only its owner takes more")
	# Enfeeble: shield halved, rounded up
	g.pl.add("enfeeble", 1)
	CreatureCmd.gain_shield(g, g.pl, 5)
	expect(g.pl.shield == 3, "Enfeeble: 5 shield -> 3 (%d)" % g.pl.shield)
	CreatureCmd.gain_shield(g, g.foe, 5)
	expect(g.foe.shield == 5, "the enemy's shield is not halved by your Enfeeble")
	g.pl.shield = 0
	g.pl.add("stalwart", 1)
	CreatureCmd.gain_shield(g, g.pl, 5)
	expect(g.pl.shield == 5, "Stalwart doubles, then Enfeeble halves: 5 -> 10 -> 5")
	# Both wear off per turn: yours when you end the turn, the enemy's once it has acted
	g.dispatch("on_turn_end")
	expect(g.pl.value("enfeeble") == 0, "your Enfeeble wears off when you end the turn")
	g.dispatch("on_turn_end")
	expect(g.foe.value("vulnerable") == 1, "the enemy's Vulnerable does not wear off when you end the turn")
	g.foe.statuses["vulnerable"].foe_turn_end()
	expect(g.foe.value("vulnerable") == 0, "it wears off after the enemy acted")
	# Thorns
	g = fresh()
	g.foe.add("thorns", 3)
	g.contact_attack = true
	DamageCmd.attack(g, g.pl, g.foe, 4)
	expect(g.pl.hp == 47, "a contact attack takes 3 from Thorns: hp %d" % g.pl.hp)
	g.contact_attack = false
	DamageCmd.attack(g, g.pl, g.foe, 4)
	expect(g.pl.hp == 47, "a ranged attack does not")
	g.contact_attack = true
	g.pl.shield = 2
	DamageCmd.attack(g, g.pl, g.foe, 4)
	expect(g.pl.hp == 46 and g.pl.shield == 0, "shield blocks 2 of the 3 Thorns: hp %d" % g.pl.hp)
	g.pl.add("thorns", 2)
	g.contact_attack = false
	var before: int = g.foe.hp
	DamageCmd.attack(g, g.foe, g.pl, 1)
	expect(g.foe.hp == before - 2, "the enemy's attacks always trigger your Thorns: %d" % (before - g.foe.hp))
	g.dispatch("on_turn_end")
	expect(g.foe.value("thorns") == 3 and g.pl.value("thorns") == 2, "Thorns last the whole battle")
	# Invincibility
	g = fresh()
	g.pl.add("invincibility", 2)
	DamageCmd.attack(g, g.foe, g.pl, 9)
	DamageCmd.attack(g, g.foe, g.pl, 9)
	expect(g.pl.hp == 50 and g.pl.value("invincibility") == 0, "two hits used up Invincibility 2")
	DamageCmd.attack(g, g.foe, g.pl, 9)
	expect(g.pl.hp == 41, "the third hit lands")
	g.pl.add("invincibility", 1)
	DamageCmd.lose_hp(g, g.pl, 3)
	expect(g.pl.hp == 38 and g.pl.value("invincibility") == 1, "losing HP is not a hit")
	# Regen
	g = fresh()
	g.pl.hp = 30
	g.pl.add("regen", 3)
	g.dispatch("on_turn_start")
	expect(g.pl.hp == 33 and g.pl.value("regen") == 2, "Regen 3 heals 3, then 2: hp %d regen %d" % [g.pl.hp, g.pl.value("regen")])
	# Haste / Encumbered
	g = fresh()
	var base := g.draws_per_turn()
	g.pl.add("haste", 2)
	expect(g.draws_per_turn() == base + 2, "Haste 2 draws 2 more")
	g.pl.add("encumbered", 5)
	expect(g.draws_per_turn() == maxi(0, base - 3), "Encumbered 5 draws 5 fewer, never below 0")
	g.dispatch("on_turn_end")
	expect(g.pl.value("haste") == 2 and g.pl.value("encumbered") == 5, "both last the whole battle")
	# Stun
	g = fresh()
	g.hand = [g.make_domino(Dominoes.index_of("Slash"))]
	g.energy = 6
	expect(g.cond_ok(0), "can play")
	g.pl.add("stun", 1)
	expect(not g.cond_ok(0), "stunned: cannot play")
	g.dispatch("on_turn_end")
	expect(g.pl.value("stun") == 0 and g.cond_ok(0), "Stun wears off when you end the turn")
	g.foe.add("stun", 2)
	g.dispatch("on_turn_end")
	expect(g.foe.value("stun") == 2, "the enemy's Stun waits for its action")
	g.foe.statuses["stun"].foe_turn_end()
	expect(g.foe.value("stun") == 1, "and goes down by 1 after it")
	# Echo
	g = fresh()
	var d = g.make_domino(Dominoes.index_of("Slash"))
	g.pl.add("echo", 1)
	var hp0: int = g.foe.hp
	await g._resolve_play({"d": d, "ctx": {}})
	var one: int = hp0 - g.foe.hp
	expect(g.pl.value("echo") == 0 and one > 0, "the Echo is used up")
	g.foe.hp = hp0
	g.pl.add("echo", 0)
	await g._resolve_play({"d": d, "ctx": {}})
	expect(hp0 - g.foe.hp * 1 == one / 2, "a play without Echo hits once, with Echo twice (%d vs %d)" % [hp0 - g.foe.hp, one])
	# The contact property
	var slash: Dictionary = Dominoes.TY[Dominoes.index_of("Slash")]
	var fire: Dictionary = Dominoes.TY[Dominoes.index_of("Fireball")]
	expect(g.make_domino(Dominoes.index_of("Slash")).data.contact and not g.make_domino(Dominoes.index_of("Fireball")).data.contact, "Slash is contact, Fireball is ranged")
	expect(DominoSchema.from_row(fire).categories.has("non-contact") and DominoSchema.from_row(slash).categories.has("contact"), "the row says contact or non-contact")
	expect(DominoSchema.to_row({"name": "x", "contact": false}, true).get("ct") == false, "contact false becomes ct")
	expect(DominoSchema.validate({"contact": 3}, true).size() > 0 and DominoSchema.validate({"contact": false}, true).is_empty(), "contact must be true or false")
	# the effects and conditions
	for k in ["regen", "thorns", "invincibility", "haste", "echo", "enfeebleE", "vulnerableE", "stunE"]:
		expect(StatusEffect.knows(k), "effect kind " + k)
	for st in ["enfeeble", "vulnerable", "thorns", "regen", "invincibility", "haste", "encumbered", "stun", "echo"]:
		expect(DominoSchema.condition_id("have_at_least_1_condition_" + st) != null, "condition knows " + st)
		expect(load("res://scripts/glossary.gd").ENTRIES.has(st), "glossary has " + st)
	finish()
