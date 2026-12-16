extends "res://scripts/null_ui.gd"
## The UI of a simulated battle (sim_game.gd): shows and remembers nothing, and answers "choose a domino" with the choice
## the solver is trying. Every domino of a simulation carries a number in its meta ("sid"), so a choice is remembered by
## domino and not by its place in a list.

var want: Array = []       # sids to choose, one for each pick of the play being tried
var asked: Array = []      # every pick of this play: {list: the dominoes offered, sid: the one chosen}


## The simulation answers a choice of one with the choice the solver is trying, and takes the first dominoes of a choice of several
## (it does not try different ones).
func _choose(spec: Dictionary) -> Array:
	var list: Array = spec.items
	if int(spec.max) > 1:
		var out := []
		for i in mini(int(spec.max), list.size()):
			out.append(i)
		return out
	if list.is_empty():
		return []
	var c := 0
	if asked.size() < want.size():
		for i in list.size():
			if int(list[i].get_meta("sid", -1)) == want[asked.size()]:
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
