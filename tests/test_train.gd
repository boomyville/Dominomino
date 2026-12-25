extends "res://tests/harness.gd"
## The scoring of enemy block and tricks (solver/search.gd) and the training of the simulator's numbers (sim/sim_train.gd). Run:
##   godot --headless -s tests/test_train.gd

const Game = preload("res://scripts/game.gd")
const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimTrain = preload("res://scripts/sim/sim_train.gd")
const Search = preload("res://scripts/solver/search.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")

const TMP := "user://test_train"


func _initialize() -> void:
	Game.starter_names = []
	await test_sabotage()
	test_learning()
	test_weights_file()
	await test_classes()
	test_resume()
	test_situation()
	finish()


## The AI is given Sabotage and the enemy plans one thing: what does it play?
func plays_sabotage(enemy: String, intent: String, strategy: String) -> bool:
	var g = SimRun.new()
	g.bot.strategy = strategy
	g.bot.weights = Search.WEIGHTS.duplicate()
	g.prepare(["battle"], 77, null)
	await g.travel(true)
	g.foe = Foe.new(2, enemy)
	g.foe.build_pool(g.rng)
	var d: Dictionary = g.foe.make_domino(intent, 1)
	g.foe.hand = [d]
	g.foe.intent = [{"k": d.k, "v": g.foe.number_of(d), "name": d.name, "uid": d.uid}]
	g.hand = [g.make_domino(Dominoes.index_of("Sabotage"))]
	for n in ["Slash", "Slash"]:
		g.hand.append(g.make_domino(Dominoes.index_of(n)))
	g.energy = 20
	g.occ = {}
	g.chars = {Vector2(4, 4): "p"}
	g.placed = []
	g._cache.clear()
	var p: Dictionary = await g.bot.plan(g)
	g.release()
	return p.line.steps.any(func(s): return s.title == "Sabotage")


func test_sabotage() -> void:
	for strategy in ["balanced", "aggressive", "conservative", "tempo", "trained"]:
		var missed := []
		for c in [["brawler_hare", "Slam"], ["bulwark_hare", "Brace"], ["hexer_hare", "Trip"], ["hexer_hare", "Clutter"], ["hexer_hare", "Rubbish Heap"]]:
			if not await plays_sabotage(c[0], c[1], strategy):
				missed.append(c[1])
		expect(missed.is_empty(), "%s uses Sabotage on attacks, blocks and tricks (missed: %s)" % [strategy, str(missed)])


## Learning on a made up fitness with a known best answer.
func test_learning() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var state := SimTrain.new_state()
	var far := func(w: Dictionary): return absf(w.power - 9.0) + absf(w.block - 0.1)
	var before: float = far.call(state.mean)
	for gen in 25:
		var pool := SimTrain.candidates(state, 16, rng)
		SimTrain.update(state, pool, pool.map(func(w): return -far.call(w)))
	var after: float = far.call(state.mean)
	expect(before > 5.0 and after < 1.0 and int(state.generation) == 25, "the numbers move to what scores best (%.2f -> %.2f)" % [before, after])
	expect(SimTrain.PARAMS.keys().all(func(k): return Search.WEIGHTS.has(k)), "every trained number is one the AI uses")


func test_weights_file() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TMP))
	var path := TMP + "/weights.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var start := SimBot.load_weights(path)
	expect(start.power == 4.0 and start.cards == 1.0 and start.life == Search.WEIGHTS.life, "no file: where the training starts")
	SimTrain.write_json(path, {"weights": {"power": 7.5}})
	SimTrain.write_json(path, {"weights": {"power": 8.5}})
	var w := SimBot.load_weights(path)
	expect(w.power == 8.5 and w.taken == 1.5 and w.cards == 1.0, "the trained numbers are read, the others stay")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Each class has its own numbers and its own training folder; the swordmaster's stay where they were.
func test_classes() -> void:
	expect(SimBot.weights_file("swordmaster") == SimBot.WEIGHTS_FILE and SimTrain.dir_for("swordmaster") == SimTrain.DIR,
			"the swordmaster's training from before there were classes still counts")
	expect(SimBot.weights_file("ranger").ends_with("weights_ranger.json") and SimTrain.dir_for("ranger") == SimTrain.DIR + "/ranger",
			"the ranger's is kept apart")
	for id in ["swordmaster", "ranger"]:
		var g = SimRun.new()
		g.character = id
		g.prepare(["battle"], 5, null)
		expect(g.bot.character == id, "the player of a %s run uses the %s's numbers" % [id, id])
		g.release()


func test_resume() -> void:
	var cfg := {"seq": ["battle", "shop"], "extra": 0, "intro": true, "effort": "fast"}
	var saved: Dictionary = JSON.parse_string(JSON.stringify(cfg))
	expect(SimTrain.same_gauntlet(saved, cfg), "a saved gauntlet is recognised, so training carries on")
	expect(not SimTrain.same_gauntlet(saved, {"seq": ["battle"], "extra": 0, "intro": true, "effort": "fast"}), "another gauntlet is not")
	var state := SimTrain.new_state()
	state.mean.erase("brink")
	state.sd.erase("brink")
	state.mean.power = 7.0
	SimTrain.upgrade(state)
	expect(state.mean.brink == 0.0 and state.sd.brink > 0.0 and state.mean.power == 7.0, "new numbers are added, learned ones kept")


func test_situation() -> void:
	var w: Dictionary = Search.WEIGHTS.duplicate()
	var m := {"dealt": 0, "taken": 10, "lives": 0, "healed": 0, "shield": 0, "pl_change": {"power": 2}, "foe_change": {},
			"danger": 0.8, "brink": 5.0, "foe_left": 0.25}
	var plain := Search.value(m, w)
	expect(is_equal_approx(plain, -15.0), "at zero the situation changes nothing (%.2f)" % plain)
	w.low_hp = 1.0
	expect(is_equal_approx(Search.value(m, w), -27.0), "low HP: what is lost counts more")
	w.low_hp = 0.0
	w.brink = 2.0
	expect(is_equal_approx(Search.value(m, w), -25.0), "ending near death costs extra")
	w.brink = 0.0
	w.power = 4.0
	w.fade = 1.0
	expect(is_equal_approx(Search.value(m, w), -13.0), "set-up is worth less against a nearly dead enemy")
