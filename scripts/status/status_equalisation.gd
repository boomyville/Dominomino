extends "res://scripts/status/status.gd"
## Equalisation: every domino you play costs exactly COST energy, whatever it touches. Matching the pips of the dominoes
## already on the board no longer makes a half free, and a domino with no neighbour is no more expensive. The pips still have
## to match to be allowed (Game.check). Extra costs that are not about pips still apply on top, and so does Paralysis, which
## takes energy away at the start of the turn instead of changing a price.
## It is on or off (numbered() is false), lasts the whole battle and is usually given by an artifact
## ({"on": "battle", "do": "equalisation", "v": 1}, the Equaliser). Game.check does the work.

const COST := 3


func _init() -> void:
	id = "equalisation"


func numbered() -> bool:
	return false


## Is this combatant's dominoes' price fixed?
func is_on() -> bool:
	return value > 0


func text() -> String:
	return "Equalisation" if value > 0 else ""


func icon_id() -> String:
	return "energy"


func label() -> String:
	return "Equalisation"


func number() -> String:
	return ""
