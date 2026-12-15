extends "res://scripts/effects/effect.gd"
## Uptick dominoes in your hand for the rest of the battle: both pips of each go up by the number of the effect (at most 6).
## "pick": all (every domino in your hand, the default) or random (one random domino of your hand).

var which := "all"


func setup(row: Dictionary) -> void:
	super.setup(row)
	which = str(row.get("pick", "all"))


func icon() -> String:
	return "uptick"


func text(_game, s: int) -> String:
	return "Uptick %s in your hand by %d" % ["every domino" if which == "all" else "a random domino", value(s)]


func apply(game, _domino, s: int) -> void:
	if game.hand.is_empty():
		return
	var targets := []
	if which == "all":
		for i in game.hand.size():
			targets.append(i)
	else:
		targets.append(game.rng.randi() % game.hand.size())
	for i in targets:
		game.uptick_card_by(i, value(s))
