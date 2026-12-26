extends "res://scripts/effects/effect.gd"
## Deal damage once. "double_if_doubles" (dd): the damage is doubled when both pips of the domino are the same (Product Smash).

var dd := false


func setup(row: Dictionary) -> void:
	super.setup(row)
	dd = bool(row.get("dd", false))


func is_attack() -> bool:
	return true


func _doubled(domino) -> int:
	return 2 if dd and domino != null and domino.a == domino.b and domino.a >= 0 else 1


func text(game, s: int) -> String:
	if link >= 0 or per != "":
		return "Deal %d damage" % value(s)          # (for each ...: the Fury and the rest are added to the total, not to each)
	return "Deal %d damage%s" % [attack_value(game, value(s)), ", double if both pips are the same" if dd else ""]


func text_for(game, domino, s: int) -> String:
	if not dd:
		return text(game, s)
	return "Deal %d damage, double if both pips are the same%s" % [attack_value(game, value(s)), now_note(game, attack_value(game, value(s) * _doubled(domino)))]


func caption(game, s: int) -> String:
	return str(attack_value(game, value(s)))


func caption_for(game, domino, s: int) -> String:
	return str(attack_value(game, value(s) * _doubled(domino)))


func apply(game, domino, s: int) -> void:
	act(game, game.pl, game.foe, value(s) * _doubled(domino))


func act(game, user, target, n: int) -> void:
	DamageCmd.attack(game, user, target, n)


func preview(game, domino, s: int, sim: Dictionary) -> void:
	sim_attack(game, sim, value(s) * _doubled(domino))
