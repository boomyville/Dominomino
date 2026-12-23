extends "res://scripts/effects/effect.gd"
## Make the enemy discard dominoes from its hand (a custom enemy, see enemies.gd): "pick": "planned" takes the ones it was
## going to play (it then does nothing in their place), "random" takes any, "n" is how many. Nothing happens to an enemy
## without dominoes of its own.

var pick := "planned"
var count := 1:
	get:
		return boosted(count)


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = row.get("pick", "planned")
	count = int(row.get("n", 1))


func text(_game, _s: int) -> String:
	var what := "the domino" if count == 1 else "%d dominoes" % count
	if pick == "random":
		return "The enemy discards %s from its hand at random" % ("a domino" if count == 1 else what)
	return "The enemy discards %s it plans to play" % what


func icon() -> String:
	return "discR"


func apply(game, _domino, _s: int) -> void:
	if game.foe_discard(count, pick != "random") == 0:
		game.ui.toast("The enemy has nothing to discard", "warn")
