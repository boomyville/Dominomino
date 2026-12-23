extends "res://scripts/effects/effect.gd"
## Discard dominoes straight from your draw pile (they go to the discard pile). "pick" says which:
##   all    the whole draw pile                       top    the top "count" dominoes ("count" is the key n)
##   same   every domino of the same kind as this one (Annihilate throws away the other Annihilates)
## It produces how many it discarded, so an effect after it can be chained to it with "from".

var pick := "all"
var count := 1:
	get:
		return boosted(count)


func setup(row: Dictionary) -> void:
	super.setup(row)
	pick = str(row.get("pick", "all"))
	count = int(row.get("n", 1))


func icon() -> String:
	return "discard"


func text_for(game, domino, _s: int) -> String:
	var t: String
	match pick:
		"top":
			t = "Discard the top %d dominoes of your draw pile" % count if count != 1 else "Discard the top domino of your draw pile"
		"same":
			var name: String = domino.data.title if domino != null else "this domino"
			t = "Discard every %s in your draw pile" % name
		_:
			t = "Discard your draw pile"
	var n := output_now(game, domino)
	return t + (now_note(game, n) if n >= 0 and pick != "top" else "")


func text(game, s: int) -> String:
	return text_for(game, null, s)


func caption_for(_game, _domino, _s: int) -> String:
	return str(count) if pick == "top" else ""


## The dominoes of the draw pile this would discard.
func _targets(game, domino) -> Array:
	var out := []
	match pick:
		"all":
			out = game.stack.duplicate()
		"top":
			out = game.stack.slice(maxi(0, game.stack.size() - count))
		"same":
			for d in game.stack:
				if domino != null and d.data.title == domino.data.title:
					out.append(d)
	return out


func output_now(game, domino, _sim = null) -> int:
	if game == null or not game.in_battle:
		return -1
	return _targets(game, domino).size()


func output_phrase() -> String:
	return "for each domino discarded"


func apply(game, domino, _s: int) -> void:
	var gone: Array = _targets(game, domino)
	game.discard_from_stack(gone)
	produce(game, gone.size())
	game.ui.refresh()
	await game.ui.pause(0.25)
