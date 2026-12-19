extends "res://scripts/status/status.gd"
## Induction: every attack domino you play gives you that much energy (the energy is gained as the domino lands, so
## it can pay for the next one). It does not wear off. Given by the Dynamo.


func _init() -> void:
	id = "induction"


func on_domino_played(game, ctx: Dictionary) -> void:
	if value <= 0 or game == null or owner != game.pl or not ctx.get("attack", false):
		return
	game.gain_energy(value)


func text() -> String:
	return "Induction %d" % value if value > 0 else ""


func icon_id() -> String:
	return "lightning"


func label() -> String:
	return "Induction"


func number() -> String:
	return str(value)
