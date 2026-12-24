extends "res://tests/harness.gd"
## Multi Faceted: playable only with every pip from 1 (level 0: from 0) to 6 in hand.
##   godot --headless -s tests/test_multi_faceted.gd

const Dominoes = preload("res://scripts/dominoes.gd")
const Domino = preload("res://scripts/domino.gd")


func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var g = main.game
	g.start_battle()
	await create_timer(2.0).timeout
	var data = g.data[Dominoes.index_of("Multifaceted Strike")]
	var d = Domino.new(data)
	var rest := [Domino.new(data, 2, 3), Domino.new(data, 4, 4)]
	g.hand.clear()
	g.hand.append_array([d] + rest)
	var normal = data.at_level(1).condition
	var down = data.at_level(0).condition
	expect(not normal.met(g, 0), "5 is missing: not met")
	g.hand.append(Domino.new(data, 5, 5))
	expect(normal.met(g, 0), "1 to 6 in hand: met")
	expect(not down.met(g, 0), "level 0 also needs a blank")
	g.hand.append(Domino.new(data, 0, 0))
	expect(down.met(g, 0), "0 to 6 in hand: met")
	expect(data.max_level() == 3, "uncommon goes to level 3")
	print(normal.text, " / ", down.text)
	finish()
