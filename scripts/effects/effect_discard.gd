extends "res://scripts/effects/effect_targets.gd"
## Discard dominoes of your hand (see effect_targets.gd for which). It produces the dominoes it discarded.


func verb() -> String:
	return "discard"


func past() -> String:
	return "discarded"


func icon() -> String:
	return "discard_random" if pick == "random" else "discard"


## Under a hand domino: how many, when it is a fixed number.
func caption_for(_game, _domino, _s: int) -> String:
	return str(count) if pick == "random" or pick == "choose" else ""


func do_all(game, targets: Array, _s: int) -> void:
	_discard_chosen(game, targets)
	if pick == "type":
		game.ui.refresh()
		await game.ui.pause(0.3)
