extends "res://scripts/effects/effect.gd"
## Damage that grows while the domino waits in your hand: the number of the effect plus "times" more for every turn it has been in
## your hand without being played (Patient Strike).

var per_turn := 1


func setup(row: Dictionary) -> void:
	super.setup(row)
	per_turn = int(row.get("times", 1))


func is_attack() -> bool:
	return true


func icon() -> String:
	return "damage"


func _now(game, domino, s: int) -> int:
	if game == null or not game.in_battle or domino == null:
		return value(s)
	return value(s) + per_turn * maxi(0, game.history.turn - domino.hand_turn)


func text_for(game, domino, s: int) -> String:
	return "Deal %d damage. Gains %d damage per turn not played whilst in hand%s" % [value(s), per_turn, now_note(game, attack_value(game, _now(game, domino, s)))]


func caption_for(game, domino, s: int) -> String:
	return str(attack_value(game, _now(game, domino, s)))


func apply(game, domino, s: int) -> void:
	attack(game, _now(game, domino, s))


func preview(game, domino, s: int, sim: Dictionary) -> void:
	sim_attack(game, sim, _now(game, domino, s))
