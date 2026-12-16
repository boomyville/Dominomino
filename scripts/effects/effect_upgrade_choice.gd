extends "res://scripts/effects/effect.gd"
## Ascendency: upgrade dominoes in your hand for the rest of the battle (the hand holds copies, so the upgrade ends with the
## battle). "pick": "random" upgrades "n" random dominoes, "choose" lets you choose up to "n", "any" lets you choose as many as
## you like. A window then shows each domino before and after.
const Options = preload("res://scripts/options.gd")

var pick := "choose"
var count := 1


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = row.get("pick", "choose")
	count = int(row.get("n", 1))


func text(_game, _s: int) -> String:
	match pick:
		"random":
			return "Randomly upgrade %s in your hand this battle" % ("1 domino" if count == 1 else "%d dominoes" % count)
		"any":
			return "Choose any dominoes in your hand to upgrade this battle"
	return "Choose up to %d dominoes in your hand to upgrade this battle" % count


func icon() -> String:
	return "uptick"


func apply(game, domino, _s: int) -> void:
	var pool := []
	for d in game.hand:
		if d != null and d != domino and d.can_upgrade():
			pool.append(d)
	if pool.is_empty():
		game.ui.toast("Nothing to upgrade", "warn")
		return
	var chosen := []
	if pick == "random":
		game.rshuffle(pool)
		chosen = pool.slice(0, count)
	else:
		var most: int = pool.size() if pick == "any" else mini(count, pool.size())
		var sub := "Choose any dominoes: each goes up one level until the battle ends." if pick == "any" \
				else "Choose up to %d dominoes: each goes up one level until the battle ends." % count
		var picks: Array = await Options.many(game.ui, "Ascendency", sub, pool.duplicate(), 0, most, "upgrade")
		for i in picks:
			if chosen.size() >= most:
				break
			if i >= 0 and i < pool.size() and not chosen.has(pool[i]):
				chosen.append(pool[i])
	var shown := []
	for d in chosen:
		var was = d.copy()
		var before: String = d.display_name()
		if d.upgrade():
			shown.append({"d": d, "before": before, "was": was})
	game._cache.clear()
	game.history.add("dominoes_upgraded", {"n": shown.size()})
	if shown.is_empty():
		return
	game.ui.refresh()
	await game.ui.show_upgrades(shown, "UPGRADED")
