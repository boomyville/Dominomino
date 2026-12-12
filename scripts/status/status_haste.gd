extends "res://scripts/status/status.gd"
## Haste: you draw that many more dominoes each turn. Lasts the whole battle (Game.draws_per_turn).


func _init() -> void:
	id = "haste"


func text() -> String:
	return "Haste %d" % value if value > 0 else ""


func icon_id() -> String:
	return "draw"


func label() -> String:
	return "Haste"


func number() -> String:
	return "+%d" % value
