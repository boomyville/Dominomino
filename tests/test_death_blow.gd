extends "res://tests/harness.gd"
## The Killing Edge and its Death Blow, and the Tonic. Run:
##   godot --headless -s tests/test_death_blow.gd
const Game = preload("res://scripts/game.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Domino = preload("res://scripts/domino.gd")
const Foe = preload("res://scripts/foe.gd")
const Relics = preload("res://scripts/relics/relics.gd")

var cat: Array = Dominoes.build()


func blow(level: int):
	for d in cat:
		if d.title == "Death Blow":
			var x = Domino.new(d, 2, 5)
			x.set_level(level)
			return x
	return null


func fresh(foe_hp: int, my_hp: int) -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.max_hp = 200
	g.foe.hp = foe_hp
	g.foe.intent = []
	g.pl.hp = my_hp
	g.pl.max_hp = 70
	g.hand = []
	g.stack = []
	g.discard = []
	return g


func _initialize() -> void:
	Game.starter_gear = false
	await _tests()


func _tests() -> void:
	var d = blow(1)
	expect(d != null and d.data.rarity == "w" and d.a == 2 and d.b == 5 and d.data.bottom, "Death Blow: a 2|5 weapon domino that starts at the bottom of the stack")
	var g := fresh(60, 40)
	g.hand = [blow(1)]
	expect(not g.cond_ok(0), "it cannot be played when the enemy has more HP than you")
	g.foe.hp = 40
	expect(not g.cond_ok(0), "or the same HP")
	g.foe.hp = 39
	expect(g.cond_ok(0), "it can when the enemy has less HP than you")
	expect(g.hand[0].data.condition.text.contains("less HP than you"), "its condition reads: %s" % g.hand[0].data.condition.text)
	g.foe.lives = 3
	g.foe.shield = 50
	await g.run_fx(g.hand[0])
	expect(g.foe.hp == 0 and g.foe.lives == 1, "it kills the enemy for good, shield and extra lives or not")
	expect(g.hand[0].data.effects[0].text(g, 0) == "Kill the enemy instantly", "its text says so")

	# downgrade: one life only
	g = fresh(30, 40)
	g.foe.lives = 3
	var low = blow(0)
	expect(low.data.bottom and low.data.effects[0].text(g, 0).contains("1 of the enemy's lives"), "level 0 takes 1 life: %s" % low.data.effects[0].text(g, 0))
	g.hand = [low]
	await g.run_fx(low)
	expect(g.foe.lives == 2 and g.foe.hp == g.foe.max_hp, "the enemy loses 1 life and comes back at full HP")
	g = fresh(30, 40)
	await g.run_fx(blow(0))
	expect(g.foe.hp == 0, "on its last life the enemy is simply defeated")

	# upgrades: max HP, then no more bottom of the stack
	g = fresh(60, 30)
	g.hand = [blow(1), blow(2), blow(3)]
	expect(not g.cond_ok(0) and g.cond_ok(1) and g.cond_ok(2), "from level 2 it compares with your MAX HP (70) instead of your HP (30)")
	expect(blow(1).data.bottom and blow(2).data.bottom and not blow(3).data.bottom, "and level 3 no longer starts at the bottom of the stack")
	expect(blow(3).data.max_level() == 3, "it has 3 levels (uncommon weapon)")

	# the weapon
	var w = Relics.by_id("killing_edge")
	expect(w != null and w.rarity == "u" and w.weapon and Relics.by_id("duelists_blade").id == "killing_edge", "Killing Edge: uncommon weapon, the old id still works")
	g = Game.new()
	g.weapon = w
	g.start_battle()
	var n := 0
	for pile in [g.stack, g.hand]:
		for x in pile:
			n += int(x.data.title == "Death Blow")
	expect(n == 1 and g.stack.size() > 0 and g.stack[0].data.title == "Death Blow", "it adds 1 Death Blow at the very bottom of the stack")

	# the Tonic
	g = Game.new()
	var t = Relics.by_id("tonic")
	expect(t != null and t.counter == 5 and Relics.by_id("waning_phial").id == "tonic", "Tonic starts at 5 (the old Waning Phial id still works)")
	finish()
