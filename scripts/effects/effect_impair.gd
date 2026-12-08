extends "res://scripts/effects/effect.gd"
## Apply Impair, which is negative Fury. "impS" puts it on yourself (you deal less damage), "impE" on the enemy (its attacks hit for less).


func _on_enemy() -> bool:
	return kind == "impE"


func text(_game, s: int) -> String:
	return "Apply %d Impair to %s" % [value(s), "the enemy" if _on_enemy() else "yourself"]


func targets_enemy() -> bool:
	return _on_enemy()


func apply(game, _domino, s: int) -> void:
	PowerCmd.apply(game, game.foe if _on_enemy() else game.pl, "fury", -value(s))
