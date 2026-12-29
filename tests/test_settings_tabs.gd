extends "res://tests/harness.gd"
## Tests for the Settings window's folder tabs and the volume settings. Run:
##   godot --headless -s tests/test_settings_tabs.gd

const Settings = preload("res://scripts/settings.gd")


func _initialize() -> void:
	await test_tabs()
	test_volume()
	finish()


func test_tabs() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var w = main.hud.settings_window
	w.open(main.game, true)
	expect(w._tab_buttons.size() == 6, "six tabs")
	expect(w._tab_buttons.keys() == ["general", "game", "graphics", "keys", "run", "debug"], "General, Game, Graphics, Keys, Run, Debug: %s" % [w._tab_buttons.keys()])
	for id in w._pages:
		w._tab_buttons[id].pressed.emit()
		var shown := []
		for k in w._pages:
			if w._pages[k].visible:
				shown.append(k)
		expect(shown == [id], "pressing the %s tab shows only its page (%s)" % [id, shown])
		expect(w._tab_buttons[id].button_pressed, "and the tab is down")
	w._select_tab("game")
	w.close()
	w.open(main.game, true)
	expect(w._pages["game"].visible, "the window opens on the tab it was closed on")
	expect(w.list.get_child_count() == Settings.KEYS.size(), "the Game page's toggle list holds only the toggles")
	for key in Settings.KEYS:
		expect(w._pages["game"].is_ancestor_of(w._buttons[key]), "toggle %s is on the Game page" % key)
	expect(w._pages["general"].is_ancestor_of(w._speed_buttons["fast"]), "animation speed is on the General page")
	expect(w._pages["graphics"].is_ancestor_of(w._mode_buttons["windowed"]) and w._pages["graphics"].is_ancestor_of(w._theme_buttons["felt"]) and w._pages["graphics"].is_ancestor_of(w._skin_buttons["regal"]), "window mode, colours and border are on the Graphics page")
	expect(w._pages["run"].is_ancestor_of(w.log_b) and w._pages["run"].is_ancestor_of(w.seed_edit), "Battle log and the seed are on the Run page")
	expect(w._pages["debug"].is_ancestor_of(w.end_b) and w._pages["debug"].is_ancestor_of(w.debug_pick), "End battle and Add to hand are on the Debug page")
	expect(not w.run_note.visible and w.seed_row.visible, "during a run the Run page shows the seed, not the note")
	w.open(null, false)
	expect(w.run_note.visible and not w.seed_row.visible and not w.run_row.visible and not w.end_b.visible, "without a run the Run page only has the note")
	expect(w.debug_note.visible and not w.debug_row.visible, "and the Debug page says to start a battle")
	w.close()
	expect(w.get_combined_minimum_size().y <= 540.0, "the window fits the screen on every page (%s)" % [w.get_combined_minimum_size()])
	for id in w._pages:
		w._select_tab(id)
		expect(w.get_combined_minimum_size().y <= 540.0, "%s page: window height %s" % [id, w.get_combined_minimum_size().y])


func test_volume() -> void:
	for id in Settings.VOLUME_ORDER:
		expect(AudioServer.get_bus_index(Settings.BUSES[id]) >= 0, "the %s bus exists" % Settings.BUSES[id])
	Settings.set_volume("master", 0.5)
	expect(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)), "50%% master volume is %.1f dB" % AudioServer.get_bus_volume_db(0))
	Settings.set_volume("music", 0.0)
	var mi := AudioServer.get_bus_index("Music")
	expect(AudioServer.is_bus_mute(mi), "zero mutes the bus")
	Settings.set_volume("music", 2.0)
	expect(Settings.volume["music"] == 1.0 and not AudioServer.is_bus_mute(mi), "a volume is limited to 1")
	Settings.set_volume("nonsense", 0.1)
	expect(not Settings.volume.has("nonsense"), "an unknown bus is ignored")
	Settings.set_volume("sfx", 0.25)
	Settings.volume = {"master": 1.0, "music": 1.0, "sfx": 1.0}
	Settings.load_settings()
	expect(is_equal_approx(Settings.volume["master"], 0.5) and is_equal_approx(Settings.volume["sfx"], 0.25), "volumes are saved and loaded")
	for id in Settings.VOLUME_ORDER:
		Settings.set_volume(id, 1.0)
