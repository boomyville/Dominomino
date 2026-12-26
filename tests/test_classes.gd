extends "res://tests/harness.gd"
## The two classes: their decks, weapons, what they can be offered, and the selection screen.

const Game = preload("res://scripts/game.gd")
const Characters = preload("res://scripts/characters.gd")
const Boons = preload("res://scripts/boons.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimFiles = preload("res://scripts/sim/sim_files.gd")
const CharacterSelect = preload("res://scripts/character_select.gd")


func _initialize() -> void:
	var g = Game.new()
	g.starter_gear = true
	g.starter_names = []
	g.start_size = 0
	for id in ["swordmaster", "ranger"]:
		g.character = id
		g.new_game(5, false)
		var hero = g.hero()
		expect(g.weapon != null and g.weapon.usable_by(id), "%s starts with a weapon it can use" % id)
		var names: Array = g.collection.map(func(d): return d.data.title)
		expect(names.size() == 12 and names.has("Shoot") == (id == "ranger") and names.has("Strike") == (id == "swordmaster"), "%s deck %s" % [id, names])
		var wrong := []
		for i in 300:
			var d = g.new_domino()
			for c in d.data.categories:
				if c in DominoSchema.CLASS_CATEGORIES + DominoSchema.GEAR_CATEGORIES and not Dominoes.in_category(hero.categories, c):
					wrong.append(d.data.title)
		expect(wrong.is_empty(), "%s is only offered its own class's dominoes %s" % [id, wrong])
		var weapon_boon := false
		for i in 40:
			for b in Boons.pick(g.rng, 3, g):
				weapon_boon = weapon_boon or b.slot.k == "equip"
		expect(weapon_boon == (id == "swordmaster"), "%s: weapon boons only when there is a weapon to find" % id)
	expect(Characters.hero("fighter").id == "swordmaster", "an old save is a swordmaster")
	expect(Relics.roll_weapons([], 9, g.rng, "bow").is_empty(), "no bow to find besides the starting one")

	# artifacts and weapons: the same categories as dominoes say who can find them
	for r in Relics.build() + Relics.build_weapons():
		expect(r.categories.all(func(c): return c in DominoSchema.CATEGORIES), "%s has known categories %s" % [r.title, r.categories])
		if r.weapon:
			expect(r.wtype in DominoSchema.GEAR_CATEGORIES and r.categories.has(r.wtype), "%s is locked to its weapon type" % r.title)
			expect(r.usable_by("swordmaster") == (r.wtype == "sword") and r.usable_by("ranger") == (r.wtype == "bow"), "%s is for the right class" % r.title)
	var locked = Relics.make({"n": "Test Quiver", "r": "c", "categories": ["ranger"], "text": ""})
	expect(locked.usable_by("ranger") and not locked.usable_by("swordmaster"), "a class artifact is for that class only")
	var anyone = Relics.make({"n": "Test Coin", "r": "c", "text": ""})
	expect(anyone.usable_by("ranger") and anyone.usable_by("swordmaster"), "no categories: everyone")

	# the simulator plays the class it is given
	var wins := 0
	for seed_value in [11, 12, 13]:
		var run = SimRun.new()
		run.character = "ranger"
		var res: Dictionary = await run.play_gauntlet(["battle", "shop", "battle", "event", "battle"], seed_value)
		expect(res.character == "ranger" and run.weapon.wtype == "bow" and res.battles.size() > 0 and not res.aborted, "a ranger gauntlet, seed %d: %d battles, %d cleared" % [seed_value, res.battles.size(), res.nodes_cleared])
		wins += res.nodes_cleared
		var again = SimRun.new()
		var saved: Dictionary = JSON.parse_string(JSON.stringify(SimFiles.run_to_dict(res)))
		var back: Dictionary = await again.replay(saved)
		expect(back.nodes_cleared == res.nodes_cleared and again.character == "ranger", "the saved ranger run replays the same")
		run.release()
		again.release()

	expect(wins > 0, "the simulated ranger can win: it places ? dominoes next to numbers (%d nodes)" % wins)

	var screen = CharacterSelect.new()
	root.add_child(screen)
	await process_frame
	screen.open()
	await process_frame
	expect(screen.size == screen.get_viewport_rect().size and screen.bg.size == screen.size, "the screen covers the whole window %s" % screen.size)
	screen.highlight("ranger")
	expect(screen.heading.text == "Ranger" and screen.outlines.ranger.visible and not screen.outlines.swordmaster.visible, "hovering names and outlines the class")
	var picked := []
	screen.chosen.connect(func(id): picked.append(id))
	screen.cards.ranger.pressed.emit()
	expect(picked == ["ranger"] and not screen.visible, "a click picks it")
	finish()
