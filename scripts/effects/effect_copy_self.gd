extends "res://scripts/effects/effect.gd"
## Make temporary copies of the domino being played (they exist for this battle only). "pick" says where they go:
##   hand, stack            into your hand / shuffled into your stack
##   discard           into your discard pile
##   hand_ephemeral, stack_ephemeral   the same, and the copy is ephemeral (it is discarded if it is in your hand when the turn ends)
## "count" is how many copies (1 if left out). The number of the effect ("amount") upticks each copy: both its pips go up by that much
## (never past 6), for this battle.

var where := "hand"
var copies := 1:
	get:
		return boosted(copies)


func setup(row: Dictionary) -> void:
	super.setup(row)
	where = str(row.get("pick", "hand"))
	copies = maxi(1, int(row.get("n", 1)))


func icon() -> String:
	return "generate"


func text(_game, s: int) -> String:
	var what := "a temporary%s copy" % (" ephemeral" if where.ends_with("_ephemeral") else "") if copies == 1 else "%d temporary%s copies" % [copies, " ephemeral" if where.ends_with("_ephemeral") else ""]
	var up := " (upticked by %d)" % value(s) if mode != "N" and value(s) > 0 else ""
	if where == "discard":
		return "Add %s%s to your discard pile" % [what, up]
	return ("Add %s%s to your hand" if where.begins_with("hand") else "Shuffle %s%s into your draw pile") % [what, up]


func apply(game, domino, s: int) -> void:
	for i in copies:
		var c = domino.copy()
		c.origin = "created"
		c.played_first = false
		c.pin = ""
		c.extra_ephemeral = where.ends_with("_ephemeral")
		if mode != "N":
			for k in value(s):
				c.uptick()
		if where == "discard":
			game.discard.append(c)
		elif where.begins_with("hand"):
			if not game.add_to_hand(c, "top"):
				break
			game.ui.refresh()
			await game.ui.pause(0.2)
		else:
			game.stack.insert(game.rng.randi() % (game.stack.size() + 1), c)
	game.ui.refresh()
