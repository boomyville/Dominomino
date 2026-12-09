extends "res://tests/harness.gd"
## The one effect class for statuses (effect_status.gd): Fury, Power, Boost, Impair on you or the enemy, and Berserk.

const Game = preload("res://scripts/game.gd")
const EffectFactory = preload("res://scripts/effects/effect_factory.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")
const Relics = preload("res://scripts/relics/relics.gd")


func _init() -> void:
	test_cards()
	test_apply()
	test_preview()
	test_one_table()
	finish()


func make(kind: String, n: int = 2):
	return EffectFactory.make({"k": kind, "m": "K", "a": 0, "b": n})


func test_cards() -> void:
	var g := Game.new()
	expect(make("fury").text(g, 0) == "Gain 2 Fury" and make("power").text(g, 0) == "Gain 2 Power" and make("boost").text(g, 0) == "Gain 2 Boost", "Fury, Power and Boost read Gain n <status>")
	expect(make("impS").text(g, 0) == "Apply 2 Impair to yourself" and make("impE").text(g, 0) == "Apply 2 Impair to the enemy", "Impair says who gets it")
	expect(make("berserk").text(g, 0).begins_with("Apply 2 Berserk to yourself"), "Berserk keeps its card text")
	expect(make("impE").targets_enemy() and not make("impS").targets_enemy() and not make("fury").targets_enemy() and not make("berserk").targets_enemy(), "only Impair on the enemy acts on the enemy")
	expect(make("fury").icon() == "fury" and make("impE").icon() == "impE" and make("berserk").icon() == "fury", "icons: the kind, except Berserk which wears Fury's")


func test_apply() -> void:
	var g := Game.new()
	var pl_fury: int = g.pl.value("fury")
	var foe_fury: int = g.foe.value("fury")
	make("fury").apply(g, null, 0)
	expect(g.pl.value("fury") == pl_fury + 2 and g.foe.value("fury") == foe_fury, "Fury 2 goes on you")
	make("impS").apply(g, null, 0)
	expect(g.pl.value("fury") == pl_fury, "Impair on yourself takes the Fury down again")
	make("impE").apply(g, null, 0)
	expect(g.foe.value("fury") == foe_fury - 2 and g.pl.value("fury") == pl_fury, "Impair on the enemy goes on the enemy only")
	var power: int = g.pl.value("power")
	var boost: int = g.pl.value("boost")
	make("power", 3).apply(g, null, 0)
	make("boost", 4).apply(g, null, 0)
	expect(g.pl.value("power") == power + 3 and g.pl.value("boost") == boost + 4, "Power and Boost add their numbers")
	var berserk: int = g.pl.value("berserk")
	make("berserk").apply(g, null, 0)
	expect(g.pl.value("berserk") == berserk + 2, "Berserk goes on you")


func test_preview() -> void:
	var g := Game.new()
	var base_pl: int = DamageCmd.attack_value(g, g.pl, g.foe, 10)
	var base_foe: int = DamageCmd.attack_value(g, g.foe, g.pl, 10)
	var sim := {"pl": g.pl.snapshot(), "foe": g.foe.snapshot()}
	make("fury", 3).preview(g, null, 0, sim)
	expect(DamageCmd.attack_value(g, sim.pl, sim.foe, 10) == base_pl + 3, "preview: Fury before a hit shows the higher damage")
	expect(DamageCmd.attack_value(g, g.pl, g.foe, 10) == base_pl, "and the real fighters are untouched")
	sim = {"pl": g.pl.snapshot(), "foe": g.foe.snapshot()}
	make("impS", 3).preview(g, null, 0, sim)
	expect(DamageCmd.attack_value(g, sim.pl, sim.foe, 10) == base_pl - 3, "preview: Impair on yourself before a hit shows the lower damage")
	expect(DamageCmd.attack_value(g, g.pl, g.foe, 10) == base_pl, "and the real fighters are untouched")
	sim = {"pl": g.pl.snapshot(), "foe": g.foe.snapshot()}
	make("impE", 3).preview(g, null, 0, sim)
	expect(DamageCmd.attack_value(g, sim.foe, sim.pl, 10) == base_foe - 3 and DamageCmd.attack_value(g, sim.pl, sim.foe, 10) == base_pl, "preview: Impair on the enemy weakens its attacks, not yours")
	expect(DamageCmd.attack_value(g, g.foe, g.pl, 10) == base_foe, "and the real enemy is untouched")
	sim = {"pl": g.pl.snapshot(), "foe": g.foe.snapshot()}
	make("berserk").preview(g, null, 0, sim)
	expect(DamageCmd.attack_value(g, sim.pl, sim.foe, 10) == base_pl and g.pl.value("berserk") == 0, "preview: Berserk changes no damage and nothing real")


## Domino effects and artifacts both give statuses through the table of effect_status.gd, so a kind lives only there.
func test_one_table() -> void:
	for k in StatusEffect.KINDS:
		expect(not EffectFactory.KINDS.has(k), "%s is only in the status table, not in the factory as well" % k)
		expect(EffectFactory.make({"k": k, "m": "K", "a": 0, "b": 1}) is StatusEffect, "the factory makes %s from the status class" % k)
	var g := Game.new()
	g.add_relic(Relics.by_id("venom_fang"))     # an artifact whose action is a kind of the table (impE)
	g.start_battle()
	expect(g.foe.value("fury") == -3 and g.pl.value("fury") == 0, "an artifact gives Impair to the enemy through the table")
	g = Game.new()
	g.add_relic(Relics.by_id("stalwart_charm"))     # one that only artifacts used before (stalwart)
	g.start_battle()
	expect(g.pl.value("stalwart") == 1, "an artifact gives Stalwart through the table")
	var n: int = g.pl.value("stalwart")
	make("stalwart", 2).apply(g, null, 0)
	expect(g.pl.value("stalwart") == n + 2 and make("stalwart").text(g, 0) == "Gain 2 Stalwart", "and a domino effect can too")
