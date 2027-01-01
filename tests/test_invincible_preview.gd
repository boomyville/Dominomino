extends "res://tests/harness.gd"
## The enemy's planned damage takes Invincibility into account.

const Game = preload("res://scripts/game.gd")


func _initialize() -> void:
	var g := Game.new()
	g.start_battle()
	g.foe.intent = [{"k": "atk", "v": 8}, {"k": "atk", "v": 6}]
	g.pl.shield = 0
	var open_loss: int = g.preview_intents().loss
	g.pl.add("invincibility", 1)
	var plan := g.preview_intents()
	expect(plan.loss > 0 and plan.loss < open_loss, "one Invincibility stops the first hit (%d of %d)" % [plan.loss, open_loss])
	expect(g.pl.value("invincibility") == 1, "the preview does not use it up")
	g.pl.add("invincibility", 1)
	expect(g.preview_intents().loss == 0, "two stop both hits")
	finish()
