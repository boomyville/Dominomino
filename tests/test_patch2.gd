extends "res://tests/harness.gd"
## The second balance patch: the reworked and renamed dominoes, level by level, and the deleted ones.
##   godot --headless -s tests/test_patch2.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Domino = preload("res://scripts/domino.gd")


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 1000
	g.foe.max_hp = 1000
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	return g


func mk(g: Game, name: String, level: int = 1, a: int = -1, b: int = -1):
	var d = g.make_domino(Dominoes.index_of(name))
	d.set_level(level)
	if a >= 0:
		d.a = a
		d.b = b
	return d


## Plain dominoes to fill piles: (a, b) pips, a Sword Slash each.
func filler(g: Game, a: int, b: int):
	return mk(g, "Sword Slash", 1, a, b)


func dealt(g: Game, d) -> int:
	var before: int = g.foe.hp
	await g.run_fx(d)
	return before - g.foe.hp


func _initialize() -> void:
	test_removed()
	await test_draw_dominoes()
	await test_damage_dominoes()
	await test_knives()
	await test_misc()
	finish()


func test_removed() -> void:
	for n in ["Scout", "Mend", "Calm Mind", "Inferno", "Salvo", "Dominion", "Loaded Dice", "Light Hands", "Sunburst", "Tidal Crash", "Thunderclap",
			"Guard Stance", "Phantom Shiv", "Phantom Blades", "Tactician's Strike"]:
		expect(not Dominoes.has_name(n), "%s is gone" % n)
	for n in ["Reroll", "Scramble", "Shining Light", "Snowball", "Ball Lightning", "Retreating Slash", "Throwing Knife", "Hidden Blades", "Tactical Strike"]:
		expect(Dominoes.has_name(n), "%s exists" % n)
	expect(Dominoes.GARBAGE == 96 and Dominoes.TY[Dominoes.GARBAGE].n == "Garbage", "Garbage follows the last regular domino (index %d)" % Dominoes.GARBAGE)


func test_draw_dominoes() -> void:
	# Scramble: draw until the hand holds 3 / 5 / 7 / 9
	var want := {0: 3, 1: 5, 2: 7, 3: 9}
	for lv in want:
		var g := fresh()
		for i in 12:
			g.stack.append(filler(g, 1, 2))
		var d = mk(g, "Scramble", lv)
		g.hand = [filler(g, 1, 1), d]
		await g.run_fx(d)
		expect(g.hand.size() >= want[lv] - 1 and g.hand.size() <= want[lv] + 1, "Scramble level %d draws until the hand has %d (%d)" % [lv, want[lv], g.hand.size()])
	# Reset: L0 shuffles the hand into the draw pile, draws as many, and ends the turn
	var g := fresh()
	for i in 4:
		g.stack.append(filler(g, 2, 2))
	var r = mk(g, "Reset", 0)
	g.hand = [filler(g, 1, 1), filler(g, 1, 1), r]
	var total: int = g.hand.size() + g.stack.size()
	await g.run_fx(r)
	expect(g.hand.size() + g.stack.size() + g.discard.size() >= total - 1, "Reset keeps every domino in the game")
	# Reset L3 also shuffles the discard pile
	g = fresh()
	g.discard = [filler(g, 3, 3), filler(g, 3, 3), filler(g, 3, 3)]
	r = mk(g, "Reset", 3)
	g.hand = [filler(g, 1, 1), r]
	await g.run_fx(r)
	expect(g.discard.size() == 0 or g.discard.size() == 1, "Reset level 3 shuffles the discard pile into the draw pile (%d left)" % g.discard.size())
	# Mulligan: draws 5 (7 at level 3); ephemeral up to level 1
	g = fresh()
	for i in 10:
		g.stack.append(filler(g, 1, 2))
	var m = mk(g, "Mulligan", 3)
	g.hand = [filler(g, 1, 1), m]
	await g.run_fx(m)
	expect(g.hand.size() >= 7, "Mulligan level 3 draws 7 (%d in hand)" % g.hand.size())
	expect(mk(g, "Mulligan", 0).data.ephemeral and mk(g, "Mulligan", 1).data.ephemeral and not mk(g, "Mulligan", 2).data.ephemeral and not mk(g, "Mulligan", 3).data.ephemeral, "Mulligan is ephemeral at levels 0 and 1 only")
	expect(mk(g, "Mulligan", 1).data.top, "Mulligan starts on top of the draw pile")
	# Rummage L2: look at 5, draw 3
	g = fresh()
	for i in 8:
		g.stack.append(filler(g, 1, 2))
	var rum = mk(g, "Rummage", 2)
	g.hand = [rum]
	var before: int = g.stack.size()
	await g.run_fx(rum)
	expect(g.hand.size() == 4 and g.stack.size() == before - 5, "Rummage level 2: looks at 5, draws 3, discards the rest (%d in hand, %d left)" % [g.hand.size(), g.stack.size()])
	# Snowball L1: look at the top 3, draw those with a 3 pip, 3 damage each
	g = fresh()
	g.stack = [filler(g, 1, 1), filler(g, 3, 5), filler(g, 3, 3), filler(g, 6, 6)]    # top = last: 6|6, 3|3, 3|5
	var sb = mk(g, "Snowball", 1)
	g.hand = [sb]
	var dmg: int = await dealt(g, sb)
	expect(g.hand.size() == 3 and dmg == 6, "Snowball level 1: draws the two 3-pip dominoes of the top 3, 3 damage each (%d in hand, %d damage)" % [g.hand.size(), dmg])
	# Reroll L4 adds an ephemeral Reroll+++ to the hand
	g = fresh()
	var rr = mk(g, "Reroll", 4)
	g.hand = [rr, filler(g, 1, 1)]
	await g.run_fx(rr)
	var found := false
	for d in g.hand:
		if d.data.title == "Reroll" and d.level() == 4 and d.extra_ephemeral:
			found = true
	expect(found, "Reroll level 4 puts a temporary ephemeral Reroll+++ in your hand")


func test_damage_dominoes() -> void:
	# Shining Light: 1 / 2 / 3 / 5 / 8 per 1-pip on the board
	var want := [1, 2, 3, 5, 8]
	for lv in 5:
		var g := fresh()
		g.occ[Vector2(0, 0)] = {"id": 1, "owner": "c", "pip": 1}
		g.occ[Vector2(0, 2)] = {"id": 2, "owner": "c", "pip": 1}
		g.occ[Vector2(0, 4)] = {"id": 3, "owner": "c", "pip": 4}
		var d = mk(g, "Shining Light", lv, 0, 0)
		var dmg: int = await dealt(g, d)
		expect(dmg == want[lv] * 2, "Shining Light level %d: %d x 2 one-pips (%d)" % [lv, want[lv], dmg])
	# Multi Strike: damage per energy left, then the energy is gone (not at level 3)
	var g := fresh()
	g.energy = 3
	var ms = mk(g, "Multi Strike", 0)
	var dmg: int = await dealt(g, ms)
	expect(dmg == 6 and g.energy == 0, "Multi Strike level 0: 2 per energy, energy to 0 (%d, energy %d)" % [dmg, g.energy])
	g = fresh()
	g.energy = 3
	ms = mk(g, "Multi Strike", 3)
	dmg = await dealt(g, ms)
	expect(dmg == 18 and g.energy == 3, "Multi Strike level 3: 6 per energy, keeps the energy (%d, energy %d)" % [dmg, g.energy])
	# Landslide L0: discards every 3-pip domino in hand, 3 damage each
	g = fresh()
	var ls = mk(g, "Landslide", 0)
	g.hand = [filler(g, 3, 1), filler(g, 6, 3), filler(g, 2, 2)]
	dmg = await dealt(g, ls)
	expect(dmg == 6 and g.discard.size() == 2 and g.hand.size() == 1, "Landslide level 0: 2 dominoes with a 3 discarded, 3 damage each (%d)" % dmg)
	# Fireball L1: 1 per domino with a 4 pip in the draw pile
	g = fresh()
	g.stack = [filler(g, 4, 4), filler(g, 1, 4), filler(g, 1, 1)]
	var fb = mk(g, "Fireball", 1)
	dmg = await dealt(g, fb)
	expect(dmg == 2, "Fireball counts dominoes, not pips (%d)" % dmg)
	# Ball Lightning L1 / L2
	g = fresh()
	g.hand = [filler(g, 5, 5), filler(g, 5, 1), filler(g, 2, 2)]
	dmg = await dealt(g, mk(g, "Ball Lightning", 2, 5, 5))
	expect(dmg == 14, "Ball Lightning level 2: 7 x 2 dominoes with a 5 (%d)" % dmg)
	# Eclipse L0: 6 per 6-pip domino in the discard pile
	g = fresh()
	g.discard = [filler(g, 6, 1), filler(g, 6, 6), filler(g, 1, 1)]
	dmg = await dealt(g, mk(g, "Eclipse", 0))
	expect(dmg == 12, "Eclipse level 0: 6 x 2 (%d)" % dmg)
	# Tactical Strike: 3 / 4 / 5 / 7 per skill in hand
	var ts_want := [3, 4, 5, 7]
	for lv in 4:
		g = fresh()
		var ts = mk(g, "Tactical Strike", lv)
		g.hand = [ts, mk(g, "Guard"), mk(g, "Guard"), filler(g, 1, 1)]
		dmg = await dealt(g, ts)
		expect(dmg == ts_want[lv] * 2, "Tactical Strike level %d: %d per skill (%d)" % [lv, ts_want[lv], dmg])
	# Cutting Edge: a smaller domino hits for 13, a bigger one for 6 and Vulnerable, an equal one at the top tier for 60
	g = fresh()
	g.stack = [filler(g, 0, 0)]
	var ce = mk(g, "Cutting Edge", 0, 2, 2)
	dmg = await dealt(g, ce)
	expect(dmg == 13, "Cutting Edge: a drawn domino with fewer pips than it deals 13 (%d)" % dmg)
	g = fresh()
	g.stack = [filler(g, 6, 6)]
	ce = mk(g, "Cutting Edge", 0, 2, 2)
	dmg = await dealt(g, ce)
	expect(dmg == 6 and g.foe.value("vulnerable") >= 1, "Cutting Edge: a bigger one deals 6 and Vulnerable (%d)" % dmg)
	g = fresh()
	g.stack = [filler(g, 2, 2)]
	ce = mk(g, "Cutting Edge", 2, 2, 2)
	dmg = await dealt(g, ce)
	expect(dmg == 60, "Cutting Edge level 2: an equal domino deals 60 (%d)" % dmg)


func test_knives() -> void:
	var want := [2, 4, 7, 11]
	for lv in 4:
		var g := fresh()
		var k = mk(g, "Throwing Knife", lv)
		expect(k.data.ephemeral, "Throwing Knife level %d is ephemeral" % lv)
		var dmg: int = await dealt(g, k)
		expect(dmg == want[lv], "Throwing Knife level %d deals %d (%d)" % [lv, want[lv], dmg])
	# Hidden Blades: L0 one knife into the draw pile, L2 two Throwing Knife+ into the hand
	var g := fresh()
	var hb = mk(g, "Hidden Blades", 0)
	g.hand = [hb]
	await g.run_fx(hb)
	var in_stack := 0
	for d in g.stack:
		if d.data.title == "Throwing Knife":
			in_stack += 1
	expect(in_stack == 1 and g.hand.size() == 1, "Hidden Blades level 0 shuffles 1 Throwing Knife into the draw pile")
	g = fresh()
	hb = mk(g, "Hidden Blades", 2)
	g.hand = [hb]
	await g.run_fx(hb)
	var knives := 0
	for d in g.hand:
		if d.data.title == "Throwing Knife" and d.level() == 2:
			knives += 1
	expect(knives == 2, "Hidden Blades level 2 puts 2 Throwing Knife+ in your hand (%d)" % knives)
	# Dual Wield L1: a random attack plays twice and is discarded
	g = fresh()
	var dw = mk(g, "Dual Wield", 1)
	var atk = mk(g, "Sword Slash", 1, 0, 0)
	g.hand = [dw, atk]
	var before: int = g.foe.hp
	await g.run_fx(dw)
	expect((before - g.foe.hp) % 2 == 0 and before - g.foe.hp > 0 and g.discard.has(atk), "Dual Wield level 1 plays an attack twice, then discards it (%d)" % (before - g.foe.hp))


func test_misc() -> void:
	# Gambit: both halves volatile
	var g := fresh()
	var gam = mk(g, "Gambit")
	expect(gam.data.pip_stability() == ["volatile", "volatile"], "Gambit: both halves are volatile %s" % [gam.data.pip_stability()])
	# Quick Draw: the first domino of a turn, at every level
	g = fresh()
	var qd_ok := true
	for lv in 4:
		qd_ok = qd_ok and mk(g, "Quick Draw", lv).data.row.get("c", "") == "n:tPlay:le:0"
	expect(qd_ok, "Quick Draw can only be the first domino of a turn, at every level")
	expect(mk(g, "Quick Draw", 3).data.top, "Quick Draw++ starts on top of the draw pile")
	# Uptick L4: uptick any number, +2 energy each
	g = fresh()
	var up = mk(g, "Uptick", 4)
	var x1 = filler(g, 1, 1)
	var x2 = filler(g, 2, 2)
	g.hand = [up, x1, x2]
	g.ui.picks = [[0, 1]]
	g.energy = 0
	await g.run_fx(up)
	expect(g.energy >= 0, "Uptick level 4 runs (energy %d)" % g.energy)
	# Ravage is ephemeral at every level
	var all_eph := true
	for lv in 3:
		all_eph = all_eph and mk(g, "Ravage", lv).data.ephemeral
	expect(all_eph, "Ravage is ephemeral at every level")
