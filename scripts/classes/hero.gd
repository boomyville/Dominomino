extends RefCounted
## One playable class. Each class has its own script that fills these in (swordmaster.gd, ranger.gd); add it to
## characters.gd to make it playable.

var id := ""
var title := ""
var blurb := ""
var categories := []       # its class, gear and theme categories: what it can be offered (domino_schema.gd CATEGORIES)
var weapon := ""           # the weapon a run starts with (relics.gd id)
var wtype := ""            # the only weapon type it is offered (rewards, boons, shop)
var starter_deck := []     # [[domino name, copies]]; empty = every "starter" domino the class can use, twice each


func bust_path() -> String:
	return "res://images/event_art/%s_bust.png" % id


## The starting deck as one name per domino ([] = the usual rule, see Game.starter_collection).
func deck_names() -> Array:
	var out := []
	for row in starter_deck:
		for i in row[1]:
			out.append(row[0])
	return out
