extends "res://scripts/effects/effect.gd"
## Discard your whole hand.


func icon() -> String:
	return "discard"


func text(_game, _s: int) -> String:
	return "Discard your hand"


func apply(game, _domino, _s: int) -> void:
	note_discarded(game, game.hand.size())
	while game.hand.size() > 0:
		game.discard_hand_card(0)
