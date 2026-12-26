extends "res://scripts/status/status.gd"
## Fidgety: its owner cannot play two dominoes of the same kind in one turn (Strike and Strike+ count as the same).
## Permanent. The player is checked in Game.block_reason, an enemy when it plans (Foe).


func _init() -> void:
	id = "fidgety"


func numbered() -> bool:
	return false


func text() -> String:
	return "Fidgety" if value > 0 else ""


func icon_id() -> String:
	return "reroll"


func label() -> String:
	return "Fidgety"
