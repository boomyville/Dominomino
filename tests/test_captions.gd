extends "res://tests/harness.gd"
## The number under a hand domino must match what playing it does. Run:
##   godot --headless -s tests/test_captions.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")


func setup(name: String, level: int) -> Array:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 1000
	g.foe.max_hp = 1000
	g.foe.intent = []
	g.foe.shield = 0
	g.in_battle = true
	g.stack = []
	g.discard = []
	var d = g.make_domino(Dominoes.index_of(name))
	d.set_level(level)
	g.hand = [d]
	return [g, d]


func caption(g, d, i: int) -> String:
	return d.data.effects[i].shown_caption(g, d)


## Play it the way the game does (out of the hand first) and return the HP the enemy lost.
func play(g, d) -> int:
	var hp: int = g.foe.hp
	g.hand.erase(d)
	await g.run_fx(d)
	return hp - g.foe.hp


func _initialize() -> void:
	# Chop Chop: doubled without a shield
	var s := setup("Chop Chop", 1)
	expect(caption(s[0], s[1], 0) == "6x2", "Chop Chop, no shield: %s" % caption(s[0], s[1], 0))
	expect(await play(s[0], s[1]) == 12, "and it deals 12")
	s = setup("Chop Chop", 1)
	s[0].foe.shield = 2
	expect(caption(s[0], s[1], 0) == "3+6", "Chop Chop, shield breaks on the first hit: %s" % caption(s[0], s[1], 0))
	s = setup("Chop Chop", 1)
	s[0].foe.shield = 100
	expect(caption(s[0], s[1], 0) == "3x2", "Chop Chop, shield holds: %s" % caption(s[0], s[1], 0))

	# effects earlier on the same domino count
	s = setup("Shining Blade", 2)
	expect(caption(s[0], s[1], 1) == "8x5", "Shining Blade: its own Fury is counted: %s" % caption(s[0], s[1], 1))
	expect(s[0].pl.value("fury") == 0, "and showing the number gives no Fury")
	expect(await play(s[0], s[1]) == 40, "and it deals 40")
	s = setup("Razor Edge", 4)
	expect(caption(s[0], s[1], 1) == "15", "Razor Edge: its own Fury is counted: %s" % caption(s[0], s[1], 1))
	expect(await play(s[0], s[1]) == 15, "and it deals 15")
	s = setup("Barge", 4)
	s[0].pl.shield = 6
	expect(caption(s[0], s[1], 1) == "9", "Barge: its own Vulnerable is counted: %s" % caption(s[0], s[1], 1))
	expect(await play(s[0], s[1]) == 9, "and it deals 9")

	# Cutting Edge: Fury is in the number (an empty stack gives the "otherwise" damage)
	s = setup("Cutting Edge", 0)
	s[0].pl.add("fury", 4)
	expect(caption(s[0], s[1], 0) == "17", "Cutting Edge with 4 Fury: %s" % caption(s[0], s[1], 0))
	expect(await play(s[0], s[1]) == 10, "and drawing nothing deals 6 + 4")

	# Landslide: it does not count itself as discarded
	s = setup("Landslide", 0)
	expect(s[1].data.effects[0].output_now(s[0], s[1]) == 0, "Landslide alone in hand discards nothing")
	expect(s[0].preview_player_attack(0).hp == 0, "so the preview shows no damage")
	expect(await play(s[0], s[1]) == 0, "and it deals none")
	finish()
