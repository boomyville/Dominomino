extends "res://scripts/classes/hero.gd"


func _init() -> void:
	id = "ranger"
	title = "Ranger"
	blurb = "Shoots arrows from the hand. Starts with a Wooden Bow."
	categories = ["ranger", "archer",
			"defensive", "gambler", "draw", "discard", "self-harm", "fury", "thorn", "debuff"]
	weapon = "wooden_bow"
	wtype = "bow"
	starter_deck = [["Shoot", 3], ["Wooden Arrow", 3], ["Defend", 3], ["Block", 2], ["Accumulate", 1]]
