extends "res://scripts/status/status.gd"
## Paralysis: at the start of each of your turns you get that much less energy (never below 0), then Paralysis goes
## down by 1. Only the player has energy, so it does nothing on the enemy.


func _init() -> void:
	id = "paralysis"


func on_turn_start(game, _ctx: Dictionary) -> void:
	if value <= 0:
		return
	if game != null and owner == game.pl:
		game.lose_energy(value)
	value = maxi(0, value - 1)


func text() -> String:
	return "Paralysis %d" % value if value > 0 else ""


func icon_id() -> String:
	return "energy"


func label() -> String:
	return "Paralysis"


func number() -> String:
	return str(value)
