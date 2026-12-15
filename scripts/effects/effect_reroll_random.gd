extends "res://scripts/effects/effect.gd"
## Reroll the pips of one random domino in your hand.


func icon() -> String:
	return "rerollP"


func text(_game, _s: int) -> String:
	return "Reroll a random domino in your hand"


func apply(game, _domino, _s: int) -> void:
	if game.hand.size() > 0:
		game.reroll_card(game.rng.randi() % game.hand.size())
