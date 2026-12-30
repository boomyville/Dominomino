extends "res://tests/harness.gd"
## The Artifact creator (relic_creator.gd): edits, checks, saving a copy of the file, and "Try it". Run:
##   godot --headless -s tests/test_relic_creator.gd

const RelicCreator = preload("res://scripts/relic_creator.gd")
const RelicSchema = preload("res://scripts/relics/relic_schema.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Sandbox = preload("res://scripts/battle_sandbox.gd")
const Library = preload("res://scripts/library.gd")
const SaveGame = preload("res://scripts/save_game.gd")

const TEMP := "user://test_relics.json"


func _initialize() -> void:
	Sandbox.path = "user://test_relic_sandbox.json"
	SaveGame.path = "user://test_relic_save.dat"
	Library.path = "user://test_relic_library.dat"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Sandbox.path))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	main.time_scale = 0.0
	await test_edit()
	await test_save()
	await test_try(main)
	finish()


func test_edit() -> void:
	var file := RelicSchema.load_file()
	var f := FileAccess.open(TEMP, FileAccess.WRITE)
	f.store_string(RelicSchema.to_text(file))
	f.close()
	expect(RelicSchema.load_file(TEMP) == file, "writing the file and reading it again changes nothing")
	var c = RelicCreator.open_over(self)
	await process_frame
	c.load_from(TEMP)
	expect(c.current == 0 and c.problems().is_empty(), "the file opens with nothing wrong: %s" % str(c.problems()))
	for kind in ["artifacts", "weapons"]:
		c.show_kind(kind)
		for i in c.file[kind].size():
			c.select(i)
	expect(not c.dirty and RelicSchema.to_text(c.file) == RelicSchema.to_text(file), "looking at every one changes nothing")
	c.show_kind("artifacts")
	c.add_new()
	for condition in ["n:hand:ge:3", "n:pips:ge:2:9", "s:e:lt:2:burn", "pip", ""]:
		c._set_value("condition", condition, "")
		if condition == "pip":
			c._set_value("pip", 4)
		c._build_form()
	c._set_value("counter", {"mode": "down", "start": 2})
	c._set_value("also", {"action": "fury", "amount": 1})
	c._build_form()
	expect(c.dirty and RelicSchema.errors(c.row(), false).is_empty(), "a new artifact with every part is good")
	c._set_value("when", "passive")
	expect(not RelicSchema.errors(c.row(), false).is_empty(), "a passive cannot gain shield")
	c.save()
	expect(c.dirty and c.status.text.begins_with("Not saved"), "a file with a mistake is not saved")
	c.close()
	c.close()
	await process_frame


func test_save() -> void:
	var c = RelicCreator.open_over(self)
	await process_frame
	c.load_from(TEMP)
	var count: int = c.file.weapons.size()
	c.show_kind("weapons")
	c.add_new()
	c.add_new()
	expect(c.file.weapons[count].name == "New Weapon" and c.file.weapons[count + 1].name == "New Weapon 2", "new ones go at the end")
	c.delete_current()
	c.save()
	expect(not c.dirty and RelicSchema.load_file(TEMP).weapons.size() == count + 1, "Save writes the file")
	var starter: String = load("res://scripts/characters.gd").hero("swordmaster").weapon
	for i in c.file.weapons.size():
		if load("res://scripts/icons.gd").slug(c.file.weapons[i].name) == starter:
			c.select(i)
	var before: int = c.file.weapons.size()
	c.delete_current()
	expect(c.file.weapons.size() == before, "a class's starting weapon cannot be deleted")
	c._set_value("name", "Something Else")
	expect(not c.problems().is_empty(), "nor renamed")
	c.close()
	c.close()
	await process_frame


func test_try(main: Node) -> void:
	var c = RelicCreator.open_over(self)
	await process_frame
	var artifacts := Relics.TABLE.size()
	c.add_new()
	c._set_value("amount", 17)
	c.try_it()
	await _until(func(): return main.game.sandbox and main.game.busy == 0)
	expect(main.game.relic_ids().has("new_artifact") and main.game.pl.shield >= 17, "the unsaved artifact is worn and works")
	expect(not c.get_parent().visible, "the creator waits behind the fight")
	main._leave_sandbox()
	expect(c.get_parent().visible and c.row().amount == 17 and Relics.TABLE.size() == artifacts and Relics.by_id("new_artifact") == null,
			"Back returns to the creator, and the artifact is gone from the game")
	c.show_kind("weapons")
	c.add_new()
	c.try_it()
	await _until(func(): return main.game.sandbox and main.game.busy == 0)
	expect(main.game.weapon != null and main.game.weapon.id == "new_weapon", "an unsaved weapon is equipped")
	main._leave_sandbox()
	expect(Relics.by_id("new_weapon") == null and not SaveGame.exists(), "and nothing is left behind")
	c.close()
	c.close()


func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await process_frame
