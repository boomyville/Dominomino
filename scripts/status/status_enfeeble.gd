extends "res://scripts/status/status_decaying.gd"
## Enfeeble: the shield its owner gains is halved (rounded up). Goes down by 1 each turn.


func _init() -> void:
	id = "enfeeble"

func modify_shield_final(n: int, ctx: Dictionary) -> int:
	return (n + 1) / 2 if value > 0 and ctx.get("target") == owner else n


func text() -> String:
	return "Enfeeble %d" % value if value > 0 else ""


func icon_id() -> String:
	return "shield"


func label() -> String:
	return "Enfeeble"
