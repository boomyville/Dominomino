extends "res://scripts/effects/effect.gd"
## Take the enemy's HP to 0 at once (Death Blow). The number of the effect is how many of the enemy's lives it takes: 1 is one life
## (an enemy on its last life is defeated, one with more lives comes back at full HP), 99 or more kills it for good, whatever
## lives it has left. Shield does not matter. A domino with this effect has the play condition "enemy HP below yours".


func targets_enemy() -> bool:
	return true


func icon() -> String:
	return "life"


func text(_game, s: int) -> String:
	return "Kill the enemy instantly" if value(s) >= 99 else "Take %d of the enemy's lives" % value(s)


func caption(_game, s: int) -> String:
	return "KO" if value(s) >= 99 else str(value(s))


func apply(game, _domino, s: int) -> void:
	if game.foe.hp <= 0:
		return
	if game.foe.player_lives and value(s) < 99 and game.foe.lives > value(s):
		DamageCmd.remove_lives(game, game.foe, value(s))
		return
	DamageCmd.take_lives(game.foe, value(s))
	DamageCmd.lose_hp(game, game.foe, game.foe.hp)
