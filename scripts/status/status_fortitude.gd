extends "res://scripts/status/status.gd"
## Fortitude: every time its owner gains shield the shield is higher by the Fortitude. It never wears off in the battle.


func _init() -> void:
	id = "fortitude"


func modify_shield_final(n: int, ctx: Dictionary) -> int:
	return n + value if value > 0 and ctx.get("target") == owner else n


func text() -> String:
	return "Fortitude +%d" % value if value > 0 else ""


func icon_id() -> String:
	return "shield"


func label() -> String:
	return "Fortitude"


func number() -> String:
	return "+%d" % value
