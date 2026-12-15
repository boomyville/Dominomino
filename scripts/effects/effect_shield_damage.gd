extends "res://scripts/effects/effect.gd"
## Deal damage equal to your shield (no number of its own: the shield is the number).


func is_attack() -> bool:
	return true


func icon() -> String:
	return "damage"


func text(game, _s: int) -> String:
	var n: int = game.pl.shield if game != null and game.in_battle else 0
	return "Deal damage equal to your shield%s" % now_note(game, attack_value(game, n) if game != null and game.in_battle else 0)


func caption(game, _s: int) -> String:
	return str(attack_value(game, game.pl.shield)) if game != null and game.in_battle else ""


func apply(game, _domino, _s: int) -> void:
	attack(game, game.pl.shield)


func preview(game, _domino, _s: int, sim: Dictionary) -> void:
	sim_attack(game, sim, sim.pl.shield)
