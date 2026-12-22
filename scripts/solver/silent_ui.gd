extends "res://scripts/null_ui.gd"
## The UI of a simulated battle (sim_game.gd): shows and remembers nothing, and answers "choose a domino" with the choice
## the solver is trying. Every domino of a simulation carries a number in its meta ("sid"), so a choice is remembered by
## domino and not by its place in a list.

var want: Array = []       # sids to choose, one for each pick of the play being tried
var asked: Array = []      # every pick of this play: {list: the dominoes offered, sid: the one chosen}


## The simulation answers a choice with the one the solver is trying. With nothing to try it takes the first domino, or for a
## choice of several as many of the first ones as are allowed.
func _choose(spec: Dictionary) -> Array:
	var list: Array = spec.items
	if list.is_empty():
		return []
	var wanted = want[asked.size()] if asked.size() < want.size() else null
	if int(spec.max) > 1:
		var most := mini(int(spec.max), list.size())
		var out := []
		if wanted is Array:
			for sid in wanted:
				for i in list.size():
					if int(list[i].get_meta("sid", -1)) == sid and not out.has(i) and out.size() < most:
						out.append(i)
			for i in list.size():          # one of them is not there: the same number of others
				if out.size() < mini(wanted.size(), most) and not out.has(i):
					out.append(i)
		else:
			for i in most:
				out.append(i)
		asked.append({"list": list.duplicate(), "sid": out.map(func(i): return int(list[i].get_meta("sid", -1))),
				"min": mini(int(spec.min), most), "max": most})
		return out
	var c := 0
	if wanted != null and not (wanted is Array):
		for i in list.size():
			if int(list[i].get_meta("sid", -1)) == wanted:
				c = i
				break
	asked.append({"list": list.duplicate(), "sid": int(list[c].get_meta("sid", -1))})
	return [c]


func float_text(_who: String, _text: String) -> void:
	pass


func toast(_text: String, _kind: String = "info") -> void:
	pass


func flash() -> void:
	pass


func swing(_who: String) -> void:
	pass


func hit_taken(_who: String, _taken: int, _absorbed: int) -> void:
	pass


func card_entered(_card, _source: String) -> void:
	pass


func card_discarded(_card) -> void:
	pass


func show_upgrades(_items: Array, _heading: String = "") -> void:
	pass
