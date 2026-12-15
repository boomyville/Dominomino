extends "res://scripts/effects/effect.gd"
## Gain extra shield, but only if this was the first domino you played this turn.


func icon() -> String:
	return "shield"


func text(_game, s: int) -> String:
	return "Gain %d additional shield if it is the first domino you play this turn" % value(s)


func apply(game, domino, s: int) -> void:
	if domino.played_first:
		CreatureCmd.gain_shield(game, game.pl, value(s))
