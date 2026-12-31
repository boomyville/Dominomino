extends "res://scripts/effects/effect.gd"
## Remove the enemy's shield: all of it, or (with a number) that much of it (Rapier Thrust, Piercing Strike).


func text(_game, s: int) -> String:
	return "Remove all of the enemy's shield" if mode == "N" else "Remove %d shield from the enemy" % value(s)


func caption(_game, s: int) -> String:
	return "" if mode == "N" else str(value(s))


func icon() -> String:
	return "break_shield"


func targets_enemy() -> bool:
	return true


func apply(game, _domino, s: int) -> void:
	CreatureCmd.break_shield(game, game.foe, false, -1 if mode == "N" else value(s))


func preview(game, _domino, s: int, sim: Dictionary) -> void:
	CreatureCmd.break_shield(game, sim.foe, true, -1 if mode == "N" else value(s))
