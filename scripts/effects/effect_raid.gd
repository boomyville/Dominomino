extends "res://scripts/effects/effect.gd"
## Sudden Raid: draw random attack dominoes from your draw pile (the number of the effect) and downtick each of them: both of its
## pips go down by "n" for this battle (never below 0), so they cost less to play.

var down := 1:
	get:
		return boosted(down)


func setup(row: Dictionary) -> void:
	super.setup(row)
	down = maxi(1, int(row.get("n", 1)))


func icon() -> String:
	return "draw"


func text(_game, s: int) -> String:
	return "Draw %d random attack dominoes from your draw pile. Downtick them by %d" % [value(s), down]


func apply(game, _domino, s: int) -> void:
	for i in value(s):
		if game.draw_matching("attack"):
			game.downtick_card(game.hand.back(), down)
			game.announce_new_card()
		game.ui.refresh()
		await game.ui.pause(0.22)
	game.ui.fresh(-1)
