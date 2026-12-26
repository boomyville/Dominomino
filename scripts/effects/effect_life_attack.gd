extends "res://scripts/effects/effect_damage.gd"
## An attack that also takes one of your lives if any of it gets through. (Only you have lives to lose this way.)


func act(game, user, target, n: int) -> void:
	if DamageCmd.attack(game, user, target, n).taken > 0 and target == game.pl:
		game.lose_life()
