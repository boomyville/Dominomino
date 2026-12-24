extends "res://scripts/effects/effect.gd"
## An arrow's bonus: does nothing by itself. A domino that shoots the arrow adds this number to the hit (effect_shoot.gd).


func icon() -> String:
	return "boost"


func text(_game, s: int) -> String:
	return "Arrow: +%d damage to shoot dominoes" % value(s)


func caption(_game, s: int) -> String:
	return "+%d" % value(s)


func caption_for(game, _domino, s: int) -> String:
	return caption(game, s)
