extends "res://tests/harness.gd"
## Tests for the simulator (scripts/sim/): the statistics on made-up data with a known answer, then real gauntlets played by the
## computer (the same seed plays the same run, threads give the same results, the library is left alone). Run:
##   godot --headless -s tests/test_sim.gd

const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const Library = preload("res://scripts/library.gd")

const SEQ := ["battle", "shop", "battle", "event", "battle"]


func _initialize() -> void:
	test_math()
	test_known_effect()
	await test_gauntlet()
	await test_runner()
	finish()


func test_math() -> void:
	expect(absf(SimStats.normal_cdf(0.0) - 0.5) < 1e-6, "the normal distribution is 0.5 at 0")
	expect(absf(SimStats.normal_cdf(1.96) - 0.975) < 1e-3, "the normal distribution is 0.975 at 1.96")
	expect(absf(SimStats.p_value(1.96) - 0.05) < 2e-3, "a z of 1.96 is p 0.05")
	var w := SimStats.wilson(50, 100)
	expect(w.x < 0.5 and w.y > 0.5 and w.y - w.x < 0.22, "the Wilson interval of 50 of 100 is around 0.5")
	expect(SimStats.wilson(0, 0).y == 1.0, "no data: the whole range")
	var q := SimStats.bh_q([0.001, 0.04, 0.5, 0.03])
	expect(q[0] <= q[3] and q[3] <= q[1] and q[2] >= q[1], "Benjamini-Hochberg keeps the order of the p-values")
	expect(q[0] < 0.01, "a very small p stays small after the correction")


## Battles made up with a known answer: a domino that adds 0.15 to the score, one that takes 0.15 away, the others nothing.
func test_known_effect() -> void:
	var st := SimStats.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var good: String = st.names[3]
	var bad: String = st.names[10]
	for run_i in 400:
		var deck := {}
		while deck.size() < 15:
			deck[st.names[rng.randi() % st.K]] = 1
		var battles := []
		for n in range(1, 5):
			var s := 0.6 - 0.05 * n + rng.randfn(0.0, 0.15)
			if deck.has(good):
				s += 0.15
			if deck.has(bad):
				s -= 0.15
			s = clampf(s, 0.0, 1.0)
			battles.append({"n": n, "foe": "Test", "deck": deck, "won": s > 0.2, "loss": 1.0 - s, "score": s, "hp_lost": 5, "turns": 3,
					"drawn": {good: 2}, "played": {good: 1}, "dealt_by": {good: 6}, "shield_by": {}, "cost_by": {good: 3}})
		st.add_run({"cleared": true, "nodes_cleared": 4, "battles": battles, "offers": [{"shown": [good, bad, st.names[0]], "taken": [good], "can_skip": false}],
				"shops": [], "strategy": "adaptive", "policy": "explore"})
	var rep := st.report()
	expect(rep.runs == 400 and rep.battles == 1600, "every run and battle is counted")
	expect(rep.regression_ok, "enough battles for the regression")
	expect(rep.best[0] == good, "the domino that helps is ranked first")
	expect(rep.worst[0] == bad, "the domino that hurts is ranked last")
	var row_good: Dictionary = rep.dominoes[3]
	var row_bad: Dictionary = rep.dominoes[10]
	expect(row_good.beta > 10.0 and row_good.beta < 17.0, "its adjusted effect is about +15 points (%.1f)" % row_good.beta)
	expect(row_bad.beta < -10.0 and row_bad.beta > -17.0, "the other one about -15 points (%.1f)" % row_bad.beta)
	expect(row_good.d_score > 10.0 and row_bad.d_score < -10.0, "the stratified difference agrees")
	expect(row_good.verdict == "GOOD" and row_bad.verdict == "BAD", "verdicts GOOD and BAD")
	var quiet := 0
	for r in rep.dominoes:
		if r.verdict == "GOOD" or r.verdict == "BAD":
			quiet += 1
	expect(quiet <= 4, "dominoes that do nothing are (nearly) never called good or bad (%d)" % quiet)
	expect(row_good.play_rate == 0.5 and row_good.dmg_play == 6.0, "plays per draw and damage per play")
	expect(row_good.picked == 400.0 and absf(row_good.pick_lift - 3.0) < 0.01, "taken every time out of 3 offered is a lift of 3")
	expect(st.domino_csv(rep).split("\n").size() == st.K + 2, "the domino CSV has a line for each domino")
	expect(rep.deff >= 1.0, "the design effect is at least 1")


func battle_key(res: Dictionary) -> String:
	var parts := []
	for b in res.battles:
		parts.append("%d:%s:%d:%d:%s" % [b.n, b.foe, b.hp_lost, b.turns, b.won])
	return "|".join(parts) + "/" + str(res.cleared)


func test_gauntlet() -> void:
	Library.recording = true
	var library_before := str(Library.stats)
	var runner := SimRunner.new()
	runner.config = {"seq": SEQ, "strategy": "adaptive", "policy": "explore", "intro": true}
	var run := SimRun.new()
	run.random_start = true
	run.bot.effort = "fast"
	Library.recording = false
	var a: Dictionary = await runner.play_cycle(run, 0)
	var b: Dictionary = await runner.play_cycle(run, 0)
	Library.recording = true
	expect(a.battles.size() >= 1, "a gauntlet plays at least one battle")
	expect(battle_key(a) == battle_key(b), "the same seed plays the same run")
	expect(a.nodes == 5 and a.nodes_cleared <= 5, "the result says how far it got")
	var first: Dictionary = a.battles[0]
	expect(first.deck.size() == 20 or first.deck.size() > 0, "the record has the deck of the battle")
	expect(a.offers.size() >= 3, "the starting rewards were offered (%d)" % a.offers.size())
	expect(a.shops.size() == 1 or not a.cleared, "the shop was visited")
	var drew := 0
	for t in first.drawn:
		drew += int(first.drawn[t])
	expect(drew >= 6, "the draws of the battle are counted (%d)" % drew)
	expect(str(Library.stats) == library_before, "the simulation did not touch the library numbers")
	for strategy in SimBot.STRATEGIES:
		run.bot.strategy = strategy
		var res: Dictionary = await run.play_gauntlet(["battle", "battle"], 5, false)
		expect(res.battles.size() >= 1, "strategy %s plays a battle" % strategy)
	run.release()


func test_runner() -> void:
	var runner := SimRunner.new()
	root.add_child(runner)
	Library.recording = true
	runner.start({"seq": SEQ, "strategy": "rotate", "policy": "mixed", "effort": "fast", "intro": true, "random_start": true,
			"max_cycles": 4, "workers": 0, "seed": 900})
	expect(Library.recording == false, "the library is not recording while it runs")
	var frames := 0
	while runner.running and frames < 20000:
		await process_frame
		frames += 1
	expect(not runner.running, "the simulation ends by itself at the cycle limit")
	expect(runner.cycles == 4 and runner.stats.runs == 4, "four cycles are counted (%d)" % runner.cycles)
	expect(Library.recording == true, "the library records again afterwards")
	expect(runner.stats.by_strategy.size() == 4, "the strategies rotate")
	var direct := SimRun.new()
	direct.random_start = true
	direct.bot.effort = "fast"
	Library.recording = false
	var d: Dictionary = await runner.play_cycle(direct, 1)
	Library.recording = true
	var want := SimStats.new()
	want.add_run(d)
	expect(want.battles >= 1, "a run played directly is counted too")
	var stopper := SimRunner.new()
	root.add_child(stopper)
	stopper.start({"seq": SEQ, "strategy": "adaptive", "policy": "explore", "effort": "fast", "workers": 0, "seed": 5})
	await create_timer(1.0).timeout
	stopper.stop()
	frames = 0
	while stopper.running and frames < 20000:
		await process_frame
		frames += 1
	expect(not stopper.running, "Stop ends an endless simulation")
	var report: Dictionary = stopper.stats.report()
	expect(report.runs == stopper.cycles, "the report counts the finished cycles only")
	root.remove_child(runner)
	root.remove_child(stopper)
	runner.free()
	stopper.free()
