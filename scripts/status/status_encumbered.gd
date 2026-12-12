extends "res://scripts/status/status.gd"
## Encumbered: you draw that many fewer dominoes each turn (never below 0). Lasts the whole battle (Game.draws_per_turn).


func _init() -> void:
	id = "encumbered"


func text() -> String:
	return "Encumbered %d" % value if value > 0 else ""


func icon_id() -> String:
	return "draw"


func label() -> String:
	return "Encumbered"


func number() -> String:
	return "-%d" % value
