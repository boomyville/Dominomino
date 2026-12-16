extends "res://scripts/effects/effect.gd"
## Discard random dominoes from your hand.


func text(_game, s: int) -> String:
	return "Discard %d at random" % value(s)


func apply(game, _domino, s: int) -> void:
	var done := 0
	for i in value(s):
		if game.discard_random_from_hand():
			done += 1
	produce(game, done)


func output_phrase() -> String:
	return "for each domino discarded"
