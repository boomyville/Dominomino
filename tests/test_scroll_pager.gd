extends "res://tests/harness.gd"
## Tests for the page up / down buttons on scrolling lists (scroll_pager.gd) and their two options. Run:
##   godot --headless -s tests/test_scroll_pager.gd

const Settings = preload("res://scripts/settings.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")


func _initialize() -> void:
	Settings.anim_speed = "instant"
	Settings.show_scroll_buttons = true
	Settings.show_scrollbars = true
	await test_vertical()
	await test_fits()
	await test_options()
	await test_sideways()
	test_settings_keys()
	await test_windows()
	finish()


## A 200 px tall box holding a list of 30 rows: the list is wrapped, the strip shows, and the buttons page.
func _make(rows: int, min_y := 0.0) -> Array:
	var host := VBoxContainer.new()
	host.custom_minimum_size = Vector2(300, 200)
	host.size = Vector2(300, 200)
	root.add_child(host)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if min_y > 0.0:
		sc.custom_minimum_size.y = min_y
	host.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	for i in rows:
		var l := Label.new()
		l.text = "row %d" % i
		list.add_child(l)
	var pager = ScrollPager.attach(sc)
	await create_timer(0.3).timeout
	return [host, sc, pager]


func test_vertical() -> void:
	var made := await _make(30)
	var sc: ScrollContainer = made[1]
	var pager = made[2]
	expect(sc.get_parent() == pager and pager.get_parent() == made[0], "the scroll container sits in a pager box where it was")
	expect(ScrollPager.attach(sc) == pager, "attaching twice gives the same pager")
	expect(pager.overflows(), "30 rows do not fit in 200 px")
	expect(pager.strip.visible, "so the strip is shown")
	expect(pager.back_b.icon != null and pager.fwd_b.icon != null and pager.back_b.icon != pager.fwd_b.icon, "with an up and a down icon")
	expect(pager.back_b.disabled and not pager.fwd_b.disabled, "at the top ^ is greyed out")
	expect(pager.strip.size.y <= 24.0, "the strip is thin (%s)" % pager.strip.size.y)
	expect(sc.size.y <= 200.0 - 18.0, "the list is shorter by the strip (%s)" % sc.size.y)
	pager.fwd_b.pressed.emit()
	await process_frame
	var one: int = sc.scroll_vertical
	expect(one > 0 and one < sc.size.y, "v pages down by less than a screen (%d of %d)" % [one, sc.size.y])
	pager.fwd_b.pressed.emit()
	await process_frame
	expect(sc.scroll_vertical > one, "and again")
	for i in 40:
		pager.fwd_b.pressed.emit()
	await process_frame
	var bar: ScrollBar = sc.get_v_scroll_bar()
	expect(is_equal_approx(sc.scroll_vertical, bar.max_value - bar.page) or sc.scroll_vertical >= bar.max_value - bar.page - 1.0, "it stops at the end (%d)" % sc.scroll_vertical)
	expect(pager.fwd_b.disabled and not pager.back_b.disabled, "at the end v is greyed out")
	pager.back_b.pressed.emit()
	await process_frame
	expect(sc.scroll_vertical < bar.max_value - bar.page - 1.0, "^ pages up")
	made[0].queue_free()


func test_fits() -> void:
	var made := await _make(3)
	expect(not made[2].overflows() and not made[2].strip.visible, "three rows fit: no strip, no room lost")
	expect(made[1].size.y >= 199.0, "the list keeps all its height (%s)" % made[1].size.y)
	made[1].visible = false
	await process_frame
	expect(not made[2].visible, "a hidden list hides its pager box, so it takes no room")
	made[1].visible = true
	await process_frame
	expect(made[2].visible, "and shows it again")
	made[0].queue_free()


func test_options() -> void:
	var made := await _make(30)
	var sc: ScrollContainer = made[1]
	var pager = made[2]
	Settings.show_scroll_buttons = false
	ScrollPager.refresh_all(self)
	await process_frame
	expect(not pager.strip.visible, "buttons off: no strip")
	expect(sc.size.y >= 199.0, "and the list has its height back (%s)" % sc.size.y)
	Settings.show_scroll_buttons = true
	Settings.show_scrollbars = false
	ScrollPager.refresh_all(self)
	await process_frame
	expect(sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_NEVER, "scroll bars off: the bar is never shown")
	expect(pager.strip.visible and pager.overflows(), "the buttons still work without the bar")
	pager.fwd_b.pressed.emit()
	await process_frame
	expect(sc.scroll_vertical > 0, "and still scroll")
	Settings.show_scrollbars = true
	ScrollPager.refresh_all(self)
	await process_frame
	expect(sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO, "bars back on: the scene's own mode is back")
	made[0].queue_free()
	# a minimum height moves to the pager box: the strip takes its room from the list, the window does not grow
	var tall := await _make(30, 300.0)
	expect(tall[2].custom_minimum_size.y == 300.0 and tall[1].custom_minimum_size.y == 0.0, "the minimum height moved to the pager box")
	expect(tall[2].get_combined_minimum_size().y == 300.0, "and the box is still 300 tall with the strip showing (%s)" % tall[2].get_combined_minimum_size().y)
	tall[0].queue_free()


func test_sideways() -> void:
	var host := VBoxContainer.new()
	host.size = Vector2(300, 100)
	root.add_child(host)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.add_child(sc)
	var wide := Control.new()
	wide.custom_minimum_size = Vector2(1500, 40)
	sc.add_child(wide)
	var pager = ScrollPager.attach(sc)
	await create_timer(0.3).timeout
	expect(pager.horizontal and pager.back_b.icon != null and pager.back_b.icon.resource_path.ends_with("scroll_left.png") and pager.fwd_b.icon.resource_path.ends_with("scroll_right.png"), "a sideways scroller gets left and right icons")
	expect(pager.strip.visible, "a wide map shows the strip")
	pager.fwd_b.pressed.emit()
	await process_frame
	expect(sc.scroll_horizontal > 0, "> scrolls right (%d)" % sc.scroll_horizontal)
	expect(sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "the disabled direction stays disabled")
	host.queue_free()


func test_settings_keys() -> void:
	expect(Settings.KEYS.has("show_scroll_buttons") and Settings.KEYS.has("show_scrollbars"), "both options are saved with the others")
	Settings.set_value("show_scroll_buttons", false)
	Settings.set_value("show_scrollbars", false)
	Settings.save()
	Settings.show_scroll_buttons = true
	Settings.show_scrollbars = true
	Settings.load_settings()
	expect(not Settings.show_scroll_buttons and not Settings.show_scrollbars, "they load back")
	Settings.set_value("show_scroll_buttons", true)
	Settings.set_value("show_scrollbars", true)
	Settings.save()


## The real windows are wrapped too, and the Settings window has both toggles.
func test_windows() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var w = main.hud.settings_window
	w.open(main.game, true)
	for key in ["show_scroll_buttons", "show_scrollbars"]:
		expect(w._buttons.has(key) and w._pages["game"].is_ancestor_of(w._buttons[key]), "%s is a toggle on the Game page" % key)
	w._buttons["show_scroll_buttons"].toggled.emit(false)
	expect(not Settings.show_scroll_buttons, "the toggle changes the option")
	w._buttons["show_scroll_buttons"].toggled.emit(true)
	expect(Settings.show_scroll_buttons, "and back")
	var pagers := get_nodes_in_group(ScrollPager.GROUP)
	expect(pagers.size() >= 6, "the windows wrapped their lists (%d pagers)" % pagers.size())
	for p in pagers:
		expect(p.target != null and p.target.get_parent() == p, "%s holds its list" % p.name)
	main.queue_free()
