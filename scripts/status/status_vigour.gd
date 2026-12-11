extends "res://scripts/status/status.gd"
## Vigour: at the start of each of your turns you gain that much energy, then Vigour goes down by 1. Only the player
## has energy, so it does nothing on the enemy.


func _init() -> void:
	id = "vigour"


func on_turn_start(game, _ctx: Dictionary) -> void:
	if value <= 0:
		return
	if game != null and owner == game.pl:
		game.gain_energy(value)
	value = maxi(0, value - 1)


func text() -> String:
	return "Vigour %d" % value if value > 0 else ""


func icon_id() -> String:
	return "energy"


func label() -> String:
	return "Vigour"


func number() -> String:
	return str(value)
