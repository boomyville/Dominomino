extends "res://scripts/effects/effect.gd"
## Put after an attack: if the enemy is still alive, you lose lives. The number is how many (99 or more: all of them, you die).


func icon() -> String:
	return "life"


func text(_game, s: int) -> String:
	return "If this does not kill the enemy, you die" if value(s) >= 99 else "If this does not kill the enemy, lose %d lives" % value(s)


func apply(game, _domino, s: int) -> void:
	if game.foe.hp > 0:
		_lose(game, value(s))


func _lose(game, n: int) -> void:
	for i in mini(n, game.lives):
		game.lose_life()
	game.ui.refresh()
