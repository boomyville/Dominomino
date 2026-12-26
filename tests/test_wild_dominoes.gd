extends "res://tests/harness.gd"
## Lash Out, Bulwark, Final Cut and Thorn Armour.

const Game = preload("res://scripts/game.gd")


func _init() -> void:
	super._init()
	var g = Game.new()
	g.new_game(1)
	g.start_battle()

	# Lash Out: N x Fury, and the Fury itself on top like any attack
	var want := [3, 6, 9, 12, 18]
	for level in 5:
		var d = g.make_named("Lash Out")
		d.set_level(level)
		g.foe.hp = 500
		g.foe.max_hp = 500
		g.foe.shield = 0
		g.pl.add("fury", 3 - g.pl.value("fury"))
		await g.run_fx(d)
		expect(500 - g.foe.hp == want[level], "Lash Out L%d with 3 Fury deals %d (%d)" % [level, want[level], 500 - g.foe.hp])
		print(d.data.effects[0].text(g, 0))

	var b = g.make_named("Bulwark")
	expect(b.data.effects.size() == 2 and b.pips_text() == "?|6", "Bulwark gives shield and Fortitude")
	b.set_level(0)
	expect(b.data.effects.size() == 1, "no Fortitude when downgraded")
	var f = g.make_named("Final Cut")
	expect(f.data.effects[1].kind == "endturn" and f.pips_text() == "?|1", "Final Cut ends the turn")
	var t = g.make_named("Thorn Armour")
	g.pl.shield = 0
	await g.run_fx(t)
	expect(g.pl.shield >= 6 and g.pl.value("thorns") == 2, "Thorn Armour: %d shield, %d thorns" % [g.pl.shield, g.pl.value("thorns")])
	finish()
