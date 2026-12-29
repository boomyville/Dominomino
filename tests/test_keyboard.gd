extends "res://tests/harness.gd"
## Keyboard and controller play (keyboard.gd, keybinds.gd). Run:
##   godot --headless -s tests/test_keyboard.gd

const Settings = preload("res://scripts/settings.gd")
const Keybinds = preload("res://scripts/keybinds.gd")

var main


func key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	root.push_input(e)
	await process_frame


func pad(button: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		root.push_input(e)
		await process_frame


func stick(axis: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	root.push_input(e)
	await process_frame


func _initialize() -> void:
	install_test_dominoes()
	var saved := FileAccess.get_file_as_string(Settings.PATH)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	Settings.anim_speed = "instant"
	Keybinds.reset()
	var kb = main.keyboard
	var hud = main.hud
	var g = main.game

	# the title screen is a menu
	expect(kb.top_window() == hud.title_screen, "the title screen has the keyboard")
	await key(KEY_DOWN)
	expect(kb.current != null and hud.title_screen.is_ancestor_of(kb.current), "an arrow highlights a button")
	var first = kb.current
	await key(KEY_DOWN)
	expect(kb.current != first, "and the next arrow moves on")

	g.start_battle()
	hud.hide_title()
	for i in g.hand.size():
		g.hand[i] = g.make_named("Test Shiv")      # plain attacks: none of them opens a window when played
	main._refresh_ui()
	await create_timer(0.3).timeout
	expect(kb.top_window() == null, "the battle screen has no window")
	kb.clear()

	await key(KEY_RIGHT)
	expect(main.sel == 0, "right highlights the first domino")
	await key(KEY_RIGHT)
	expect(main.sel == 1, "and then the second")
	await key(KEY_ESCAPE)
	expect(main.sel == -1, "Escape deselects")
	await key(KEY_2)
	expect(main.drag != null and main.drag.i == 1, "2 puts the second domino on the board cursor")
	var at := Vector2(main.drag.x, main.drag.y)
	var dx := KEY_LEFT if at.x > 0 else KEY_RIGHT
	await key(dx)
	expect(absf(main.drag.x - at.x) == 1.0, "an arrow moves the cursor one square")
	var rot: int = main.drag.rot
	await key(KEY_R)
	expect(main.drag.rot == (rot + 1) % 4, "R rotates")
	await key(KEY_BACKSPACE)
	expect(main.drag == null and main.pending == null and main.sel == 1, "Backspace takes it back")

	# place one
	var before: int = g.placed.size()
	var found := false
	for i in g.hand.size():
		if not g.can_play(i):
			continue
		kb._take(i)
		for r in 4:
			for x in g.N:
				for y in g.N:
					main.drag.x = x
					main.drag.y = y
					if not found and g.check_p(main.drag).ok:
						found = true
					if found:
						break
				if found:
					break
			if found:
				break
			kb._turn()
		break
	expect(found, "there is a legal place for a domino")
	await key(KEY_SPACE)
	await create_timer(0.5).timeout
	expect(g.placed.size() == before + 1, "Space places it")

	# the battle's buttons
	await key(KEY_TAB)
	expect(kb.bar and kb.current != null, "Tab goes to the battle buttons")
	await key(KEY_TAB)
	expect(not kb.bar, "and back")

	# windows
	hud.open_settings()
	await process_frame
	var w = hud.settings_window
	expect(kb.top_window() == w, "the settings window has the keyboard")
	w._select_tab("keys")
	w._key_buttons["rotate"][0].pressed.emit()
	await key(KEY_T)
	expect(Keybinds.action_of(KEY_T) == "rotate" and Keybinds.action_of(KEY_R) == "", "a key can be changed")
	Keybinds.reset()
	Settings.load_settings()
	expect(Keybinds.action_of(KEY_T) == "rotate", "and is saved")
	Settings.anim_speed = "instant"
	Keybinds.bind("rotate", 0, KEY_ENTER)
	expect(Keybinds.action_of(KEY_ENTER) == "rotate" and not Keybinds.keys("confirm").is_empty(), "a key does one thing, OK keeps a key")
	Keybinds.reset()
	w._key_buttons["rotate"][0].pressed.emit()
	await key(KEY_ESCAPE)
	expect(Keybinds.action_of(KEY_R) == "rotate" and w.visible, "Escape gives up changing a key")
	await key(KEY_PAGEDOWN)
	await create_timer(0.2).timeout
	expect(kb.pane != null and kb.pane.scroll_vertical > 0, "page down scrolls the list")
	await key(KEY_TAB)
	expect(kb.current != null, "Tab goes into a list")
	await key(KEY_BACKSPACE)
	expect(not w.visible, "Backspace closes the window")

	# a controller
	kb.clear()
	main._refresh_ui()
	await pad(JOY_BUTTON_START)
	expect(w.visible, "Start opens the settings")
	await pad(JOY_BUTTON_START)
	expect(not w.visible, "and closes them")
	main.sel = -1
	await pad(JOY_BUTTON_DPAD_RIGHT)
	expect(main.sel == 0, "the D-pad walks the hand")
	await stick(JOY_AXIS_LEFT_X, 0.9)
	await stick(JOY_AXIS_LEFT_X, 0.95)
	expect(main.sel == 1, "a push of the stick moves once")
	await stick(JOY_AXIS_LEFT_X, 0.0)
	expect(kb._held == 0, "letting go stops the repeat")
	await pad(JOY_BUTTON_A)
	expect(main.drag != null and main.drag.i == 1, "A takes the domino to the board")
	expect(main._kb_hint().contains("X rotates"), "the hint names the controller's buttons")
	await pad(JOY_BUTTON_B)
	expect(main.drag == null, "B takes it back")
	hud.open_settings()
	await process_frame
	w._select_tab("keys")
	w._key_buttons["rotate"][Keybinds.SLOTS].pressed.emit()
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	expect(Keybinds.pad("rotate") == Keybinds.PAD + JOY_BUTTON_LEFT_SHOULDER, "a controller button can be changed")
	w._key_buttons["rotate"][0].pressed.emit()
	await pad(JOY_BUTTON_A)
	expect(Keybinds.keys("rotate")[0] == KEY_R and Keybinds.pad("confirm") == Keybinds.PAD + JOY_BUTTON_A, "a key slot takes no button")
	w.close()

	if saved == "":
		DirAccess.remove_absolute(Settings.PATH)
	else:
		FileAccess.open(Settings.PATH, FileAccess.WRITE).store_string(saved)
	finish()
