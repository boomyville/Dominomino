extends "res://scripts/effects/effect.gd"
## Upgrade every other domino in your hand ("w": "hand") or in your hand and your stack ("w": "hand+stack") by one level, for the
## rest of the battle (Self Improvement). The played domino itself is not upgraded.

var scope := "hand"


func setup(row: Dictionary) -> void:
	super.setup(row)
	scope = row.get("w", "hand")


func text(_game, _s: int) -> String:
	return "Upgrade every other domino in your hand and in your stack" if scope == "hand+stack" else "Upgrade every other domino in your hand"


func icon() -> String:
	return "uptick"


func apply(game, domino, _s: int) -> void:
	var done := []
	var piles := [game.hand, game.stack] if scope == "hand+stack" else [game.hand]
	for pile in piles:
		for d in pile:
			if d != null and d != domino and d.can_upgrade():
				var before: String = d.display_name()
				d.upgrade()
				done.append("%s to %s" % [before, d.display_name()])
	game._cache.clear()
	game.history.add("dominoes_upgraded", {"n": done.size()})
	if done.is_empty():
		game.ui.toast("Nothing to upgrade", "warn")
	else:
		game.ui.toast("Upgraded %d: %s" % [done.size(), ", ".join(done.slice(0, 6)) + (", ..." if done.size() > 6 else "")])
	game.ui.refresh()
	await game.ui.pause(0.4)
