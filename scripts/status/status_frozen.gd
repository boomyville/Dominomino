extends "res://scripts/status/status.gd"
## Frozen: while it is on you cannot rotate dominoes: a domino can only be played the way it sits in your hand
## (Game.can_rotate, Game.check_p). It goes down by 1 each time you end a turn, so Frozen 1 lasts the rest of the turn.


func _init() -> void:
	id = "frozen"


func on_turn_end(_game, _ctx: Dictionary) -> void:
	value = maxi(0, value - 1)


func text() -> String:
	return "Frozen %d" % value if value > 0 else ""


func icon_id() -> String:
	return "water"


func label() -> String:
	return "Frozen"


func number() -> String:
	return str(value)
