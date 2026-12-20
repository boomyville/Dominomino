extends "res://scripts/effects/effect.gd"
## Shuffle your hand into your draw pile (Reset, Mulligan). "w": "hand+discard" shuffles your discard pile in as well. It produces the
## number of dominoes your HAND held, so "draw as many" is a draw chained to it with "from".


func text(_game, _s: int) -> String:
	return "Shuffle your hand and discard pile into your draw pile" if scope() == "hand+discard" else "Shuffle your hand into your draw pile"


func scope() -> String:
	return link_where if link_where == "hand+discard" else "hand"


func icon() -> String:
	return "reroll_all"


func output_now(game, _domino, _sim = null) -> int:
	return game.hand.size() if game != null and game.in_battle else -1


func output_phrase() -> String:
	return "for each domino shuffled away"


func apply(game, _domino, _s: int) -> void:
	var n: int = game.hand.size()
	var moved: Array = game.hand.duplicate()
	if scope() == "hand+discard":
		moved.append_array(game.discard)
	game.shuffle_into_stack(moved)
	produce(game, n)
	game.ui.refresh()
	await game.ui.pause(0.25)
