extends "res://scripts/effects/effect_targets.gd"
## Uptick dominoes in your hand for the rest of the battle: both pips of each go up by the number of the effect (never past 6).
## It produces the dominoes it upticked.


func verb() -> String:
	return "uptick"


func past() -> String:
	return "upticked"


func icon() -> String:
	return "uptick"


func change_kind() -> String:
	return "uptick"


func prompt(n_text: String) -> String:
	return "Choose %s: both pips go up (at most 6)." % n_text


## (no number under the hand domino when you choose one: it is always the same)
func caption_for(_game, _domino, s: int) -> String:
	return "" if pick == "choose" else str(value(s))


func line_end(s: int) -> String:
	return " by %d" % value(s)


func do_all(game, targets: Array, s: int) -> void:
	produce(game, targets.size())
	for d in targets:
		game.uptick_card_by(game.hand.find(d), value(s))


func can_target(d) -> bool:
	return d != null and not d.all_special()
