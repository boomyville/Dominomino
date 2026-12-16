extends "res://scripts/effects/effect.gd"
## Discard up to N dominoes of your choice (N is "hits" in the row), and gain shield for each one you discard.
## The number of the effect is the shield per domino. One screen: tick up to N, then Discard (or Discard none).
const Options = preload("res://scripts/options.gd")


func icon() -> String:
	return "shield"


func text(_game, s: int) -> String:
	return "Discard up to %d dominoes. Gain %d shield for each domino discarded" % [hits, value(s)]


func apply(game, _domino, s: int) -> void:
	var done := 0
	var shown: Array = game.hand.duplicate()
	if not shown.is_empty():
		var picks: Array = await Options.many(game.ui, "Discard dominoes", "Choose up to %d dominoes to discard for %d shield each, then press Discard." % [hits, value(s)], shown, 0, mini(hits, shown.size()), "", "Discard", "Discard none")
		done = _discard_chosen(game, Options.items_at(shown, picks))
	_reward(game, done, value(s))


func _reward(game, done: int, per: int) -> void:
	if done > 0:
		CreatureCmd.gain_shield(game, game.pl, done * per)
