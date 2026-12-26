extends "res://tests/harness.gd"
## The hint solver: it must give the real game's numbers, change nothing in the real battle and never peek.
##   godot --headless -s tests/test_hint.gd

const Game = preload("res://scripts/game.gd")
const Solver = preload("res://scripts/solver/solver.gd")
const SimGame = preload("res://scripts/solver/sim_game.gd")
const Search = preload("res://scripts/solver/search.gd")


func _init() -> void:
	test_fury_first()
	test_thorns_and_impair()
	test_real_battle_untouched()
	finish()


## A battle where the hand, the enemy and the statuses are chosen.
func fresh(cards: Array) -> Game:
	Game.custom_foes = false       # a bare enemy: no shield or statuses to change the numbers
	var g := Game.new()
	g.new_game(4242)
	g.relics.clear()
	g.hand.clear()
	for c in cards:
		g.hand.append(g.make_named(c[0]) if c.size() < 3 else g.make_domino(g.make_named(c[0]).data.id, c[1], c[2]))
	g.foe.intent = []
	return g


func solve(g) -> Dictionary:
	var s := Solver.new()
	s.begin(g)
	while not s.step(50):
		pass
	return s.results()


## The simulated numbers of playing these hand dominoes in this order, at the first place that works.
func line(g, order: Array) -> Dictionary:
	var sim := SimGame.new()
	sim.load_from(g)
	var base := Search.measure_base(sim)
	for sid in order:
		var i := -1
		for k in sim.hand.size():
			if int(sim.hand[k].get_meta("sid")) == sid:
				i = k
		var places: Array = Search.placements(sim, i, 1)
		Search.play(sim, sid, places[0], [], {})
	if not sim.turn_closed:
		sim.end_turn()
	return {"dealt": base.foe - Search.foe_health(sim), "taken": sim.stats.taken + sim.stats.selfdmg - base.hurt}


func test_fury_first() -> void:
	var g := fresh([["Slash", 1, 4]])
	var plain := line(g, [0])
	g.pl.add("fury", 3)
	expect(line(g, [0]).dealt == plain.dealt + 3, "Fury raises the damage of the attack")
	g.pl.add("fury", -6)
	expect(line(g, [0]).dealt == plain.dealt - 3, "Impair on yourself lowers it")


func test_thorns_and_impair() -> void:
	var g := fresh([["Slash", 1, 4]])
	g.foe.add("thorns", 3)
	expect(line(g, [0]).taken == 3, "the enemy's Thorns hurt you")
	g.foe.intent = [{"k": "atk", "v": 7}]
	expect(line(g, [0]).taken == 10, "and the enemy's attack is added at the end of the turn")
	var r := solve(g)
	expect(r.defend.m.taken <= r.attack.m.taken, "defence never takes more than attack")
	expect(r.attack.m.dealt >= r.defend.m.dealt, "attack never deals less than defence")


func test_real_battle_untouched() -> void:
	var g := Game.new()
	g.new_game(123456789)
	var state := func():
		return var_to_str([g.pl.get_state(), g.foe.get_state(), g.energy, g.placed, g.occ, g.stats, g.rng.state,
				g.history.save(), g.hand.map(func(d): return d.get_state()), g.stack.map(func(d): return d.get_state())])
	var before: String = state.call()
	var r := solve(g)
	expect(state.call() == before, "asking for a hint changes nothing in the battle")
	var shuffled: Array = g.stack.duplicate()
	g.stack.reverse()
	var again := solve(g)
	expect(again.attack.m.dealt == r.attack.m.dealt, "the order of the draw pile is not looked at")
	g.stack = shuffled
