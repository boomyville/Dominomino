extends "res://scripts/effects/effect.gd"
## Put a status on you or on the enemy. One class serves every effect of that shape; each kind is a row of KINDS:
##   status   the status that changes (Impair is Fury going down, so it uses "fury")
##   sign     +1 adds the number, -1 takes it away
##   enemy    true when it lands on the enemy (the camera pans there)
##   text     the line on the card, %d is the number
##   icon     optional: the icon id when it is not the kind (Berserk wears the Fury icon)
## It always takes part in the damage preview (the change is made to the copies), so a domino that gives itself
## Impair before its hit shows the lower damage. A status that does not change damage (Berserk) just changes nothing there.
## To add another of this shape: a row here, the kind in effect_factory.gd and the status in combatant.gd.

const KINDS := {
	"fury": {"status": "fury", "sign": 1, "text": "Gain %d Fury"},
	"power": {"status": "power", "sign": 1, "text": "Gain %d Power"},
	"boost": {"status": "boost", "sign": 1, "text": "Gain %d Boost"},
	"impS": {"status": "fury", "sign": -1, "text": "Apply %d Impair to yourself"},
	"impE": {"status": "fury", "sign": -1, "enemy": true, "text": "Apply %d Impair to the enemy"},
	"berserk": {"status": "berserk", "sign": 1, "icon": "fury", "text": "Apply %d Berserk to yourself (only attack dominoes can be played)"},
}


func text(_game, s: int) -> String:
	return KINDS[kind].text % value(s)


func icon() -> String:
	return KINDS[kind].get("icon", kind)


func targets_enemy() -> bool:
	return KINDS[kind].get("enemy", false)


func apply(game, _domino, s: int) -> void:
	var row: Dictionary = KINDS[kind]
	PowerCmd.apply(game, game.foe if targets_enemy() else game.pl, row.status, row.sign * value(s))


func preview(_game, _domino, s: int, sim: Dictionary) -> void:
	var row: Dictionary = KINDS[kind]
	PowerCmd.apply(null, sim.foe if targets_enemy() else sim.pl, row.status, row.sign * value(s), true)
