extends RefCounted
## The record of one simulated run: every decision that was made, in order. With the seed (and the gauntlet settings) it is a whole
## run that can be played again exactly: the same seed and the same decisions give the same run (the game is deterministic).
## Entries (each has "t"):
##   choose  {pick: [indexes]}                 a choice window, or a choice a domino asked for in a battle
##   event   {option}                          the option taken at an event
##   buy     {i, target, equip}                a purchase in the shop: item i, the domino or weapon it was used on (index in the list of
##                                             the ones that could be upgraded, -1 none), whether the weapon bought was equipped
##   shop_end                                  the visit to the shop is over
##   play    {m: {x, y, rot, a, b, i}, key}    a domino played: hand index i, the place, and which domino it was (sim_key.gd) for people
##   end                                       the turn ended
##   giveup                                    the battle lasted too long and the run was stopped
## While replaying, take() hands the entries back in the same order; if one is not what the game asks for, `broken` is set (the game
## is not the same as when it was recorded, for instance after a balance change).

const VERSION := 1

var entries: Array = []
var replaying := false
var cursor := 0
var broken := false
var side := Callable()     # applies a "gear" entry (a person changing weapon or artifact can do that between any two decisions)


func _sides() -> void:
	while replaying and cursor < entries.size() and str(entries[cursor].t) == "gear":
		cursor += 1
		if side.is_valid():
			side.call(entries[cursor - 1])


func add(e: Dictionary) -> void:
	if not replaying:
		entries.append(e)


## The next entry, which must be of this kind; null when it is not (and `broken` is set).
func take(kind: String):
	_sides()
	if cursor >= entries.size() or str(entries[cursor].t) != kind:
		broken = true
		return null
	cursor += 1
	return entries[cursor - 1]


func peek() -> Dictionary:
	_sides()
	return entries[cursor] if cursor < entries.size() else {}


## JSON turns integers into floats: make them integers again where it matters.
static func ints(a) -> Array:
	var out := []
	for v in a:
		out.append(int(v))
	return out


static func move(m: Dictionary) -> Dictionary:
	return {"x": int(m.x), "y": int(m.y), "rot": int(m.rot), "a": int(m.a), "b": int(m.b), "i": int(m.i)}


func plays() -> int:
	var n := 0
	for e in entries:
		if e.t == "play":
			n += 1
	return n
