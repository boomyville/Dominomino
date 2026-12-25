extends "res://tests/harness.gd"
## The scenarios of the add-one test (scripts/sim/sim_scenarios.gd). Run: godot --headless -s tests/test_scenarios.gd

const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimAddOne = preload("res://scripts/sim/sim_addone.gd")
const SimScenarios = preload("res://scripts/sim/sim_scenarios.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const Game = preload("res://scripts/game.gd")

const TMP := "user://test_scenarios"


func _initialize() -> void:
	await process_frame
	Game.starter_names = []
	var plain = prepared("normal")
	var boss = prepared("boss")
	expect(boss.collection.size() == plain.collection.size() - 2 + 30, "boss: 30 extra dominoes (%d, %d)" % [boss.collection.size(), plain.collection.size()])
	expect(boss.relics.size() == plain.relics.size() + 8, "boss: 8 artifacts worn (%d)" % boss.relics.size())
	expect(boss.foe.max_hp == plain.foe.max_hp * 2 and boss.foe.damage_scale == 2.0, "boss: enemy HP and damage doubled")
	var hurt = prepared("hurt")
	expect(hurt.pl.hp == roundi(hurt.pl.max_hp * 0.25), "hurt: a quarter of the HP (%d/%d)" % [hurt.pl.hp, hurt.pl.max_hp])
	var halved = prepared("halved")
	expect(halved.pl.max_hp == plain.pl.max_hp / 2 and halved.foe.max_hp == roundi(plain.foe.max_hp * 0.5), "halved: both max HP")
	expect(prepared("onelife").lives == 1, "one life")
	var brutal = prepared("brutal")
	var normal_hit: int = DamageCmd.attack_value(plain, plain.foe, plain.pl, 5)
	expect(DamageCmd.attack_value(brutal, brutal.foe, brutal.pl, 5) == normal_hit * 2, "brutal: an enemy attack does double")
	expect(DamageCmd.attack_value(brutal, brutal.foe.snapshot(), brutal.pl.snapshot(), 5) == normal_hit * 2, "also in previews")
	expect(DamageCmd.attack_value(brutal, brutal.pl, brutal.foe, 5) == DamageCmd.attack_value(plain, plain.pl, plain.foe, 5), "your attacks do not change")
	const Characters = preload("res://scripts/characters.gd")
	for id in Characters.LIST:
		var run = SimRun.new()
		run.character = id
		run.scenario = SimScenarios.by_id("relics")
		run.prepare(["battle"], 11, null)
		expect(run.relics.all(func(x): return x.starter or x.usable_by(id)), "%s only gets its own artifacts" % id)

	var runner := SimRunner.new()
	runner.config = {"seq": ["battle", "battle"], "effort": "fast", "extra": 2, "intro": true, "seed": 9, "scenarios": true}
	var ended := 0
	for n in SimScenarios.LIST.size():
		var run = runner._make_run()
		var res: Dictionary = await runner.play_cycle(run, n)
		run.release()
		if res.scenario == SimScenarios.LIST[n].id and not res.battles.is_empty():
			ended += 1
		if n == 1:
			var again: Dictionary = await SimRun.new().replay(preload("res://scripts/sim/sim_files.gd").run_to_dict(res))
			expect(not again.broken and runner.run_score(again) == runner.run_score(res), "a boss run plays again the same")
	expect(ended == SimScenarios.LIST.size(), "a gauntlet is played in every scenario (%d)" % ended)
	runner.free()

	var test := SimAddOne.new()
	root.add_child(test)
	test.save_dir = TMP
	test.start({"seq": ["battle"], "effort": "fast", "extra": 2, "intro": false, "seed": 3, "workers": 3, "max_cycles": 10, "scenarios": true}, ["Sabotage"])
	while test.running:
		await process_frame
	expect(test.rows.size() == 1 and test.rows[0].by.size() == 10 and test.base.by.size() == 10, "the add-one test reports each scenario")
	var head := FileAccess.get_file_as_string(test.path).get_slice("\n", 0)
	expect(head.contains("change_boss") and head.contains("change_onelife"), "and the table has a column for each")
	test.queue_free()
	finish()


func prepared(id: String):
	var run = SimRun.new()
	run.extra = 2
	run.scenario = SimScenarios.by_id(id)
	run.prepare(["battle"], 11, null)
	run._begin_battle(true)
	return run
