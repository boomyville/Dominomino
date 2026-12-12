extends "res://scripts/status/status.gd"
## Echo: the next domino you play is played twice (its effects run again). Each domino played uses up 1
## (Game._resolve_play). A domino that gives Echo is not itself echoed.


func _init() -> void:
	id = "echo"


func text() -> String:
	return "Echo %d" % value if value > 0 else ""


func icon_id() -> String:
	return "reroll"


func label() -> String:
	return "Echo"


func number() -> String:
	return str(value)
