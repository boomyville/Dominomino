extends "res://scripts/effects/effect_per.gd"
## Deal damage for every domino of one type ("ty": attack or skill) you have played this turn (this one counts).

var ty := "attack"


func setup(row: Dictionary) -> void:
	super.setup(row)
	ty = row.get("ty", "attack")


func icon() -> String:
	return "dmg"


## (this domino counts, so there is always at least one)
func count(game, _domino, _sim = null) -> int:
	return maxi(1, game.history.count("domino_played", {"turn": game.history.turn, "attack": ty == "attack"}))


func line(_game, _domino, s: int) -> String:
	return "Deal %d damage for every %s you played this turn, this one included" % [value(s), ty]
