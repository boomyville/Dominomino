extends "res://scripts/effects/effect.gd"
## Gain a status yourself. The row's kind is the status (and its icon): "fury" (more damage on your attacks, it ticks
## down after each attack), "power" (more damage for the rest of the battle) or "boost" (more damage on your next attack only).


func text(_game, s: int) -> String:
	return "Gain %d %s" % [value(s), kind.capitalize()]


func apply(game, _domino, s: int) -> void:
	PowerCmd.apply(game, game.pl, kind, value(s))


func preview(_game, _domino, s: int, sim: Dictionary) -> void:
	PowerCmd.apply(null, sim.pl, kind, value(s), true)
