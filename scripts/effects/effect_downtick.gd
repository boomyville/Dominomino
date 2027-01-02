extends "res://scripts/effects/effect_targets.gd"
## Downtick dominoes of your hand for the rest of the battle: both pips go down by the number of the effect (never below 0).


func verb() -> String:
	return "downtick"


func past() -> String:
	return "downticked"


func icon() -> String:
	return "uptick"


func prompt(n_text: String) -> String:
	return "Choose %s: both pips go down (at least 0)." % n_text


func line_end(s: int) -> String:
	return " by %d" % value(s)


func can_target(d) -> bool:
	return d != null and not d.all_special()


func do_all(game, targets: Array, s: int) -> void:
	produce(game, targets.size())
	for d in targets:
		game.downtick_card(d, value(s))
