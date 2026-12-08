extends "res://scripts/conditions/condition.gd"
## Hold a number of dominoes (this one counts). One class for the ids "hand6" (6 or more), "hand4" (4 or more)
## and "handLe3" (3 or fewer); the Loose Grip artifact ignores them (hand_size). Add a rule here to add a sibling.

const RULES := {"hand6": [6, 99], "hand4": [4, 99], "handLe3": [0, 3]}     # id: [at least, at most]

var least := 0
var most := 99


func configure(rule_id: String) -> void:
	id = rule_id
	least = RULES[rule_id][0]
	most = RULES[rule_id][1]
	text = "you hold %d or fewer dominoes" % most if most < 99 else "you hold %d or more dominoes" % least
	hand_size = true


func met(game, _i: int) -> bool:
	var n: int = game.hand.size()
	return n >= least and n <= most
