extends "res://scripts/effects/effect.gd"
## Make temporary copies of the domino being played (they exist for this battle only). "pick" says where they go:
##   hand, stack            into your hand / shuffled into your stack
##   hand_ephemeral, stack_ephemeral   the same, and the copy is ephemeral (it is discarded if it is in your hand when the turn ends)
## "count" is how many copies (1 if left out).

var where := "hand"
var copies := 1


func setup(row: Dictionary) -> void:
	super.setup(row)
	where = str(row.get("pick", "hand"))
	copies = maxi(1, int(row.get("n", 1)))


func icon() -> String:
	return "generate"


func text(_game, _s: int) -> String:
	var what := "a temporary%s copy" % (" ephemeral" if where.ends_with("_ephemeral") else "") if copies == 1 else "%d temporary%s copies" % [copies, " ephemeral" if where.ends_with("_ephemeral") else ""]
	return ("Add %s to your hand" if where.begins_with("hand") else "Shuffle %s into your draw pile") % what


func apply(game, domino, _s: int) -> void:
	for i in copies:
		var c = domino.copy()
		c.origin = "created"
		c.played_first = false
		c.pin = ""
		c.extra_ephemeral = where.ends_with("_ephemeral")
		if where.begins_with("hand"):
			if not game.add_to_hand(c, "top"):
				break
			game.ui.refresh()
			await game.ui.pause(0.2)
		else:
			game.stack.insert(game.rng.randi() % (game.stack.size() + 1), c)
	game.ui.refresh()
