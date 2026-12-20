extends "res://scripts/effects/effect.gd"
## Deal damage, but "n" less for every domino you played earlier this turn (Swift Strike). The number of the effect is the damage
## when it is the first domino of the turn.

var per_domino := 1


func setup(row: Dictionary) -> void:
	super.setup(row)
	per_domino = maxi(0, int(row.get("n", 1)))


func is_attack() -> bool:
	return true


func icon() -> String:
	return "damage"


## How many dominoes were played before this one this turn. (A domino that is still in the hand has not been played yet; one
## being played is already in the history.)
func _before(game, domino) -> int:
	if game == null or not game.in_battle:
		return 0
	var n: int = game.history.count("domino_played", {"turn": game.history.turn})
	return maxi(0, n - (0 if game.hand.has(domino) else 1))


func _now(game, domino, s: int) -> int:
	return maxi(0, value(s) - per_domino * _before(game, domino))


func text_for(game, domino, s: int) -> String:
	return "Deal %d damage. Deal %d less damage for every domino played this turn%s" % [value(s), per_domino, now_note(game, attack_value(game, _now(game, domino, s)))]


func text(game, s: int) -> String:
	return "Deal %d damage. Deal %d less damage for every domino played this turn" % [value(s), per_domino]


func caption_for(game, domino, s: int) -> String:
	return str(attack_value(game, _now(game, domino, s)))


func apply(game, domino, s: int) -> void:
	attack(game, _now(game, domino, s))


func preview(game, domino, s: int, sim: Dictionary) -> void:
	sim_attack(game, sim, _now(game, domino, s))
