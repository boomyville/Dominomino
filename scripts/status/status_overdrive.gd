extends "res://scripts/status/status.gd"
## Overdrive: at the start of each of your turns you gain that much energy. Unlike Vigour it never goes down. Only the
## player has energy, so it does nothing on the enemy.


func _init() -> void:
	id = "overdrive"


func on_turn_start(game, _ctx: Dictionary) -> void:
	if value > 0 and game != null and owner == game.pl:
		game.gain_energy(value)


func text() -> String:
	return "Overdrive %d" % value if value > 0 else ""


func icon_id() -> String:
	return "energy"


func label() -> String:
	return "Overdrive"


func number() -> String:
	return str(value)
