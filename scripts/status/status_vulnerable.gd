extends "res://scripts/status/status_decaying.gd"
## Vulnerable: its owner takes 50% more damage from attacks (rounded up). Goes down by 1 each turn.


func _init() -> void:
	id = "vulnerable"

func modify_damage_received(n: int, ctx: Dictionary) -> int:
	return (n * 3 + 1) / 2 if value > 0 and ctx.get("target") == owner else n


func text() -> String:
	return "Vulnerable %d" % value if value > 0 else ""


func icon_id() -> String:
	return "damage"


func label() -> String:
	return "Vulnerable"
