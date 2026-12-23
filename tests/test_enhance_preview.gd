extends "res://tests/harness.gd"
## Enhance shows before the domino is played: hand numbers, damage preview, hit counts and card text.
##   godot --headless -s tests/test_enhance_preview.gd

const Dominoes = preload("res://scripts/dominoes.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Effect = preload("res://scripts/effects/effect.gd")
const MultiHit = preload("res://scripts/effects/effect_multi_hit.gd")
const Tutor = preload("res://scripts/effects/effect_tutor.gd")


func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var g = main.game
	g.start_battle()
	await create_timer(3.0).timeout
	g.hand[0] = g.make_domino(Dominoes.index_of("Slash"))
	g.foe.shield = 0
	g._cache.clear()
	var hp: int = g.preview_player_attack(0).hp
	var num: String = g.caps(0)[0].num
	g.pl.add("enhance", 2)
	expect(g.preview_player_attack(0).hp == hp + 2, "the damage preview counts Enhance")
	var chip: Dictionary = g.caps(0)[0]
	expect(int(chip.num) == int(num) + 2 and chip.get("up", false), "the hand number is raised and marked: %s" % str(chip))
	var rt := RichTextLabel.new()
	root.add_child(rt)
	DominoText.setup(rt)
	DominoText.fill(rt, g, g.hand[0], 0, false, true)
	expect(rt.get_parsed_text().contains(str(int(num) + 2)), "the card text is raised: %s" % rt.get_parsed_text())
	expect(Effect.enhance == 0, "nothing stays enhanced")

	var m = MultiHit.new()
	m.setup({"k": "dmg", "m": "K", "b": 3, "t": 3})
	var t = Tutor.new()
	t.setup({"k": "tutor", "n": 1})
	Effect.enhance = 2
	expect(m.value(0) == 5 and m.hits == 5, "3 x 3 becomes 5 x 5")
	expect(t.count == 3, "counts are raised too")
	Effect.enhance = 0
	expect(m.hits == 3 and t.count == 1, "and back to normal")
	finish()
