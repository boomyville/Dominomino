extends "res://tests/harness.gd"
## Headless tests for the rules, the dominoes and the battle loop. Run from the project folder:
##   godot --headless -s tests/test_rules.gd
## Exits with the number of failures.

const Game = preload("res://scripts/game.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const NullUI = preload("res://scripts/null_ui.gd")
const Domino = preload("res://scripts/domino.gd")
const Foe = preload("res://scripts/foe.gd")
const Combatant = preload("res://scripts/combatant.gd")

var cat: Array = Dominoes.build()


func mk(x: int, y: int, rot: int, a: int, b: int) -> Dictionary:
	return {"x": x, "y": y, "rot": rot, "a": a, "b": b}


func mki(x: int, y: int, rot: int, a: int, b: int, i: int) -> Dictionary:
	var m := mk(x, y, rot, a, b)
	m.i = i
	return m


func ti(name: String) -> int:
	for i in cat.size():
		if cat[i].title == name:
			return i
	return -1


func dom(name: String, a: int, b: int):
	return Domino.new(cat[ti(name)], a, b)


## Make the combat history say that n dominoes have been played this battle.
func set_played(g: Game, n: int) -> void:
	g.history.clear()
	for i in n:
		g.history.add("domino_played", {"a": 0, "b": 0, "cost": 0, "attack": false})


func garb():
	return Domino.new(cat[Dominoes.GARBAGE], 0, 0)


## A game set up for testing one domino: 30/50 HP, a 200 HP enemy, 4 dominoes in the stack.
func fresh() -> Game:
	var g := Game.new()
	g.pl.hp = 30
	g.foe = Foe.new(1)
	g.foe.hp = 200
	g.foe.max_hp = 200
	g.foe.intent = []
	g.hand = []
	g.stack = [dom("Sword Slash", 1, 1), dom("Twin Strike", 2, 2), dom("Guard", 3, 3), dom("Fortify", 4, 4)]
	g.discard = []
	return g


func run(g: Game, name: String, a: int, b: int) -> Dictionary:
	await g.run_fx(dom(name, a, b))
	return {"dealt": 200 - g.foe.hp, "hp": g.pl.hp, "sh": g.pl.shield, "max_sh": g.pl.max_shield, "pow": g.pl.value("power"),
			"boost": g.pl.value("boost"), "fury": g.pl.value("fury"), "efury": g.foe.value("fury"), "hand": g.hand.size(),
			"stack": g.stack.size(), "disc": g.discard.size(), "lives": g.lives}


## Find a legal spot for a domino with these pips (null if none).
func find_spot(g: Game, a: int, b: int):
	for r in 4:
		var dm := Game.dims(r)
		for x in range(0, Game.N - int(dm.x) + 1):
			for y in range(0, Game.N - int(dm.y) + 1):
				if g.check({"x": x, "y": y, "rot": r, "a": a, "b": b}).ok:
					return {"x": x, "y": y, "rot": r}
	return null


func _initialize() -> void:
	randomize()
	Game.starter_gear = false      # these tests want a plain start (no weapon, no pendant)
	await _tests()
	finish()


func _tests() -> void:
	# ---------- catalogue ----------
	expect(Dominoes.TY.size() >= 127 and Dominoes.TY[Dominoes.GARBAGE].n == "Garbage", "126 dominoes (80 from the web build + 46 new) plus Garbage; dominoes made later come after Garbage")
	var rc := {"c": 0, "u": 0, "r": 0, "w": 0, "g": 0, "x": 0, "l": 0}
	var names := {}
	for i in Dominoes.TY.size():
		var t = Dominoes.TY[i]
		if i < 127:       # the built-in dominoes: dominoes added later (after Garbage) do not change these counts
			rc[t.r] += 1
		names[t.n] = true
	expect(rc == {"c": 35, "u": 51, "r": 28, "w": 10, "g": 1, "x": 1, "l": 1}, "rarity counts 35 common / 51 uncommon / 28 rare / 10 weapon / 1 token / 1 legendary (retired ones included) %s" % rc)
	expect(names.size() == Dominoes.TY.size(), "all names are unique")
	expect(cat[Dominoes.GARBAGE].title == "Garbage" and cat[Dominoes.GARBAGE].is_garbage(), "Garbage is the last entry")
	# every effect size matches the balance fixture (tools/dump_domino_values.gd rewrites it after a balance change on purpose)
	var fixture = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/domino_values.json"))
	var bad := 0
	for i in fixture.size():
		var f = fixture[i]
		# the fixture ends with Garbage, which sits after the new dominoes in the Godot catalogue
		var at: int = Dominoes.GARBAGE if f.n == "Garbage" else i
		var t = Dominoes.TY[at]
		var d = cat[at]
		var cid: String = d.condition.id if d.condition != null else ""
		if f.n != d.title or f.r != d.rarity or f.c != cid or f.fx.size() != d.effects.size():
			bad += 1
			continue
		for j in f.fx.size():
			var e = d.effects[j]
			if f.fx[j].k != e.kind or int(f.fx[j].t) != (int(t.fx[j].get("t", 0)) if e.kind == "hit" else 0):
				bad += 1
			for s in 13:
				if int(f.fx[j].vals[s]) != e.value(s):
					bad += 1
	expect(bad == 0, "every domino x 13 pip totals match the balance fixture (%d mismatches)" % bad)
	var allc := true
	for d in cat:
		if d.condition != null and d.condition.text == "":
			allc = false
	expect(allc, "every play condition has text")

	# ---------- Combatant and statuses ----------
	var cb := Combatant.new(40)
	expect(cb.hp == 40 and cb.max_hp == 40 and cb.shield == 0 and cb.max_shield == 9, "a Combatant starts at full HP, no shield, max shield 9")
	cb.add("fury", 3)
	cb.add("power", 2)
	cb.add("boost", 4)
	expect(cb.attack_damage(5) == 14, "Fury, Power and Boost all add to damage (5 + 3 + 2 + 4)")
	expect(cb.status_lines() == ["Fury 3", "Power +2", "Boost +4"], "status lines in tag order %s" % [cb.status_lines()])
	cb.finish_attack()
	expect(cb.value("fury") == 2 and cb.value("power") == 2 and cb.value("boost") == 0, "after an attack: Fury ticks, Power stays, Boost is used up")
	cb.add("fury", -6)
	expect(cb.value("fury") == -4 and cb.status_lines()[0] == "Impair 4", "Impair is just negative Fury (2 - 6 = Impair 4)")
	expect(cb.attack_damage(3) == 1 and cb.attack_damage(1) == 0, "Impair lowers damage but never below 0")
	cb.finish_attack()
	expect(cb.value("fury") == -3, "Impair ticks toward 0 too")
	cb.shield = 5
	var tk := cb.take_damage(8)
	expect(tk.absorbed == 5 and tk.taken == 3 and cb.hp == 37 and cb.shield == 0, "shield soaks first, the rest hurts")
	expect(cb.heal(10) == 3 and cb.hp == 40, "healing stops at max HP")
	cb.lose_hp(100)
	expect(cb.hp == 0, "HP never goes below 0")
	expect(Foe.new(1).title == "Gruff Hare" and Foe.new(2).lv == 2 and Foe.new(7).title == "Hare Lord 7", "Foe has a level and a name")
	expect(cat[ti("Sword Slash")].has_attack() and not cat[ti("Guard")].has_attack() and cat[ti("Twin Strike")].has_attack(), "DominoData knows which dominoes are attacks")
	var orig = dom("Sword Slash", 3, 4)
	orig.ang = 180
	var cp2 = orig.copy()
	expect(cp2.a == 3 and cp2.b == 4 and cp2.ang == 180 and cp2.data == orig.data and cp2 != orig, "a Domino copy keeps kind, pips and turn (it is used to restore a battle)")

	# ---------- board rules ----------
	var g := Game.new()
	expect(g.check(mk(5, 5, 0, 1, 1)).why == "Connect to your character", "must connect to own character")
	expect(g.check(mk(10, 7, 0, 1, 1)).why == "Space taken", "cannot overlap a character")
	expect(g.check(mk(5, 7, 0, 1, 1)).why == "Cannot touch the enemy's base", "the player cannot play next to the enemy's base")
	expect(g.check(mk(5, 7, 0, 1, 1), true, "c").get("why", "") != "Cannot touch the enemy's base", "the rule is the player's: the computer is not held to it")
	var r := g.check(mk(9, 7, 0, 3, 6))
	expect(r.ok and r.cost == 9, "3|6 touching only the character costs 9")
	g.hand = [dom("Sword Slash", 3, 6)]
	var m := mk(9, 7, 0, 3, 6)
	m.i = 0
	await g.play_domino(m)
	expect(g.energy == 1 and g.hand.size() == 0 and g.placed.size() == 1, "energy 10 -> 1, domino leaves hand and stays on the board")
	expect(g.discard.size() == 0, "a played domino does not go to the discard pile")
	expect(g.check(mk(9, 7, 0, 1, 1)).why == "Space taken", "cannot overlap a domino")
	expect(g.check(mk(8, 6, 1, 5, 2)).why == "Pips must match", "touching pips must match")
	expect(g.check(mk(9, 8, 0, 3, 6)).why == "Touches same domino twice", "touch the same domino only once")
	g.energy = 5
	r = g.check(mk(8, 7, 1, 3, 2))
	expect(r.ok and r.cost == 2, "touching half is free, other half costs its pips")
	g.energy = 1
	expect(g.check(mk(8, 7, 1, 3, 2)).why == "Needs 2 energy", "not enough energy")
	expect(g.check(mk(8, 7, 1, 3, 2), true).ok, "free flag ignores energy")

	# ---------- the original effects ----------
	g = fresh(); r = await run(g, "Sword Slash", 3, 4);       expect(r.dealt == 9, "Slash 3|4 deals 9")
	g = fresh(); r = await run(g, "Sword Slash", 6, 6);       expect(r.dealt == 14, "Slash 6|6 deals 14 (bigger pips, bigger effect)")
	g = fresh(); r = await run(g, "Twin Strike", 3, 4);   expect(r.dealt == 6, "Twin Strike 3|4 deals 3 + 3")
	g = fresh(); r = await run(g, "Triple Attack", 3, 3); expect(r.dealt == 9, "Triple Attack deals 3 x 3")
	g = fresh(); r = await run(g, "Guard", 2, 3);  expect(r.sh == 10, "Guard 2|3 gains 10 shield (2 x the pips)")
	g = fresh(); r = await run(g, "Fortify", 2, 4);     expect(r.max_sh == 11 and r.sh == 4, "Fortify 2|4: max shield + the lowest pip (2 on 9), shield the highest pip (4)")
	g = fresh(); g.hand = [dom("Guard", 1, 1), dom("Guard", 2, 2), dom("Guard", 3, 3)]; g.ui.picks = [0, 0, -1]
	r = await run(g, "Brace", 2, 2);                    expect(r.sh == 8 and r.hand == 1, "Brace 2|2: discard 2 of 3 dominoes (then Done) for 4 shield each: 8")
	g = fresh(); r = await run(g, "Surveillance", 5, 5); expect(r.hand == 2, "Surveillance 5|5 draws 2 (fixed)")
	g = fresh(); g.hand = [dom("Guard", 1, 1), dom("Guard", 2, 2)]
	r = await run(g, "Reckless Strike", 3, 3);          expect(r.dealt == 15 and r.hand == 1 and r.disc == 1, "Reckless Strike 3|3: 15 damage + a random discard")
	g = fresh(); g.stack = [dom("Guard", 1, 1), dom("Guard", 2, 2)]
	r = await run(g, "Gambit", 2, 3);                   expect(r.hand == 1 and r.fury == 3 and r.hp == 28, "Gambit 2|3: draw 1, Fury equal to the highest pip (3), lose the lowest pip (2) HP")
	g = fresh(); r = await run(g, "Scout", 3, 3);       expect(r.hand == 1 and r.stack == 3 and r.sh == 3, "Scout 3|3: finds a domino from the stack (pick), shield 3")
	g = fresh(); r = await run(g, "War Cry", 4, 4);     expect(r.pow == 3, "War Cry 4|4 gains Power 3")
	g = fresh(); r = await run(g, "Sharpen", 3, 4);     expect(r.boost == 6, "Sharpen 3|4 gives Boost 6 (fixed)")
	g = fresh(); r = await run(g, "Mend", 3, 4);        expect(r.hp == 39, "Mend 3|4 heals 9")
	g = fresh(); g.pl.hp = 45; r = await run(g, "Mend", 6, 6); expect(r.hp == 50, "healing is capped at max HP")
	g = fresh(); g.hand = [dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1)]
	var e0 := g.energy
	r = await run(g, "Chaotic Force", 3, 2)
	expect(g.hand[0].a == 3 and g.hand[2].b == 3 and g.energy == e0 + 3, "Chaotic Force 3|2: every domino in hand up by the lowest pip (2), energy the highest (3)")
	g = fresh(); g.hand = [dom("Sword Slash", 1, 1)]
	r = await run(g, "Regenerate", 3, 4);              expect(r.hp == 34 and r.hand == 1, "Regenerate 3|4: heal 4 (fixed), no draw")
	g = fresh(); g.stack = [dom("Guard", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1)]; r = await run(g, "Battle Trance", 3, 4); expect(r.hand == 2 and r.stack == 2, "Battle Trance: draws 2 attacks from the stack (not the skill)")
	g = fresh(); g.pl.shield = 6; r = await run(g, "Barge", 3, 4); expect(r.dealt == 6 and r.sh == 6, "Barge 3|4: damage equal to your shield (6)")
	g = fresh(); r = await run(g, "Precision", 3, 4);   expect(r.boost == 7 and r.hand == 1, "Precision 3|4: Boost 7 and draw 1")
	g = fresh(); r = await run(g, "Lifesteal", 3, 4);   expect(r.dealt == 6 and r.hp == 33, "Lifesteal 3|4: 6 damage and heal 3")
	g = fresh(); g.hand = [dom("Sword Slash", 1, 1)]; g.ui.picks = [0]
	await run(g, "Loaded Dice", 2, 2)
	expect(g.hand.size() == 3 and g.stats.rerolls == 1, "Loaded Dice rerolls the chosen domino (pick) and draws 2")

	# ---------- Fury / Impair ----------
	g = fresh(); r = await run(g, "Enrage", 3, 3);     expect(r.fury == 3, "Enrage 3|3 gains 3 Fury")
	g = fresh(); r = await run(g, "Cripple", 3, 3);       expect(r.efury == -4, "Cripple 3|3 puts 4 Impair on the enemy")
	g = fresh(); g.pl.add("fury", 3); r = await run(g, "Sword Slash", 3, 4)
	expect(r.dealt == 12 and r.fury == 2, "Fury adds to damage (9 + 3) and ticks down after an attack")
	g = fresh(); g.pl.add("fury", -3); r = await run(g, "Sword Slash", 3, 4)
	expect(r.dealt == 6 and r.fury == -2, "Impair subtracts (9 - 3) and ticks up toward 0")
	g = fresh(); g.pl.add("fury", -9); r = await run(g, "Sword Slash", 0, 0);  expect(r.dealt == 0, "damage never goes below 0")
	g = fresh(); g.pl.add("fury", 3); r = await run(g, "All Out Attack", 4, 4)
	expect(r.dealt == 14 and r.fury == 0, "3 Fury + 3 Impair on self nets 0 (dealt %d, fury %d)" % [r.dealt, r.fury])
	g = fresh(); g.pl.add("fury", -2); r = await run(g, "Enrage", 0, 0); expect(r.fury == 1, "gaining Fury (3) cancels Impair (-2) first (no attack, no tick)")
	g = fresh(); r = await run(g, "Rampage", 2, 3);   expect(r.dealt == 5 and r.fury == 1 and r.stack == 5, "Rampage: Fury 2 first, then 3 + 2 damage, ticks to 1, and a copy goes into the stack (4 + 1)")
	g = fresh(); r = await run(g, "Ward", 2, 3);       expect(r.sh == 6, "Ward 2|3: shield 2 x the highest pip (6)")
	g = fresh(); r = await run(g, "Vengeance", 2, 3);  expect(r.fury == 0, "Vengeance: no Fury before you have lost HP")
	g = fresh(); g.history.add("hp_lost", {"who": "p", "amount": 3, "kind": "attack"}); g.history.add("hp_lost", {"who": "p", "amount": 2, "kind": "attack"})
	r = await run(g, "Vengeance", 2, 3);                 expect(r.fury == 2, "Vengeance: Fury equal to the times you lost HP this battle (2)")
	g = fresh(); r = await run(g, "Spare Parts", 2, 2); expect(r.stack == 5 and r.sh == 7, "Spare Parts adds a random domino to the stack")
	g = fresh(); r = await run(g, "Second Chance", 3, 3); expect(r.lives == 5 and r.stack == 6, "Second Chance: +2 lives and 2 dominoes in the stack")
	g = fresh(); r = await run(g, "Overwhelm", 3, 3);   expect(r.efury == -8 and r.boost == 8, "Overwhelm 3|3: 8 Impair on the enemy, Boost 8")
	g = fresh(); g.pl.add("boost", 9); r = await run(g, "Sword Slash", 3, 4)
	var second := await run(g, "Sword Slash", 3, 4)
	expect(r.dealt == 18 and r.boost == 0 and second.dealt - r.dealt == 9, "Boost is used up by the first attack: 18, then 9")
	g = fresh(); g.pl.add("boost", 9); r = await run(g, "Mend", 3, 4); expect(r.boost == 9, "Boost is kept when the domino is not an attack")
	g = fresh(); await run(g, "War Cry", 4, 4); await run(g, "Sword Slash", 3, 4); r = await run(g, "Sword Slash", 3, 4)
	expect(r.pow == 3, "Power stays after attacks")

	# ---------- play conditions ----------
	var cases := [
		["Hundred Cuts", [dom("Sword Slash", 6, 1)], [dom("Sword Slash", 2, 1)], "n:pips:le:0:6"],
		["Mulligan", [dom("Sword Slash", 1, 1)], [dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1)], "n:hand:ge:6"],
		["Light Hands", [dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1), dom("Sword Slash", 1, 1)], [], "n:hand:le:3"],
		["Steady Guard", [dom("Sword Slash", 1, 1)], [dom("Guard", 1, 1)], "n:atkHand:le:0"],
	]
	for c in cases:
		g = fresh()
		g.hand = [dom(c[0], 3, 3)] + c[1]
		var blocked := not g.cond_ok(0)
		g.hand = [dom(c[0], 3, 3)] + c[2]
		expect(blocked and g.cond_ok(0), "%s: blocked, then playable (%s)" % [c[0], c[3]])
	var single := [
		["Whirlwind", "pl.sh", 4, 0], ["Pure Heart", "bat", 1, 0], ["Cheap Shot", "turn", 1, 0],
		["Veteran's Edge", "played", 8, 9], ["Last Gasp", "hp", 40, 25],
	]
	for c in single:
		g = fresh()
		g.hand = [dom(c[0], 3, 3)]
		match c[1]:
			"pl.sh":
				g.pl.shield = c[2]
			"bat":
				g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "attack"})
			"turn":
				g.played_this_turn = true
			"played":
				set_played(g, c[2])
			"hp":
				g.pl.hp = c[2]
			"fsh":
				g.foe.shield = c[2]
		var before := g.cond_ok(0)
		match c[1]:
			"pl.sh":
				g.pl.shield = c[3]
			"bat":
				g.history.clear()
			"turn":
				g.played_this_turn = false
			"played":
				set_played(g, c[3])
			"hp":
				g.pl.hp = c[3]
			"fsh":
				g.foe.shield = c[3]
		expect(not before and g.cond_ok(0), "%s: blocked, then playable" % c[0])
	g = fresh(); g.hand = [garb()]
	expect(not g.can_play(0) and g.check_p(mki(12, 8, 0, 0, 0, 0)).why == "Garbage cannot be played", "Garbage can never be played")
	g.hand = [dom("Fortress", 3, 3)]
	g.pl.shield = 5
	expect(g.check_p(mki(12, 8, 0, 3, 3, 0)).why.begins_with("Needs:") and not g.can_play(0), "an unmet condition blocks the drop and the highlight")
	g.hand = [dom("Fortress", 3, 3), garb(), dom("Sword Slash", 3, 4)]
	g.pl.shield = 5
	var cp = [g.caps(0), g.caps(1), g.caps(2)]
	expect(cp[0].size() == 1 and cp[0][0].k == "x" and cp[0][0].num == "", "caption: unmet condition shows only a red X")
	expect(cp[1][0].k == "x" and cp[1][0].num == "", "caption: Garbage shows only an X")
	expect(cp[2][0].k == "damage" and cp[2][0].num == "9", "caption: Slash 3|4 shows damage 9")
	g.pl.shield = 0
	expect(g.caps(0)[0].k == "shield", "caption: the icon returns once the condition is met")

	# ---------- hand, stack and discard ----------
	g = fresh()
	g.hand = []
	for i in 12:
		g.hand.append(dom("Sword Slash", 1, 1))
	g.stack = [dom("Sword Slash", 2, 2)]
	expect(not g.draw_one() and g.hand.size() == 12 and g.stack.size() == 1, "a full hand (12) draws nothing")
	expect(g.ui.log.has("toast: Hand size is maxed"), "a 'Hand size is maxed' message is shown")
	g = fresh(); g.hand = []
	for i in 11:
		g.hand.append(dom("Sword Slash", 1, 1))
	g.stack = [dom("Sword Slash", 1, 2), dom("Sword Slash", 1, 2), dom("Sword Slash", 1, 2), dom("Sword Slash", 1, 2)]
	r = await run(g, "Surveillance", 5, 5)
	expect(r.hand == 12 and r.stack == 3, "a draw of 2 stops at the hand limit")
	g = fresh(); g.hand = []
	for i in 12:
		g.hand.append(dom("Sword Slash", 1, 1))
	g.ui.log.clear()
	r = await run(g, "Scout", 3, 3)
	expect(r.hand == 12 and r.stack == 4 and r.sh == 3 and not g.ui.log.has("pick: Find a domino"), "Scout with a full hand skips the search but still gives shield")
	g = fresh(); g.stack = []; g.discard = [dom("Sword Slash", 1, 2), dom("Sword Slash", 3, 4)]; g.hand = []
	expect(not g.draw_one() and g.discard.size() == 2 and g.hand.size() == 0, "the discard pile never goes back into the stack")

	# ---------- enemy intents ----------
	var intent_cases := [
		[[{"k": "atk", "v": 7}], 43, 0],
		[[{"k": "lifeatk", "v": 8}], 42, 1],
	]
	for c in intent_cases:
		g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.foe.intent = c[0]
		var l0 := g.lives
		await g.end_turn()
		expect(g.pl.hp == c[1] and l0 - g.lives == c[2], "%s: HP %d, lives lost %d" % [c[0][0].k, g.pl.hp, l0 - g.lives])
	g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.pl.shield = 9; g.pl.max_shield = 20; g.foe.intent = [{"k": "lifeatk", "v": 8}]
	await g.end_turn()
	expect(g.lives == 3 and g.pl.hp == 50, "life-attack fully blocked: no life lost")
	g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.foe.intent = [{"k": "discH"}]
	await g.end_turn()
	expect(g.discard.size() == 1, "enemy discards a random domino from your hand")
	g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.foe.intent = [{"k": "mill"}]
	g.stack = [dom("Sword Slash", 1, 1), dom("Sword Slash", 2, 2), dom("Sword Slash", 3, 3), dom("Sword Slash", 4, 4), dom("Sword Slash", 5, 5), dom("Sword Slash", 6, 6), dom("Sword Slash", 0, 1)]
	await g.end_turn()
	var gar := 0
	for d in g.hand + g.stack + g.discard:
		if d.data.is_garbage():
			gar += 1
	expect(g.discard.size() == 1 and gar == 1, "mill: top stack domino discarded, 1 Garbage added")
	g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.foe.intent = [{"k": "junk"}]
	await g.end_turn()
	gar = 0
	for d in g.hand + g.stack + g.discard:
		if d.data.is_garbage():
			gar += 1
	expect(gar == 3, "junk: 3 Garbage shuffled into the stack")
	g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.foe.add("fury", -3); g.foe.intent = [{"k": "atk", "v": 8}]
	expect(g.intent_text(g.foe.intent[0]) == "Attack 5", "intent shows the impaired damage")
	await g.end_turn()
	expect(g.pl.hp == 45 and g.foe.value("fury") == -2, "enemy Impair reduces its attack and ticks down")
	g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.foe.add("fury", -2); g.foe.intent = [{"k": "atk", "v": 4}, {"k": "atk", "v": 4}]
	await g.end_turn()
	expect(g.pl.hp == 50 - (2 + 3) and g.foe.value("fury") == 0, "Impair ticks per attack: 4-2 then 4-1")
	var kinds := {}
	var common := 0
	var other := 0
	var counts := {1: 0, 2: 0}
	for i in 3000:
		g.history.turn = i + 1            # the plan depends on the seed, the battle and the turn
		g.new_intent()
		counts[g.foe.intent.size()] += 1
		for it in g.foe.intent:
			kinds[it.k] = true
			if it.k == "atk" or it.k == "blk":
				common += 1
			else:
				other += 1
	expect(kinds.size() == 6, "all 6 intent kinds occur %s" % [kinds.keys()])
	expect(common > other * 2, "attacks and blocks are common, the new effects uncommon")
	expect(counts[1] > 800 and counts[2] > 800 and counts.size() == 2, "the enemy plans 1 or 2 dominoes")
	g = Game.new(); g.played_this_turn = true; g.hand.resize(3); g.foe.intent = [{"k": "atk", "v": 6}, {"k": "atk", "v": 4}]
	await g.end_turn()
	expect(g.stats.cpu == 2 and g.pl.hp == 40, "two planned attacks: two enemy dominoes placed, 6 + 4 damage")
	expect(g.hand.size() == 7 and g.energy == 10 and g.history.turn == 2, "end of turn: 4 drawn, energy refilled, turn counter up")

	# ---------- lives and being stuck ----------
	g = Game.new(); g.foe.intent = [{"k": "blk", "v": 3}]
	await g.end_turn()
	expect(g.lives == 2 and g.ui.flashes >= 1, "ending a turn with no play loses a life and flashes")
	g = Game.new()
	g.hand = [garb()]
	g.stack = []
	g.foe.intent = [{"k": "blk", "v": 3}]
	await g.stuck_check()
	expect(g.ended and g.lives == 0 and g.reason == "You ran out of lives", "stuck turn after turn: lives run out, game over (%s)" % g.reason)
	g = Game.new()
	var l0 := g.lives
	await g.stuck_check()
	expect(g.lives == l0, "a playable hand does not cost a life")
	g = Game.new(); g.pl.hp = 5; g.played_this_turn = true; g.hand.resize(3); g.foe.intent = [{"k": "atk", "v": 11}]
	await g.end_turn()
	expect(g.ended and g.reason == "You were defeated", "defeat when HP reaches 0")
	g = Game.new(); g.hand.clear()
	g.hand.append(dom("Battle Lust", 6, 6))
	g.pl.hp = 2
	g.energy = 12
	var sp = find_spot(g, 6, 6)
	var pm := {"x": sp.x, "y": sp.y, "rot": sp.rot, "a": 6, "b": 6, "i": 0}
	await g.play_domino(pm)
	expect(g.ended and g.reason == "You were defeated", "losing HP to your own domino can defeat you")

	# ---------- victory, reward, next battle ----------
	g = Game.new()
	g.pl.add("fury", 3)
	g.pl.add("power", 4)
	g.pl.add("boost", 6)
	g.pl.max_shield = 14
	g.pl.shield = 11
	g.pl.hp = 12
	g.foe.hp = 1
	g.hand = [dom("Sword Slash", 6, 6)]
	g.energy = 12
	sp = find_spot(g, 6, 6)
	pm = {"x": sp.x, "y": sp.y, "rot": sp.rot, "a": 6, "b": 6, "i": 0}
	g.relic_chance = 0.0       # no artifact choice this time: just the domino reward
	g.ui.picks = [1]
	await g.play_domino(pm)
	expect(g.battle_no == 2 and g.stats.battles == 1 and not g.ended, "victory starts battle 2")
	expect(g.pl.hp == 12 and g.pl.max_hp == 50 and g.pl.value("fury") == 0 and g.pl.value("power") == 0 and g.pl.value("boost") == 0 and g.pl.max_shield == 9 and g.pl.shield == 0, "no healing between battles (HP stays 12), every status cleared")
	expect(g.collection.size() == 21 and g.hand.size() + g.stack.size() == 21, "the chosen domino is added: 21 owned, all in the new stack and hand")
	expect(g.placed.size() == 0 and g.discard.size() == 0 and g.hand.size() == 6, "board and discard pile cleared, a fresh hand of 6")
	expect(g.foe.lv == 2 and g.foe.hp == 85, "the next enemy is stronger (HP %d)" % g.foe.hp)
	expect(g.lives == 3, "lives carry over")
	expect(Foe.new(1).hp < Foe.new(2).hp and Foe.new(2).hp < Foe.new(3).hp, "each enemy has more HP")
	g = Game.new(); g.foe.hp = 1; g.hand = [dom("Sword Slash", 6, 6)]; g.energy = 12
	sp = find_spot(g, 6, 6)
	pm = {"x": sp.x, "y": sp.y, "rot": sp.rot, "a": 6, "b": 6, "i": 0}
	g.relic_chance = 0.0
	g.ui.picks = [-1]
	await g.play_domino(pm)
	expect(g.collection.size() == 20 and g.battle_no == 2, "Skip adds nothing and still starts the next battle")
	expect(g.ui.log.has("pick: Victory!"), "the reward screen was shown")

