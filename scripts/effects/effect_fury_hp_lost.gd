extends "res://scripts/effects/effect_per.gd"
## Gain Fury for the times you have lost HP (Vengeance). "pick" (a row key) says what is counted:
##   battle             the times you lost HP this battle (the default)
##   turn               the times you lost HP this turn
##   attacked_or_lost   the times you were attacked (even if it was blocked) or lost HP some other way, this battle
## The number of the effect is how many Fury for each time (1, 2 or 3).

var pick := "battle"


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = str(row.get("pick", "battle"))
	outcome = "fury"


func count(game, _domino, _sim = null) -> int:
	if game == null or not game.in_battle:
		return 0
	match pick:
		"turn":
			return game.history.count("hp_lost", {"who": "p", "turn": game.history.turn})
		"attacked_or_lost":
			var other: int = game.history.query("hp_lost", {"who": "p"}).filter(func(e): return e.get("kind", "") != "attack").size()
			return game.times_attacked() + other
	return game.history.count("hp_lost", {"who": "p"})


func line(_game, _domino, s: int) -> String:
	var what := "lost HP this battle"
	if pick == "turn":
		what = "lost HP this turn"
	elif pick == "attacked_or_lost":
		what = "been attacked or lost HP this battle"
	var times := "" if value(s) <= 1 else "%d times " % value(s)
	return "Gain %sFury equal to the number of times you have %s" % [times, what]


func text(game, s: int) -> String:
	return text_for(game, null, s)


func caption(game, s: int) -> String:
	return caption_for(game, null, s)
