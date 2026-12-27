extends "res://scripts/status/status.gd"
## Restraint: its owner can play at most this many attacks in a turn. Permanent, only gear gives it. More of it allows
## MORE attacks. The player is checked in Game.block_reason, an enemy when it plans (Foe).


func _init() -> void:
	id = "restraint"


func text() -> String:
	return "Restraint %d" % value if value > 0 else ""


func icon_id() -> String:
	return "end_turn"


func label() -> String:
	return "Restraint"


func number() -> String:
	return str(value)
