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
	var chosen := "injured_zycorian_spearfighter"
	# --- every enemy is complete
	expect(not Enemies.for_act(1).is_empty() and Enemies.for_act(9).is_empty(), "act 1 has enemies, act 9 has none")
	for id in Enemies.LIST:
		var def: Dictionary = Enemies.LIST[id]
		for row in def.pool:
			expect(Dominoes.has_name(row[0]), "%s plays a domino that exists (%s)" % [id, row[0]])
		expect(def.hand >= def.plays and def.hp <= def.max_hp, "%s has sensible numbers" % id)

	# --- a battle with one
	var g := battle(77)
	var f = g.foe
	expect(f.has_pool() and Enemies.for_act(1).has(f.id), "act 1 gives a custom enemy (%s)" % f.id)
	var pool := 0
	for row in Enemies.by_id(f.id).pool:
		pool += int(row[2])
	expect(total(f) == pool + 1, "all its dominoes are in the stack, hand or discard (%d of %d)" % [total(f), pool])
	expect(f.intent.size() >= 1 and f.intent.size() <= int(Enemies.by_id(f.id).plays), "it plans no more than it plays")
	for it in f.intent:
		expect(f.in_hand(int(it.uid)) and it.name != "", "each planned domino is in its hand (%s)" % it.name)
	var g2 := battle(77)
	expect(g2.foe.id == f.id and str(g2.foe.intent) == str(f.intent), "the same seed gives the same enemy and plan")
	expect(g.preview_intents().entries[0].text.begins_with(f.intent[0].name + ": "), "the plan shows the domino's name")

	# --- playing and disrupting
	g = battle(5)
	f = g.foe
	g.pl.hp = 500
	g.pl.max_hp = 500
	var first_uid: int = int(f.intent[0].uid)
	var n_plays: int = f.intent.size()
	expect(g.foe_discard(1, true) == 1, "a planned domino can be discarded")
	expect(not f.in_hand(first_uid) and f.intent.size() == n_plays - 1, "it left the hand and its plan is gone")
	await g.end_turn()
	expect(f.intent.size() >= 1, "it plans again next turn")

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
	var before_draw: int = f.hand.size()
	f.plan(r, g)
	expect(f.hand.size() > before_draw, "an empty stack is refilled from the discard pile")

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
	var held: int = f.hand.size()
	await e.apply(g, sab, 5)
	expect(f.intent.size() == planned_n - 1 and f.hand.size() == held - 1, "playing it discards a planned domino")
	sab.set_level(2)
	expect(sab.data.effects[0].text(g, 5) == "The enemy discards 2 dominoes it plans to play", "level 2 takes two")

	# --- saving and the hint solver copy the piles
	g = battle(12)
	g.foe_discard(1, true)
	var st: Dictionary = g.foe.get_state()
	var copy = Foe.new(g.foe.lv)
	copy.set_state(JSON.parse_string(JSON.stringify(st)))
	expect(copy.id == g.foe.id and copy.hand.size() == g.foe.hand.size() and copy.stack.size() == g.foe.stack.size() and copy.discard.size() == g.foe.discard.size(), "the piles survive a save")
	expect(copy.has_pool() and copy.title == g.foe.title, "and so does its name")
	st["enemy"] = "brawler_hare"
	var gone = Foe.new(1)
	gone.set_state(st)
	expect(not gone.has_pool(), "a save against a removed enemy still loads")
	# --- the Injured Zycorian Spearfighter
	g = battle(5)
	f = g.foe
	expect(f.id == "injured_zycorian_spearfighter" and f.hp >= 36 and f.hp <= 44 and f.max_hp >= 72 and f.max_hp <= 88 and f.lives == 5, "about 40 of 80 HP and 5 lives (%d/%d)" % [f.hp, f.max_hp])
	expect(f.shield == 8 and f.value("fidgety") == 1 and f.value("restraint") == 1, "armour and shackles")
	g.pl.hp = 500
	g.pl.max_hp = 500
	var count := {}
	var stabbed_twice := 0
	var stabbed_before := false
	var cheap := 0
	for turn in 30:
		var attacks := 0
		var names := []
		var pips := []
		for it in f.intent:
			names.append(it.name)
			pips.append(it.pips)
			attacks += 1 if it.k == "atk" else 0
			count[it.name] = int(count.get(it.name, 0)) + 1
		var cost: int = g.foe_cost(pips)
		if f.hand.any(func(d): return d.name == "Stab"):
			expect(names.has("Stab"), "holding a Stab it plays it %s" % [names])
		elif f.hand.any(func(d): return d.name == "Strike"):
			expect(names.has("Strike"), "else it attacks with Strike %s" % [names])
		stabbed_twice += 1 if stabbed_before and names.has("Stab") else 0
		stabbed_before = names.has("Stab")
		expect(names.size() <= 2 and attacks <= 1 and cost <= 8, "a legal plan %s (%d)" % [names, cost])
		var tiles: int = g.placed.filter(func(p): return p.owner == "c").size()
		g.played_this_turn = true
		g.pl.hp = 500
		await g.end_turn()
		if g.ended or f.hp <= 0:
			break
		cheap += 1 if g.placed.filter(func(p): return p.owner == "c").size() > tiles else 0
	print("played in 30 turns: %s, turns with a tile: %d" % [count, cheap])
	expect(stabbed_twice == 0, "no Stab two turns running")
	g = battle(5)
	g.foe.intent = []
	g.played_this_turn = true
	g.pl.hp = 500
	await g.end_turn()
	expect(g.foe.lives == 4, "playing nothing costs it a life")
	g.foe.lives = 3
	g.foe.hp = 1
	preload("res://scripts/cmd/damage_cmd.gd").lose_hp(g, g.foe, 1)
	expect(g.foe.hp == 0, "0 HP kills it, whatever its lives")

	# --- the library's enemy page and your record
	var Lib = preload("res://scripts/library.gd")
	Lib.path = "user://test_enemy_library.dat"
	Lib.reset_memory()
	Game.custom_foes = true
	g = battle(5)
	await g.battle_won()
	expect(Lib.enemy_record(chosen).killed == 1, "a win is counted")
	g = battle(6)
	g.finish("You were defeated")
	expect(Lib.enemy_record(chosen).killed_by == 1, "a defeat is counted")
	var page = preload("res://scripts/library_enemies.gd")
	for id in Enemies.LIST:
		var text: String = page.describe(g, id)
		expect("BEHAVIOUR" in text and "DOMINOES" in text, "a page for %s" % id)
	print(page.describe(g, chosen))
	var view = preload("res://scripts/library_window.gd").new()
	root.add_child(view)
	await process_frame
	view.open(g)
	view.show_tab("enemy")
	expect(view.enemy_view.visible and view.enemy_view.names.get_child_count() == Enemies.LIST.size(), "the Enemies tab lists them all")
	view.queue_free()
	DirAccess.remove_absolute(Lib.path)

	# --- drawing and picking: an enemy does them itself, for its next turn
	Game.custom_foes = true
	g = battle(5)
	f = g.foe
	g.pl.hp = 500
	f.hand.clear()
	f.intent.clear()
	var held_uid := 900
	var give := func(dname: String, lv: int): return {"uid": held_uid, "name": dname, "lv": lv}
	var seek: Dictionary = give.call("Seek", 2)
	var weighed: Dictionary = f._weigh(g, seek)
	expect(weighed.order == 3 and weighed.parts.map(func(p): return p.k) == ["gain", "tutor"], "Seek is read, and played last %s" % [weighed.parts])
	var it: Dictionary = weighed.parts[0].duplicate()
	it.merge({"name": "Seek", "lv": 2, "extra": weighed.parts.slice(1)})
	expect("Search its stack" in g.intent_text(weighed.parts[1]), "its plan says so")
	var stack_was: int = f.stack.size()
	var uid_was: int = g.uid
	await g._run_enemy_effect(it)
	expect(f.hand.size() == 2 and f.stack.size() == stack_was - 2 and g.uid == uid_was, "Seek+ takes 2 from its stack")
	var attacks: int = f.hand.filter(func(d): return d.name in ["Strike", "Stab"]).size()
	expect(attacks >= 1, "it chooses by its behaviour: an attack first %s" % [f.hand.map(func(d): return d.name)])
	f.hand.clear()
	f.look_and_pick(g, 4, 2, false)
	expect(f.hand.size() == 2, "Rummage draws 2 of the top 4")
	f.hand.clear()
	f.fetch_top(g, 20)
	expect(f.hand.size() == 8, "never past its hand size")
	f.hand = [{"uid": 901, "name": "Stab", "lv": 1, "temp": true, "fetched": true}]
	f.stack = f.stack.filter(func(d): return d.name != "Stab")
	f.intent = f.plan(RandomNumberGenerator.new(), g)
	expect(f.intent.any(func(x): return x.name == "Stab"), "a fetched ephemeral domino is there on its next turn")
	expect((f.stack + f.hand).filter(func(d): return d.name == "Stab").size() == 1, "and the spear does not add a second one")
	for dname in ["Seek", "Rummage"]:
		for n in 3:
			g = battle(20 + n)
			g.pl.hp = 500
			g.foe.hand.append({"uid": 950, "name": dname, "lv": 1})
			g.foe.intent = g.foe.plan(RandomNumberGenerator.new(), g)
			g.played_this_turn = true
			await g.end_turn()

	# --- the data file: it loads, has nothing to warn about, survives a save, and mistakes are caught
	g = battle(5)
	expect(Enemies.LIST.size() >= 1 and Enemies.LIST[chosen].hp is int, "the file loads, numbers whole")
	for id in Enemies.LIST:
		var found: Array = Enemies.warnings(g, Enemies.LIST[id])
		expect(found.is_empty(), "%s has no warnings %s" % [id, found])
	var tmp := "user://test_enemies.json"
	expect(Enemies.save(Enemies.LIST, tmp) == OK and Enemies.load_file(tmp) == Enemies.LIST, "saved and read back the same")
	DirAccess.remove_absolute(tmp)
	var bad: Dictionary = Enemies.LIST[chosen].duplicate(true)
	bad.pool = [["Snowball", 1, 1]]
	bad.primary = "sleepy"
	var said := ", ".join(Enemies.warnings(g, bad))
	expect("Snowball" in said and "sleepy" in said, "it warns: %s" % said)
	bad.pool = [["No Such Domino", 1, 1]]
	bad.erase("hp")
	expect(Enemies.errors(bad).size() == 2, "it refuses a broken enemy %s" % [Enemies.errors(bad)])
	# every effect listed as usable by an enemy really has an act()
	var Factory = preload("res://scripts/effects/effect_factory.gd")
	for kind in Enemies.USABLE:
		var script: Script = Factory.make({"k": kind}).get_script()
		var has_act := false
		while script != null and not script.resource_path.ends_with("/effect.gd"):
			has_act = has_act or "\nfunc act(" in script.source_code
			script = script.get_base_script()
		expect(has_act, "'%s' can be done by an enemy" % kind)

	# --- you with the spear and the shackles
	Game.custom_foes = false
	g = Game.new()
	g.new_game(11)
	g.weapon = preload("res://scripts/relics/relics.gd").by_id("wooden_spear")
	g.start_battle()
	var stabs := func(): return (g.hand + g.stack + g.discard).filter(func(d): return d.data.title == "Stab").size()
	expect(g.hand.any(func(d): return d.data.title == "Stab"), "your first hand has the Stab")
	for turn in 4:
		g.played_this_turn = true
		g.pl.hp = 500
		await g.end_turn()
		expect(g.hand.any(func(d): return d.data.title == "Stab") and stabs.call() == 1, "one Stab, drawn every turn you did not use it")
	g.hand.clear()                   # (a full hand would draw nothing)
	g.history.add("domino_played", {"attack": true, "title": "Stab"})
	g.played_this_turn = true
	g.pl.hp = 500
	await g.end_turn()
	expect(not g.hand.any(func(d): return d.data.title == "Stab"), "no new Stab after a turn you played it")
	g.played_this_turn = true
	g.pl.hp = 500
	await g.end_turn()
	expect(g.hand.any(func(d): return d.data.title == "Stab"), "it is back the turn after")
	g.pl.add("restraint", 1)
	g.history.add("domino_played", {"attack": true, "title": "Strike"})
	var at: int = g.hand.map(func(d): return d.data.title).find("Stab")
	expect(not g.cond_ok(at), "Restraint stops a second attack")
	finish()

