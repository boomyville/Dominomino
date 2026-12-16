extends "res://scripts/effects/effect.gd"
## Discard dominoes of your choice, up to "hits" of them (99 = as many as you like). One screen: tick some, then Discard (or
## Discard none). It gives nothing by itself: chain an effect to it ("from": its index) for the reward.

const Options = preload("res://scripts/options.gd")


func icon() -> String:
	return "discard"


func _any() -> bool:
	return hits >= 99


func text(_game, _s: int) -> String:
	return "Discard any number of dominoes from your hand" if _any() else "Discard up to %d dominoes" % hits


func apply(game, _domino, _s: int) -> void:
	var shown: Array = game.hand.duplicate()
	if shown.is_empty():
		return
	var most: int = shown.size() if _any() else mini(hits, shown.size())
	var body := "Choose any number of dominoes to discard, then press Discard." if _any() else "Choose up to %d dominoes to discard, then press Discard." % hits
	var picks: Array = await Options.many(game.ui, "Discard dominoes", body, shown, 0, most, "", "Discard", "Discard none")
	_discard_chosen(game, Options.items_at(shown, picks))


func output_phrase() -> String:
	return "for each domino discarded"
