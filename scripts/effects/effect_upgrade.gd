extends "res://scripts/effects/effect_targets.gd"
## Upgrade dominoes for the rest of the battle (the hand holds copies, so the upgrade ends with the battle): see effect_targets.gd for
## which. A window shows each one before and after. It produces the dominoes it upgraded.


func verb() -> String:
	return "upgrade"


func past() -> String:
	return "upgraded"


func icon() -> String:
	return "uptick"


func leaves_played() -> bool:
	return true


func phrase() -> String:
	var p := super.phrase()
	return p.replace("every domino", "every other domino") if pick == "all" else p


func change_kind() -> String:
	return "upgrade"


func can_target(d) -> bool:
	return d != null and d.can_upgrade()


func line_end(_s: int) -> String:
	return " this battle"


func prompt(n_text: String) -> String:
	return "Choose %s: each goes up one level until the battle ends." % n_text


func apply(game, domino, s: int) -> void:
	var t: Array = await targets(game, domino)
	if t.is_empty():
		produce(game, 0)
		game.ui.toast("Nothing to upgrade", "warn")
		return
	await do_all(game, t, s)


func do_all(game, targets: Array, _s: int) -> void:
	var shown := []
	for d in targets:
		var was = d.copy()
		var before: String = d.display_name()
		if d.upgrade():
			shown.append({"d": d, "before": before, "was": was})
	produce(game, shown.size())
	game._cache.clear()
	game.history.add("dominoes_upgraded", {"n": shown.size()})
	if shown.is_empty():
		return
	game.ui.refresh()
	if pick == "all":
		var names := []
		for x in shown:
			names.append("%s to %s" % [x.before, x.d.display_name()])
		game.ui.toast("Upgraded %d: %s" % [names.size(), ", ".join(names.slice(0, 6)) + (", ..." if names.size() > 6 else "")])
		await game.ui.pause(0.4)
	else:
		await game.ui.show_upgrades(shown, "UPGRADED")
