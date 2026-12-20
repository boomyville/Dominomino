extends "res://scripts/effects/effect_targets.gd"
## Shuffle dominoes of your hand back into your draw pile (Landslide at its top level; see effect_targets.gd for which).
## It produces the dominoes it shuffled away.


func verb() -> String:
	return "shuffle"


func past() -> String:
	return "shuffled away"


func icon() -> String:
	return "reroll_all"


func line_end(_s: int) -> String:
	return " into your draw pile"


func prompt(n_text: String) -> String:
	return "Choose %s to shuffle into your draw pile, then press Shuffle." % n_text


func do_all(game, targets: Array, _s: int) -> void:
	produce(game, targets.size())
	game.shuffle_into_stack(targets)
	game.ui.refresh()
	await game.ui.pause(0.25)
