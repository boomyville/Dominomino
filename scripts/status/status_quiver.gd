extends "res://scripts/status/status.gd"
## Magic Quiver: at the start of your turn, a Phantom Arrow goes into your hand for every stack. Lasts the whole battle.


func _init() -> void:
	id = "quiver"


func on_turn_start(game, _ctx: Dictionary) -> void:
	if value <= 0 or game == null or owner != game.pl:
		return
	for i in value:
		var d = game.make_named("Phantom Arrow")
		d.origin = "created"
		if not game.add_to_hand(d, "top"):
			break


func text() -> String:
	return "Magic Quiver %d" % value if value > 0 else ""


func icon_id() -> String:
	return "draw"


func label() -> String:
	return "Quiver"


func number() -> String:
	return str(value)
