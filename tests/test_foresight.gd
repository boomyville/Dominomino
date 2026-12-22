extends "res://tests/harness.gd"
## The hint's outlook tabs (1, 3 and 5 turns), Foresight and the status changes it reports. Run:
##   godot --headless -s tests/test_foresight.gd

const Game = preload("res://scripts/game.gd")
const Solver = preload("res://scripts/solver/solver.gd")
const SimGame = preload("res://scripts/solver/sim_game.gd")
const Search = preload("res://scripts/solver/search.gd")
const HintWindow = preload("res://scripts/hint_window.gd")


## A battle where the hand is chosen and nothing can kill anybody soon.
func fresh(cards: Array, seed_value := 4242) -> Game:
	var g := Game.new()
	g.new_game(seed_value)
	g.relics.clear()
	g.hand.clear()
	for c in cards:
		g.hand.append(g.make_domino(g.make_named(c[0]).data.id, c[1], c[2]))
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.intent = [{"k": "atk", "v": 3}]
	g.pl.hp = 80
	g.pl.max_hp = 80
	return g


func solve(g, horizon := 1, foresight := false, msec := 4000) -> Dictionary:
	var s := Solver.new()
	s.begin(g, horizon, foresight)
	s.time_limit = msec
	while not s.step(50):
		pass
	return s.results()


func sid_index(sim, sid: int) -> int:
	for k in sim.hand.size():
		if int(sim.hand[k].get_meta("sid")) == sid:
			return k
	return -1


func pips_of(hand: Array) -> Array:
	var out := []
	for d in hand:
		out.append("%s %d|%d" % [d.data.title, d.a, d.b])
	out.sort()
	return out


func _initialize() -> void:
	install_test_dominoes()
	# --- the simulation follows the conditional tiles
	var g := fresh([["Slash", 1, 4]])
	var cells: Array = []
	for y in Game.N:
		for x in Game.N:
			g.tiles[Vector2(x, y)] = "skill"
	g.hand = [g.make_named("Slash")]
	var r := solve(g)
	expect(r.balanced.steps.is_empty(), "an attack is never planned onto green (skills only) tiles")
	g.tiles.clear()
	r = solve(g)
	expect(not r.balanced.steps.is_empty(), "and is planned again once the tiles are gone")

	# --- status changes
	g = fresh([["Seething Rage", 3, 2], ["Debilitate", 4, 4]])
	r = solve(g)
	var saw_fury := false
	var saw_foe := false
	for mode in Solver.MODES:
		var m: Dictionary = r[mode].m
		if m.pl_change.get("fury", 0) > 0:
			saw_fury = true
		if not m.foe_change.is_empty():
			saw_foe = true
	expect(saw_fury, "a plan that plays Seething Rage reports + Fury for you")
	expect(saw_foe, "a plan that plays Debilitate reports a status change for the enemy")
	var text := HintWindow.describe(r.balanced)
	expect(text.find("You:") >= 0 or text.find("Enemy:") >= 0, "the preview text lists the status changes")
	expect(HintWindow.status_text({"fury": 3, "burn": -1}) == "Burn -1, Fury +3", "status changes are named and signed")
	expect(HintWindow.changes_text({}, {}) == "", "nothing changed: nothing said")

	# --- 3 and 5 turn outlooks
	g = fresh([["Slash", 1, 4], ["Guard", 2, 3]])
	var r3 := solve(g, 3)
	expect(r3.balanced.has("outlook") and r3.balanced.outlook.size() == 2, "the 3 turn outlook describes turns 2 and 3")
	var r5 := solve(g, 5, false, 8000)
	expect(r5.balanced.has("outlook") and r5.balanced.outlook.size() == 4, "the 5 turn outlook describes turns 2 to 5")
	var r1 := solve(g, 1)
	expect(r1.balanced.has("outlook") and r1.balanced.outlook.size() == 1, "the 1 turn outlook describes turn 2 only (as before)")
	expect(HintWindow.describe(r3.balanced).find("Turn 3") >= 0, "and the text lists each turn")

	# --- foresight: the simulation peeks
	g = fresh([["Slash", 1, 4]])
	var real_order := g.stack.map(func(d): return d.data.title + str(d.a) + str(d.b))
	var blind := SimGame.new()
	blind.load_from(g)
	blind.deal_sample(0)
	var seer := SimGame.new()
	seer.load_from(g, true)
	seer.deal_sample(0)
	expect(seer.stack.map(func(d): return d.data.title + str(d.a) + str(d.b)) == real_order, "with foresight the draw pile keeps the real order")
	expect(seer.rng.state == g.rng.state, "and continues from the real random numbers")
	expect(seer.seed_value == g.seed_value, "and the real seed, so the enemy's plans are the real ones")
	expect(blind.stack.map(func(d): return d.data.title + str(d.a) + str(d.b)) != real_order, "without it the pile is shuffled")
	expect(blind.seed_value != g.seed_value and seer.seed_value == g.seed_value, "the blind simulation makes up the enemy's plans (a seed of its own)")

	# the enemy's plan for turn 2 is the real one with foresight
	var cur := g.seed_value
	seer.end_turn()
	seer.advance_turn()
	var real_next := Game.new()
	real_next.seed_value = g.seed_value
	real_next.battle_no = g.battle_no
	real_next.history.turn = seer.history.turn
	real_next.new_intent()
	expect(str(seer.foe.intent) == str(real_next.foe.intent), "with foresight the enemy's next plan is what it will really do")

	# nothing is a surprise
	g = fresh([["Old Loaded Dice", 2, 3]])
	var sim_blind := SimGame.new()
	sim_blind.load_from(g)
	sim_blind.deal_sample(0)
	var sim_seer := SimGame.new()
	sim_seer.load_from(g, true)
	sim_seer.deal_sample(0)
	var played_blind := Search.play(sim_blind, 0, Search.placements(sim_blind, 0, 1)[0], [], {})
	var played_seer := Search.play(sim_seer, 0, Search.placements(sim_seer, 0, 1)[0], [], {})
	expect(played_blind.random and not played_seer.random, "a roll is random to the blind hint and known to the one with foresight")
	var rs := solve(g, 1, true)
	expect(not rs.balanced.m.random, "a plan found with foresight never says it has random parts")

	# --- foresight is exact: playing the plan in the real game gives what the simulation said
	var exact := 0
	for seed_try in [11, 22, 33, 44]:
		g = fresh([["Slash", 1, 4], ["Seething Rage", 3, 2], ["Reset", 2, 3], ["Guard", 2, 3]], seed_try)
		var plan: Dictionary = solve(g, 1, true).attack
		var choosing := false
		for s in plan.steps:
			if not s.choices.is_empty():
				choosing = true
		if choosing or plan.steps.is_empty():
			continue
		var before_foe := Search.foe_health(g)
		var before_hurt: int = g.stats.taken + g.stats.selfdmg
		for step in plan.steps:
			var i := g.hand.find(step.real)
			var mv: Dictionary = step.m.duplicate()
			mv["i"] = i
			await g.play_domino(mv)
		g.played_this_turn = true
		await g.end_turn()
		var dealt: int = before_foe - Search.foe_health(g)
		var taken: int = g.stats.taken + g.stats.selfdmg - before_hurt
		var same: bool = dealt == plan.m.dealt and taken == plan.m.taken
		expect(same, "seed %d: the real turn dealt %d and took %d, the plan said %d and %d" % [seed_try, dealt, taken, plan.m.dealt, plan.m.taken])
		exact += 1
	expect(exact >= 2, "at least two seeds had a plan with no choices to compare")

	# the hand of the next turn is the one the simulation showed
	g = fresh([["Slash", 1, 4], ["Reset", 2, 3]], 55)
	var sim := SimGame.new()
	sim.load_from(g, true)
	sim.deal_sample(0)
	var steps := []
	for sid in [0, 1]:
		var i := sid_index(sim, sid)
		var places := Search.placements(sim, i, 1)
		if places.is_empty():
			continue
		var p := Search.play(sim, sid, places[0], [], {})
		if not p.is_empty():
			steps.append(p.step)
	sim.end_turn()
	sim.advance_turn()
	for step in steps:
		var i := g.hand.find(step.real)
		var mv: Dictionary = step.m.duplicate()
		mv["i"] = i
		await g.play_domino(mv)
	g.played_this_turn = true
	await g.end_turn()
	expect(pips_of(g.hand) == pips_of(sim.hand), "the next hand is the one foresight showed")
	expect(str(g.foe.intent) == str(sim.foe.intent), "and the enemy's next plan too")
	expect(g.pl.hp == sim.pl.hp and g.foe.hp == sim.foe.hp, "and the health of both")
	finish()
