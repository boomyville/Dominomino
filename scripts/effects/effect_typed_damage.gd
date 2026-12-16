extends "res://scripts/effects/effect_per.gd"
## Deal damage for every domino of one type ("ty": attack or skill) in your hand (this domino does not count).

var ty := "skill"


func setup(row: Dictionary) -> void:
	super.setup(row)
	ty = row.get("ty", "skill")


func icon() -> String:
	return "dmg"


func count(game, domino, _sim = null) -> int:
	var n := 0
	for d in game.hand:
		if d != domino and d.type() == ty:
			n += 1
	return n


func line(_game, _domino, s: int) -> String:
	return "Deal %d damage for every %s in your hand" % [value(s), ty]
