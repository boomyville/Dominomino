extends "res://tests/harness.gd"
## The hand's outlines: playable dominoes are marked from the start of a battle, without a click.
##   godot --headless -s tests/test_hand_outline.gd

const Outline = preload("res://scripts/domino_outline.gd")


func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var g = main.game
	g.start_battle()
	main._refresh_ui()
	await create_timer(3.0).timeout
	var views: Array = main.hud.views
	var ok: bool = views.size() == g.hand.size() and views.size() > 0
	var any := false
	for i in views.size():
		ok = ok and views[i].playable == g.can_play(i)
		any = any or views[i].playable
		ok = ok and (views[i].outline.style == {}) == (not views[i].playable)
	expect(any, "something can be played on the first turn")
	expect(ok, "every hand domino that can be played is outlined before any click")
	main.sel = 0
	main._refresh_ui()
	await create_timer(0.2).timeout
	expect(views[0].outline.style == Outline.SELECTED, "the selected domino has the red outline")
	# free: a domino whose two halves can each touch one of your dominoes. Build a board of blanks until such a spot exists.
	var d = g.hand[0]
	d.a = 1
	d.b = 1
	g._cache.clear()
	expect(not g.can_play_free(0), "nothing is free on an empty board")
	for n in 12:
		if g.can_play_free(0):
			break
		var done := false
		for x in g.N - 1:
			for y in g.N:
				var m := {"x": x, "y": y, "rot": 0, "a": 1, "b": 1}
				if not done and g.check(m).ok:
					g.place(m, "p")
					g._cache.clear()
					done = true
	expect(g.can_play_free(0), "a spot that costs no energy is found")
	main._refresh_ui()
	await create_timer(0.2).timeout
	main.sel = -1
	main._refresh_ui()
	await create_timer(0.2).timeout
	expect(views[0].outline.style == Outline.FREE, "a free domino is outlined green")
	finish()
