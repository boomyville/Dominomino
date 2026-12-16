extends "res://scripts/effects/effect.gd"
## Discard dominoes from your hand, you choose which (one screen: tick exactly that many, or all of them when the hand is small).
const Options = preload("res://scripts/options.gd")


func text(_game, s: int) -> String:
	return "Discard %d of your choice" % value(s)


func apply(game, _domino, s: int) -> void:
	var shown: Array = game.hand.duplicate()
	var n := mini(value(s), shown.size())
	if n <= 0:
		return
	if n == shown.size():                    # nothing to choose: the whole hand goes
		_discard_chosen(game, shown)
		return
	var picks: Array = await Options.many(game.ui, "Discard a domino" if n == 1 else "Discard dominoes", "Choose a domino from your hand to discard." if n == 1 else "Choose %d dominoes from your hand to discard, then press Discard." % n, shown, n, n, "", "Discard")
	_discard_chosen(game, Options.items_at(shown, picks))


func output_phrase() -> String:
	return "for each domino discarded"
