extends "res://scripts/effects/effect.gd"
## Messes with your dominoes: "discH" discards one at random, "mill" swaps the top of your stack for Garbage, "junk"
## shuffles 3 Garbage in. They do nothing when the target is not you.


func act(game, user, target, _n: int) -> void:
	if target != game.pl:
		return
	match kind:
		"discH":
			if game.discard_random_from_hand():
				game.ui.float_text("p", "Domino discarded")
				game.say("c", "%s makes Player discard a domino at random." % user.title)
		"mill":
			if game.stack.size() > 0:
				game.discard.append(game.stack.pop_back())
			game.stack.append(game.garbage())
			game.ui.float_text("p", "Garbage on your stack")
			game.say("c", "%s puts Garbage on Player's stack." % user.title)
		"junk":
			for i in 3:
				game.stack.append(game.garbage())
			game.rshuffle(game.stack)
			game.ui.float_text("p", "3 Garbage shuffled in")
			game.say("c", "%s shuffles 3 Garbage into Player's stack." % user.title)
