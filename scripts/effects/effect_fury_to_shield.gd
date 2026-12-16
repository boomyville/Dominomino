extends "res://scripts/effects/effect_per.gd"
## Turn your Fury into shield and max shield: both go up by your Fury (the number of the effect is how many times it, 1 or 2 for
## the shield; the max shield rises by the Fury once). "pick": lose (you lose the Fury), keep (you keep it), lose_impair (you lose it
## and get that much Impair).


var mode_pick := "lose"


func setup(row: Dictionary) -> void:
	super.setup(row)
	mode_pick = str(row.get("pick", "lose"))
	outcome = "shield"


## Your Fury, now.
func count(game, _domino, _sim = null) -> int:
	return maxi(0, game.pl.value("fury")) if game != null and game.in_battle else 0


func _fury(game) -> int:
	return count(game, null)


func text(game, s: int) -> String:
	var t := "Gain max shield and %s shield equal to your Fury" % ("" if value(s) == 1 else "%dx " % value(s))
	if mode_pick == "keep":
		t += " (you keep it)"
	else:
		t = "Lose all of your Fury. " + t + (" and Impair" if mode_pick == "lose_impair" else "")
	var n := _fury(game)
	return t + (now_note(game, n) if n > 0 else "")


## (the note says the Fury, the caption under a hand domino the shield it would give now)
func text_for(game, _domino, s: int) -> String:
	return text(game, s)


func caption(game, s: int) -> String:
	return caption_for(game, null, s)


func apply(game, _domino, s: int) -> void:
	var n := _fury(game)
	if n <= 0:
		return
	_convert(game, n, value(s))


func _convert(game, n: int, times_shield: int) -> void:
	CreatureCmd.gain_max_shield(game, game.pl, n)
	deliver(game, n * times_shield)
	if mode_pick != "keep":
		StatusEffect.give(game, "impS", n)                   # Impair is negative Fury: n Impair cancels the Fury
		if mode_pick == "lose_impair":
			StatusEffect.give(game, "impS", n)
