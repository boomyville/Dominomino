extends "res://scripts/status/status.gd"
## Invincibility: the next hit of an attack does no damage at all. Each hit uses up 1, so a multi-hit attack uses up
## one per hit. It does not wear off with time. DamageCmd.deal does this.


func _init() -> void:
	id = "invincibility"


func text() -> String:
	return "Invincible %d" % value if value > 0 else ""


func icon_id() -> String:
	return "shield"


func label() -> String:
	return "Invincibility"


func number() -> String:
	return str(value)
