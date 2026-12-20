extends RefCounted
## Stateless helpers for shield, max shield, HP and max HP of a Combatant (you or the enemy).
## A Combatant only holds the numbers; every change goes through here so it is shown and counted
## the same way no matter what caused it.


const AbstractModel = preload("res://scripts/model.gd")


## The shield or healing after every model has had its say (Stalwart and Regenerative double it).
static func scaled(game, target, n: int, shield: bool) -> int:
	var factor := 1.0
	for m in game.active_models():
		factor *= m.modify_shield_multiplicative(n, {"target": target}) if shield \
				else m.modify_heal_multiplicative(n, {"target": target})
	var out := int(floor(n * factor))
	if shield:
		for m in AbstractModel.in_order(game.active_models()):
			out = m.modify_shield_final(out, {"target": target})
	return out


static func gain_shield(game, target, n: int) -> void:
	n = scaled(game, target, n, true)
	target.shield += n
	var side: String = game.side_of(target)
	if side == "p":
		game.stats.shield += n
	game.ui.float_status(side, "shield", "+%d Shield" % n)
	game.say(side, "%s gains %d shield (%d in total)." % [game.who_name(side), n, target.shield])


## Remove all of a creature's shield. silent = true is for previews on copies.
## Remove shield: all of it (amount -1), or that much (never more than there is).
static func break_shield(game, target, silent: bool = false, amount: int = -1) -> void:
	if target.shield <= 0:
		return
	var removed: int = target.shield if amount < 0 else mini(amount, target.shield)
	target.shield -= removed
	if not silent and game != null:
		if target.shield <= 0:
			game.ui.float_text(game.side_of(target), "Shield broken")
			game.say(game.side_of(target), "%s's shield is broken." % game.who_name(game.side_of(target)))
		else:
			game.ui.float_text(game.side_of(target), "-%d Shield" % removed)
			game.say(game.side_of(target), "%s loses %d shield (%d left)." % [game.who_name(game.side_of(target)), removed, target.shield])


static func gain_max_shield(game, target, n: int) -> void:
	target.max_shield += n
	game.ui.float_status(game.side_of(target), "max_shield", "Max Shield +%d" % n)
	game.say(game.side_of(target), "%s's max shield goes up by %d." % [game.who_name(game.side_of(target)), n])


static func gain_max_hp(game, target, n: int) -> void:
	target.max_hp += n
	target.hp += n
	game.ui.float_text(game.side_of(target), "Max HP +%d" % n)
	game.say(game.side_of(target), "%s's max HP goes up by %d (%d/%d HP)." % [game.who_name(game.side_of(target)), n, target.hp, target.max_hp])


## Heals up to max HP. Returns how much was healed.
static func heal(game, target, n: int) -> int:
	var healed: int = target.heal(scaled(game, target, n, false))
	var side: String = game.side_of(target)
	if side == "p":
		game.stats.healed += healed
	game.ui.float_number(side, "+%d HP" % healed, "heal")
	game.say(side, "%s heals %d HP. %s has %d/%d HP." % [game.who_name(side), healed, game.who_name(side), target.hp, target.max_hp])
	return healed
