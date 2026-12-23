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
