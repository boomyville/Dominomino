extends "res://scripts/effects/effect.gd"
## Draw until you have this many dominoes in your hand (Scramble). The number of the effect is the hand size to reach; nothing is
## drawn when you already hold that many (the played domino has left your hand by now).


func text(_game, s: int) -> String:
	return "Draw until you have %d dominoes" % value(s)


func icon() -> String:
	return "draw"


func draws_or_picks() -> bool:
	return true


func act(game, user, _target, n: int) -> void:
	user.fetch_top(game, n - user.hand.size())


func apply(game, _domino, s: int) -> void:
	var target: int = mini(value(s), game.MAXH)
	while game.hand.size() < target and not game.stack.is_empty():
		if game.draw_one():
			game.announce_new_card()
		game.ui.refresh()
		await game.ui.pause(0.22)
	game.ui.fresh(-1)
