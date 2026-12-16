extends "res://scripts/effects/effect_per.gd"
## Do something for every domino the earlier effects of this domino discarded ("Discard 2. Gain 3 shield for each domino
## discarded"). The catalogue row says what: {"k": "perDiscard", "o": "shield" | "draw" | "energy" | a status, "m": "K", "b": per domino}.
## Nothing happens when nothing was discarded. Chain it after any discard effect (see Game.play_vars).


func setup(row: Dictionary) -> void:
	super.setup(row)
	outcome = str(row.get("o", "shield"))


## (the draw and the energy are not made bigger by Enhance, the shield is)
func value(s: int) -> int:
	return _value(s) if outcome == "draw" or outcome == "energy" else super.value(s)


func count(game, _domino, _sim = null) -> int:
	return int(game.play_vars.get("discarded", 0)) if game != null else 0


func line(_game, _domino, s: int) -> String:
	if outcome == "draw":
		return "Draw %d for each domino discarded" % value(s)
	var what: String = "shield" if outcome == "shield" else ("energy" if outcome == "energy" else outcome.capitalize())
	return "Gain %d %s for each domino discarded" % [value(s), what]


## (what the earlier effects of the same play discard is not known before it is played)
func text_for(game, domino, s: int) -> String:
	return line(game, domino, s)


## Under a hand domino: the reward, when what is discarded before it is known now (discard every attack in your hand).
func caption_for(game, domino, s: int) -> String:
	if domino == null or game == null or not game.in_battle:
		return ""
	for e in domino.data.effects:
		if e == self:
			break
		if e.kind == "discType":
			return str(value(s) * e._count(game, domino))
	return ""
