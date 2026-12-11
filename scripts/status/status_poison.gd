extends "res://scripts/status/status.gd"
## Poison: each time you end a turn its owner loses HP equal to its Poison (shield does not help), then Poison goes
## down by 1.


func _init() -> void:
	id = "poison"


func on_turn_end(game, _ctx: Dictionary) -> void:
	if value <= 0:
		return
	if game != null:
		game.status_damage(owner, value, "Poison", false)
	value = maxi(0, value - 1)


func text() -> String:
	return "Poison %d" % value if value > 0 else ""


func icon_id() -> String:
	return "darkness"


func label() -> String:
	return "Poison"


func number() -> String:
	return str(value)
