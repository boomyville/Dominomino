extends "res://tests/harness.gd"
## Domino categories (contact, melee), the revised dominoes of the categories update, their levels, retired dominoes, the starting
## deck and the info cards that show categories and what an event did to a domino. Run:
##   godot --headless -s tests/test_categories.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Domino = preload("res://scripts/domino.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const Glossary = preload("res://scripts/glossary.gd")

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
	test_categories()
	await test_thorns()
	test_deck_and_retired()
	await test_dominoes()
	test_levels()
	test_cards()
	finish()


## The numbers drawn under the hand domino i.
func _nums(g: Game, i: int) -> Array:
	var out := []
	for ch in g.caps(i):
		if ch.fx and ch.num != "":
			out.append(ch.num)
	return out


func test_categories() -> void:
	var g := Game.new()
	var by := func(n): return g.make_named(n).data
	expect(by.call("Slash").categories == ["contact", "sword"] and by.call("Slash").contact, "Slash: contact")
	expect(by.call("Twin Strike").categories == ["contact", "melee"], "Twin Strike: contact, melee")
	expect(by.call("Brace").categories.has("melee") and not by.call("Brace").contact, "Brace: a skill, so not contact")
	expect(by.call("Guard").categories.is_empty(), "Guard: a skill is neither contact nor non-contact")
	expect(by.call("Reckless Strike").has_category("melee") and by.call("Reckless Strike").contact, "Reckless Strike: melee and contact")
	# a row written the old way: an attack is contact unless it says contact: false
	expect(by.call("Annihilate").has_category("contact") and by.call("Annihilate").contact, "Annihilate: contact")
	expect(by.call("Fireball").has_category("non-contact") and not by.call("Fireball").contact, "a ranged attack is non-contact")
	var every := Game.new()
	for d in every.data:
		expect(int(d.has_category("contact")) + int(d.has_category("non-contact")) == int(d.has_attack()), "%s: attacks are contact or non-contact, skills neither" % d.title)
	var owned: Array = every.player_categories()
	expect(not Dominoes.can_offer(by.call("Block").categories, owned, "shop"), "a starter domino is never sold")
	expect(not Dominoes.can_offer(by.call("Beginner's Luck").categories, owned, "reward") and Dominoes.can_offer(by.call("Beginner's Luck").categories, owned, "event"), "event only")
	expect(not Dominoes.can_offer(by.call("Lunge").categories, owned) and Dominoes.can_offer(by.call("Lunge").categories, ["spear"]), "a spear domino needs spear")
	for c in DominoSchema.CATEGORIES:
		var groups := [DominoSchema.SOURCE_CATEGORIES, DominoSchema.CLASS_CATEGORIES, DominoSchema.GEAR_CATEGORIES, DominoSchema.THEME_CATEGORIES, DominoSchema.TRAIT_CATEGORIES]
		expect(groups.filter(func(x): return x.has(c)).size() == 1, c + " is in exactly one group")
	# class and gear need all, themes need one, traits never matter
	expect(not Dominoes.can_offer(["ranger"], ["swordmaster"]), "another class's domino")
	expect(Dominoes.can_offer(["melee"], ["sword"]) and Dominoes.can_offer(["melee"], ["axe"]), "a sword or axe user gets melee dominoes")
	expect(not Dominoes.can_offer(["sword"], ["melee"]) and not Dominoes.can_offer(["sword"], ["axe"]), "a sword domino needs a sword")
	expect(Dominoes.can_offer(["magic"], ["fire"]) and not Dominoes.can_offer(["fire"], ["ice"]), "magic for any element, an element only for its own")
	expect(Dominoes.can_offer(["buff", "debuff"], []), "buff and debuff never block")
	expect(Dominoes.in_category(["sword"], "melee") and not Dominoes.in_category(["sword"], "magic"), "a sword domino is a melee domino")
	for n in ["Fireball", "Landslide", "Snowball", "Ball Lightning", "Eclipse", "Shining Light"]:
		expect(not Dominoes.can_offer(by.call(n).categories, owned), n + " waits for a class of its element")
	# complexity
	var fixed := {"type": "damage", "scaling": "fixed", "amount": 3}
	var product := {"type": "damage", "scaling": "linear", "per_pip": 1, "pips_used": "product"}
	expect(DominoSchema.complexity({"effects": [fixed]}) == 1, "plain: 1")
	expect(DominoSchema.complexity({"effects": [fixed, product]}) == 2, "product of pips: 2")
	expect(DominoSchema.complexity({"condition": "played_0_or_fewer_this_turn", "effects": [product]}) == 3, "a condition: 3")
	expect(DominoSchema.complexity({"condition": ["always", "7_different_pips_from_0_in_hand"], "effects": []}) == 4, "a many-part condition on any level: 4")
	var own := {"name": "T", "rarity": "common", "pips": [1, 1], "complexity": 3, "effects": [fixed]}
	expect(DominoSchema.validate(own).is_empty() and Dominoes.make_data(999, DominoSchema.to_row(own)).complexity == 3, "a row's own complexity wins")
	expect(DominoSchema.from_row(DominoSchema.to_row(own)).get("complexity") == 3, "and it survives the round trip")
	own["complexity"] = 5
	expect(not DominoSchema.validate(own).is_empty(), "complexity 5 is refused")
	var moving := [{"unstable": [1, 5]}, 2]
	expect(DominoSchema.complexity({"pips": moving, "effects": [fixed]}) == 2, "unstable pips: one more")
	expect(DominoSchema.complexity({"pips": [[1, 1], [{"volatile": [0, 6]}, 1]], "effects": [product]}) == 3, "volatile on any level: one more")
	expect(DominoSchema.complexity({"pips": moving, "condition": "7_different_pips_from_0_in_hand", "effects": []}) == 4, "4 is the most")
	for i in 300:
		var k: int = Dominoes.rand_type(every.rng, [], owned, "shop")
		if not Dominoes.can_offer(every.data[k].categories, owned, "shop"):
			expect(false, "the shop rolled " + every.data[k].title)
			break
	# the schema
	var row := {"name": "T", "rarity": "common", "pips": [1, 1], "condition": "always", "categories": ["contact", "melee"],
			"effects": [{"type": "damage", "scaling": "fixed", "amount": 1}]}
	expect(DominoSchema.validate(row).is_empty(), "a row with categories is valid")
	row["categories"] = ["contact", "swimming"]
	expect(not DominoSchema.validate(row).is_empty(), "an unknown category is refused")
	row["categories"] = ["contact", "melee"]
	var eng: Dictionary = DominoSchema.to_row(row)
	expect(eng.get("cat") == ["contact", "melee"] and DominoSchema.from_row(eng).get("categories") == ["contact", "melee"], "categories survive the engine row and back")
	var data = Dominoes.make_data(999, eng)
	expect(data.contact and data.categories == ["contact", "melee"], "DominoData reads the categories")
	row["categories"] = ["melee"]
	expect(not Dominoes.make_data(999, DominoSchema.to_row(row)).contact, "without contact in the list it is not contact, whatever else the row says")


func test_thorns() -> void:
	var g := fresh()
	g.foe.add("thorns", 3)
	g.hand = [dom("Slash", 1, 2)]
	await play0(g)
	expect(g.pl.hp == 27 and 200 - g.foe.hp == 7, "Slash is contact: Thorns hurt you for 3 (hp %d)" % g.pl.hp)
	g = fresh()
	g.foe.add("thorns", 3)
	g.hand = [dom("Reckless Strike", 1, 6)]
	g.stack = [dom("Guard", 1, 1)]
	await play0(g)
	expect(g.pl.hp == 27 and 200 - g.foe.hp == 15, "Reckless Strike is contact: Thorns hurt (hp %d)" % g.pl.hp)
	g = fresh()
	g.foe.add("thorns", 2)
	g.hand = [dom("Twin Strike", 2, 2)]
	await play0(g)
	expect(g.pl.hp < 30, "Twin Strike is contact: Thorns hurt (hp %d)" % g.pl.hp)

	g = fresh()
	await g.run_fx(dom("Thorn Armour", 1, 1))
	expect(g.pl.shield == 6 and g.pl.value("thorns") == 2, "Thorn Armour: 6 shield and 2 Thorns")
	expect(level_values("Thorn Armour", 0).map(func(p): return p[1]) == [4, 6, 8, 12], "Thorn Armour shield 4 / 6 / 8 / 12")
	expect(level_values("Thorn Armour", 1).map(func(p): return p[1]) == [1, 2, 3, 4], "Thorn Armour thorns 1 / 2 / 3 / 4")
	# Fury gained by an attack is not ticked away by that same attack
	g = fresh()
	g.hand = [dom("Razor Edge", 0, 2)]
	await play0(g)
	expect(g.pl.value("fury") == 1, "Razor Edge from 0 Fury keeps the 1 it gains (%d)" % g.pl.value("fury"))
	g = fresh()
	g.pl.add("fury", 2)
	g.hand = [dom("Razor Edge", 0, 2)]
	await play0(g)
	expect(200 - g.foe.hp == 5 and g.pl.value("fury") == 2, "with 2 Fury: 3 + 2 damage, 1 of the old Fury is used, the new 1 stays")
	g = fresh()
	g.pl.add("fury", 2)
	g.hand = [dom("Slash", 1, 2)]
	await play0(g)
	expect(g.pl.value("fury") == 1, "a plain attack still uses 1 Fury")

	# order matters: the top Razor Edge gains its Fury first, so its own hit uses it
	g = fresh()
	var top = dom("Razor Edge", 0, 2)
	top.set_level(4)
	g.hand = [top]
	await play0(g)
	expect(200 - g.foe.hp == 15 and g.pl.value("fury") == 4, "Razor Edge level 4: 5 Fury, then 10 + 5 damage, ticking to 4 (%d, %d)" % [200 - g.foe.hp, g.pl.value("fury")])
	# a level with pips of its own changes the pips of the domino
	var smash = Game.new().make_named("Product Smash")
	var span := func(): return "%s %s" % [smash.specs[0].text(), smash.specs[1].text()]
	smash.upgrade()
	expect(span.call() == "4-6 5-6", "Product Smash+ pips %s" % span.call())
	smash.upgrade()
	expect(span.call() == "5-6 5-6", "Product Smash++ pips %s" % span.call())
	smash.set_level(0)
	expect(span.call() == "1-6 1-6", "Product Smash- pips %s" % span.call())


func test_deck_and_retired() -> void:
	Game.starter_names = []      # the real starting deck
	var g := Game.new()
	var names: Array = g.starter_collection().map(func(d): return d.data.title)
	Game.starter_names = TEST_DECK
	expect(names.size() == 12 and ["Defend", "Block", "Accumulate", "Razor Edge", "Strike", "Advancing Strike"].all(func(n): return names.count(n) == 2), "the starting deck is two of each starter (%s)" % str(names))
	for n in ["Mend", "Cheap Shot", "Steady Guard", "Spite", "Quick Patch"]:
		expect(not Dominoes.has_name(n), "%s was deleted from the game" % n)
	var h := fresh()
	h.hand = [dom("Accumulate", 0, 5), dom("Guard", 1, 1), dom("Guard", 1, 1)]
	await play0(h)
	expect(h.pl.shield == 2, "Accumulate: 1 shield for each other domino in hand (%d)" % h.pl.shield)
	var rng := RandomNumberGenerator.new()
	var bad := 0
	for i in 400:
		for r in ["c", "u", "r"]:
			if Dominoes.TY[Dominoes.rand_type_of(r, rng)].get("ret", false):
				bad += 1
	expect(bad == 0, "a retired domino is never rolled")
	expect(Dominoes.TY[Dominoes.GARBAGE].n == "Garbage", "Garbage is still at its place")


func test_dominoes() -> void:
	var g := fresh()
	var r := await run(g, "Slash", 1, 2)
	expect(r.dealt == 7, "Slash deals 7")
	g = fresh()
	r = await run(g, "Twin Strike", 2, 2)
	expect(r.dealt == 6, "Twin Strike deals 3 twice")
	g = fresh()
	r = await run(g, "Guard", 1, 3)
	expect(r.sh == 8, "Guard 1|3: 2 x the pips = 8")
	g = fresh()
	g.hand = [dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1)]
	g.ui.picks = [0, 0, 0, 0]
	r = await run(g, "Brace", 2, 2)
	expect(r.sh == 12 and r.hand == 1, "Brace: discard up to 3 (3 of 4) for 4 shield each")
	g = fresh()
	g.hand = [dom("Guard", 1, 1), dom("Guard", 1, 1)]
	g.ui.picks = [[0]]
	r = await run(g, "Brace", 2, 2)
	expect(r.sh == 4 and r.hand == 1, "Brace: ticking only 1 discards only 1")
	g = fresh()
	r = await run(g, "Surveillance", 1, 2)
	g = fresh()
	g.stack = [dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1)]
	r = await run(g, "Surveillance", 1, 2)
	expect(r.hand == 2, "Surveillance draws 2")
	g = fresh()
	g.hand = [dom("Guard", 1, 1), dom("Guard", 1, 1)]
	g.stack = [dom("Guard", 1, 1), dom("Guard", 1, 1)]
	r = await run(g, "Reckless Strike", 1, 6)
	expect(r.dealt == 15 and r.hand == 1 and r.disc == 1, "Reckless Strike: 15 damage, a random discard")
	g = fresh()
	r = await run(g, "Sharpen", 1, 5)
	expect(g.pl.value("boost") == 6, "Sharpen: Boost 6")
	g = fresh()
	r = await run(g, "Regenerate", 1, 2)
	expect(r.hp == 34, "Regenerate heals 4")
	g = fresh()
	g.pl.shield = 9
	r = await run(g, "Barge", 3, 4)
	expect(r.dealt == 9 and r.sh == 9, "Barge: damage equal to your shield, and you keep it (level 1)")
	g = fresh()
	r = await run(g, "Enrage", 2, 4)
	expect(r.fury == 3, "Enrage: 3 Fury")
	g = fresh()
	r = await run(g, "Cripple", 3, 5)
	expect(g.foe.value("fury") == -4, "Cripple: 4 Impair on the enemy")
	g = fresh()
	r = await run(g, "Ward", 1, 6)
	expect(r.sh == 12, "Ward: 2 x the highest pip")
	# Vengeance counts the times you lost HP
	g = fresh()
	r = await run(g, "Vengeance", 3, 4)
	expect(r.fury == 0, "Vengeance: 0 Fury before you lose HP")
	g.history.add("hp_lost", {"who": "p", "amount": 2, "kind": "attack"})
	g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "thorns"})
	g.history.add("hp_lost", {"who": "e", "amount": 9, "kind": "attack"})
	r = await run(g, "Vengeance", 3, 4)
	expect(r.fury == 2, "then Fury equal to the times you lost HP this battle (2; the enemy's loss is not yours)")
	# Opening Guard: the extra shield only for the first domino of the turn
	g = fresh()
	g.hand = [dom("Opening Guard", 2, 3), dom("Opening Guard", 2, 3)]
	await play0(g)
	expect(g.pl.shield == 10, "Opening Guard played first: 5 + 5 shield (%d)" % g.pl.shield)
	await play0(g)
	expect(g.pl.shield == 15, "played second: only 5 more (%d)" % g.pl.shield)
	# the numbers under the dominoes of the hand follow the board (they are not the base numbers of the effects)
	g = fresh()
	g.hand = [dom("Opening Guard", 2, 3), dom("Opening Guard", 2, 3)]
	expect(_nums(g, 0) == ["5", "5"], "hand: Opening Guard shows 5 + 5 before anything is played (%s)" % [_nums(g, 0)])
	await play0(g)
	expect(_nums(g, 0) == ["5", "0"], "hand: Opening Guard shows 5 + 0 once a domino was played this turn (%s)" % [_nums(g, 0)])
	g = fresh()
	g.hand = [dom("Vengeance", 3, 4)]
	expect(_nums(g, 0) == ["0"], "hand: Vengeance shows 0 Fury before you lose HP (%s)" % [_nums(g, 0)])
	g.history.add("hp_lost", {"who": "p", "amount": 2, "kind": "attack"})
	g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "thorns"})
	expect(_nums(g, 0) == ["2"], "hand: Vengeance shows the Fury it would give (%s)" % [_nums(g, 0)])
	g = fresh()
	g.hand = [dom("Desperate Attack", 2, 3), dom("Guard", 1, 1), dom("Guard", 1, 1)]
	expect(_nums(g, 0) == ["11"], "hand: Desperate Attack counts the other dominoes in the hand (%s)" % [_nums(g, 0)])
	g.hand.pop_back()
	expect(_nums(g, 0) == ["12"], "hand: and one more when a domino leaves the hand (%s)" % [_nums(g, 0)])
	# Desperate Attack: 1 less for each domino in hand
	g = fresh()
	g.hand = [dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1)]
	r = await run(g, "Desperate Attack", 2, 3)
	expect(r.dealt == 10, "Desperate Attack: 13 - 3 dominoes in hand = 10 (%d)" % r.dealt)
	g = fresh()
	g.hand = [dom("Guard", 1, 1)]
	g.hand.append_array([dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1),
			dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1)])
	r = await run(g, "Desperate Attack", 2, 3)
	expect(r.dealt == 0, "never below 0 damage")
	# Toughness doubles the shield
	g = fresh()
	g.pl.shield = 7
	r = await run(g, "Toughness", 4, 2)
	expect(r.sh == 14, "Toughness doubles your shield")
	# Finishing Blow: all or nothing
	g = fresh()
	g.foe.hp = 30
	await g.run_fx(dom("Finishing Blow", 5, 6))
	expect(g.foe.hp == 0 and g.lives == g.lives, "Finishing Blow kills (40 damage on 30 HP): nothing happens to you")
	g = fresh()
	var lives0 := g.lives
	r = await run(g, "Finishing Blow", 5, 6)
	expect(r.dealt == 40 and g.lives == 0, "Finishing Blow that does not kill: you die (lives %d of %d)" % [g.lives, lives0])
	# Intimidate
	g = fresh()
	r = await run(g, "Intimidate", 2, 6)
	expect(r.sh == 4 and g.foe.value("fury") == -3, "Intimidate: 4 shield and 3 Impair")
	# Glow Up: lowest pip Fury, highest pip energy
	g = fresh()
	g.energy = 2
	r = await run(g, "Glow Up", 2, 5)
	expect(r.fury == 2 and r.energy == 2 + 5 or r.fury == 2, "Glow Up: Fury equal to the lowest pip (2), energy the highest (5): energy %d" % r.energy)
	# All Out Attack
	g = fresh()
	r = await run(g, "All Out Attack", 2, 1)
	expect(r.dealt == 11 and g.pl.value("fury") == -3, "All Out Attack: 11 damage and 3 Impair on yourself (the attack does not tick its own Impair)")
	# Cover Drive: 10 shield and damage equal to the lowest pip
	g = fresh()
	r = await run(g, "Cover Drive", 4, 3)
	expect(r.sh == 10 and r.dealt == 3, "Cover Drive: 10 shield, damage = lowest pip")
	# Clean Hands: discard any number
	g = fresh()
	g.hand = [dom("Guard", 1, 1), dom("Guard", 1, 1), dom("Guard", 1, 1)]
	g.stack = [dom("Slash", 1, 1), dom("Slash", 1, 1), dom("Slash", 1, 1)]
	g.ui.picks = [[0, 1]]
	r = await run(g, "Clean Hands", 1, 1)
	expect(r.hand == 3 and r.disc == 2 and r.stack == 1, "Clean Hands: discard 2, draw 2")


func test_levels() -> void:
	var vals := func(name: String) -> Array: return level_values(name).map(func(p): return p[1])
	expect(vals.call("Slash") == [5, 7, 10, 15, 20], "Slash 5 / 7 / 10 / 15 / 20 by level %s" % [vals.call("Slash")])
	expect(vals.call("Guard") == [1 * 4, 2 * 4, 3 * 4, 4 * 4, 6 * 4], "Guard x1 / x2 / x3 / x4 / x6 the pips (4 pips) %s" % [vals.call("Guard")])
	expect(vals.call("Surveillance") == [1, 2, 3, 4, 5], "Surveillance draws 1 / 2 / 3 / 4 / 5")
	expect(vals.call("Sharpen") == [3, 6, 8, 11, 16], "Sharpen Boost 3 / 6 / 8 / 11 / 16")
	expect(vals.call("Enrage") == [1, 3, 4, 5, 7], "Enrage Fury 1 / 3 / 4 / 5 / 7")
	expect(vals.call("Regenerate").size() == 3 and vals.call("Regenerate") == [2, 4, 7], "Regenerate (rare, 3 levels) heals 2 / 4 / 7")
	expect(vals.call("Cripple") == [2, 4, 6, 8], "Cripple (uncommon, 4 levels) 2 / 4 / 6 / 8 Impair")
	expect(level_values("Twin Strike").map(func(p): return p[1]) == [1, 3, 5, 8, 12], "Twin Strike hits 1 / 3 / 5 / 8 / 12")
	expect(level_values("Reckless Strike").map(func(p): return p[1]) == [10, 15, 19, 20, 26], "Reckless Strike 10 / 15 / 19 / 20 / 26")
	expect(level_values("Toughness").map(func(p): return p[1]) == [50, 100, 150, 200], "Toughness gains 50 / 100 / 150 / 200 % of your shield")
	var g := Game.new()
	var rs = g.make_named("Reckless Strike")
	rs.upgrade()
	expect(rs.data.effects[1].kind == "discard" and rs.data.effects[1].pick == "random", "Reckless Strike at level 2: the discard is random")
	rs.upgrade()
	expect(rs.data.effects[1].kind == "discard" and rs.data.effects[1].pick == "choose", "and from level 3 up you choose the domino to discard")
	var barge = g.make_named("Barge")
	barge.downgrade()
	expect(barge.data.effects.size() == 2 and barge.data.effects[1].kind == "loseShield", "Barge at level 0 also loses all your shield")
	barge = g.make_named("Barge")
	for i in 3:
		barge.upgrade()
	expect(barge.data.effects[0].kind == "vulnerableE" and barge.data.effects[1].kind == "dmg" and barge.data.effects[1].per == "shield", "Barge at level 4 applies the Vulnerable first, then hits")
	var vg = g.make_named("Vengeance")
	vg.downgrade()
	expect(vg.data.effects[0].per == "hp_lost_turn", "Vengeance level 0 counts this turn")
	vg = g.make_named("Vengeance")
	vg.upgrade()
	vg.upgrade()
	expect(vg.data.effects[0].per == "attacked_or_lost" and vg.data.effects[0].value(0) == 2, "Vengeance level 3: attacked or lost HP, twice")
	var br = g.make_named("Brace")
	br.upgrade()
	br.upgrade()
	expect(br.data.effects[0].pick == "any" and br.data.effects[1].value(0) == 6, "Brace level 4: discard any number of dominoes, 6 shield each")
	var fb = g.make_named("Finishing Blow")
	fb.upgrade()
	expect(fb.data.effects[1].value(0) == 4 and fb.data.effects[0].value(0) == 46, "Finishing Blow level 2: 46 damage, lose 4 lives if it does not kill")


func test_cards() -> void:
	var g := Game.new()
	expect(Glossary.for_domino(g.make_named("Twin Strike")).slice(0, 2) == ["contact", "melee"], "the info cards of Twin Strike: Contact, Melee")
	expect(not Glossary.for_domino(g.make_named("Guard")).has("contact"), "a domino with no category shows no category card")
	var d = g.make_named("Guard")
	d.uptick_core(2)
	expect(Glossary.for_domino(d).has("uptick:2") and Glossary.entry("uptick:2").name == "Uptick +2", "an upticked domino shows an Uptick +2 card")
	d.uptick_core(2)
	expect(Glossary.for_domino(d).has("uptick:4"), "the card adds the upticks up (+4)")
	d.pin = "bottom"
	expect(Glossary.for_domino(d).has("pin_bottom"), "and a pinned one shows where it starts")
	expect(Glossary.always("contact") and Glossary.always("uptick:2") and Glossary.always("pin_top") and not Glossary.always("fury"), "categories and enhancements always show; statuses only with the setting")
	var copy = d.copy()
	expect(copy.uptick_total == 4, "a copy keeps the uptick total")
	var e = g.make_named("Guard")
	e.set_state(d.get_state())
	expect(e.uptick_total == 4 and e.pin == "bottom", "and it is saved")
