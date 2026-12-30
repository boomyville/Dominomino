extends "res://tests/harness.gd"
## The battle sandbox (battle_sandbox.gd): the fight is set up as asked, and nothing of the player's run is written. Run:
##   godot --headless -s tests/test_sandbox.gd

const Game = preload("res://scripts/game.gd")
const Sandbox = preload("res://scripts/battle_sandbox.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Library = preload("res://scripts/library.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const Settings = preload("res://scripts/settings.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DominoBench = preload("res://scripts/domino_bench.gd")
const DominoCreator = preload("res://scripts/domino_creator.gd")
const EnemyCreator = preload("res://scripts/enemy_creator.gd")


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
	await test_opening()
	await test_try_domino()
	await test_try_enemy()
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
	Sandbox.begin(g, s)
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
	main._on_restart_battle()
	await _until(func(): return main.game.busy == 0 and not main.game.ended)
	expect(main.game == old and main.game.foe.hp == main.game.foe.max_hp, "Restart is the battle's own restart")
	expect(main.game.in_battle and not main.game.ended and not main.sandbox_bar.shade.visible, "Restart fights it again")
	main._open_menu()
	await process_frame
	expect(main.sandbox_bar == null and Library.recording and not main.game.sandbox and main.hud.title_screen.visible
			and root.find_child(Sandbox.NAME, true, false) != null, "the menu goes back to the setup window")
	expect(not SaveGame.exists() and not FileAccess.file_exists(Library.path), "your files are untouched")


## The hand waits for the opening, as in a run; the setting skips the opening; a custom fight restarts.
func test_opening() -> void:
	var main: Node = current_scene
	var old_speed: String = Settings.anim_speed
	var old_skip := Settings.skip_battle_intro
	Settings.anim_speed = "medium"
	Settings.skip_battle_intro = false
	main.time_scale = 1.0
	var s := Sandbox.defaults()
	s.hare_level = 3
	s.enemy_hp = 90
	s.hp = 11
	main.start_sandbox(s)
	expect(main.intro and main.game.busy == 1 and not main.hud.tray.visible and main.hud._flying.is_empty(),
			"the hand is not on screen while the opening plays")
	expect(not main.sandbox_bar.bar.visible, "nor are the sandbox buttons")
	await _until(func(): return not main.intro and main.game.busy == 0, 3000)
	expect(main.hud.tray.visible, "then it is")
	main.game.finish("test")
	Settings.skip_battle_intro = true
	main._on_restart_battle()
	expect(not main.intro and not main.game.ended and main.game.foe.hp == 90 and main.game.foe.title == "Iron Hare"
			and main.game.pl.hp == 11, "a lost fight restarts as it began, with no opening when it is switched off")
	Settings.skip_battle_intro = old_skip
	Settings.anim_speed = old_speed


## "Try it" in the Domino creator: the unsaved domino is in the first hand; Back returns to the creator.
func test_try_domino() -> void:
	var main: Node = current_scene
	main._leave_sandbox()
	root.find_child(Sandbox.NAME, true, false).close()
	main.time_scale = 0.0
	var size := Dominoes.TY.size()
	var creator = DominoCreator.of(self)
	creator.open(null, "Strike")
	await process_frame
	creator.try_b.pressed.emit()
	await _until(func(): return main.game.sandbox and main.game.busy == 0)
	var mine := "Strike" + DominoBench.DRAFT
	expect(main.game.hand.filter(func(d): return d.data.title == mine).size() == 2, "two of the domino are in the first hand")
	expect(not creator.visible and main.sandbox_bar.back_buttons[0].text == "Back", "the creator waits behind the fight")
	main._on_restart_battle()
	expect(main.game.hand.any(func(d): return d.data.title == mine), "Restart keeps it")
	main._leave_sandbox()
	expect(creator.visible and creator.holder.visible and creator.name_e.text == "Strike", "Back returns to the creator")
	expect(Dominoes.TY.size() == size and root.find_child(Sandbox.NAME, true, false) == null,
			"the tried domino leaves the catalogue")
	creator.close()


func test_try_enemy() -> void:
	var main: Node = current_scene
	var creator = EnemyCreator.open_over(self)
	await process_frame
	creator.add_enemy(EnemyCreator.NEW_ENEMY)
	creator.list[creator.current].max_hp = 61
	creator.list[creator.current].hp = 61
	creator.try_it()
	await _until(func(): return main.game.sandbox and main.game.busy == 0)
	expect(main.game.foe.title == "New Enemy" and main.game.foe.hp == 61 and not creator.get_parent().visible,
			"the unsaved enemy is fought")
	main._leave_sandbox()
	expect(creator.get_parent().visible and creator.dirty and not Enemies.LIST.has(main.TRY_ENEMY),
			"and Back returns to the creator, nothing left behind")
	creator.close()
	creator.close()


func _until(done: Callable, frames: int = 600) -> void:
	for i in frames:
		if done.call():
			return
		await process_frame
