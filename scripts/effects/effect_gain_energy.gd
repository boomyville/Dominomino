extends "res://scripts/effects/effect.gd"
## Gain energy this turn (Beginner's Luck).


func text(_game, s: int) -> String:
	return "Gain %d energy" % value(s)


func icon() -> String:
	return "energy"


func act(_game, _user, _target, _n: int) -> void:
	pass          # an enemy plans its whole turn at once: the energy is counted then (Foe.plan)


func apply(game, _domino, s: int) -> void:
	game.gain_energy(value(s))
