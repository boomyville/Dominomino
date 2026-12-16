extends "res://tests/harness.gd"
## The "count something, then do something for it" effects (effect_per.gd): what they do when played, and that the number
## under the hand domino and the damage preview agree with it. Run:
##   godot --headless -s tests/test_per_effects.gd

const Game = preload("res://scripts/game.gd")
const Factory = preload("res://scripts/effects/effect_factory.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")


func _initialize() -> void:
	var g := Game.new()
	g.start_battle()
	g.hand.clear()
	var host = g.make_domino(0, 3, 4)
	g.hand.append(host)
	for t in ["Sword Slash", "Sword Slash", "Defend"]:
		g.hand.append(g.make_named(t))
	var att := 0
	var skl := 0
	for d in g.hand:
		if d != host:
			if d.type() == "attack":
				att += 1
			else:
				skl += 1
	g.pl.shield = 6
	g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "attack"})
	g.history.add("hp_lost", {"who": "p", "amount": 2, "kind": "self"})
	g.history.add("domino_played", {"turn": g.history.turn, "attack": true})

	# Barge: damage equal to the shield
	var e = Factory.make({"k": "shieldDmg", "m": "K", "a": 0, "b": 0})
	var hp: int = g.foe.hp + g.foe.shield
	e.apply(g, host, 0)
	expect(hp - (g.foe.hp + g.foe.shield) == 6 and e.shown_caption(g, host) == "6", "shield damage deals the shield (6) and says so under the domino")
	var sim := {"pl": g.pl.snapshot(), "foe": g.foe.snapshot()}
	sim.pl.shield = 2
	var before: int = sim.foe.hp + sim.foe.shield
	e.preview(g, host, 0, sim)
	expect(before - (sim.foe.hp + sim.foe.shield) == 2, "the preview uses the shield the earlier effects left (2)")

	# damage per domino of a type in the hand
	e = Factory.make({"k": "typedmg", "m": "K", "a": 0, "b": 2, "ty": "attack"})
	hp = g.foe.hp + g.foe.shield
	e.apply(g, host, 0)
	expect(hp - (g.foe.hp + g.foe.shield) == 2 * att, "typed damage: 2 for each of the %d attacks in the hand" % att)

	# damage per domino played this turn (this one counts)
	e = Factory.make({"k": "playeddmg", "m": "K", "a": 0, "b": 3, "ty": "attack"})
	hp = g.foe.hp + g.foe.shield
	e.apply(g, host, 0)
	expect(hp - (g.foe.hp + g.foe.shield) == 3, "played damage: 3 for the one attack played")

	# Fury per time you lost HP, and it is not an attack
	e = Factory.make({"k": "furyHit", "m": "K", "a": 0, "b": 2})
	expect(not e.is_attack() and e.shown_caption(g, host) == "4", "fury per HP lost: 2 times 2 losses = 4 under the domino")
	var f: int = g.pl.value("fury")
	e.apply(g, host, 0)
	expect(g.pl.value("fury") == f + 4, "it gives 4 Fury")
	sim = {"pl": g.pl.snapshot(), "foe": g.foe.snapshot()}
	e.preview(g, host, 0, sim)
	expect(sim.pl.value("fury") == g.pl.value("fury") + 4, "the preview gives the Fury to the copy only")

	# damage with 1 less per domino in the hand
	e = Factory.make({"k": "handDmg", "m": "K", "a": 0, "b": 9})
	hp = g.foe.hp + g.foe.shield
	var held: int = g.hand.size() - 1
	var want: int = DamageCmd.attack_value(g, g.pl, g.foe, maxi(0, 9 - held))
	e.apply(g, host, 0)
	expect(hp - (g.foe.hp + g.foe.shield) == want, "damage less hand: 9 - %d held" % held)

	# Fury into shield (Fury is lost, max shield and shield rise)
	g.pl.shield = 0
	g.pl.add("fury", 5 - g.pl.value("fury"))
	e = Factory.make({"k": "furyShield", "m": "K", "a": 0, "b": 2, "pick": "lose"})
	expect(e.shown_caption(g, host) == "10", "Fury to shield: 5 Fury x2 = 10 under the domino")
	e.apply(g, host, 0)
	expect(g.pl.shield == 10 and g.pl.max_shield == 14 and g.pl.value("fury") <= 0, "it gives the shield (capped by max shield) and takes the Fury")

	# chaining: what an effect discards feeds the effect after it
	g.play_vars = {"discarded": 0}
	g.hand.clear()       # (the played domino has left the hand)
	for t in ["Sword Slash", "Sword Slash", "Defend"]:
		g.hand.append(g.make_named(t))
	g.pl.shield = 0
	e = Factory.make({"k": "discType", "m": "N", "ty": "attack"})
	e.apply(g, host, 0)
	expect(g.play_vars.discarded == att and g.pl.shield == 0, "discard every attack: %d go, it is recorded, and nothing is gained by itself" % att)
	var chain = Factory.make({"k": "perDiscard", "m": "K", "a": 0, "b": 2, "o": "shield"})
	g.pl.shield = 0
	chain.apply(g, host, 0)
	expect(g.pl.shield == 2 * att, "a chained effect gives 2 shield for each domino discarded before it (%d)" % att)
	expect(chain.text_for(g, host, 0) == "Gain 2 shield for each domino discarded" and not chain.is_attack(), "its text and icon")
	g.play_vars = {"discarded": 0}
	chain = Factory.make({"k": "perDiscard", "m": "K", "a": 0, "b": 1, "o": "energy"})
	var en: int = g.energy
	chain.apply(g, host, 0)
	expect(g.energy == en, "nothing discarded, nothing gained")
	g.hand.append(g.make_named("Defend"))
	Factory.make({"k": "discR", "m": "K", "a": 0, "b": 2}).apply(g, host, 0)
	expect(g.play_vars.discarded == 2, "a random discard records the dominoes it discarded")
	chain.apply(g, host, 0)
	expect(g.energy == en + 2, "and the energy follows")
	finish()
