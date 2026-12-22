extends "res://tests/harness.gd"
## Tests for the order the board is drawn in: the battlers stand on the ground and the placed dominoes lie flat on it, so the
## battlers are always above every domino (also while one lunges across the board to attack), and the one further forward on
## the screen is drawn last. Run:
##   godot --headless -s tests/test_draw_order.gd

const Game = preload("res://scripts/game.gd")



func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var g = main.game
	g.start_battle()
	g.placed.clear()
	var cp: Vector2 = Game.CH["p"]
	var cc: Vector2 = Game.CH["c"]
	# dominoes on both battlers' spots, in front of the player, behind the enemy and in the middle of the board
	for pos in [cp, cp + Vector2(2, 2), cc, cc - Vector2(1, 1), Vector2(4, 4), Vector2(2, 6)]:
		g.placed.append({"x": int(clampf(pos.x, 0, Game.N - 2)), "y": int(clampf(pos.y, 0, Game.N - 2)), "rot": 0, "a": 1, "b": 2, "owner": "p"})
	var order: Array = main.draw_order()
	var n: int = g.placed.size()
	expect(order.size() == n + 2, "everything is drawn once: %d dominoes and 2 battlers" % n)
	var last_two: Array = order.slice(n)
	expect(last_two.all(func(it): return it.has("ch")) and order.slice(0, n).all(func(it): return not it.has("ch")), "every domino is drawn before the battlers")
	expect(last_two[0].ch == "c" and last_two[1].ch == "p", "at rest the enemy (further back) is drawn first")
	# the enemy lunges all the way past the player
	var lunge := Vector2(0, 400)
	main.chor.actors["c"].offset = lunge
	order = main.draw_order()
	expect(order[n].ch == "p" and order[n + 1].ch == "c", "a lunging enemy that is further forward than the player is drawn after it")
	expect(order.slice(0, n).all(func(it): return not it.has("ch")), "and still after every domino")
	main.chor.actors["c"].offset = Vector2.ZERO
	main.chor.actors["p"].offset = Vector2(0, -400)
	order = main.draw_order()
	expect(order[n].ch == "p" and order[n + 1].ch == "c", "a lunging player that is further back than the enemy is drawn before it")
	main.chor.actors["p"].offset = Vector2.ZERO
	# a hint domino is sorted with the placed ones, so a domino in front of it covers it
	g.placed.clear()
	g.placed.append({"x": 4, "y": 6, "rot": 0, "a": 1, "b": 2, "owner": "p"})
	main.hint = {"steps": [{"m": {"x": 4, "y": 5, "rot": 0, "a": 3, "b": 4}}]}
	order = main.draw_order()
	expect(order.size() == 4 and order[0].has("hint") and order[1].y == 6, "a hint behind a domino is drawn before it")
	main.hint = null
	g.placed.clear()
	order = main.draw_order()
	expect(order.size() == 2, "an empty board is just the battlers")
	finish()
