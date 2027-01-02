extends "res://scripts/status/status.gd"
## Strikepower: every attack domino with "Strike" in its name does this much more damage, for the rest of the battle.


func _init() -> void:
	id = "strikepower"


func modify_damage_additive(_base: int, ctx: Dictionary) -> int:
	return value if is_source(ctx) and ctx.get("strike", false) else 0


func icon_id() -> String:
	return "damage"


func text() -> String:
	return "Strikepower %d" % value if value > 0 else ""


func label() -> String:
	return "Strikepower"


func number() -> String:
	return "+%d" % value
