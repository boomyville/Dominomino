extends "res://scripts/effects/effect.gd"
## Deal damage, 1 less for every domino in your hand (the played domino has left it). The number is the damage with an empty hand.


func is_attack() -> bool:
	return true


func icon() -> String:
	return "damage"


func _now(game, domino, s: int) -> int:
	if game == null or not game.in_battle:
		return value(s)
	var held: int = game.hand.size() - (1 if game.hand.has(domino) else 0)     # (a domino being previewed is still in the hand)
	return maxi(0, value(s) - held)


func text(game, s: int) -> String:
	return "Deal %d damage. Deal 1 less damage for each domino in your hand" % attack_value(game, value(s))


func text_for(game, domino, s: int) -> String:
	return "Deal %d damage. Deal 1 less damage for each domino in your hand%s" % [value(s), now_note(game, attack_value(game, _now(game, domino, s)))]


func caption_for(game, domino, s: int) -> String:
	return str(attack_value(game, _now(game, domino, s)))


func apply(game, domino, s: int) -> void:
	attack(game, _now(game, domino, s))


func preview(game, domino, s: int, sim: Dictionary) -> void:
	sim_attack(game, sim, _now(game, domino, s))
