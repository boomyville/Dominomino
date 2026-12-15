extends "res://scripts/status/status.gd"
## Double Damage: your next attack deals double damage. It does not wear off with time; every attack you make uses up 1 stack
## (with 2 stacks the next 2 attacks are doubled).


func _init() -> void:
	id = "doubled"


func modify_damage_multiplicative(_n: int, ctx: Dictionary) -> float:
	return 2.0 if value > 0 and is_source(ctx) else 1.0


func after_attack(_game, ctx: Dictionary) -> void:
	if value > 0 and is_source(ctx):
		value -= 1


func text() -> String:
	return "Double Damage %d" % value if value > 0 else ""


func icon_id() -> String:
	return "damage"


func label() -> String:
	return "Double Damage"


func number() -> String:
	return str(value)
