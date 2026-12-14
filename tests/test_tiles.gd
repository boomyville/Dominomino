extends "res://tests/harness.gd"
## Conditional tiles: light green takes skills only, pink takes attacks only. Run:
##   godot --headless -s tests/test_tiles.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")


func fresh() -> Game:
	var g := Game.new()
	g.specials.clear()           # the battle may have put an effect tile where these tests place their dominoes
	g.foe = Foe.new(1)
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	g.bat = {"extra_draw": 0}
	g.energy = 20
	g.in_battle = true
	for who in Game.CH:
		for i in Game.CHAR_SIZE:
			for j in Game.CHAR_SIZE:
				g.chars[Game.CH[who] + Vector2(i, j)] = who
	return g


func _initialize() -> void:
	Game.board_tiles = true
	var g := fresh()
	g.seed_value = 12345
	g.battle_no = 2
	g.roll_tiles()
	var sk := 0
	var at := 0
	var bad := 0
	for c in g.tiles:
		if g.tiles[c] == "skill":
			sk += 1
		else:
			at += 1
		if g.chars.has(c):
			bad += 1
		for who in Game.CH:
			var o: Vector2 = Game.CH[who]
			if c.x >= o.x - 1 and c.x <= o.x + Game.CHAR_SIZE and c.y >= o.y - 1 and c.y <= o.y + Game.CHAR_SIZE:
				bad += 1
	expect(sk == Game.TILES_EACH and at == Game.TILES_EACH, "6 green and 6 pink tiles")
	expect(bad == 0, "no tile on or next to a character")
	var first: Dictionary = g.tiles.duplicate()
	g.roll_tiles()
	expect(g.tiles == first, "the same battle always gets the same tiles")
	g.battle_no = 3
	g.roll_tiles()
	expect(g.tiles != first, "another battle gets other tiles")

	# the rule: a move that covers a tile of the other kind is refused
	g = fresh()
	var slash = g.make_domino(Dominoes.index_of("Slash"), 0, 0)       # an attack
	var guard = g.make_domino(Dominoes.index_of("Iron Guard"), 0, 0)       # a skill (no damage)
	g.hand = [slash, guard]
	expect(slash.type() == "attack" and guard.type() == "skill", "Slash is an attack and Guard a skill")
	var o: Vector2 = Game.CH["p"]
	var x := int(o.x) - 2           # a flat domino whose right half touches the player's base
	var y := int(o.y)
	var m0 := {"i": 0, "x": x, "y": y, "rot": 0, "a": 0, "b": 0}
	var m1 := {"i": 1, "x": x, "y": y, "rot": 0, "a": 0, "b": 0}
	g.tiles.clear()
	g.specials.clear()
	expect(g.check_p(m0).ok and g.check_p(m1).ok, "no tiles: both can go there")
	g.tiles[Vector2(x, y)] = "skill"
	expect(not g.check_p(m0).ok and g.check_p(m0).why == "Green tile: skills only", "an attack cannot cover a green tile")
	expect(g.check_p(m1).ok, "a skill can cover a green tile")
	g.tiles.clear()
	g.tiles[Vector2(x + 1, y)] = "attack"
	expect(g.check_p(m0).ok, "an attack can cover a pink tile")
	expect(not g.check_p(m1).ok and g.check_p(m1).why == "Pink tile: attacks only", "a skill cannot cover a pink tile")
	var oc: Vector2 = Game.CH["c"]
	g.tiles.clear()
	g.tiles[Vector2(oc.x + Game.CHAR_SIZE, oc.y)] = "attack"
	var mc := {"type": "skill", "x": int(oc.x) + Game.CHAR_SIZE, "y": int(oc.y), "rot": 0, "a": 0, "b": 0}
	expect(g.check(mc, true, "c").ok, "the computer's dominoes ignore the tiles")
	expect(not g.check(mc, true, "p").ok, "the same spot is refused for the player (wrong base or tile)")
	g.tiles.clear()
	g.tiles[Vector2(x + 1, y)] = "attack"
	expect(g.check({"x": x, "y": y, "rot": 0, "a": 0, "b": 0}).ok, "a move without a domino type has no tile rule")

	# can_play knows about the tiles: a skill with every legal spot pink cannot be played
	g.tiles.clear()
	for yy in Game.N:
		for xx in Game.N:
			g.tiles[Vector2(xx, yy)] = "attack"
	g._cache.clear()
	expect(not g.can_play(1) and g.can_play(0), "with pink everywhere a skill cannot be played, an attack can")

	# a saved battle gets the same tiles back
	g = fresh()
	g.seed_value = 777
	g.battle_no = 4
	g.roll_tiles()
	var t1: Dictionary = g.tiles.duplicate()
	g.tiles.clear()
	g.roll_tiles()
	expect(g.tiles == t1, "rolling again from the same seed restores the tiles")
	finish()
