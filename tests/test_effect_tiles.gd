extends "res://tests/harness.gd"
## Effect tiles: heal, Fury, Impair, damage, draw, discard. Run:
##   godot --headless -s tests/test_effect_tiles.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Special = preload("res://scripts/special_tiles.gd")


class RecUI extends "res://scripts/null_ui.gd":
	var spawned: Array = []

	func spawn_special(cell: Vector2, kind: String) -> void:
		spawned.append([cell, kind])


func fresh() -> Game:
	var g := Game.new()
	g.ui = RecUI.new()
	g.foe = Foe.new(1)
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	g.specials.clear()
	g.tiles.clear()
	g.pl.hp = 30
	g.pl.max_hp = 50
	g.pl.shield = 0
	g.bat = {"extra_draw": 0}
	g.energy = 20
	g.in_battle = true
	return g


## A move that covers the cell (x, y) with the first half of a flat domino.
func over(x: int, y: int) -> Dictionary:
	return {"x": x, "y": y, "rot": 0, "a": 1, "b": 2}


## Give the board numbers under which these squares have (or have not) a bonus, if they are conditional tiles.
func pick_seed(g: Game, cells: Array, bonus: bool = true) -> void:
	for s in 100000:
		g.tile_seed_override = s
		if cells.all(func(c): return (g.condition_n(c) > 0) == bonus):
			return


## Real plays onto tiles, next to your own base.
func test_played_bonus() -> void:
	var cell: Vector2 = Game.CH["p"] + Vector2(-2, 0)      # a flat domino here touches your base with its second half
	var move := {"x": int(cell.x), "y": int(cell.y), "rot": 0, "a": 3, "b": 3, "i": 0}
	var hp := [0, 0]
	for with_tile in [0, 1]:
		var g := fresh()
		for who in Game.CH:
			for i in Game.CHAR_SIZE:
				for j in Game.CHAR_SIZE:
					g.chars[Game.CH[who] + Vector2(i, j)] = who
		g.hand = [g.make_domino(Dominoes.index_of("Slash"), 3, 3)]
		var n: int = 0
		if with_tile == 1:
			g.tiles[cell] = "attack"
			pick_seed(g, [cell])
			n = g.condition_n(cell)
			expect(g.preview_player_attack(0, move).hp == g.preview_player_attack(0).hp + n, "the damage preview counts the pink tile")
		await g.play_domino(move)
		hp[with_tile] = 500 - g.foe.hp
		if with_tile == 1:
			expect(hp[1] == hp[0] + n and g.pl.value("boost") == 0, "an attack on a pink tile is boosted, once")
	var shields := [0, 0]
	for with_tile in [0, 1]:
		var g := fresh()
		for who in Game.CH:
			for i in Game.CHAR_SIZE:
				for j in Game.CHAR_SIZE:
					g.chars[Game.CH[who] + Vector2(i, j)] = who
		g.pl.max_shield = 99
		g.hand = [g.make_domino(Dominoes.index_of("Guard"), 3, 3)]
		if with_tile == 1:
			g.tiles[cell] = "skill"
			pick_seed(g, [cell])
		await g.play_domino(move)
		shields[with_tile] = g.pl.shield
		if with_tile == 1:
			expect(shields[1] == shields[0] + g.condition_n(cell) and g.pl.value("fortitude") == 0,
					"a skill on a green tile gets its Fortitude, and only that skill (%s)" % str(shields))


func _initialize() -> void:
	Game.board_tiles = true
	# --- the start of a battle
	var g := Game.new()
	var all_ok := true
	for s in 20:
		g.seed_value = 1000 + s
		g.battle_no = 1 + s % 4
		g.start_battle()
		var n := g.specials.size()
		if n < Special.START_MIN or n > Special.START_MAX:
			all_ok = false
		for c in g.specials:
			if g.chars.has(c) or g.tiles.has(c) or not Special.valid(g.specials[c]):
				all_ok = false
			for who in Game.CH:
				var o: Vector2 = Game.CH[who]
				if c.x >= o.x - Special.MARGIN and c.x < o.x + Game.CHAR_SIZE + Special.MARGIN and c.y >= o.y - Special.MARGIN and c.y < o.y + Game.CHAR_SIZE + Special.MARGIN:
					all_ok = false
	expect(all_ok, "2 to 5 effect tiles, away from the characters and off the conditional tiles, in 20 battles")
	g.seed_value = 55
	g.start_battle()
	var first: Dictionary = g.specials.duplicate()
	g.start_battle()
	expect(g.specials == first, "the same battle gets the same effect tiles")

	# --- what each kind does
	g = fresh()
	g.specials[Vector2(6, 2)] = "heal"
	g._trigger_specials(over(4, 2))
	expect(g.pl.hp == 30, "a domino that does not cover the tile does nothing")
	expect(g.specials.has(Vector2(6, 2)), "the tile is still there")
	g._trigger_specials(over(6, 2))
	expect(g.pl.hp == 35 and g.specials.is_empty(), "the second half covering a heal tile heals 5 and uses the tile up")

	g = fresh()
	g.specials[Vector2(2, 2)] = "fury"
	g._trigger_specials(over(2, 2))
	var gain: int = g.special_n(Vector2(2, 2), "fury")
	expect((gain == 2 or gain == 3) and g.pl.value("fury") == gain, "a Fury tile gives 2 or 3 Fury")
	g.specials[Vector2(2, 2)] = "impair"
	g._trigger_specials(over(2, 2))
	expect(g.pl.value("fury") == gain - 1, "an Impair tile takes 1 away")
	for i in gain:
		g.specials[Vector2(2, 2)] = "impair"
		g._trigger_specials(over(2, 2))
	expect(g.pl.value("fury") == -1, "Impair goes below 0")

	g = fresh()
	g.pl.shield = 1
	g.specials[Vector2(2, 2)] = "hurt"
	g._trigger_specials(over(2, 2))
	var pct: int = g.special_n(Vector2(2, 2), "hurt")
	expect(pct >= 5 and pct <= 10 and g.pl.hp == 30 - (roundi(50 * pct / 100.0) - 1) and g.pl.shield == 0,
			"a Spike tile deals 5 to 10 percent of max HP, shield first")

	g = fresh()
	var a = g.make_domino(Dominoes.index_of("Slash"), 1, 1)
	var b = g.make_domino(Dominoes.index_of("Slash"), 2, 2)
	g.stack = [a]
	g.hand = [b]
	g.specials[Vector2(2, 2)] = "draw"
	g._trigger_specials(over(2, 2))
	expect(g.hand.size() == 2 and g.stack.is_empty(), "a Draw tile draws a domino")
	g.specials[Vector2(2, 2)] = "discard"
	g._trigger_specials(over(2, 2))
	expect(g.hand.size() == 1 and g.discard.size() == 1, "a Discard tile discards one at random")
	g.hand.clear()
	g.specials[Vector2(2, 2)] = "discard"
	g._trigger_specials(over(2, 2))
	expect(g.specials.is_empty(), "a Discard tile with an empty hand is simply used up")

	g = fresh()
	g.specials[Vector2(2, 2)] = "heal"
	g.specials[Vector2(3, 2)] = "heal"
	g._trigger_specials(over(2, 2))
	expect(g.pl.hp == 40 and g.specials.is_empty(), "both halves on a tile: both tiles go off")

	# --- what the tiles give the domino put on them
	g = fresh()
	g.tiles[Vector2(2, 2)] = "attack"
	g.tiles[Vector2(3, 2)] = "attack"
	var with_bonus := 0
	for y in 40:
		for x in 50:
			var got: int = g.condition_n(Vector2(x, y))
			if got != 0:
				with_bonus += 1
				if got < 2 or got > 5:
					with_bonus += 100000
	expect(with_bonus > 320 and with_bonus < 480, "about 1 conditional tile in 5 has a bonus of 2 to 5 (%d of 2000)" % with_bonus)
	pick_seed(g, [Vector2(2, 2), Vector2(3, 2)], false)
	expect(g.tile_bonus(over(2, 2)).boost == 0 and g.condition_text(Vector2(2, 2)) == Game.TILE_NAMES["attack"],
			"the others only restrict")
	pick_seed(g, [Vector2(2, 2), Vector2(3, 2)])
	var n: int = g.condition_n(Vector2(2, 2)) + g.condition_n(Vector2(3, 2))
	expect(n >= 4 and n <= 10 and g.tile_bonus(over(2, 2)) == {"boost": n, "fortitude": 0, "enhance": 0},
			"each pink tile gives 2 to 5 Boost, both halves add up")
	g.tiles = {Vector2(2, 2): "skill"}
	expect(g.tile_bonus(over(2, 2)).fortitude == g.condition_n(Vector2(2, 2)), "a green tile gives Fortitude")
	g.tiles.clear()
	g.specials = {Vector2(2, 2): "enhance", Vector2(3, 2): "enhance"}
	expect(g.tile_bonus(over(2, 2)).enhance == 1, "two Enhance tiles under one domino give 1 Enhance")
	var sim_seed = load("res://scripts/solver/sim_game.gd").new()
	sim_seed.load_from(g)
	sim_seed.deal_sample(3)
	expect(sim_seed.condition_n(Vector2(4, 4)) == g.condition_n(Vector2(4, 4)), "the hint's simulation sees the same numbers")
	await test_played_bonus()

	# --- new tiles during a battle
	g = fresh()
	for who in Game.CH:
		for i in Game.CHAR_SIZE:
			for j in Game.CHAR_SIZE:
				g.chars[Game.CH[who] + Vector2(i, j)] = who
	g.occ[Vector2(0, 0)] = {"id": 1, "owner": "p", "pip": 1}
	expect(not g.add_special(Vector2(0, 0), "heal"), "no tile on an occupied square")
	expect(not g.add_special(Game.CH["p"] + Vector2(-1, 0), "heal"), "no tile next to a character")
	g.tiles[Vector2(0, 5)] = "skill"
	expect(not g.add_special(Vector2(0, 5), "heal"), "no tile on a conditional tile")
	expect(g.add_special(Vector2(0, 8), "heal") and not g.add_special(Vector2(0, 8), "fury"), "a free square takes one tile")
	expect(not g.add_special(Vector2(0, 9), "nonsense"), "an unknown kind is refused")

	var ui: RecUI = g.ui
	var spawned := 0
	for s in 60:
		g.specials.clear()
		g.rng.seed = s
		await g._maybe_spawn_special()
		spawned += g.specials.size()
	expect(spawned > 5 and spawned < 40, "about a quarter of the turns spawn a tile (%d of 60)" % spawned)
	expect(ui.spawned.size() == spawned, "the UI is told to pan to each new tile before it appears")
	var cell: Vector2 = ui.spawned[0][0]
	expect(not g.chars.has(cell) and not g.occ.has(cell) and not g.tiles.has(cell), "it appears on a free square")
	g.specials.clear()
	for i in Special.MAX_ON_BOARD:
		g.specials[Vector2(i, 0)] = "heal"
	var before := ui.spawned.size()
	for s in 20:
		g.rng.seed = s
		await g._maybe_spawn_special()
	expect(ui.spawned.size() == before, "no new tiles when the board already holds the most")

	# --- the hint's simulation knows the effect tiles
	g = fresh()
	g.specials[Vector2(6, 2)] = "heal"
	var sim = load("res://scripts/solver/sim_game.gd").new()
	sim.load_from(g)
	expect(sim.specials == g.specials, "the simulation copies the effect tiles")
	var point: Dictionary = sim.keep_point()
	sim._trigger_specials(over(6, 2))
	expect(sim.specials.is_empty() and g.specials.size() == 1, "stepping on one in the simulation does not touch the real board")
	sim.go_back(point)
	expect(sim.specials.has(Vector2(6, 2)), "and going back to a saved point puts the tile back")

	# --- saved and restored
	g = Game.new()
	g.specials.clear()
	g.specials[Vector2(7, 3)] = "draw"
	var st: Dictionary = g.capture_battle_state()
	g.specials.clear()
	g.restore_battle_state(st)
	expect(g.specials == {Vector2(7, 3): "draw"}, "a restored battle has its effect tiles back")
	g.snapshot_turn()
	expect(g.turn_snap.specials == {Vector2(7, 3): "draw"}, "the start-of-turn snapshot keeps them")
	finish()
