extends "res://tests/harness.gd"
## Marks on dominoes: Burned, Electrified, Frostbite, Petrified. Run:
##   godot --headless -s tests/test_domino_marks.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Marks = preload("res://scripts/marks.gd")


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	g.pl.hp = 50
	g.pl.max_hp = 50
	g.pl.shield = 0
	g.bat = {"extra_draw": 0}
	g.energy = 20
	g.in_battle = true
	return g


## A hand domino with these pips (a Slash), and a move that puts it with its first half at (x, y), lying flat (rot 0).
func hd(g: Game, a: int, b: int):
	var d = g.make_domino(Dominoes.index_of("Slash"), a, b)
	g.hand.append(d)
	return d


## Put a domino on the board for the test (no effects): returns its id.
func put(g: Game, x: int, y: int, a: int, b: int, kind := "", n := 0, rot := 0) -> int:
	var d = g.make_domino(Dominoes.index_of("Slash"), a, b)
	if kind != "":
		d.mark = kind
		d.mark_n = n
	g.place({"x": x, "y": y, "rot": rot, "a": a, "b": b}, "p", d)
	return g.uid


func move(g: Game, i: int, x: int, y: int, rot := 0) -> Dictionary:
	var d = g.hand[i]
	return {"i": i, "x": x, "y": y, "rot": rot, "a": d.a, "b": d.b}


func _initialize() -> void:
	# --- rules of the mark itself
	var g := fresh()
	var d = hd(g, 1, 2)
	expect(g.mark_domino(d, "burned", 3) and d.mark == "burned" and d.mark_n == 3, "a domino can be marked")
	expect(not g.mark_domino(d, "petrified", 2) and d.mark == "burned" and d.mark_n == 3, "a marked domino cannot get a second mark")
	expect(not g.mark_domino(hd(g, 1, 1), "burned", 0) and not g.mark_domino(hd(g, 1, 1), "nonsense", 2), "0 or an unknown mark does nothing")
	var st: Dictionary = d.get_state()
	var e = g.make_domino(Dominoes.index_of("Slash"))
	e.set_state(st)
	expect(e.mark == "burned" and e.mark_n == 3, "marks are saved with the domino")
	# --- it ticks down at the start of the turn, in hand and on the board
	g = fresh()
	d = hd(g, 1, 2)
	g.mark_domino(d, "frostbite", 2)
	var pid := put(g, 5, 5, 3, 3, "burned", 1)
	g._tick_marks()
	expect(d.mark_n == 1 and g.placed_mark(pid).k == "", "hand mark 2 -> 1, board mark 1 -> gone")
	g._tick_marks()
	expect(d.mark == "" and d.mark_n == 0, "and gone at 0")
	# --- Petrified: cannot be played
	g = fresh()
	d = hd(g, 1, 2)
	g.mark_domino(d, "petrified", 2)
	expect(not g.cond_ok(0) and not g.can_play(0) and g.block_reason(0).begins_with("Petrified"), "Petrified: cannot be played")
	g._tick_marks()
	g._tick_marks()
	expect(g.can_play(0), "and can after it wears off")
	# --- Burned: its own cost, with Invincibility, and shield blocks it
	g = fresh()
	d = hd(g, 1, 2)
	g.mark_domino(d, "burned", 4)
	var spot := _free_spot(g, 0)
	var ck := g.check_p(spot)
	expect(ck.ok, "a burned domino can be placed: %s" % str(ck))
	g.pl.shield = 3
	await g.play_domino(spot)
	expect(g.pl.hp == 49 and g.pl.shield == 0, "Burned 4 with 3 shield: 1 HP lost (hp %d shield %d)" % [g.pl.hp, g.pl.shield])
	var placed_id: int = g.placed.back().id
	expect(g.placed_mark(placed_id).k == "burned" and g.placed_mark(placed_id).n == 4, "it keeps its mark on the board")
	g = fresh()
	d = hd(g, 1, 2)
	g.mark_domino(d, "burned", 4)
	g.pl.add("invincibility", 1)
	await g.play_domino(_free_spot(g, 0))
	expect(g.pl.hp == 50 and g.pl.value("invincibility") == 0, "Invincibility is used up by Burned")
	# --- Burned spreads: a new domino played next to burned ones pays and catches the sum
	g = fresh()
	var b1 := put(g, 6, 6, 3, 4, "burned", 3)
	hd(g, 4, 5)
	var nb := _spot_next_to(g, 0, b1)
	expect(not nb.is_empty() and g.check_p(nb).ok, "found a spot next to the burned domino")
	await g.play_domino(nb)
	expect(g.pl.hp == 47, "played next to Burned 3: lost 3 HP (hp %d)" % g.pl.hp)
	var caught: Dictionary = g.placed_mark(g.placed.back().id)
	expect(caught.k == "burned" and caught.n == 3, "and it is Burned 3 now: %s" % str(caught))
	# --- a domino that is already marked pays but keeps its own mark
	g = fresh()
	b1 = put(g, 6, 6, 3, 4, "burned", 2)
	var other = hd(g, 4, 5)
	g.mark_domino(other, "electrified", 1)
	nb = _spot_next_to(g, 0, b1)
	await g.play_domino(nb)
	expect(g.pl.hp == 48 and g.placed_mark(g.placed.back().id).k == "electrified", "it pays the burn but keeps Electrified")
	# --- Electrified: unlock cost, neighbour tax after, never below 0
	g = fresh()
	d = hd(g, 1, 2)
	g.mark_domino(d, "electrified", 3)
	spot = _free_spot(g, 0)
	g.energy = 5
	expect(g.check_p(spot).cost == 6, "cost = the pips (3) + 3 to unlock: %d" % g.check_p(spot).cost)
	expect(not g.check_p(spot).ok, "5 energy is not enough")
	g.energy = 6
	expect(g.check_p(spot).ok, "6 is")
	g = fresh()
	var e1 := put(g, 6, 6, 3, 4, "electrified", 3)
	hd(g, 4, 5)
	g.energy = 6
	nb = _spot_next_to(g, 0, e1)
	await g.play_domino(nb)
	expect(g.energy == 0, "paid the cost (the matched half is free), then lost the rest to 0: %d" % g.energy)
	# --- Frostbite
	g = fresh()
	var f1 := put(g, 6, 6, 3, 4, "frostbite", 2)
	hd(g, 4, 5)
	nb = _spot_next_to(g, 0, f1)
	expect(nb.is_empty() or not g.check_p(nb).ok, "no domino can be played next to a frostbitten one")
	g = fresh()
	var plain := put(g, 6, 6, 3, 4)
	var plain2 := put(g, 8, 6, 5, 5)
	d = hd(g, 4, 5)
	g.mark_domino(d, "frostbite", 2)
	expect(g.check(_between(g, d, plain, plain2)).ok == false, "a frostbitten domino cannot touch two dominoes")
	# --- the badge / tint data and the tooltip
	expect(Marks.tooltip("burned", 3).begins_with("Burned 3:") and Marks.tooltip("burned", 0) == "", "tooltip text")
	expect(Marks.short("petrified", 2) == "Petrified 2: cannot be played", "short text")
	d = hd(fresh(), 2, 2)
	d.mark = "frostbite"
	d.mark_n = 2
	expect(load("res://scripts/domino_art.gd").sides(d).mark == "frostbite", "the picture knows the mark")
	expect(load("res://scripts/glossary.gd").for_domino(d).has("frostbite"), "the info panel explains the mark")
	# --- the hint's simulation knows the marks
	var SimGame = load("res://scripts/solver/sim_game.gd")
	var Solver = load("res://scripts/solver/solver.gd")
	g = fresh()
	var marked = hd(g, 2, 3)
	g.mark_domino(marked, "burned", 4)
	hd(g, 1, 1)
	var sim = SimGame.new()
	sim.load_from(g)
	expect(sim.hand[0].mark == "burned" and sim.hand[0].mark_n == 4 and sim.hand[1].mark == "", "the simulation's dominoes keep their marks")
	var pt: Dictionary = sim.keep_point()
	sim.hand[0].mark_n = 1
	sim.go_back(pt)
	expect(sim.hand[0].mark_n == 4, "and going back to a saved point restores them")
	var s = Solver.new()
	s.begin(g)
	s.time_limit = 3000
	while not s.step(50):
		pass
	var cost_seen := false
	for mode in Solver.MODES:
		var plan = s.results()[mode]
		if plan.m.taken >= 4 and plan.steps.size() > 0:
			cost_seen = true
	var cheapest = s.results().defend
	expect(cost_seen or cheapest.m.taken == 0, "a plan that plays the Burned domino pays its HP (or the defensive plan leaves it)")
	finish()


## A legal spot for hand domino i (anywhere on the board): the first one found.
func _free_spot(g: Game, i: int) -> Dictionary:
	for r in 4:
		var dm := Game.dims(r)
		for x in range(0, Game.N - int(dm.x) + 1):
			for y in range(0, Game.N - int(dm.y) + 1):
				var m := {"i": i, "x": x, "y": y, "rot": r, "a": g.hand[i].a, "b": g.hand[i].b}
				if g.check_p(m).ok:
					return m
	return {}


## A legal spot for hand domino i that touches the board domino with this id.
func _spot_next_to(g: Game, i: int, id: int) -> Dictionary:
	for r in 4:
		var dm := Game.dims(r)
		for x in range(0, Game.N - int(dm.x) + 1):
			for y in range(0, Game.N - int(dm.y) + 1):
				var m := {"i": i, "x": x, "y": y, "rot": r, "a": g.hand[i].a, "b": g.hand[i].b}
				var ck := g.check_p(m)
				if ck.ok and ck.touches.has(id):
					return m
	return {}


## A spot that would touch both dominoes, if there is one (the check says why not otherwise).
func _between(g: Game, d, id1: int, id2: int) -> Dictionary:
	for r in 4:
		var dm := Game.dims(r)
		for x in range(0, Game.N - int(dm.x) + 1):
			for y in range(0, Game.N - int(dm.y) + 1):
				var m := {"x": x, "y": y, "rot": r, "a": d.a, "b": d.b, "mark": d.mark, "mark_n": d.mark_n}
				var ck := g.check(m)
				if ck.has("touches") and ck.touches.has(id1) and ck.touches.has(id2):
					return m
	return {"x": 0, "y": 0, "rot": 0, "a": d.a, "b": d.b, "mark": d.mark, "mark_n": d.mark_n}
