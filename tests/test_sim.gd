extends "res://tests/harness.gd"
## Tests for the simulator (scripts/sim/): the statistics on made-up data with a known answer, then real gauntlets played by the
## computer (the same seed plays the same run, threads give the same results, the library is left alone). Run:
##   godot --headless -s tests/test_sim.gd

const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")
const SimFiles = preload("res://scripts/sim/sim_files.gd")
const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const Game = preload("res://scripts/game.gd")
const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimRemoval = preload("res://scripts/sim/sim_removal.gd")
const Library = preload("res://scripts/library.gd")

const SEQ := ["battle", "shop", "battle", "event", "battle"]


func _initialize() -> void:
	await process_frame          # until then the root is not in the tree, and nodes added to it have no get_tree()
	Game.starter_names = []      # the simulator builds on the real starters, not the 20 test dominoes
	test_math()
	test_known_effect()
	await test_window()
	await test_gauntlet()
	await test_record_and_replay()
	await test_look_ahead_and_removal()
	await test_balance_fixes()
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


func row_of(rep: Dictionary, key: String) -> Dictionary:
	for r in rep.dominoes:
		if r.key == key:
			return r
	return {}


## Battles made up with a known answer: a domino that adds 0.15 to the score, one that takes 0.15 away, the others nothing.
func test_known_effect() -> void:
	var st := SimStats.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var base_k: int = st.K
	var good: String = st.names[3]
	var bad: String = st.names[10]
	var upgraded: String = SimKey.title(good) + "|2"          # the upgraded version of the good one is another domino: it does nothing here
	for run_i in 400:
		var deck := {}
		while deck.size() < 15:
			deck[st.names[rng.randi() % base_k]] = 1
		if rng.randf() < 0.1:
			deck[upgraded] = 1
		var battles := []
		for n in range(1, 5):
			var s := 0.6 - 0.05 * n + rng.randfn(0.0, 0.15)
			if deck.has(good):
				s += 0.15
			if deck.has(bad):
				s -= 0.15
			s = clampf(s, 0.0, 1.0)
			battles.append({"n": n, "foe": "Test", "deck": deck, "won": s > 0.2, "loss": 1.0 - s, "score": s, "hp_lost": 5, "turns": 3,
					"drawn": ({good: 2, bad: 1} if rng.randf() < 0.5 else {good: 2}), "played": {good: 1}, "dealt_by": {good: 6}, "shield_by": {}, "cost_by": {good: 3}})
		st.add_run({"cleared": true, "nodes_cleared": 4, "battles": battles, "offers": [{"shown": [good, bad, st.names[0]], "taken": [good], "can_skip": false}],
				"shops": [], "strategy": "adaptive", "policy": "explore"})
	var rep := st.report()
	expect(rep.runs == 400 and rep.battles == 1600, "every run and battle is counted")
	expect(rep.regression_ok, "enough battles for the regression")
	expect(rep.best[0] == SimKey.label(good), "the domino that helps is ranked first")
	expect(rep.worst[0] == SimKey.label(bad), "the domino that hurts is ranked last")
	var row_good := row_of(rep, good)
	var row_bad := row_of(rep, bad)
	expect(row_good.beta > 10.0 and row_good.beta < 17.0, "its adjusted effect is about +15 points (%.1f)" % row_good.beta)
	expect(row_bad.beta < -10.0 and row_bad.beta > -17.0, "the other one about -15 points (%.1f)" % row_bad.beta)
	expect(row_good.d_score > 10.0 and row_bad.d_score < -10.0, "the stratified difference agrees")
	expect(row_good.verdict == "GOOD" and row_bad.verdict == "BAD", "verdicts GOOD and BAD")
	var row_up := row_of(rep, upgraded)
	expect(not row_up.is_empty() and row_up.level == 2 and row_up.base == SimKey.title(good), "the upgraded version has a row of its own")
	expect(row_up.n1 > 100.0 and row_up.n1 < 260.0, "and its own count of battles (%d)" % row_up.n1)
	expect(absf(row_up.get("beta", 0.0)) < 8.0, "it does not inherit the effect of the plain one (%.1f)" % row_up.get("beta", 0.0))
	var quiet := 0
	for r in rep.dominoes:
		if r.verdict == "GOOD" or r.verdict == "BAD":
			quiet += 1
	expect(quiet <= 4, "dominoes that do nothing are (nearly) never called good or bad (%d)" % quiet)
	expect(row_good.n_drawn == row_good.n1 and not row_good.has("iwd"), "drawn in every battle: no 'never drawn' group, so no IWD")
	expect(row_bad.has("iwd") and row_bad.n_drawn > 0.0 and row_bad.n_drawn < row_bad.n1, "a domino drawn in some battles has GIH and IWD (%.1f)" % row_bad.get("iwd", 0.0))
	expect(row_good.play_rate == 0.5 and row_good.dmg_play == 6.0, "plays per draw and damage per play")
	expect(row_good.picked == 400.0 and absf(row_good.pick_lift - 3.0) < 0.01, "taken every time out of 3 offered is a lift of 3")
	var csv: String = st.domino_csv(rep)
	expect(csv.split("\n").size() == rep.dominoes.size() + 2, "the domino CSV has a line for each domino")
	expect(rep.deff >= 1.0, "the design effect is at least 1")
	test_files(st, rep, csv, good, bad)
	_csv = csv


func test_files(st, rep: Dictionary, csv: String, good: String, bad_key: String) -> void:
	var back := SimFiles.parse(csv)
	expect(back.rows.size() == rep.dominoes.size(), "a saved table reads back with all its rows")
	expect(back.runs == 400 and back.battles == 1600 and back.cleared == 400, "and the totals of the run")
	var rb := row_of({"dominoes": back.rows}, good)
	expect(absf(rb.beta - row_of(rep, good).beta) < 0.001 and rb.title == SimKey.label(good), "the numbers and the names survive the file")
	var two := SimFiles.aggregate([back, SimFiles.parse(csv)])
	var ra := row_of({"dominoes": two.rows}, good)
	expect(two.runs == 800 and ra.n1 == rb.n1 * 2.0, "adding two files adds the counts")
	var rbad := row_of({"dominoes": two.rows}, bad_key)
	var rbad1 := row_of({"dominoes": back.rows}, bad_key)
	expect(rbad.n_drawn == rbad1.n_drawn * 2.0 and absf(rbad.iwd - rbad1.iwd) < 0.01, "the draw columns survive adding two files")
	expect(absf(ra.beta - rb.beta) < 0.01 and absf(ra.beta_se - rb.beta_se / sqrt(2.0)) < 0.01, "the same effect twice: same size, error / sqrt 2")
	var other := SimFiles.parse(csv)
	for r in other.rows:
		r["win_with"] = float(r.get("win_with", 0.0)) - 5.0
	SimFiles.add_compare(back.rows, other.rows, "last")
	expect(absf(row_of({"dominoes": back.rows}, good).c_last_win - 5.0) < 0.01, "the compare column is this table minus the other")
	expect(SimFiles.split_line("a,\"b,c\",\"d\"\"e\"") == ["a", "b,c", "d\"e"], "quoted cells are read")
	var dir := "user://sim_test"
	var path := SimFiles.save(st, rep, "2026-01-02_03-04-05", dir)
	expect(path.ends_with("sim_dominoes_2026-01-02_03-04-05.csv") and FileAccess.file_exists(path), "a saved file has the date and time in its name")
	expect(SimFiles.load_file(path).rows.size() == rep.dominoes.size(), "and can be opened again")
	expect(FileAccess.file_exists(dir + "/sim_battles_2026-01-02_03-04-05.csv"), "the battles file is saved with it")
	expect(SimFiles.delete(path) and not FileAccess.file_exists(path), "a saved report can be deleted")
	expect(not FileAccess.file_exists(dir + "/sim_battles_2026-01-02_03-04-05.csv"), "and its battles file with it")
	expect(not SimFiles.delete("user://settings.cfg"), "a file that is not a simulator report is never deleted")
	for f in DirAccess.open(dir).get_files():
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
	expect(SimKey.label("Slash|3") == "Slash++" and SimKey.label("Slash|0") == "Slash-" and SimKey.label("Slash|1") == "Slash", "level tags")


var _csv := ""


## The window: it builds, shows a table read from a file, has its tabs, and its tooltip makes a domino card.
func test_window() -> void:
	var win = load("res://scenes/sim_window.tscn").instantiate()
	root.add_child(win)
	win.open()
	expect(win.tabs.get_tab_count() == 4, "the window has four tabs")
	var data := SimFiles.parse(_csv)
	data["title"] = "test"
	win._present(data.rows, data, "", {}, false)
	expect(win.tree.get_root().get_child_count() == data.rows.size(), "the table shows a line for each domino")
	expect(win.tree.get_root().get_child(0).get_tooltip_text(0).begins_with("card:"), "a name has the card as its tooltip")
	expect(win._columns().size() == 7 and win._columns()[0][2] == "title", "by default the name and six columns are shown")
	expect(win.shown_keys == win.DEFAULT_COLUMNS, "the default ones")
	win._toggle_column("pick_lift")
	expect(win.shown_keys.size() == 6 and win.shown_keys.has("pick_lift") and not win.shown_keys.has("n1"), "a seventh column takes the place of the one chosen first")
	win._toggle_column("pick_lift")
	expect(win.shown_keys.size() == 5, "a column can be put off")
	expect(not win._columns().any(func(c): return c[2] == "c_last_win"), "compare columns are not shown when there is nothing to compare with")
	win._reset_columns()
	expect(win.shown_keys == win.DEFAULT_COLUMNS and win.tree.columns == 7, "reset gives the default columns")
	win._sort_by(0, 0)
	expect(win.tree.get_root().get_child_count() == data.rows.size(), "sorting keeps every line")
	var card = win.card_for("Twin Strike|2")
	expect(card != null, "the tooltip makes a card")
	root.add_child(card)
	await process_frame
	expect(card.title.text == "Twin Strike+", "of the upgraded domino (%s)" % card.title.text)
	expect(win.card_for("No Such Domino|1") == null, "and none for a name that is not a domino")
	root.remove_child(card)
	card.free()
	root.remove_child(win)
	win.free()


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
	run.extra = 8
	run.bot.effort = "fast"
	Library.recording = false
	var a: Dictionary = await runner.play_cycle(run, 0)
	var run2 := SimRun.new()                 # (a new object for every gauntlet, see SimRunner._worker)
	run2.extra = 8
	run2.bot.effort = "fast"
	var b: Dictionary = await runner.play_cycle(run2, 0)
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
	runner.start({"seq": SEQ, "strategy": "rotate", "policy": "mixed", "effort": "fast", "intro": true, "extra": 8,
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
	direct.extra = 8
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


## A run is recorded, saved, read back and played again: the same run comes out. The same seed on the same object plays the same run
## (a run that ended in a battle used to leave the game "in battle", and the intro of the next one was answered wrongly).
func test_record_and_replay() -> void:
	var runner := SimRunner.new()
	runner.config = {"seq": SEQ, "strategy": "adaptive", "policy": "explore", "intro": true, "effort": "fast", "extra": 8}
	var run := SimRun.new()
	run.extra = 8
	run.bot.effort = "fast"
	Library.recording = false
	var first: Dictionary = await run.play_gauntlet(SEQ, 31, true, 77)
	var again: Dictionary = await run.play_gauntlet(SEQ, 31, true, 77)
	expect(battle_key(first) == battle_key(again), "the same seed and decisions on the SAME object play the same run")
	var other: Dictionary = await run.play_gauntlet(SEQ, 31, true, 78)
	expect(other.seed == 31 and first.seed == 31, "a fixed seed with another bot seed is the same world")
	expect(battle_key(first) != battle_key(other) or first.log.entries != other.log.entries, "played with other decisions")
	expect(first.log.entries.size() > 10 and first.log.plays() >= 1, "the run has its decisions recorded (%d entries)" % first.log.entries.size())
	var path := SimFiles.save_run(first, "2026-01-02_03-04-05", "user://sim_test_runs")
	expect(FileAccess.file_exists(path) and path.contains("seed31"), "a run is saved with its seed and a date in the name")
	var saved := SimFiles.load_run(path)
	expect(saved.seed == 31 and saved.entries.size() == first.log.entries.size(), "and read back")
	expect(SimFiles.list_runs("user://sim_test_runs").size() == 1, "saved runs are listed")
	for n in [0, 10]:
		var sized := SimRun.new()
		sized.extra = n
		sized.new_game(31, false)
		var kinds := {}
		for d in sized.collection.slice(0, 12):
			kinds[d.data.title] = int(kinds.get(d.data.title, 0)) + 1
		expect(sized.collection.size() == 12 + n and kinds.size() == 6 and kinds.values().all(func(c): return c == 2),
				"two of each starter and %d random ones (%d)" % [n, sized.collection.size()])
		sized.release()
	var opening := SimRun.new()
	opening.extra = 10
	opening.bot.effort = "fast"
	opening.policy.skip_chance = 1.0          # even a player that skips everything takes the starting rewards
	var began: Dictionary = await opening.play_gauntlet(["battle"], 31, true, 77)
	var count: int = began.battles[0].deck.values().reduce(func(x, y): return x + y, 0)
	expect(count == 25, "12 starters, 10 random, 3 starting rewards (%d)" % count)
	expect(SimFiles.run_to_dict(began).extra == 10, "and a saved run remembers the number")
	var began_again: Dictionary = await SimRun.new().replay(SimFiles.run_to_dict(began))
	expect(not began_again.broken and battle_key(began_again) == battle_key(began), "so it replays the same")
	opening.release()
	var fresh := SimRun.new()
	var replayed: Dictionary = await fresh.replay(saved)
	expect(not replayed.broken and not replayed.aborted, "the replay follows the record")
	expect(battle_key(replayed) == battle_key(first), "and is the same run: same enemies, same damage, same turns")
	expect(replayed.nodes_cleared == first.nodes_cleared and replayed.deck == first.deck, "ends with the same deck and the same progress")
	expect(replayed.offers.size() == first.offers.size() and replayed.shops.size() == first.shops.size(), "and the same offers and shops")
	saved.entries[3] = {"t": "event", "option": 0}
	saved.entries[4] = {"t": "event", "option": 0}
	var broken: Dictionary = await SimRun.new().replay(saved)
	expect(broken.broken or broken.aborted or battle_key(broken) != battle_key(first), "a record that does not fit the game is noticed")
	for f in DirAccess.open("user://sim_test_runs").get_files():
		DirAccess.remove_absolute("user://sim_test_runs/" + f)
	DirAccess.remove_absolute("user://sim_test_runs")
	Library.recording = true
	runner.free()


## Looking 3 turns ahead repeats itself, and the removal test plays the same attempts without each domino of the best run.
func test_look_ahead_and_removal() -> void:
	Library.recording = false
	var played := []
	for i in 2:
		var run := SimRun.new()
		run.extra = 0
		run.bot.effort = "fast"
		run.bot.horizon = 3
		played.append(await run.play_gauntlet(["battle"], 31, false, 77))
		run.release()
	expect(not played[0].aborted and played[0].log.plays() >= 1, "looking ahead plays dominoes")
	expect(battle_key(played[0]) == battle_key(played[1]) and played[0].log.entries == played[1].log.entries, "and repeats itself")
	var without := SimRun.new()
	without.extra = 0
	without.bot.effort = "fast"
	var title: String = played[0].battles[0].deck.keys()[0].get_slice("|", 0)
	without.banned = title
	var res: Dictionary = await without.play_gauntlet(["battle"], 31, false, 77)
	expect(res.battles[0].deck.keys().all(func(k): return k.get_slice("|", 0) != title), "a banned domino is not in the deck")
	without.release()
	var runner := SimRunner.new()
	root.add_child(runner)
	runner.start({"seq": ["battle"], "intro": false, "effort": "fast", "extra": 0, "fixed_seed": false,
			"seed": 31, "max_cycles": 2, "workers": 0})
	while runner.running:
		await process_frame
	var removal := SimRemoval.new()
	root.add_child(removal)
	removal.start(runner)
	while removal.running:
		await process_frame
	expect(not removal.titles.is_empty() and removal.rows.size() == removal.titles.size(), "every domino of the best run is tried")
	expect(removal.rows.all(func(row): return row.seeds >= 1 and row.seeds <= 2), "over the runs that had it")
	expect(removal.text().contains(removal.rows[0].title), "and listed")
	var path := SimRemoval.save(removal, "user://sim_test_removal")
	expect(FileAccess.file_exists(path), "and saved")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute("user://sim_test_removal")
	root.remove_child(removal)
	root.remove_child(runner)
	removal.free()
	runner.free()
	Library.recording = true


## Healing counts, several dominoes can be chosen, and only files of this version and these settings are added up.
func test_balance_fixes() -> void:
	var run := SimRun.new()
	run.new_game(31, false)
	run.cur = {"t_taken": 0, "t_self": 0, "t_lost": 0, "t_healed": 0, "max_hp": 100}
	run.battles = []
	run.stats.taken = 10
	run.stats.healed = 25
	run.stats.selfdmg = 0
	run.stats.lost = 0
	run._close_record(true)
	expect(is_equal_approx(run.battles[0].score, 1.15), "healing more than the damage is worth more than a full score")
	run.release()
	var ui = load("res://scripts/solver/silent_ui.gd").new()
	var list := []
	var maker := SimRun.new()
	maker.new_game(31, false)
	for i in 4:
		var d = maker.collection[i]
		d.set_meta("sid", i)
		list.append(d)
	var spec := {"items": list, "min": 0, "max": 4}
	ui._choose(spec)
	var others: Array = load("res://scripts/solver/search.gd")._other_choices(ui.asked[0])
	expect(others.has([]) and others.any(func(g): return g.size() == 2), "none and two are tried too")
	ui.asked = []
	ui.want = [[2, 0]]
	expect(ui._choose(spec) == [2, 0], "and the chosen group is taken")
	var real_ui = load("res://scripts/sim/sim_ui.gd").new()
	real_ui.want_reals = [[list[3], list[1]]]
	expect(real_ui._choose_in_battle(spec) == [3, 1], "the simulated game takes the planned dominoes, not the fewest")
	maker.release()
	var mine := {"rows": [{}], "version": "a", "settings": "s"}
	var sets := [mine, {"rows": [{}], "version": "old", "settings": "s"}, {"rows": [{}], "version": "a", "settings": "t"}]
	expect(SimFiles.matching(sets, "a") == [mine], "other versions and settings are left out")
