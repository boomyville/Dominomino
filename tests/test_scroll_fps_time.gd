extends "res://tests/harness.gd"
## Wheel scrolling speed, the FPS counter and the time played. Run:
##   godot --headless -s tests/test_scroll_fps_time.gd

const Game = preload("res://scripts/game.gd")
const Settings = preload("res://scripts/settings.gd")
const FpsLabel = preload("res://scripts/fps_label.gd")
const SettingsWindow = preload("res://scripts/settings_window.gd")
const SaveGame = preload("res://scripts/save_game.gd")


func wheel(events: int) -> void:
	for i in events:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		e.factor = 1.0
		e.position = Vector2(50, 50)
		root.push_input(e, true)


func _initialize() -> void:
	await process_frame
	var sc := ScrollContainer.new()
	sc.size = Vector2(200, 200)
	var tall := Button.new()                  # (a row under the pointer, as in the game's lists)
	tall.custom_minimum_size = Vector2(150, 3000)
	sc.add_child(tall)
	root.add_child(sc)
	await process_frame
	await process_frame
	for c in [[1.0, 1, 60], [0.2, 1, 12], [0.2, 30, 12]]:
		await create_timer(0.1).timeout
		Settings.scroll_speed = c[0]
		sc.scroll_vertical = 0
		wheel(c[1])
		expect(sc.scroll_vertical == c[2], "speed %s, %d events: %d, want %d" % [c[0], c[1], sc.scroll_vertical, c[2]])

	# a drop-down list: one notch, or a burst of them, is one small step
	var pick := MenuButton.new()
	root.add_child(pick)
	var menu := pick.get_popup()
	for i in 80:
		menu.add_item("item %d" % i)
	menu.max_size = Vector2i(200, 200)
	menu.popup()
	await process_frame
	await process_frame
	Settings.scroll_speed = 0.5
	var scroller: ScrollContainer = root.get_node("ScrollSpeed")._popup_scroller(menu)
	for i in 20:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		e.factor = 1.0
		menu.window_input.emit(e)
	expect(scroller.scroll_vertical == 30, "drop-down moved %d, want 30" % scroller.scroll_vertical)
	menu.hide()

	# spinning the wheel fast: every notch counts
	await create_timer(0.1).timeout
	Settings.scroll_speed = 0.5
	sc.scroll_vertical = 0
	for i in 10:
		wheel(1)
		await create_timer(0.02).timeout
	expect(sc.scroll_vertical == 300, "10 quick notches moved %d, want 300" % sc.scroll_vertical)

	var f = FpsLabel.new()
	root.add_child(f)
	Settings.show_fps = true
	await process_frame
	await process_frame
	expect(f.label.visible and f.label.text.ends_with("FPS"), "FPS shown")
	Settings.show_fps = false
	await process_frame
	await process_frame
	expect(not f.label.visible, "FPS hidden")

	expect(SettingsWindow.time_text(3725.9) == "1:02:05", "time text")
	var g := Game.new()
	g.play_time = 99.0
	g.new_game(5, false)
	expect(g.play_time == 0.0, "a new run starts at zero")
	var w = load("res://scenes/settings_window.tscn").instantiate()
	root.add_child(w)
	await process_frame
	g.play_time = 65.0
	w.open(g, true)
	w._select_tab("game")
	await process_frame
	expect(w.time_l.is_visible_in_tree() and w.time_l.text == "Time played: 0:01:05", "time on the Game page: " + w.time_l.text)
	expect(w.get_combined_minimum_size().y <= 540.0, "the page still fits: %s" % w.get_combined_minimum_size().y)
	finish()
