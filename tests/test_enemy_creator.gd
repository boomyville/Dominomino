extends "res://tests/harness.gd"

const Enemies = preload("res://scripts/enemies.gd")
const SpriteDefs = preload("res://scripts/anim/sprite_defs.gd")


func _initialize() -> void:
	var tmp := "user://test_creator.json"
	var real: Dictionary = Enemies.LIST.duplicate(true)
	Enemies.save(real, tmp)
	var c = preload("res://scripts/enemy_creator.gd").open_over(self)
	c.path = tmp
	await process_frame
	await process_frame
	c.list = Enemies.load_file(tmp)
	c.select(c.list.keys()[0])
	expect(c.names.get_child_count() == real.size() and c.pose_o.item_count == SpriteDefs.POSES.size(), "lists enemies and poses")
	expect(not c.dirty and c.list == real, "looking changes nothing")
	c.add_enemy(c.NEW_ENEMY)
	c._set_value("name", "Test Goblin")
	c._set_value("hp", 25)
	c._set_value("primary", "")
	c.save()
	var back: Dictionary = Enemies.load_file(tmp)
	expect(back.has("test_goblin") and back.test_goblin.hp == 25 and c.current == "test_goblin", "a new enemy is saved under its name")
	expect(back[real.keys()[0]] == real[real.keys()[0]], "the others are as they were")
	expect(c.warn_l.text == "No warnings.", c.warn_l.text)
	c.add_enemy(c.list.test_goblin)
	expect(c.list.size() == real.size() + 2, "copy")
	c.delete_enemy()
	expect(c.list.size() == real.size() + 1, "delete")
	for art in SpriteDefs.enemy_art_names():
		c._set_value("sprite", art)
		expect(c.preview.actor.sprite.frame_texture("idle", 0.0) != null, "sprite %s shows" % art)
	c._set_value("sprite", "missing.png")
	expect("missing.png" in c.warn_l.text, "a missing sprite is warned about")
	expect(Enemies.LIST == real, "a file elsewhere does not change the game's enemies")
	c._set_value("sprite", "")
	# --- the difficulty button (one fight with each deck)
	var Rating = preload("res://scripts/sim/enemy_rating.gd")
	c.seeds = 1
	c.rate()
	expect(c.runner.running, "rating runs")
	await c.runner.finished
	var rated: Dictionary = c.list[c.current]
	expect(c.runner.fights.size() == 4 and rated.has("rating"), "a fight with each deck %s" % [c.runner.fights])
	expect(c.runner.records.size() == 4, "four runs")
	expect(rated.rating.score >= 0 and rated.rating.score <= 100 and rated.rating.by_deck.size() == 4, str(rated.rating))
	expect(not Enemies.LIST.has(Rating.ID), "the enemy under test is not left in the game")
	c.save()
	expect(Enemies.load_file(tmp)[c.current].rating.score == rated.rating.score, "the rating is saved")
	c._set_value("name", "Renamed")
	expect(not Rating.is_old(c.list[c.current]), "a new name keeps the rating")
	c._set_value("hp", 33)
	expect(Rating.is_old(c.list[c.current]) and "OLD" in c.rating_l.text, "new HP makes it old")
	# a simulated fight starts an injured enemy injured
	var run = preload("res://scripts/sim/sim_run.gd").new()
	var hurt: String = real.keys()[0]
	run.own_foe = hurt
	run.prepare(["battle"], 3, null)
	run.start_battle()
	expect(run.foe.hp < run.foe.max_hp, "%d of %d" % [run.foe.hp, run.foe.max_hp])
	run.release()

	c.close()
	expect(is_instance_valid(c) and not c.is_queued_for_deletion(), "unsaved: the first Close only warns")
	c.close()
	DirAccess.remove_absolute(tmp)
	finish()
