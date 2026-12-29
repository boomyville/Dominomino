extends "res://tests/harness.gd"
## The battle sandbox (battle_sandbox.gd): the fight is set up as asked, and nothing of the player's run is written. Run:
##   godot --headless -s tests/test_sandbox.gd

const Game = preload("res://scripts/game.gd")
const Sandbox = preload("res://scripts/battle_sandbox.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Library = preload("res://scripts/library.gd")
const SaveGame = preload("res://scripts/save_game.gd")


func _initialize() -> void:
	Sandbox.path = "user://test_sandbox.json"
	SaveGame.path = "user://test_sandbox_save.dat"
	Library.path = "user://test_sandbox_library.dat"
	for p in [Sandbox.path, SaveGame.path, Library.path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Library.reset_memory()
	test_setup()
	test_apply()
	await test_screen()
	finish()


func test_setup() -> void:
	var d := Sandbox.defaults("ranger")
	expect(d.weapon == "wooden_bow" and not d.deck.is_empty(), "a class's defaults: its weapon and starting dominoes")
	expect(Sandbox.load_setup() == Sandbox.defaults(), "with nothing saved the default class is set up")
	d.enemy_hp = 77
	d.hp = 9
	Sandbox.save_setup(d)
	expect(Sandbox.load_setup() == d, "the last setup is remembered")
	var bad := Sandbox.clean({"class": "ranger", "enemy": "nobody", "weapon": "nothing", "artifacts": ["gone"],
			"deck": [["No Such Domino", 1, 1], ["Strike", 1, 2]]})
	expect(bad.enemy == "" and bad.weapon == "wooden_bow" and bad.artifacts.is_empty() and bad.deck == [["Strike", 1, 2]],
			"things that no longer exist are dropped")


func test_apply() -> void:
	var s := Sandbox.defaults()
	s.deck = [["Strike", 2, 3], ["Block", 1, 1]]
	s.weapon = ""
	s.artifacts = []
	s.enemy_hp = 123
	s.hp = 7
	if not Enemies.LIST.is_empty():
		s.enemy = Enemies.LIST.keys()[0]
	var g := Game.new()
	Sandbox.apply(g, s)
	expect(g.sandbox and g.in_battle and not g.ended, "the battle has started")
	expect(g.battle_deck.size() == 4 and g.collection.filter(func(x): return x.data.title == "Strike" and x.level() == 2).size() == 3,
			"the stack is the chosen dominoes at the chosen levels")
	expect(g.foe.id == s.enemy and g.foe.hp == 123 and g.foe.max_hp == 123, "the chosen enemy with the chosen HP")
	expect(g.pl.hp == 7 and g.weapon == null and g.relics.is_empty(), "your HP, weapon and artifacts as chosen")


func test_screen() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	main.time_scale = 0.0
	Library.recording = true
	main.open_sandbox()
	var window = root.find_child(Sandbox.NAME, true, false)
	expect(window != null, "the setup window opens")
	await process_frame
	window.show_setup(Sandbox.defaults())
	window.add_domino("Strike")
	window.change_class("ranger")
	expect(window.current().weapon == "wooden_bow" and window.current().deck == Sandbox.starter_deck("ranger"),
			"another class brings its weapon and dominoes")
	window.start()
	await _until(func(): return main.game.sandbox and main.game.busy == 0)
	expect(main.game.in_battle and main.sandbox_bar != null, "Start fight begins a battle")
	expect(not Library.recording and not SaveGame.exists(), "nothing is noted or saved")
	main.game.debug_end_battle()
	await _until(func(): return main.game.ended)
	expect(main.game.ended and main.sandbox_bar.shade.visible and main.sandbox_bar.result_l.text == "You win",
			"winning ends the fight with the sandbox result, no rewards")
	expect(not main.hud.game_over.visible, "the run's game over screen stays away")
	var old = main.game
	main._restart_sandbox()
	await _until(func(): return main.game != old and main.game.busy == 0)
	expect(main.game.in_battle and not main.game.ended and not main.sandbox_bar.shade.visible, "Restart fights it again")
	main._open_menu()
	await process_frame
	expect(main.sandbox_bar == null and Library.recording and not main.game.sandbox and main.hud.title_screen.visible
			and root.find_child(Sandbox.NAME, true, false) != null, "the menu goes back to the setup window")
	expect(not SaveGame.exists() and not FileAccess.file_exists(Library.path), "your files are untouched")


func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await process_frame
