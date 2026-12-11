extends "res://scripts/status/status.gd"
## Burn: each time its owner finishes an attack, it takes damage equal to its Burn (shield blocks it), then Burn goes
## down by 1. It also goes down by 1 each time you end a turn.


func _init() -> void:
	id = "burn"


func after_attack(game, ctx: Dictionary) -> void:
	if game == null or value <= 0 or not is_source(ctx):
		return            # (previews run attacks on copies with no game: Burn does nothing there)
	game.status_damage(owner, value, "Burn", true)
	value = maxi(0, value - 1)


func on_turn_end(_game, _ctx: Dictionary) -> void:
	value = maxi(0, value - 1)


func text() -> String:
	return "Burn %d" % value if value > 0 else ""


func icon_id() -> String:
	return "fire"


func label() -> String:
	return "Burn"


func number() -> String:
	return str(value)
