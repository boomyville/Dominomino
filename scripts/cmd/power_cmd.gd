extends RefCounted
## Stateless helper for statuses (Fury, Power, Boost). Effects and relics call apply() instead of
## touching a Combatant's statuses, so every change is logged and shown the same way.
## silent = true is for previews on copies of the combatants.

const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")


## Add n to a status (negative n removes it: Impair is negative Fury).
static func apply(game, target, status_id: String, n: int, silent: bool = false) -> void:
	target.add(status_id, n)
	if silent or game == null:
		return
	var side: String = game.side_of(target)
	game.history.add("power_applied", {"to": side, "power": status_id, "amount": n})
	var who: String = game.who_name(side)
	if n < 0 and status_id == "fury":
		game.say(side, "%s is afflicted with Impair %d (now %s)." % [who, -n, DamageCmd.status_text(status_id, target.value(status_id))])
	elif n < 0:
		game.say(side, "%s loses %d %s (now %d)." % [who, -n, status_id.capitalize(), target.value(status_id)])
	else:
		game.say(side, "%s gains %d %s (now %s)." % [who, n, DamageCmd.status_name(status_id, n), DamageCmd.status_text(status_id, target.value(status_id))])
	var shown = target.statuses.get(status_id)
	var icon: String = shown.icon_id() if shown != null else status_id
	if status_id == "fury":
		game.ui.float_status(side, icon, target.fury_text())
	else:
		game.ui.float_status(side, icon, "%s +%d" % [status_id.capitalize(), n])
