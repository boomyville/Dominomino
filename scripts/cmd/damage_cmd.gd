extends RefCounted
## Stateless helpers for everything that costs HP. An effect or a relic says what it wants
## (DamageCmd.attack(game, game.pl, game.foe, 6)); this runs the math hooks, changes the
## Combatant, writes the event log, updates the stats, tells the UI and runs the after hooks.
## A Combatant only stores HP and shield and does the basic subtraction (take_damage, lose_hp).
##
## silent = true is for previews: only the numbers change (on copies), nothing is logged or shown.

const AbstractModel = preload("res://scripts/model.gd")


## The damage after every model has had its say. Three passes, each in a fixed order:
##   1 additive (+6 Fury)   2 multiplicative (x1.5)   3 cap / override (by priority).
## Never below 0. ctx should hold source and target.
static func calculate(models: Array, base: int, ctx: Dictionary) -> int:
	var ordered := AbstractModel.in_order(models)
	var delta := 0
	for m in ordered:
		delta += m.modify_damage_additive(base, ctx)
	var n := maxi(0, base + delta)
	var factor := 1.0
	if ctx.get("source") != null:
		factor = ctx.source.damage_scale
	for m in ordered:
		factor *= m.modify_damage_multiplicative(n, ctx)
	n = int(floor(n * factor))
	for m in ordered:
		n = m.modify_damage_received(n, ctx)
	for m in ordered:
		n = m.modify_damage_cap(n, ctx)
	return maxi(0, n)


## What an attack of this base size does right now, source and target statuses and relics counted.
## game can be null (then only the two combatants' statuses count).
static func attack_value(game, source, target, base: int) -> int:
	var models: Array = game.active_models(source, target) if game != null \
			else source.models() + target.models()
	return calculate(models, base, {"source": source, "target": target, "base": base,
			"strike": game != null and game.strike_played})


## Work out the damage of an attack and deal it. Returns {absorbed, taken}.
static func attack(game, source, target, base: int, silent: bool = false) -> Dictionary:
	var n := attack_value(game, source, target, base)
	if source.fury_spent != null:
		source.fury_spent = source.value("fury")
	if not silent and game != null and target == game.pl and source == game.foe:
		game.bat["attacked"] = int(game.bat.get("attacked", 0)) + 1          # (Vengeance counts the times you were attacked)
	var r := deal(game, source, target, n, silent, "attack")
	# Thorns: a contact attack hurts the attacker (the enemy's attacks always count; yours only if the domino is contact)
	var thorns: int = target.value("thorns")
	if thorns > 0 and not silent and game != null and (source != game.pl or game.contact_attack):
		game.say(game.side_of(target), "%s's Thorns hurt %s." % [game.who_name(game.side_of(target)), game.who_name(game.side_of(source))])
		deal(game, target, source, thorns, false, "thorns")
	return r


## Deal a final amount (no modifiers). Shield soaks first. Returns {absorbed, taken}.
static func deal(game, source, target, amount: int, silent: bool = false, kind: String = "direct") -> Dictionary:
	if (kind == "attack" or kind == "burned") and target.value("invincibility") > 0:
		target.add("invincibility", -1)           # Invincibility: this hit does nothing, and uses up 1
		amount = 0
		if not silent and game != null:
			game.ui.float_text(game.side_of(target), "Invincible")
	var r: Dictionary = target.take_damage(amount)
	if silent or game == null:
		return r
	var side: String = game.side_of(target)
	if side == "c":
		game.stats.dealt += r.taken
		if r.taken > 0:
			game.ui.float_number("c", "-%d" % r.taken, "damage")
		else:
			game.ui.float_text("c", "Blocked")
	else:
		game.stats.taken += r.taken
		game.stats.absorbed += r.absorbed
		if r.taken > 0:
			game.ui.float_number("p", "-%d HP" % r.taken, "damage")
		else:
			game.ui.float_text("p", "Blocked")
	game.ui.hit_taken(side, r.taken, r.absorbed)
	game.say(game.side_of(source), "%s deals %d damage to %s (%d blocked, %d taken). %s has %d/%d HP." % [
			game.who_name(game.side_of(source)), r.taken + r.absorbed, game.who_name(side), r.absorbed, r.taken,
			game.who_name(side), target.hp, target.max_hp])
	if side == "p" and r.taken > 0:
		game.history.add("hp_lost", {"who": "p", "amount": r.taken, "kind": kind})
	game.emit("damage", "after_damage", {"from": game.side_of(source), "to": side,
			"taken": r.taken, "absorbed": r.absorbed, "kind": kind},
			{"source": source, "target": target})
	_revive_if_down(game, target, side)
	return r


## An enemy with more than one life that is brought to 0 HP loses a life instead of being defeated: it comes back at full
## HP with no shield (its statuses stay). Only its last life counts. (You lose the run in Game, not here.)
static func _revive_if_down(game, target, side: String) -> void:
	if side != "c" or target.hp > 0 or target.lives <= 1 or target.player_lives:
		return
	target.lives -= 1
	target.hp = target.max_hp
	target.shield = 0
	game.ui.float_text("c", "Lost a life")
	game.say("c", "%s loses a life (%d left) and recovers all its HP." % [game.who_name("c"), target.lives])
	game.ui.refresh()


## Set up a killing blow that takes n of the target's lives (99 or more: all of them). The lose_hp that follows takes the
## last of them.
static func take_lives(target, n: int) -> void:
	target.lives = 1 if n >= 99 else maxi(1, target.lives - (n - 1))


## Take lives from an enemy whose lives work like yours (one at a time, no new HP bar).
static func remove_lives(game, target, n: int) -> void:
	target.lives -= n
	game.ui.float_text("c", "Lost a life")
	game.say("c", "%s loses a life (%d left)." % [target.title, target.lives])


## Lose HP that ignores shield (it is not an attack, no modifiers).
static func lose_hp(game, target, amount: int, silent: bool = false) -> void:
	target.lose_hp(amount)
	if silent or game == null:
		return
	var side: String = game.side_of(target)
	if side == "p":
		game.stats.selfdmg += amount
	game.history.add("hp_lost", {"who": side, "amount": amount, "kind": "self"})
	game.ui.float_number(side, "-%d HP" % amount, "damage")
	game.ui.hit_taken(side, amount, 0)
	game.say(side, "%s loses %d HP. %s has %d/%d HP." % [game.who_name(side), amount, game.who_name(side), target.hp, target.max_hp])
	_revive_if_down(game, target, side)


## Call once when an attack is over: Fury / Impair tick down, Boost is used up (statuses do this in
## their after_attack hook). Not an attack of its own, so nothing is dealt.
static func finish_attack(game, source, silent: bool = false) -> void:
	if silent or game == null:
		source.finish_attack()
		return
	var before := {}
	for id in source.statuses:
		before[id] = source.statuses[id].value
	game.emit("attack_finished", "after_attack", {"who": game.side_of(source)}, {"source": source})
	var side: String = game.side_of(source)
	for id in before:
		var now: int = source.statuses[id].value
		if now == before[id]:
			continue
		var label := status_name(id, before[id])
		if now == 0:
			game.say(side, "%s's %s %s." % [game.who_name(side), label, "is used up" if id == "boost" else "wears off"])
		else:
			game.say(side, "%s's %s drops by %d (now %s)." % [game.who_name(side), label, absi(before[id] - now), status_text(id, now)])


## "Fury" or "Impair" (Fury below zero), else the status name.
static func status_name(id: String, value: int) -> String:
	return "Impair" if id == "fury" and value < 0 else id.capitalize()


## "Fury 3", "Impair 2", "Power 4" ...
static func status_text(id: String, value: int) -> String:
	return "%s %d" % [status_name(id, value), absi(value)]
