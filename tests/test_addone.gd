extends "res://tests/harness.gd"
## The add-one test (scripts/sim/sim_addone.gd) and the per energy columns of the report. Run:
##   godot --headless -s tests/test_addone.gd

const SimAddOne = preload("res://scripts/sim/sim_addone.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimFiles = preload("res://scripts/sim/sim_files.gd")
const Game = preload("res://scripts/game.gd")
const Characters = preload("res://scripts/characters.gd")

const TMP := "user://test_addone"
const SEQ := ["battle", "battle", "battle"]


func _initialize() -> void:
	await process_frame          # until then the root is not in the tree, and nodes added to it have no get_tree()
	Game.starter_names = []
	test_names()
	test_ranking()
	test_per_energy()
	await test_runs()
	finish()


func clean() -> void:
	var d := DirAccess.open(TMP)
	if d != null:
		for f in d.get_files():
			d.remove(f)


func test_names() -> void:
	var p := SimAddOne.parse_names(" slash, Quick draw ,, Nonsense, Slash")
	expect(p.titles == ["Slash", "Quick Draw"] and p.unknown == ["Nonsense"], "typed names are found whatever the case (%s)" % str(p))
	var all := SimAddOne.candidates(Characters.DEFAULT_CATEGORIES)
	var common := SimAddOne.candidates(Characters.DEFAULT_CATEGORIES, "c")
	expect(all.size() > common.size() and common.size() > 0 and common.all(func(t): return SimAddOne._rarity(t) == "c"), "candidates by rarity (%d, %d common)" % [all.size(), common.size()])


func test_ranking() -> void:
	var t = SimAddOne.new()
	for i in 6:
		t.rows.append({"title": "c%d" % i, "rarity": "c", "seeds": 100, "score": -0.1 + 0.02 * i, "ci": 0.1, "drawn": 100.0, "play_rate": 0.9})
	t.rows.append({"title": "big", "rarity": "c", "seeds": 100, "score": 1.0, "ci": 0.1, "drawn": 100.0, "play_rate": 0.9})
	t.rows.append({"title": "dud", "rarity": "c", "seeds": 100, "score": -1.0, "ci": 0.1, "drawn": 100.0, "play_rate": 0.1})
	var r: Array = t.ranked()
	expect(r[0].title == "big" and r[0].verdict == "OP", "far above its rarity: OP (%s %s)" % [r[0].title, r[0].verdict])
	expect(r[-1].title == "dud" and r[-1].verdict == "WEAK (AI rarely plays it)", "far below: WEAK, and said when the AI rarely plays it (%s)" % r[-1].verdict)
	expect(r.filter(func(x): return x.title.begins_with("c")).all(func(x): return x.verdict == "-"), "the ordinary ones are neither")
	t.free()


func test_per_energy() -> void:
	var rows := [{"title": "a", "rarity": "c", "played": 50.0, "dmg_play": 8.0, "shield_play": 0.0, "cost_play": 4.0, "n1": 0.0},
			{"title": "b", "rarity": "c", "played": 50.0, "dmg_play": 4.0, "shield_play": 4.0, "cost_play": 4.0, "n1": 0.0},
			{"title": "op", "rarity": "c", "played": 50.0, "dmg_play": 24.0, "shield_play": 0.0, "cost_play": 4.0, "n1": 0.0},
			{"title": "rarely", "rarity": "c", "played": 3.0, "dmg_play": 99.0, "shield_play": 0.0, "cost_play": 1.0, "n1": 0.0}]
	SimStats.finish_rows(rows)
	expect(rows[2].per_energy == 6.0 and rows[2].vs_rarity == 3.0, "3 times the typical of its rarity (%s)" % str(rows[2]))
	expect(not rows[3].has("per_energy"), "too few plays: no number")
	var back: Dictionary = SimFiles.parse(SimStats.rows_csv(rows))
	expect(back.rows[2].vs_rarity == 3.0, "the column is saved and read back")


func test_runs() -> void:
	clean()
	var cfg := {"seq": SEQ, "strategy": "balanced", "effort": "fast", "horizon": 1, "extra": 4, "intro": true, "workers": 0,
			"max_cycles": 6, "seed": 4242}
	var run = SimRun.new()
	run.extra = 4
	run.added = {"title": "Slash", "level": 2, "copies": 2}
	run.prepare(SEQ, 4242, null)
	var plain = SimRun.new()
	plain.extra = 4
	plain.prepare(SEQ, 4242, null)
	var names := func(g): return g.collection.map(func(d): return "%s|%d" % [d.data.title, d.level()])
	var with_it: Array = names.call(run)
	var without: Array = names.call(plain)
	expect(with_it.size() == without.size() + 2 and with_it.slice(0, without.size()) == without and with_it[-1] == "Slash|2", "the domino is added and the rest of the stack stays")
	run.release()
	plain.release()
	var t = SimAddOne.new()
	root.add_child(t)
	t.save_dir = TMP
	t.start(cfg, ["Slash", "Twin Strike"])
	while t.running:
		await process_frame
	expect(t.rows.size() == 2 and int(t.base.runs) == 6 and t.rows.all(func(r): return int(r.seeds) == 6), "two dominoes on 6 seeds each (%s)" % str(t.rows.size()))
	expect(FileAccess.file_exists(t.path), "the table is written")
	expect(SimAddOne.read_state(TMP).is_empty(), "a finished test has nothing to resume")
	# stopped after the first domino, then carried on: the same numbers
	var full: Array = t.rows.duplicate(true)
	clean()
	var half = SimAddOne.new()
	root.add_child(half)
	half.save_dir = TMP
	half.start(cfg, ["Slash", "Twin Strike"])
	while half.running and half.rows.size() < 1:
		await process_frame
	half.stop()
	while half.running:
		await process_frame
	var state := SimAddOne.read_state(TMP)
	expect(not state.is_empty() and state.rows.size() == 1, "a stopped test can be carried on")
	var again = SimAddOne.new()
	root.add_child(again)
	again.save_dir = TMP
	again.resume(state, 0)
	while again.running:
		await process_frame
	var same: bool = again.rows.size() == 2
	for i in mini(again.rows.size(), 2):
		same = same and is_equal_approx(float(again.rows[i].score), float(full[i].score)) and int(again.rows[i].seeds) == int(full[i].seeds)
	expect(same, "resumed gives the same result as in one go (%s / %s)" % [str(again.rows), str(full)])
	for n in [t, half, again]:
		n.queue_free()
	clean()
