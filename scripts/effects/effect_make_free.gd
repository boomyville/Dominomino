extends "res://scripts/effects/effect_targets.gd"
## Unleash: dominoes in your hand become Free (they cost no energy) until they are played. The one being played has left
## the hand, so it is never freed, and copies do not inherit it.


func verb() -> String:
	return "free"


func past() -> String:
	return "made Free"


func icon() -> String:
	return "energy"


func can_target(d) -> bool:
	return d != null and not d.made_free


func line_end(_s: int) -> String:
	return " (costs no energy until played)"


func do_all(game, targets: Array, _s: int) -> void:
	for d in targets:
		d.made_free = true
	produce(game, targets.size())
	game._cache.clear()
	game.ui.refresh()
	await game.ui.pause(0.25)
