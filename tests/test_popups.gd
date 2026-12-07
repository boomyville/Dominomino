extends SceneTree
## Tests for the popups over the characters (words, gains, damage numbers): they stay where they are in the world when the
## camera moves, they start a little below the point above the head, and the words and gains over one character come one at a
## time. Run:
##   godot --headless -s tests/test_popups.gd

var fails := 0
var checks := 0


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func _clear(hud) -> void:
	for c in hud.floats.get_children():
		c.free()
	hud._status_queue.clear()
	hud._status_next.clear()


func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	var g = main.game
	var hud = main.hud
	g.start_battle()
	main._refresh_ui()
	main._process(0.0)
	_clear(hud)

	# ---- they start below the point above the head
	var top: Vector2 = hud.tag_top("p")
	expect(top.y + hud.POPUP_DROP - 14.0 > hud.POPUP_MIN_Y, "(the player's popups are not near the top clamp: the checks below mean something)")
	main.float_text("p", "Hello")
	hud._show_statuses(Time.get_ticks_msec())
	var f = hud.floats.get_child(0)
	expect(is_equal_approx(f.position.y, top.y + hud.POPUP_DROP - 14.0), "a word starts %d px below where it used to" % int(hud.POPUP_DROP))
	expect(hud.POPUP_DROP >= 20.0 and hud.POPUP_DROP <= 40.0, "the drop is 20 to 40 px")
	_clear(hud)
	main.float_status("c", "shield", "+5 Shield")
	hud._show_statuses(Time.get_ticks_msec())
	top = hud.tag_top("c")
	f = hud.floats.get_child(0)
	expect(is_equal_approx(f.position.y + f.size.y, maxf(top.y + hud.POPUP_DROP - 14.0, hud.POPUP_MIN_Y)), "a gain starts the same distance below")
	_clear(hud)
	main.float_number("c", "-9", "damage")
	top = hud.tag_top("c")
	f = hud.floats.get_child(0)
	expect(is_equal_approx(f.position.y + f.size.y / 2.0, maxf(top.y + hud.POPUP_DROP - 4.0, hud.POPUP_MIN_Y)), "a damage number starts below too")
	_clear(hud)
	main.float_text("c", "High")
	hud._show_statuses(Time.get_ticks_msec())
	f = hud.floats.get_child(0)
	expect(f.position.y >= hud.POPUP_MIN_Y - 0.01 or hud.tag_top("c").y + hud.POPUP_DROP - 14.0 >= hud.POPUP_MIN_Y, "a popup over a head at the top edge of the screen stays on the screen: y = %d" % int(f.position.y))

	# ---- they stay where they are in the world when the camera moves
	for kind in ["word", "gain", "number"]:
		_clear(hud)
		match kind:
			"word": main.float_text("p", "Garbage on your stack")
			"gain": main.float_status("p", "shield", "+5 Shield")
			"number": main.float_number("p", "-5", "damage")
		hud._show_statuses(Time.get_ticks_msec())
		var p = hud.floats.get_child(0)
		var before: Vector2 = p.position
		var shift := Vector2(-120.0, 45.0)
		main.position += shift
		main._process(0.0)
		p._process(0.0)
		expect(p.position.is_equal_approx(before + shift), "a %s moves with the world when the camera pans: %s" % [kind, str(p.position - before)])
		main.position -= shift
		main._process(0.0)
		p._process(0.0)
		expect(p.position.is_equal_approx(before), "and comes back with it when the camera resets (%s)" % kind)

	# ---- one at a time over each character
	_clear(hud)
	var now := Time.get_ticks_msec()
	main.float_text("p", "A")
	main.float_status("p", "shield", "+5 Shield")
	main.float_text("p", "C")
	main.float_text("c", "X")
	hud._show_statuses(now)
	expect(hud.floats.get_child_count() == 2, "only one popup for each character at first (2 characters: %d)" % hud.floats.get_child_count())
	hud._show_statuses(now + 50)
	expect(hud.floats.get_child_count() == 2, "the next one waits")
	var gap: int = int(hud._status_next["p"]) - now
	expect(gap > 300, "it waits for the one before to be mostly gone (%d ms)" % gap)
	hud._show_statuses(now + gap + 1)
	expect(hud.floats.get_child_count() == 3, "then the next one comes: 3 popups")
	hud._show_statuses(now + gap + 5)
	expect(hud.floats.get_child_count() == 3, "and again only one at a time")
	hud._show_statuses(now + 3 * gap)
	expect(hud.floats.get_child_count() == 4 and hud._status_queue.is_empty(), "the queue empties in order: 4 popups")
	# a long queue speeds up
	_clear(hud)
	for i in 8:
		main.float_text("p", "w%d" % i)
	hud._show_statuses(now)
	var gap_long: int = int(hud._status_next["p"]) - now
	expect(gap_long < gap, "a long queue goes faster (%d ms instead of %d)" % [gap_long, gap])
	_clear(hud)
	main.queue_free()
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)
