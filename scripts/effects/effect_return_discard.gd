extends "res://scripts/effects/effect.gd"
## Choose dominoes of your discard pile and shuffle them back into your draw pile (Strategem). "n" is how many (1 if left out).
## "pick": "top" puts them on top of the draw pile instead of at a random place.
const Options = preload("res://scripts/options.gd")

var count := 1:
	get:
		return boosted(count)
var pick := "random"


func setup(row: Dictionary) -> void:
	super.setup(row)
	count = maxi(1, int(row.get("n", 1)))
	pick = str(row.get("pick", "random"))


func icon() -> String:
	return "draw"


func text(_game, _s: int) -> String:
	var one := "a domino" if count == 1 else "%d dominoes" % count
	return "Put %s from your discard pile back into your draw pile%s" % [one, " (on top)" if pick == "top" else ""]


func apply(game, _domino, _s: int) -> void:
	for i in count:
		var pool: Array = game.discard.duplicate()
		if pool.is_empty():
			game.ui.toast("Your discard pile is empty", "warn")
			return
		pool.sort_custom(func(p, q): return p.data.title < q.data.title)
		var c: int = await Options.single(game.ui, "Put a domino back", "Choose a domino of your discard pile to put back into your draw pile.", pool)
		if c < 0 or c >= pool.size():
			return
		game.discard_to_stack(pool[c], pick == "top")
		game.ui.refresh()
		await game.ui.pause(0.2)
