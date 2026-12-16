extends "res://scripts/effects/effect.gd"
## Discard your whole hand.


func icon() -> String:
	return "discard"


func text(_game, _s: int) -> String:
	return "Discard your hand"


func apply(game, _domino, _s: int) -> void:
	produce(game, game.hand.size())
	while game.hand.size() > 0:
		game.discard_hand_card(0)


func output_now(game, domino, _sim = null) -> int:
	return game.hand.size() - (1 if game.hand.has(domino) else 0)


func output_phrase() -> String:
	return "for each domino discarded"
