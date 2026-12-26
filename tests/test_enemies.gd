extends "res://tests/harness.gd"
## Custom enemies (scripts/enemies.gd): acts, their own dominoes, a hand and discard pile, and disrupting a plan. Run:
##   godot --headless -s tests/test_enemies.gd

const Game = preload("res://scripts/game.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")


func battle(seed_no: int) -> Game:
	Game.custom_foes = true
	var g := Game.new()
	g.new_game(seed_no)
	g.relics.clear()
	return g


func total(f) -> int:
	return f.stack.size() + f.hand.size() + f.discard.size()


func _initialize() -> void:
	var chosen := Game.only_foe
	Game.only_foe = ""
	# --- the acts
	expect(Enemies.for_act(1).size() == 4 and Enemies.for_act(2).size() == 5 and Enemies.for_act(3).size() == 4, "each act has its enemies")
	expect(Enemies.for_act(9).is_empty(), "an act with none uses the plain Hare")
	for id in Enemies.LIST:
		for row in Enemies.LIST[id].pool:
			expect(Enemies.DOMINOES.has(row[0]) or (Enemies.LIST[id].has("energy") and Dominoes.has_name(row[0])), "%s plays a domino that exists (%s)" % [id, row[0]])
		expect(Enemies.LIST[id].hand >= Enemies.LIST[id].plays, "%s holds at least what it plays" % id)

	# --- a battle with one
	var g := battle(77)
	var f = g.foe
	expect(f.has_pool() and Enemies.for_act(1).has(f.id), "act 1 gives a custom enemy (%s)" % f.id)
	var pool := 0
	for row in Enemies.by_id(f.id).pool:
		pool += int(row[2])
	expect(total(f) == pool, "all its dominoes are in the stack, hand or discard (%d of %d)" % [total(f), pool])
	expect(f.hand.size() == int(Enemies.by_id(f.id).hand), "it holds a full hand after the first plan")
	expect(f.intent.size() == int(Enemies.by_id(f.id).plays), "it plans as many as it plays")
	for it in f.intent:
		expect(f.in_hand(int(it.uid)) and it.name != "", "each planned domino is in its hand (%s)" % it.name)
	var g2 := battle(77)
	expect(g2.foe.id == f.id and str(g2.foe.intent) == str(f.intent), "the same seed gives the same enemy and plan")
	expect(g.preview_intents().entries[0].text.begins_with(f.intent[0].name + ": "), "the plan shows the domino's name")

	# --- playing: the dominoes go to the discard pile and the hand is refilled
	g = battle(5)
	f = g.foe
	g.pl.hp = 500
	g.pl.max_hp = 500
	var planned: Array = f.intent.duplicate(true)
	var hp0: int = g.pl.hp
	await g.end_turn()
	expect(f.discard.size() == planned.size(), "what it played is in its discard pile")
	expect(f.hand.size() == int(Enemies.by_id(f.id).hand), "and it drew a new hand for the next plan")
	expect(total(f) == pool or total(f) == _pool_of(f.id), "no domino was lost")

	# --- disrupting
	g = battle(5)
	f = g.foe
	g.pl.hp = 500
	g.pl.max_hp = 500
	var first_uid: int = int(f.intent[0].uid)
	var n_plays: int = f.intent.size()
	expect(g.foe_discard(1, true) == 1, "a planned domino can be discarded")
	expect(not f.in_hand(first_uid) and f.discard.size() == 1, "it went to the discard pile")
	expect(f.intent.size() == n_plays - 1, "and its plan is gone")
	hp0 = g.pl.hp
	var shield0: int = f.shield
	await g.end_turn()
	if n_plays == 1:
		expect(g.pl.hp == hp0 and f.shield == shield0 and f.discard.size() == 1, "with nothing left to play the enemy does nothing")
	else:
		expect(f.discard.size() == 2, "the other planned domino was still played")

	g = battle(5)
	f = g.foe
	var before_hand: int = f.hand.size()
	expect(g.foe_discard(2, false) == 2 and f.hand.size() == before_hand - 2, "random discards take any from the hand")
	g.foe_discard(9, false)
	expect(f.hand.is_empty() and g.foe_discard(1, false) == 0, "an empty hand has nothing to discard")
	await g.end_turn()
	expect(f.hand.size() > 0, "it draws again next turn")

	# --- the stack runs out: the discard pile is shuffled back in
	g = battle(9)
	f = g.foe
	f.discard.append_array(f.stack)
	f.stack.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 1
	f.discard.append_array(f.hand)
	f.hand.clear()
	f.plan(r)
	expect(f.hand.size() == int(Enemies.by_id(f.id).hand) and total(f) == _pool_of(f.id), "an empty stack is refilled from the discard pile")

	# --- a plain enemy is unaffected
	Game.custom_foes = false
	var p := Game.new()
	p.new_game(3)
	expect(not p.foe.has_pool() and p.foe_discard(1, true) == 0, "a plain Hare has nothing to discard")

	# --- the effect and the domino
	Game.custom_foes = true
	g = battle(5)
	f = g.foe
	var sab = g.make_domino(Dominoes.index_of("Sabotage"), 2, 3)
	var e = sab.data.effects[0]
	expect(e.text(g, 5) == "The enemy discards the domino it plans to play", "the text (%s)" % e.text(g, 5))
	var planned_n: int = f.intent.size()
	await e.apply(g, sab, 5)
	expect(f.intent.size() == planned_n - 1 and f.discard.size() == 1, "playing it discards a planned domino")
	sab.set_level(2)
	expect(sab.data.effects[0].text(g, 5) == "The enemy discards 2 dominoes it plans to play", "level 2 takes two")

	# --- saving and the hint solver copy the piles
	g = battle(12)
	g.foe_discard(1, true)
	var st: Dictionary = g.foe.get_state()
	var copy = Foe.new(g.foe.lv)
	copy.set_state(JSON.parse_string(JSON.stringify(st)))
	expect(copy.id == g.foe.id and copy.hand.size() == g.foe.hand.size() and copy.stack.size() == g.foe.stack.size() and copy.discard.size() == g.foe.discard.size(), "the piles survive a save")
	expect(copy.has_pool() and copy.gear.size() == g.foe.gear.size() and copy.title == g.foe.title, "and so do its name and gear")
	# --- the one enemy of every battle, and its status domino goes through the shared effect
	Game.only_foe = "duelist_hare"
	g = battle(5)
	expect(g.foe.id == "duelist_hare", "every battle is the chosen enemy")
	g.foe.intent = [{"k": "poisonE", "v": 2}]
	g.played_this_turn = true
	var shield_before: int = g.foe.shield
	await g._run_enemy_effect(g.foe.intent[0])
	expect(g.pl.value("poison") == 2 and g.foe.value("poison") == 0 and g.foe.shield == shield_before, "its poison lands on you")
	# --- the Zycorian Spearfighter: real dominoes, energy, a spear and armour
	Game.only_foe = chosen
	g = battle(5)
	f = g.foe
	expect(f.id == "zycorian_spearfighter" and f.shield == 8 and f.value("fidgety") == 1, "it starts armoured and Fidgety")
	expect(f.hand.size() == 4, "2 opening and 2 drawn (%d)" % f.hand.size())
	expect(f.hand.any(func(d): return d.name == "Stab"), "the Stab on top is drawn")
	g.pl.hp = 500
	g.pl.max_hp = 500
	var both := 0
	for turn in 20:
		var names := []
		var cost := 0
		for it in f.intent:
			names.append(it.name)
			cost += 3 if it.name == "Block" else 4
		expect(names.size() <= 2 and cost <= 8 and (names.size() < 2 or names[0] != names[1]), "a legal plan %s" % [names])
		if names.has("Strike") and names.has("Stab"):
			both += 1
		g.played_this_turn = true
		await g.end_turn()
		expect(f.hand.size() <= 8 and f.discard.all(func(d): return d.name != "Stab"), "hand limit, and used Stabs vanish")
	print("Strike + Stab turns: %d of 20" % both)
	finish()


func _pool_of(id: String) -> int:
	var n := 0
	for row in Enemies.by_id(id).pool:
		n += int(row[2])
	return n
