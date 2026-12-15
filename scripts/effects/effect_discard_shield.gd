extends "res://scripts/effects/effect.gd"
## Discard up to N dominoes of your choice (N is "hits" in the row), and gain shield for each one you discard.
## The number of the effect is the shield per domino. The player can stop at any time ("Done").


func icon() -> String:
	return "shield"


func text(_game, s: int) -> String:
	return "Discard up to %d dominoes. Gain %d shield for each domino discarded" % [hits, value(s)]


func apply(game, _domino, s: int) -> void:
	var done := 0
	for i in hits:
		if game.hand.size() == 0:
			break
		var c: int = await game.ui.pick("Discard a domino", "Choose a domino to discard for %d shield (%d of up to %d)." % [value(s), i + 1, hits],
				game.hand.duplicate(), "Done")
		if c < 0:
			break
		game.discard_hand_card(c)
		done += 1
	_reward(game, done, value(s))


func _reward(game, done: int, per: int) -> void:
	if done > 0:
		CreatureCmd.gain_shield(game, game.pl, done * per)
