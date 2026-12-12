extends "res://scripts/status/status_decaying.gd"
## Stun: the enemy skips its next action (all of its intent). On you, you cannot play dominoes this turn (Game.cond_ok) and the turn does not cost a life. Goes down by 1 each turn.


func _init() -> void:
	id = "stun"


func text() -> String:
	return "Stun %d" % value if value > 0 else ""


func icon_id() -> String:
	return "end_turn"


func label() -> String:
	return "Stun"
