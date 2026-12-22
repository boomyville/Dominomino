extends "res://tests/harness.gd"
## The second batch of revised dominoes (Seething Rage ... Strategise): what they do, their levels, the new statuses Double Damage and
## Fortitude, copies of a domino, and the dominoes that were taken out. Run:
##   godot --headless -s tests/test_dominoes2.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Domino = preload("res://scripts/domino.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const Glossary = preload("res://scripts/glossary.gd")
const DominoText = preload("res://scripts/domino_text.gd")

var cat: Array = []


func ti(name: String) -> int:
	return Dominoes.index_of(name)


func dom(name: String, a: int, b: int):
	return Domino.new(cat[ti(name)], a, b)


func fresh() -> Game:
	var g := Game.new()
	g.pl.hp = 30
	g.pl.max_hp = 50
	g.foe = Foe.new(1)
	g.foe.hp = 200
	g.foe.max_hp = 200
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	return g


func run(g: Game, name: String, a: int, b: int) -> Dictionary:
	await g.run_fx(dom(name, a, b))
	return {"dealt": 200 - g.foe.hp, "hp": g.pl.hp, "sh": g.pl.shield, "fury": g.pl.value("fury"), "hand": g.hand.size(), "stack": g.stack.size(),
			"disc": g.discard.size(), "lives": g.lives, "energy": g.energy, "vuln": g.foe.value("vulnerable")}


func find_spot(g: Game, a: int, b: int):
	for r in 4:
		var dm := Game.dims(r)
		for x in range(0, Game.N - int(dm.x) + 1):
			for y in range(0, Game.N - int(dm.y) + 1):
				if g.check({"x": x, "y": y, "rot": r, "a": a, "b": b}).ok:
					return {"x": x, "y": y, "rot": r}
	return null


## Play the domino at hand[0] for real (so Thorns, "first domino of the turn" and the like happen).
func play0(g: Game) -> void:
	var d = g.hand[0]
	var sp = find_spot(g, d.a, d.b)
	g.energy = 12
	await g.play_domino({"x": sp.x, "y": sp.y, "rot": sp.rot, "a": d.a, "b": d.b, "i": 0})


func level_values(name: String, which: int = 0) -> Array:
	var g := Game.new()
	var d = g.make_named(name)
	var out := []
	for lv in [0, 1, 2, 3, 4]:
		var x = g.make_named(name)
		while x.level() > lv and x.downgrade():
			pass
		while x.level() < lv and x.upgrade():
			pass
		if x.level() != lv:
			continue
		out.append([lv, x.data.effects[which].value(x.total())])
	return out


func _initialize() -> void:
	Game.starter_gear = false
	cat = Game.new().data
	await test_dominoes()
	await test_statuses()
	test_levels()
	test_removed()
	finish()


func hand_of(g: Game, n: int, name: String = "Guard") -> void:
	g.hand = []
	for i in n:
		g.hand.append(dom(name, 1, 1))


func test_dominoes() -> void:
	var g := fresh()
	g.stack = [dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1)]
	var r := await run(g, "Seething Rage", 3, 2)
	expect(r.hand == 2 and r.fury == 3, "Seething Rage 3|2: draw the lowest pip (2), Fury the highest pip (3)")
	# Sharp Eyes: the next attack is doubled, the stack is used up by an attack
	g = fresh()
	await g.run_fx(dom("Sharp Eyes", 3, 1))
	expect(g.pl.value("doubled") == 1, "Sharp Eyes: 1 stack of Double Damage")
	await g.run_fx(dom("Slash", 1, 4))
	expect(200 - g.foe.hp == 14 and g.pl.value("doubled") == 0, "the next attack hits twice as hard (7 x 2) and uses the stack up")
	await g.run_fx(dom("Slash", 1, 4))
	expect(200 - g.foe.hp == 21, "the one after is normal (7)")
	g = fresh()
	g.pl.add("doubled", 2)
	await g.run_fx(dom("Slash", 1, 4))
	await g.run_fx(dom("Slash", 1, 4))
	await g.run_fx(dom("Slash", 1, 4))
	expect(200 - g.foe.hp == 14 + 14 + 7 and g.pl.value("doubled") == 0, "2 stacks: the next 2 attacks are doubled, one stack each")
	g = fresh()
	g.pl.add("doubled", 1)
	await g.run_fx(dom("Guard", 1, 1))
	expect(g.pl.value("doubled") == 1, "a skill does not use a stack up")
	# Barrage: damage, then a temporary copy in the hand
	g = fresh()
	g.hand = []
	var barrage = dom("Barrage", 1, 3)
	await g.run_fx(barrage)
	expect(200 - g.foe.hp == 4 and g.hand.size() == 1 and g.hand[0].data.title == "Barrage" and g.hand[0].origin == "created", "Barrage: damage equal to the sum of the pips, and a temporary copy in your hand")
	# Lunge: damage and Vulnerable on yourself, contact
	g = fresh()
	r = await run(g, "Lunge", 5, 4)
	expect(r.dealt == 14 and g.pl.value("vulnerable") == 1 and g.make_named("Lunge").data.contact, "Lunge: 14 damage, 1 Vulnerable on yourself, contact")
	# Quick Guard
	g = fresh()
	g.hand = [dom("Quick Guard", 3, 3), dom("Guard", 1, 1)]
	expect(g.cond_ok(0), "Quick Guard is playable as the first domino of the turn")
	g.history.add("domino_played", {})
	expect(not g.cond_ok(0), "and not after another domino")
	expect(g.make_named("Quick Guard").data.ephemeral, "it is ephemeral")
	# Wild Swing: damage 2 x the sum and reroll a random domino
	g = fresh()
	hand_of(g, 3)
	r = await run(g, "Wild Swing", 2, 2)
	expect(r.dealt == 8 and g.hand.size() == 3, "Wild Swing 2|2: 2 x the sum, and a random domino is rerolled")
	# Triple Attack, Fortify, Gambit, War Cry
	g = fresh()
	r = await run(g, "Triple Attack", 3, 3)
	expect(r.dealt == 9, "Triple Attack: 3 damage 3 times")
	g = fresh()
	var ms0: int = g.pl.max_shield
	r = await run(g, "Fortify", 4, 2)
	expect(g.pl.max_shield == ms0 + 6 and r.sh == 5, "Fortify: 6 max shield and 5 shield")
	g = fresh()
	g.stack = [dom("Guard", 1, 1), dom("Guard", 1, 1)]
	r = await run(g, "Gambit", 2, 3)
	expect(r.hand == 1 and r.fury == 3 and r.hp == 28, "Gambit: draw 1, Fury the highest pip, lose the lowest pip in HP")
	g = fresh()
	r = await run(g, "War Cry", 5, 6)
	expect(g.pl.value("power") == 3, "War Cry: 3 Power")
	# Chaotic Force
	g = fresh()
	hand_of(g, 3)
	g.hand[1] = dom("Guard", 5, 6)
	var e0 := g.energy
	await g.run_fx(dom("Chaotic Force", 2, 4))
	expect(g.hand[0].a == 3 and g.hand[0].b == 3 and g.hand[1].a == 6 and g.hand[1].b == 6 and g.hand[2].a == 3 and g.energy == e0 + 4, "Chaotic Force 2|4: every domino in hand up by 2 (at most 6), energy +4")
	# Battle Trance
	g = fresh()
	g.stack = [dom("Guard", 1, 1), dom("Slash", 1, 1), dom("Slash", 1, 1), dom("Slash", 1, 1)]
	r = await run(g, "Battle Trance", 3, 2)
	expect(r.hand == 2 and g.hand.all(func(d): return d.data.has_attack()), "Battle Trance: draws 2 attacks")
	# Rampage: damage equal to the sum of the pips, and a temporary ephemeral copy upticked by 1 goes into your hand
	g = fresh()
	r = await run(g, "Rampage", 3, 4)
	var copy_found := false
	for d in g.hand:
		if d.data.title == "Rampage":
			copy_found = d.extra_ephemeral and d.origin == "created" and d.a == 4 and d.b == 5
	expect(r.dealt == 7 and r.hand == 1 and copy_found, "Rampage: damage equal to the pips (7), and a temporary ephemeral copy (4|5) goes into your hand")
	# the copy is discarded when it is in the hand at the end of the turn
	var ec = dom("Guard", 1, 1)
	ec.extra_ephemeral = true
	g.hand = [ec, dom("Guard", 2, 2)]
	g._discard_ephemeral()
	expect(g.hand.size() == 1 and g.discard.size() == 1 and g.hand[0].a == 2, "an ephemeral copy in your hand at the end of the turn is discarded (the other domino stays)")
	# Debilitate, Iron Will
	g = fresh()
	r = await run(g, "Debilitate", 4, 5)
	expect(g.foe.value("fury") == -5, "Debilitate: 5 Impair")
	g = fresh()
	await g.run_fx(dom("Iron Will", 2, 4))
	expect(g.pl.value("fortitude") == 2, "Iron Will: 2 Fortitude")
	await g.run_fx(dom("Guard", 1, 3))
	expect(g.pl.shield == 8 + 2, "Fortitude adds to every shield you gain (8 + 2)")
	# Last Stand
	g = fresh()
	r = await run(g, "Last Stand", 1, 6)
	expect(r.fury == 7 and g.pl.value("vulnerable") == 99, "Last Stand: 7 Fury and 99 Vulnerable on yourself")
	# Levelheaded
	g = fresh()
	g.pl.add("fury", 6)
	var ms: int = g.pl.max_shield
	await g.run_fx(dom("Levelheaded", 3, 3))
	expect(g.pl.value("fury") == 0 and g.pl.shield == 6 and g.pl.max_shield == ms + 6, "Levelheaded: lose all Fury, gain that much max shield and shield")
	# Shatter
	g = fresh()
	hand_of(g, 4)
	r = await run(g, "Shatter", 5, 3)
	expect(r.dealt == 12 and g.hand.is_empty() and g.discard.size() == 4, "Shatter: 3 damage 4 times, then your hand is discarded")
	# Patient Strike grows while it waits in your hand
	g = fresh()
	var ps = dom("Patient Strike", 4, 3)
	ps.hand_turn = g.history.turn
	g.hand = [ps]
	await g.run_fx(ps)
	expect(200 - g.foe.hp == 3, "Patient Strike played at once: 3 damage")
	g = fresh()
	ps = dom("Patient Strike", 4, 3)
	ps.hand_turn = g.history.turn
	g.history.next_turn()
	g.history.next_turn()
	g.hand = [ps]
	await g.run_fx(ps)
	expect(200 - g.foe.hp == 3 + 2 * 2, "after 2 turns in hand: 3 + 2 x 2 = 7 damage")
	# Strategise
	g = fresh()
	g.hand = [dom("Guard", 1, 1), dom("Guard", 2, 2), dom("Guard", 3, 3)]
	g.stack = [dom("Slash", 1, 1), dom("Slash", 1, 1), dom("Slash", 1, 1), dom("Slash", 1, 1)]
	g.ui.picks = [0, 0]
	r = await run(g, "Strategise", 1, 2)
	expect(r.hand == 4 and r.disc == 2, "Strategise: draw 3, discard 2 of your choice (3 + 3 - 2 = 4)")


func test_statuses() -> void:
	var g := fresh()
	expect(g.pl.value("doubled") == 0 and g.pl.value("fortitude") == 0, "new statuses start at 0")
	var Glossary = load("res://scripts/glossary.gd")
	expect(DominoText.card_ids(g, g.make_named("Sharp Eyes")).has("doubled") and DominoText.card_ids(g, g.make_named("Iron Will")).has("fortitude"), "their info cards show under the dominoes that give them")
	expect(DominoText.card_ids(g, g.make_named("Lunge")).has("vulnerable"), "Lunge shows a Vulnerable card")


func test_levels() -> void:
	var vals := func(name: String, which: int = 0) -> Array: return level_values(name, which).map(func(p): return p[1])
	var gg := Game.new()
	var sr = gg.make_named("Seething Rage")
	expect(sr.data.effects[0].src == "min", "Seething Rage level 1 draws by the lowest pip")
	sr.upgrade()
	expect(sr.data.effects[0].src == "max", "level 2 by the highest")
	sr.upgrade()
	expect(sr.data.effects[1].value(5) == 10 or sr.data.effects[1].value(5) >= 10, "level 3: twice the highest pip in Fury")
	sr.downgrade()
	sr.downgrade()
	sr.downgrade()
	expect(sr.data.effects.size() == 1 and sr.data.effects[0].kind == "fury", "level 0: Fury only, no drawing")
	expect(vals.call("War Cry") == [2, 3, 4, 6], "War Cry 2 / 3 / 4 / 6 Power %s" % [vals.call("War Cry")])
	expect(vals.call("Debilitate") == [3, 5, 7, 9], "Debilitate 3 / 5 / 7 / 9 Impair")
	expect(vals.call("Iron Will") == [1, 2, 3, 5], "Iron Will 1 / 2 / 3 / 5 Fortitude")
	expect(vals.call("Battle Trance") == [1, 2, 3, 5], "Battle Trance draws 1 / 2 / 3 / 5 attacks")
	expect(vals.call("Triple Attack") == [2, 3, 4, 6], "Triple Attack 2 / 3 / 4 / 6 damage")
	expect(vals.call("Last Stand") == [5, 7, 9, 13], "Last Stand 5 / 7 / 9 / 13 Fury")
	expect(vals.call("Lunge") == [11, 14, 19, 25, 30], "Lunge 11 / 14 / 19 / 25 / 30")
	expect(vals.call("Quick Guard") == [5, 10, 14, 17, 20], "Quick Guard 5 / 10 / 14 / 17 / 20 shield")
	var g := Game.new()
	var qg = g.make_named("Quick Guard")
	expect(qg.data.ephemeral, "Quick Guard level 1: ephemeral")
	qg.upgrade()
	qg.upgrade()
	expect(not qg.data.ephemeral, "level 3: no longer ephemeral")
	qg.upgrade()
	expect(not qg.data.ephemeral, "level 4: still not ephemeral")
	var gc := fresh()
	gc.hand = [qg]
	gc.history.add("domino_played", {})
	expect(gc.cond_ok(0), "level 4 may be played after 1 domino this turn")
	gc.history.add("domino_played", {})
	expect(not gc.cond_ok(0), "but not after 2")
	var se = g.make_named("Sharp Eyes")
	se.downgrade()
	expect(se.data.effects.size() == 2 and se.data.effects[1].kind == "endturn", "Sharp Eyes level 0 ends your turn")
	se = g.make_named("Sharp Eyes")
	for i in 3:
		se.upgrade()
	expect(se.data.effects[0].kind == "vulnerableE" and se.data.effects[0].value(0) == 2 and se.data.effects[1].value(0) == 2, "Sharp Eyes level 4: 2 Vulnerable and 2 stacks of Double Damage")
	var lh = g.make_named("Levelheaded")
	lh.downgrade()
	expect(lh.data.effects[0].pick == "lose_impair", "Levelheaded level 0: you also get Impair")
	lh = g.make_named("Levelheaded")
	lh.upgrade()
	lh.upgrade()
	expect(lh.data.effects[0].per == "fury" and lh.data.effects[1].value(0) == 2, "Levelheaded level 3: you keep your Fury and gain twice the shield")
	var ra = g.make_named("Rampage")
	ra.upgrade()
	ra.upgrade()
	expect(ra.data.effects[1].kind == "fury" and ra.data.effects[2].where == "hand_ephemeral", "Rampage level 3: 2 Fury as well, and the copy goes into your hand")
	var ba = g.make_named("Barrage")
	ba.downgrade()
	expect(ba.data.effects[1].where == "stack", "Barrage level 0: the copy is shuffled into the draw pile")


func test_removed() -> void:
	var g := Game.new()
	for n in ["Lucky Guard", "Scout", "Precision", "Lifesteal", "Crippling Blow", "Battle Lust", "Hard Bargain", "Veteran's Edge", "Bare Knuckle", "Meditate", "Whirlwind", "Overclock", "Blood Pact"]:
		expect(not Dominoes.has_name(n), "%s was deleted from the game" % n)
	for n in ["Salvo", "Stampede", "Fortress", "Dominion", "Last Gasp", "Ascension", "Skew Strike", "Rolling Thunder", "Chaos Force", "Fickle Fury", "Calm Mind", "Inferno"]:
		expect(not Dominoes.has_name(n), "%s was deleted from the game" % n)
	var left := 0
	for t in Dominoes.TY:
		if t.get("ret", false):
			left += 1
	expect(left == 0, "no retired domino is left in the catalogue")
	var rng := RandomNumberGenerator.new()
	var bad := 0
	for i in 300:
		for r in ["c", "u", "r"]:
			if Dominoes.TY[Dominoes.rand_type_of(r, rng)].get("ret", false):
				bad += 1
	expect(bad == 0, "no retired domino is rolled")
	Game.starter_names = []      # the real starting deck
	var deck: Array = Game.new().starter_collection()
	Game.starter_names = TEST_DECK
	expect(deck.size() == 12 and deck.all(func(d): return d.data.categories.has("starter") and not d.data.retired), "the starting deck is 2 of each of the 6 starter dominoes")
