extends "res://scripts/pick_window.gd"
## The REWARD window (see rewards.gd): the slots of a reward as cards, up to 5, and you take one of them. It is the pick
## window with a wider frame, so five cards fit in two rows. ask() returns the index of the slot taken, or -1 for Skip.


func _ready() -> void:
	super()
	custom_minimum_size = Vector2(760, 0)
