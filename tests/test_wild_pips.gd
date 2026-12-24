extends "res://tests/harness.gd"
## ? (wild) and X (dead) pips.

const Game = preload("res://scripts/game.gd")
const PipSpec = preload("res://scripts/pip_spec.gd")
const Relics = preload("res://scripts/relics/relics.gd")


func _init() -> void:
	super._init()
	var g = Game.new()
	g.new_game(1)
	g.start_battle()
	g.energy = 10
	var w := PipSpec.WILD
	var x := PipSpec.DEAD
	var d = g.make_domino(0, w, 3)
	expect(d.total() == 3 and d.pips_text() == "?|3", "? adds nothing")
	d.uptick()
	d.downtick()
	d.reroll_core(g.rng)
	d.uptick_core(1)
	expect(d.a == w, "? never changes")
	var s = g.make_domino(0, 1, 1)
	s.set_state(d.get_state())
	expect(s.a == w, "? survives a save state")

	# player stands at (11,7): cell (10,7) is next to it; b goes on (9,7)
	g.occ.clear()
	g.placed.clear()
	var at := func(a: int, b: int) -> Dictionary:
		return g.check({"x": 9, "y": 7, "rot": 2, "a": a, "b": b})
	expect(not at.call(w, 3).ok, "? cannot open")
	expect(not at.call(w, w).ok, "?|? cannot open")
	expect(not at.call(3, x).ok, "X cannot open")
	expect(at.call(2, 3).ok, "a normal domino still opens")

	# a domino to the left of the spot: its near half is at (8,7)
	g.place({"x": 7, "y": 7, "rot": 0, "a": 5, "b": 5}, "p")
	var r: Dictionary = at.call(3, w)
	expect(r.ok and r.cost == 3, "touching ? is free, the other half is paid")
	r = at.call(w, w)
	expect(r.ok and r.cost == 0, "?|? needs only one ? touching")
	expect(not at.call(3, x).ok, "X matches nothing")
	expect(not at.call(x, x).ok, "X|X can never be played")
	expect(not at.call(w, 3).ok, "? away from dominoes, 3 against a 5")
	expect(not at.call(w, 5).ok, "? half must be the one touching")
	g.relics.append(Relics.by_id("mysterious_box") if Relics.by_id("mysterious_box") != null else _box())
	r = at.call(w, 5)
	expect(r.ok and r.cost == 0, "Mysterious Box: ? need not touch")

	g.occ.clear()
	g.placed.clear()
	g.place({"x": 7, "y": 7, "rot": 0, "a": 5, "b": w}, "p")
	r = at.call(1, 4)
	expect(r.ok and r.cost == 5, "a number fits a ? but pays full cost")
	expect(not at.call(1, x).ok, "X does not match ?")

	g.occ.clear()
	g.placed.clear()
	g.place({"x": 7, "y": 7, "rot": 0, "a": 5, "b": x}, "p")
	expect(not at.call(1, w).ok and not at.call(1, x).ok, "nothing matches X")

	var junk = g.garbage()
	expect(junk.pips_text() == "X|X" and junk.data.condition == null, "Garbage is X|X")
	finish()


func _box():
	for rel in Relics.build():
		if rel.title == "Mysterious Box":
			return rel
	return null
