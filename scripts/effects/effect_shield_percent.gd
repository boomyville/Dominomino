extends "res://scripts/effects/effect.gd"
## Gain a share of the shield you already have (the number is the percent): 100 doubles it, 200 triples it, 50 gains half again.


func icon() -> String:
	return "shield"


func text(game, s: int) -> String:
	var pct := value(s)
	var words := "Double your shield" if pct == 100 else ("Triple your shield" if pct == 200 else "Gain %d%% of your shield" % pct)
	return words + now_note(game, int(game.pl.shield * pct / 100.0) if game != null and game.in_battle else 0)


func caption(_game, _s: int) -> String:
	return ""


func apply(game, _domino, s: int) -> void:
	_gain(game, value(s))


func _gain(game, pct: int) -> void:
	var n := int(game.pl.shield * pct / 100.0)
	if n > 0:
		CreatureCmd.gain_shield(game, game.pl, n)
