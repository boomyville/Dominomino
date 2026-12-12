extends "res://scripts/status/status.gd"
## A status that goes down by 1 each time its owner's turn ends: yours when you end the turn, the enemy's once it has
## acted (Game.end_turn calls foe_turn_end). Enfeeble, Vulnerable and Stun are this.


func on_turn_end(game, _ctx: Dictionary) -> void:
	if game != null and owner == game.pl:
		_decay()


func foe_turn_end() -> void:
	_decay()


func _decay() -> void:
	value = maxi(0, value - 1)


func number() -> String:
	return str(value)
