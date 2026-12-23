extends "res://scripts/effects/effect.gd"
## Play the effects of dominoes that are in a pile instead of your hand (Resolution, Revelation). They cost nothing, they do not
## go on the board, and afterwards they are in your discard pile. "w" says which pile (stack = your draw pile, discard), "pick"
## which dominoes: top (the top "n" of the pile) or choose (you choose "n"). "times" is how often each one is played.
## A domino that plays dominoes from a pile is never chosen itself (it would play itself for ever).
const Options = preload("res://scripts/options.gd")

var pick := "top"
var count := 1:
	get:
		return boosted(count)
var times := 1:
	get:
		return boosted(times)
var scope := "stack"


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = str(row.get("pick", "top"))
	count = maxi(1, int(row.get("n", 1)))
	times = maxi(1, int(row.get("times", 1)))
	scope = str(row.get("w", "stack"))


func icon() -> String:
	return "boost"


func text(_game, _s: int) -> String:
	var pile := "draw pile" if scope == "stack" else "discard pile"
	var how := "" if times == 1 else " %d times" % times
	if pick == "top":
		var which := "the top domino" if count == 1 else "the top %d dominoes" % count
		return "Play %s of your %s%s (their effects happen, then they are discarded)" % [which, pile, how]
	var one := "a domino" if count == 1 else "%d dominoes" % count
	return "Choose %s from your %s and play it%s (its effects happen, then it is discarded)" % [one, pile, how] if count == 1 \
			else "Choose %s from your %s and play them%s (their effects happen, then they are discarded)" % [one, pile, how]


func _pool(game) -> Array:
	var pile: Array = game.stack if scope == "stack" else game.discard
	return pile.filter(func(d): return not d.data.has_effect("playPile"))


func apply(game, _domino, _s: int) -> void:
	var pile: Array = game.stack if scope == "stack" else game.discard
	var pool := _pool(game)
	if pool.is_empty():
		game.ui.toast("No domino to play in your %s" % ("draw pile" if scope == "stack" else "discard pile"), "warn")
		return
	var chosen := []
	if pick == "top":
		for k in range(pool.size() - 1, -1, -1):          # (the top of a pile is its end)
			if chosen.size() >= count:
				break
			chosen.append(pool[k])
	else:
		pool.sort_custom(func(p, q): return p.data.title < q.data.title)       # (sorted by name: the order of the pile stays hidden)
		var most := mini(count, pool.size())
		if most == 1:
			var c: int = await Options.single(game.ui, "Play a domino", "It is played %s for free, then discarded." % ("once" if times == 1 else "%d times" % times), pool)
			if c >= 0 and c < pool.size():
				chosen = [pool[c]]
		else:
			var picks: Array = await Options.many(game.ui, "Play %d dominoes" % most, "Each is played %s for free, then discarded." % ("once" if times == 1 else "%d times" % times), pool, most, most, "", "Play")
			chosen = Options.items_at(pool, picks)
	for d in chosen:
		if game.foe.hp <= 0 or game.pl.hp <= 0:
			break
		await game.replay_domino(d, times, pile)
