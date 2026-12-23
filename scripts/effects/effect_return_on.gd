extends "res://scripts/effects/effect.gd"
## Does nothing when the domino is played. While the domino is in your discard pile, it goes back to your hand whenever
## you apply a certain status to the enemy (game.status_applied). "pick" says which: "vulnerable", "impair", "burn", ...

var status := "vulnerable"


func setup(row: Dictionary) -> void:
	super.setup(row)
	status = str(row.get("pick", "vulnerable"))


func icon() -> String:
	return "draw"


func text(_game, _s: int) -> String:
	return "Returns from your discard pile to your hand when you apply %s" % status.capitalize()


func apply(_game, _domino, _s: int) -> void:
	pass
