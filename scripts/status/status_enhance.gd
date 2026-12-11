extends "res://scripts/status/status.gd"
## Enhance: the next domino you play has every number of its effects raised by the Enhance (damage, shield, max
## shield, Fury, draw ...; not its drawbacks, see Effect.enhanced()). Playing a domino uses all of it up: the amount
## is put in the play's ctx here and Game.run_fx hands it to the effects.


func _init() -> void:
	id = "enhance"


func on_domino_played(game, ctx: Dictionary) -> void:
	if value <= 0 or game == null or owner != game.pl:
		return
	ctx["enhance"] = value
	game.say("p", "Enhance %d is used up: every number of this domino is %d higher." % [value, value])
	value = 0


func text() -> String:
	return "Enhance +%d" % value if value > 0 else ""


func icon_id() -> String:
	return "uptick"


func label() -> String:
	return "Enhance"


func number() -> String:
	return "+%d" % value
