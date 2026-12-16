extends "res://scripts/effects/effect.gd"
## Gain extra shield, but only if this was the first domino you played this turn.


func icon() -> String:
	return "shield"


func text(_game, s: int) -> String:
	return "Gain %d additional shield if it is the first domino you play this turn" % value(s)


## Would this domino be the first one played this turn? A domino in the hand is the first if nothing has been played yet; one that
## is being played already knows (played_first).
func _is_first(game, domino) -> bool:
	if game == null or not game.in_battle:
		return true
	if not game.hand.has(domino):
		return domino.played_first
	return game.history.count("domino_played", {"turn": game.history.turn}) == 0


## Under a hand domino: the extra shield it would give now (0 once something has been played this turn).
func caption_for(game, domino, s: int) -> String:
	return str(value(s) if _is_first(game, domino) else 0)


func apply(game, domino, s: int) -> void:
	if domino.played_first:
		CreatureCmd.gain_shield(game, game.pl, value(s))
