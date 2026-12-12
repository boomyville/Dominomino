extends "res://scripts/status/status.gd"
## Thorns: whoever hits its owner with a contact attack takes this much damage (shield blocks it) for every hit. Lasts
## the whole battle. A domino with "contact": false (ranged) does not trigger it; the enemy's attacks always do.
## DamageCmd.attack does the damage.


func _init() -> void:
	id = "thorns"


func text() -> String:
	return "Thorns %d" % value if value > 0 else ""


func icon_id() -> String:
	return "spiked_buckler"


func label() -> String:
	return "Thorns"


func number() -> String:
	return str(value)
