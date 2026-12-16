extends "res://scripts/effects/effect_per.gd"
## Deal damage equal to your shield (no number of its own: the shield is the number).


func count(game, _domino, sim = null) -> int:
	return sim.pl.shield if sim != null else game.pl.shield


func amount(game, domino, _s: int, sim = null) -> int:
	return count(game, domino, sim)


func line(_game, _domino, _s: int) -> String:
	return "Deal damage equal to your shield"


func text(game, s: int) -> String:
	return text_for(game, null, s)


func text_for(game, domino, s: int) -> String:
	if game == null or not game.in_battle:
		return line(game, domino, s)
	return super.text_for(game, domino, s)


func caption(game, s: int) -> String:
	return caption_for(game, null, s)


func caption_for(game, domino, s: int) -> String:
	return super.caption_for(game, domino, s) if game != null and game.in_battle else ""
