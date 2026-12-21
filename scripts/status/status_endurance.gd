extends "res://scripts/status/status.gd"
## Endurance: each charge saves you once from being defeated. When your HP hits 0 it uses up 1 charge to leave you at 1 HP;
## when your lives run out it uses up 1 charge to give you 1 life. If both have run out it takes 2 charges and fixes both
## (with only 1 it does nothing, so a charge is never wasted on a run that is lost anyway). It does not wear off.
## Game._death_reason runs the on_death hook of every model; Endurance goes before the artifacts that also save you
## (the Jade Pendant), so the cheaper one is used first. Given by the Phoenix Feather.


func _init() -> void:
	id = "endurance"
	priority = -10


func on_death(game, _ctx: Dictionary) -> void:
	if value <= 0 or game == null or owner != game.pl:
		return
	var no_hp: bool = game.pl.hp <= 0
	var no_lives: bool = game.lives <= 0
	var need := (1 if no_hp else 0) + (1 if no_lives else 0)
	if need == 0 or value < need:
		return
	value -= need
	game.say("p", "Endurance: you refuse to fall (%d left)." % value)
	if no_hp:
		game.pl.hp = 1
		game.ui.float_text("p", "Endurance: 1 HP")
	if no_lives:
		game.gain_life(1)


func text() -> String:
	return "Endurance %d" % value if value > 0 else ""


func icon_id() -> String:
	return "life"


func label() -> String:
	return "Endurance"


func number() -> String:
	return str(value)
