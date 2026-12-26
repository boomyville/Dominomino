extends "res://scripts/effects/effect.gd"
## Gain shield.


func text(_game, s: int) -> String:
	return "Gain %d shield" % value(s)


func apply(game, _domino, s: int) -> void:
	act(game, game.pl, game.foe, value(s))


func act(game, user, _target, n: int) -> void:
	CreatureCmd.gain_shield(game, user, n)
