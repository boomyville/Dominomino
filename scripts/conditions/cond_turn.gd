extends "res://scripts/conditions/condition.gd"
## The turn of the battle. "turn1": only on the first turn. "turn2": not on the first turn.

var first := true


func configure(rule_id: String) -> void:
	id = rule_id
	first = rule_id == "turn1"
	text = "it is the first turn of the battle" if first else "it is not the first turn of the battle"


func met(game, _i: int) -> bool:
	return (game.history.turn == 1) if first else (game.history.turn > 1)
