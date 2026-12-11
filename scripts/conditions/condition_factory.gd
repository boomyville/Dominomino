extends RefCounted
## Turns a condition id from the catalogue into a Condition object ("" means no condition).
##   "n:<measure>:<op>:<X>[:<Y>]"  a number compared with X (cond_count.gd): plays, hand, HP, shield, intent ...
##   "s:<who>:<op>:<X>:<status>"   a status of you or the enemy (cond_status.gd)
##   "never"                       cannot be played (Garbage)

const Count = preload("res://scripts/conditions/cond_count.gd")
const StatusCond = preload("res://scripts/conditions/cond_status.gd")
const Never = preload("res://scripts/conditions/cond_never.gd")


## Is this a condition id the factory can make?
static func has(id: String) -> bool:
	return id == "never" or Count.valid(id) or StatusCond.valid(id)


static func make(id: String):
	if id == "":
		return null
	var c
	if Count.valid(id):
		c = Count.new()
	elif StatusCond.valid(id):
		c = StatusCond.new()
	elif id == "never":
		c = Never.new()
	else:
		push_error("unknown play condition: " + id)
		return null
	c.configure(id)
	return c
