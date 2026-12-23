extends "res://tests/harness.gd"
## Bloodthirsty (comes back from the discard pile when you apply Vulnerable) and the outline of a tapped square.
##   godot --headless -s tests/test_bloodthirsty.gd

const Dominoes = preload("res://scripts/dominoes.gd")
const Domino = preload("res://scripts/domino.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")


func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var g = main.game
	g.start_battle()
	await create_timer(2.0).timeout
	expect(Dominoes.has_name("Bloodthirsty"), "the domino is in the list")
	var d = Domino.new(g.data[Dominoes.index_of("Bloodthirsty")])
	g.discard.append(d)
	StatusEffect.give(g, "vulnerableS", 1)
	expect(g.discard.has(d), "Vulnerable on yourself does not bring it back")
	StatusEffect.give(g, "impE", 1)
	expect(g.discard.has(d), "another status does not bring it back")
	StatusEffect.give(g, "vulnerableE", 1)
	expect(g.hand.has(d) and not g.discard.has(d), "Vulnerable on the enemy brings it to the hand")
	var copy = d.data.effects[1]
	copy.apply(g, d, 0)
	expect(g.discard.size() > 0 and g.discard.back().data.title == "Bloodthirsty", "a copy goes to the discard pile")

	main.sel = -1
	main.picked_cell = Vector2(3, 3)
	await create_timer(0.2).timeout
	expect(main.cell_outline.visible, "a picked square is outlined")
	main.sel = 0
	await create_timer(0.2).timeout
	expect(not main.cell_outline.visible, "selecting a domino takes the outline off")
	finish()
