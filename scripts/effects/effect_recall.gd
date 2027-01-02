extends "res://scripts/effects/effect.gd"
## Summon Blade: choose "n" attack dominoes of your discard pile. "pick": "stack" shuffles them into your draw pile,
## "hand" puts them in your hand.
const Options = preload("res://scripts/options.gd")

var count := 1:
	get:
		return boosted(count)
var to_hand := false


func setup(row: Dictionary) -> void:
	super.setup(row)
	count = maxi(1, int(row.get("n", 1)))
	to_hand = str(row.get("pick", "stack")) == "hand"


func icon() -> String:
	return "draw"


func draws_or_picks() -> bool:
	return true


func text(_game, _s: int) -> String:
	var what := "an attack" if count == 1 else "%d attacks" % count
	return "Put %s from your discard pile into your %s" % [what, "hand" if to_hand else "draw pile"]


func apply(game, _domino, _s: int) -> void:
	for i in count:
		var pool: Array = game.discard.filter(func(d): return d.type() == "attack")
		if pool.is_empty():
			game.ui.toast("No attack in your discard pile", "warn")
			return
		if to_hand and game.hand.size() >= game.MAXH:
			game.ui.hand_full()
			return
		pool.sort_custom(func(p, q): return p.data.title < q.data.title)
		var c: int = await Options.single(game.ui, "Take back an attack", "Choose an attack of your discard pile.", pool)
		if c < 0 or c >= pool.size():
			return
		if to_hand:
			game.discard.erase(pool[c])
			game.add_to_hand(pool[c], "top")
		else:
			game.discard_to_stack(pool[c])
		game.ui.refresh()
		await game.ui.pause(0.2)
