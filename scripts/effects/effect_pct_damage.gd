extends "res://scripts/effects/effect.gd"
## Deal damage equal to a share of the enemy's HP right now (Annihilate). The number of the effect is the percentage
## ({"type": "percent_hp_damage", "scaling": "fixed", "amount": 25}). Fury, Vulnerable and the rest still apply to the result.


func is_attack() -> bool:
	return true


func icon() -> String:
	return "dmg"


## The damage for an enemy with this much HP (at least 1).
func _of(hp: int, s: int) -> int:
	return maxi(1, int(ceil(hp * value(s) / 100.0)))


func _base(game, s: int) -> int:
	return _of(game.foe.hp, s) if game != null and game.foe != null else 0


func text(game, s: int) -> String:
	var t := "Deal damage equal to %d%% of the enemy's HP" % value(s)
	if game != null and game.in_battle:
		t += " (%d now)" % attack_value(game, _base(game, s))
	return t


func caption(game, s: int) -> String:
	return "%d%%" % value(s) if game == null or not game.in_battle else str(attack_value(game, _base(game, s)))


func apply(game, _domino, s: int) -> void:
	attack(game, _base(game, s))


func preview(game, _domino, s: int, sim: Dictionary) -> void:
	sim_attack(game, sim, _of(sim.foe.hp, s))
