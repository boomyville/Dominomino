extends "res://tests/harness.gd"
## The slanted hand: a long hand parks its dominoes close together at full size, and only the domino itself takes clicks.
##   godot --headless -s tests/test_hand_overlap.gd

const Settings = preload("res://scripts/settings.gd")

var tapped: Array = []


func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	Settings.anim_speed = "instant"
	Settings.slant_hand = true
	var g = main.game
	var hud = main.hud
	hud.hide_title()
	g.start_battle()
	main._refresh_ui()
	await create_timer(0.3).timeout

	await fill(main, 7)
	expect(spacing(hud).all(func(d): return is_equal_approx(d, 104.0)), "a short hand stands a tile apart, as before: %s" % [spacing(hud)])

	await fill(main, 12)
	var views: Array = hud.views
	expect(views.all(func(v): return v.zoom == 2.0), "a full slanted hand is not shrunk")
	expect(spacing(hud).all(func(d): return d < 104.0), "the dominoes of a full hand move together")
	expect(left_edge(views[0]) >= 0.0 and left_edge(views[11]) + 96.0 <= 960.0, "all 12 are on the screen")
	var apart := true
	for i in 11:
		apart = apart and mid(views[i + 1]).x - mid(views[i]).x > hud.slant_touch(0, 0, 2.0)
	expect(apart, "no domino touches its neighbour")

	for v in views:
		v.tapped.connect(func(view): tapped.append(view.index))
	for i in [0, 5, 11]:
		tapped.clear()
		click(mid(views[i]))
		await process_frame
		expect(tapped == [i], "a click on the middle of domino %d taps it: %s" % [i, tapped])
		main.sel = -1
		g.hand[i].ang = 0
		main._refresh_ui()
		await process_frame
		await process_frame
	tapped.clear()
	var corner: Vector2 = views[5].global_position + views[5].domino_center() + Vector2(30, -20)
	click(corner + Vector2(12, 0))
	await process_frame
	expect(not tapped.has(5), "the empty corner of the square round a domino is not the domino: %s" % [tapped])
	expect(not views[5]._has_point(views[5].domino_center() + Vector2(0, 60)), "nor is the room under it")

	for i in [1, 3, 5, 7, 9, 11]:
		g.hand[i].ang = 90
	main.sel = -1
	main._refresh_ui()
	await process_frame
	await process_frame
	expect(views.all(func(v): return v.zoom == 2.0) and left_edge(views[0]) >= 0.0 and mid(views[11]).x + 48.0 <= 960.0, "turned dominoes: still full size and on the screen")

	Settings.slant_hand = false
	main._refresh_ui()
	await process_frame
	await process_frame
	expect(views.all(func(v): return v.custom_minimum_size.x == 48.0 * v.zoom + 8.0 and v._has_point(Vector2(1, 1))), "the flat hand is as it was")
	finish()


## Make the hand n dominoes long, all lying the same way.
func fill(main, n: int) -> void:
	var g = main.game
	while g.hand.size() < n:
		g.hand.append(g.stack.pop_back())
	g.hand.resize(n)
	for d in g.hand:
		d.ang = 0
	main._refresh_ui()
	await create_timer(0.3).timeout


func mid(v) -> Vector2:
	return v.global_position + v.domino_center()


func left_edge(v) -> float:
	return mid(v).x - 48.0


func spacing(hud) -> Array:
	var out := []
	for i in hud.views.size() - 1:
		out.append(mid(hud.views[i + 1]).x - mid(hud.views[i]).x)
	return out


func click(pos: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		root.push_input(e, true)
