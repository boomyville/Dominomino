extends "res://tests/harness.gd"
## The Equaliser (Equalisation), the Dynamo (Induction) and the Phoenix Feather (Endurance). Run:
##   godot --headless -s tests/test_new_artifacts.gd
const Game = preload("res://scripts/game.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Domino = preload("res://scripts/domino.gd")
const Foe = preload("res://scripts/foe.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Glossary = preload("res://scripts/glossary.gd")
const Library = preload("res://scripts/library.gd")

var cat: Array = Dominoes.build()


func mk(x: int, y: int, rot: int, a: int, b: int) -> Dictionary:
	return {"x": x, "y": y, "rot": rot, "a": a, "b": b}


func dom(title: String, a: int, b: int):
	for d in cat:
		if d.title == title:
			return Domino.new(d, a, b)
	return null


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 200
	g.foe.max_hp = 200
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	return g


func _initialize() -> void:
	Game.starter_gear = false      # a plain start: no weapon, no Piece of Time
	await _tests()
	finish()


func _tests() -> void:
	# ---------- Equalisation ----------
	var g := Game.new()
	var normal: Dictionary = g.check(mk(9, 7, 0, 3, 6))
	expect(normal.ok and normal.cost == 9, "without it 3|6 touching only the character costs 9")
	g.pl.add("equalisation", 1)
	var r: Dictionary = g.check(mk(9, 7, 0, 3, 6))
	expect(r.ok and r.cost == 3, "Equalisation: the same domino costs 3 (%d)" % r.get("cost", -1))
	expect(g.check(mk(9, 7, 0, 0, 0)).cost == 3, "even a 0|0 costs 3")
	expect(g.check(mk(9, 7, 0, 6, 6)).cost == 3, "and a 6|6 costs 3")
	g.hand = [dom("Sword Slash", 3, 6)]
	var m := mk(9, 7, 0, 3, 6)
	m.i = 0
	await g.play_domino(m)
	expect(g.energy == 7 and g.placed.size() == 1, "playing it takes 3 energy (10 -> 7), not 9")
	g.energy = 5
	r = g.check(mk(8, 7, 1, 3, 2))
	expect(r.ok and r.cost == 3, "matching a pip no longer makes it cheaper (cost 3, not 2)")
	expect(g.check(mk(8, 6, 1, 5, 2)).why == "Pips must match", "the pips still have to match")
	expect(g.check(mk(9, 8, 0, 3, 6)).why == "Touches same domino twice", "the other placement rules still hold")
	g.energy = 2
	expect(g.check(mk(8, 7, 1, 3, 2)).why == "Needs 3 energy", "with less than 3 energy it cannot be played")
	g.energy = 10
	g.pl.add("paralysis", 2)
	g.pl.status("paralysis").on_turn_start(g, {})
	expect(g.energy == 8 and g.check(mk(8, 7, 1, 3, 2)).cost == 3, "Paralysis still takes energy away, and the price stays 3")
	var gc := Game.new()
	gc.pl.add("equalisation", 1)
	var ec: Dictionary = gc.check({"x": 9, "y": 7, "rot": 0, "a": 3, "b": 6}, true, "c")
	expect(ec.get("cost", 99) != 3 or not ec.ok, "the enemy's dominoes are not equalised")

	g = fresh()
	g.add_relic(Relics.by_id("equaliser"))
	expect(Relics.by_id("equaliser").rarity == "r" and g.pl.value("equalisation") == 0, "the Equaliser is rare and does nothing until a battle starts")
	g.start_battle()
	expect(g.pl.value("equalisation") == 1, "the Equaliser gives Equalisation at the start of a battle")
	expect(g.pl.status_entries().any(func(e): return e.name == "Equalisation"), "Equalisation is shown on your tag")
	g.pl = g.fresh_player()      # the next battle: statuses are cleared first, as the game does between battles
	g.start_battle()
	expect(g.pl.value("equalisation") == 1, "the next battle gives it again: still 1, not 2")

	# ---------- Induction ----------
	g = Game.new()
	g.pl.add("induction", 2)
	g.hand = [dom("Sword Slash", 3, 6)]
	m = mk(9, 7, 0, 3, 6)
	m.i = 0
	await g.play_domino(m)
	expect(g.energy == 3, "Induction 2: an attack domino costs 9 and gives 2 back (10 - 9 + 2 = %d)" % g.energy)
	g = Game.new()
	g.pl.add("induction", 2)
	g.hand = [dom("Guard", 3, 6)]
	m = mk(9, 7, 0, 3, 6)
	m.i = 0
	await g.play_domino(m)
	expect(g.energy == 1, "a skill domino gives nothing (10 - 9 = %d)" % g.energy)
	g = fresh()
	g.add_relic(Relics.by_id("dynamo"))
	g.start_battle()
	expect(g.pl.value("induction") == 1 and g.pl.status_lines().has("Induction 1"), "the Dynamo gives 1 Induction at the start of a battle")
	g.pl.add("induction", 2)
	expect(g.pl.value("induction") == 3, "Induction is a number that adds up")

	# ---------- Endurance ----------
	g = fresh()
	g.pl.add("endurance", 2)
	expect(g._death_reason() == "" and g.pl.value("endurance") == 2, "alive: no charge is used")
	g.pl.hp = 0
	expect(g._death_reason() == "" and g.pl.hp == 1 and g.pl.value("endurance") == 1 and g.lives == 3, "0 HP: 1 charge leaves you at 1 HP")
	g.lives = 0
	expect(g._death_reason() == "" and g.lives == 1 and g.pl.value("endurance") == 0, "0 lives: 1 charge gives 1 life")
	g.pl.hp = 0
	expect(g._death_reason() == "You were defeated" and g.pl.value("endurance") == 0, "with no charge left you fall")
	g = fresh()
	g.pl.add("endurance", 1)
	g.pl.hp = 0
	g.lives = 0
	expect(g._death_reason() != "" and g.pl.value("endurance") == 1, "both run out but only 1 charge: nothing is used up, you fall")
	g.pl.add("endurance", 1)
	expect(g._death_reason() == "" and g.pl.hp == 1 and g.lives == 1 and g.pl.value("endurance") == 0, "with 2 charges both are fixed")
	g = fresh()
	g.add_relic(Relics.by_id("jade_pendant"))
	g.pl.add("endurance", 1)
	g.pl.hp = 0
	expect(g._death_reason() == "" and g.pl.hp == 1 and g.has_relic("jade_pendant"), "Endurance goes first: the Jade Pendant is kept")
	g.pl.hp = 0
	expect(g._death_reason() == "" and not g.has_relic("jade_pendant") and g.lives == 6, "then the Jade Pendant saves you")
	g = fresh()
	g.add_relic(Relics.by_id("phoenix_feather"))
	g.start_battle()
	expect(g.pl.value("endurance") == 1, "the Phoenix Feather gives 1 Endurance at the start of a battle")
	g.pl.hp = 0
	expect(g._death_reason() == "" and g.pl.hp == 1 and g.pl.value("endurance") == 0, "and it saves you once")
	var p = Relics.by_id("phoenix_feather")
	expect(p.rarity == "r" and p.cond == "" and p.act == "endurance", "the Phoenix Feather is still rare and no longer needs a lost life")

	# ---------- the glossary and the renames ----------
	for id in ["equalisation", "induction", "endurance"]:
		expect(Glossary.ENTRIES.has(id), "glossary entry: %s" % id)
	expect(Glossary.keywords(Relics.by_id("dynamo").text).has("induction"), "Induction is a keyword in the Dynamo's text")
	var names := {"iced_coffee": "Iced Coffee", "brigadine": "Brigadine", "mark_of_valour": "Mark of Valour", "piece_of_time": "Piece of Time",
			"second_heart": "Second Heart", "backpack": "Backpack", "pendulum": "Pendulum", "atropine": "Atropine"}
	for id in names:
		var rel = Relics.by_id(id)
		expect(rel != null and rel.title == names[id], "renamed: %s" % names[id])
	for old_id in Relics.RENAMED:
		expect(Relics.by_id(old_id) != null and Relics.by_id(old_id).id == Relics.RENAMED[old_id], "an old id still works: %s" % old_id)
	for old_name in ["Overcharged Core", "Bulwark Seed", "Corrupted Power", "Time Pendant", "Spare Heart", "Bottomless Satchel", "Devil's Bargain", "Starter Spark"]:
		var found := false
		for rel in Relics.build():
			found = found or rel.title == old_name
		expect(not found, "no artifact is still called %s" % old_name)
	Library.path = "user://zz_test_library.dat"
	Library.reset_memory()
	Library.stats = {"artifact:overcharged_core": {"used": 4}}
	Library._migrate_renamed()
	expect(Library.stats.has("artifact:iced_coffee") and not Library.stats.has("artifact:overcharged_core"), "library numbers follow a renamed artifact")
	Library.reset_memory()
