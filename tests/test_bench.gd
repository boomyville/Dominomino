extends "res://tests/harness.gd"
## The "Sim" button of the domino creator (scripts/domino_bench.gd): a domino that is not saved is played, the baseline is kept
## and used again, the history grows and the catalogue is left as it was.
##   godot --headless -s tests/test_bench.gd

const Bench = preload("res://scripts/domino_bench.gd")
const Creator = preload("res://scripts/domino_creator.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Game = preload("res://scripts/game.gd")

const FILE := "user://test_creator_bench.json"


func _initialize() -> void:
	await process_frame
	Game.starter_names = []          # like the real game
	DirAccess.remove_absolute(FILE)
	var size := Dominoes.TY.size()
	var row := {"name": "Bench Blade", "rarity": "common", "pips": [2, 3], "categories": ["sword"],
			"effects": [{"type": "damage", "scaling": "linear", "per_pip": 3, "plus": 0}]}
	var bench = Bench.new()
	bench.file = FILE
	bench.seq = ["battle"]
	root.add_child(bench)

	bench.start(row, 1, 3, 0)
	expect(Dominoes.TY.size() == size + 1 and Dominoes.has_name("Bench Blade (draft)"), "the draft is in the catalogue while it runs")
	var first: Dictionary = await bench.finished
	expect(not first.is_empty() and int(first.seeds) == 3, "three seeds were compared")
	expect(float(first.get("drawn", 0.0)) > 0.0, "the draft was drawn")
	expect(not first.baseline_reused, "the first run plays its baseline")
	expect(Dominoes.TY.size() == size, "the catalogue is as it was")

	bench.start(row, 1, 3, 0)
	var second: Dictionary = await bench.finished
	expect(second.baseline_reused, "the second run uses the kept baseline")
	expect(is_equal_approx(float(second.score), float(first.score)), "the same domino on the same seeds gives the same result")
	expect(bench.read().history.size() == 2, "both runs are in the history")
	var d := Bench.between(second, first)
	expect(int(d.get("seeds", 0)) == 3 and int(d.same) == 3 and is_zero_approx(float(d.change)), "seed by seed they are the same")
	expect(Bench.between({"scores": {"0": 2.0, "1": 1.0}}, {"scores": {"0": 1.0, "1": 0.0}}).change == 1.0, "the change is the mean over shared seeds")

	bench.start(row, 1, 3, 0)
	await process_frame
	bench.stop()
	var stopped: Dictionary = await bench.finished
	expect(stopped.is_empty() and bench.read().history.size() == 2, "a stopped run is not kept")
	expect(Dominoes.TY.size() == size, "and leaves nothing behind")

	expect(Bench.character_for(["bow"]) == "ranger" and Bench.character_for(["sword"]) == "swordmaster", "the class follows the categories")

	var w = Creator.of(self)
	w.open(null, "Strike")
	w.open_sim()
	expect(w.sim_window.visible, "the Sim button opens its window")
	w.sim_window.bench.file = FILE
	w.sim_window.show_for(row, 1)
	expect("Last run" in w.sim_window.result_l.text, "it shows the earlier runs of the domino")
	w.close()
	DirAccess.remove_absolute(FILE)
	finish()
