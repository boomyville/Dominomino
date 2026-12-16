extends "res://scripts/effects/effect.gd"
## Discard any number of dominoes of your choice from your hand (the player stops with "Done"), then for each one discarded:
## draw a domino (row key "count": 1, the default, or 0 for no drawing) and gain energy (the number of the effect: 0, 1 or 2).

const Options = preload("res://scripts/options.gd")
var draws := 1


func setup(row: Dictionary) -> void:
	super.setup(row)
	draws = int(row.get("n", 1))


func icon() -> String:
	return "draw"


func caption(_game, _s: int) -> String:
	return ""


func text(_game, s: int) -> String:
	var t := "Discard any number of dominoes from your hand"
	if draws > 0:
		t += ". Draw that many dominoes"
	if value(s) > 0:
		t += (" and gain" if draws > 0 else ". Gain") + " that much energy" + ("" if value(s) == 1 else " x%d" % value(s))
	return t


func apply(game, _domino, s: int) -> void:
	var done := 0
	var shown: Array = game.hand.duplicate()
	if not shown.is_empty():                 # one screen: tick any number, then Discard (or Discard none)
		var picks: Array = await Options.many(game.ui, "Discard dominoes", "Choose any number of dominoes to discard, then press Discard.", shown, 0, shown.size(), "", "Discard", "Discard none")
		done = _discard_chosen(game, Options.items_at(shown, picks))
	_after(game, done, value(s))


func _after(game, done: int, energy_each: int) -> void:
	if done > 0 and draws > 0:
		game.draw(done * draws)
	if done > 0 and energy_each > 0:
		game.gain_energy(done * energy_each)
