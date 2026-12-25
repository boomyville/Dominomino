extends "res://tests/harness.gd"
## The two classes: their decks, weapons, what they can be offered, and the selection screen.

const Game = preload("res://scripts/game.gd")
const Characters = preload("res://scripts/characters.gd")
const Boons = preload("res://scripts/boons.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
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
		expect(g.weapon != null and g.weapon.wtype == hero.wtype, "%s starts with a %s" % [id, hero.wtype])
		var names: Array = g.collection.map(func(d): return d.data.title)
		expect(names.size() == 12 and names.has("Shoot") == (id == "ranger") and names.has("Strike") == (id == "swordmaster"), "%s deck %s" % [id, names])
		var wrong := []
		for i in 300:
			var d = g.new_domino()
			for c in d.data.categories:
				if c in ["melee", "blade", "aggressive", "archer"] and not hero.categories.has(c):
					wrong.append(d.data.title)
		expect(wrong.is_empty(), "%s is only offered its own class's dominoes %s" % [id, wrong])
		var weapon_boon := false
		for i in 40:
			for b in Boons.pick(g.rng, 3, g):
				weapon_boon = weapon_boon or b.slot.k == "equip"
		expect(weapon_boon == (id == "swordmaster"), "%s: weapon boons only when there is a weapon to find" % id)
	expect(Characters.hero("fighter").id == "swordmaster", "an old save is a swordmaster")
	expect(Relics.roll_weapons([], 9, g.rng, "bow").is_empty(), "no bow to find besides the starting one")

	var screen = CharacterSelect.new()
	root.add_child(screen)
	await process_frame
	screen.open()
	screen.highlight("ranger")
	expect(screen.heading.text == "Ranger" and screen.outlines.ranger.visible and not screen.outlines.swordmaster.visible, "hovering names and outlines the class")
	var picked := []
	screen.chosen.connect(func(id): picked.append(id))
	screen.cards.ranger.pressed.emit()
	expect(picked == ["ranger"] and not screen.visible, "a click picks it")
	finish()
