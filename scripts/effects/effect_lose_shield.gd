extends "res://scripts/effects/effect.gd"
## You lose all of your shield.


func icon() -> String:
	return "shield"


func text(_game, _s: int) -> String:
	return "Lose all of your shield"


func apply(game, _domino, _s: int) -> void:
	CreatureCmd.break_shield(game, game.pl)


func preview(game, _domino, _s: int, sim: Dictionary) -> void:
	CreatureCmd.break_shield(game, sim.pl, true)
