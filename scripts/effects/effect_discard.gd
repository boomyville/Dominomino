extends "res://scripts/effects/effect_targets.gd"
## Discard dominoes of your hand (see effect_targets.gd for which). It produces the dominoes it discarded.


## "pick": "all" with a "domino_type" discards the whole hand but only counts that type for the effects chained to it
## (Outrage: "Discard your hand. Gain 1 Fury for each attack domino discarded").
var count_type := false


func setup(row: Dictionary) -> void:
	super.setup(row)
	count_type = pick == "all" and row.has("ty")


func verb() -> String:
	return "discard"


func past() -> String:
	return "discarded"


func icon() -> String:
	return "discard_random" if pick == "random" else "discard"


## Under a hand domino: how many, when it is a fixed number.
func caption_for(_game, _domino, _s: int) -> String:
	return str(count) if pick == "random" or pick == "choose" else ""


func output_now(game, domino, _sim = null) -> int:
	if count_type:
		if game == null or not game.in_battle:
			return -1
		return pool(game, domino).filter(func(d): return d != domino and d.type() == ty).size()
	return super.output_now(game, domino, _sim)


func output_phrase() -> String:
	return "for each %s discarded" % ty if count_type else super.output_phrase()


func do_all(game, targets: Array, _s: int) -> void:
	_discard_chosen(game, targets)
	if count_type:
		produce(game, targets.filter(func(d): return d.type() == ty).size())
	if pick == "type":
		game.ui.refresh()
		await game.ui.pause(0.3)
