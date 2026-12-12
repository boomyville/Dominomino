extends "res://scripts/status/status.gd"
const CreatureCmd = preload("res://scripts/cmd/creature_cmd.gd")
## Regen: at the start of each turn its owner heals that much HP, then Regen goes down by 1.


func _init() -> void:
	id = "regen"


func on_turn_start(game, _ctx: Dictionary) -> void:
	if value <= 0 or game == null:
		return
	CreatureCmd.heal(game, owner, value)
	value = maxi(0, value - 1)


func text() -> String:
	return "Regen %d" % value if value > 0 else ""


func icon_id() -> String:
	return "heal"


func label() -> String:
	return "Regen"


func number() -> String:
	return str(value)
