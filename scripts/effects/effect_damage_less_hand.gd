extends "res://scripts/effects/effect_per.gd"
## Deal damage, 1 less for every domino in your hand (the played domino has left it). The number is the damage with an empty hand.


## The dominoes in your hand (a domino being previewed is still in it, so it does not count).
func count(game, domino, _sim = null) -> int:
	return game.hand.size() - (1 if game.hand.has(domino) else 0)


func amount(game, domino, s: int, sim = null) -> int:
	if game == null or not game.in_battle:
		return value(s)
	return maxi(0, value(s) - count(game, domino, sim))


func line(_game, _domino, s: int) -> String:
	return "Deal %d damage. Deal 1 less damage for each domino in your hand" % value(s)


## (the info window without a domino shows the damage with an empty hand, after Fury and the rest)
func text(game, s: int) -> String:
	return "Deal %d damage. Deal 1 less damage for each domino in your hand" % attack_value(game, value(s))
