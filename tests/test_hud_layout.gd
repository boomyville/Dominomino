extends "res://tests/harness.gd"
## Tests for the battle screen layout: the enemy tag in the top left with your lives (hearts) under it, your tag in the top
## right with your energy (a number in a circle) under it, the hint in the bottom left, no gems or stats on screen, gems in
## the inventory and "Battle x, turn y" in the settings. Run:
##   godot --headless -s tests/test_hud_layout.gd

const Game = preload("res://scripts/game.gd")
const LivesView = preload("res://scripts/lives_view.gd")



func _initialize() -> void:
	test_lives_view()
	await test_layout()
	await test_hand_options()
	finish()


func test_lives_view() -> void:
	var lv := LivesView.new()
	root.add_child(lv)
	var widths := []
	for n in [1, 2, 3, 4, 5]:
		lv.set_lives(n)
		widths.append(lv.size.x)
		expect(lv.hearts() == n and not lv.shows_number(), "%d lives: %d hearts and no number" % [n, n])
	expect(widths[0] < widths[1] and widths[3] < widths[4], "more hearts are wider")
	for n in [6, 12, 100]:
		lv.set_lives(n)
		expect(lv.hearts() == 1 and lv.shows_number(), "%d lives: one heart and the number" % n)
	lv.set_lives(6)
	var w6 := lv.size.x
	lv.set_lives(100)
	expect(lv.size.x > w6, "the number takes more room when it has more digits")
	lv.queue_free()


func test_layout() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var g = main.game
	var hud = main.hud
	g.start_battle()
	g.energy = 7
	g.lives = 3
	main._refresh_ui()
	main._process(0.0)
	await process_frame
	main._process(0.0)
	var vp: Vector2 = hud.get_viewport_rect().size
	var c := 8.0
	expect(hud.enemy_tag.position.is_equal_approx(Vector2(c, c)), "the enemy tag is in the top left corner")
	expect(is_equal_approx(hud.player_tag.position.x + hud.player_tag.size.x, vp.x - c) and hud.player_tag.position.y == c, "your tag is in the top right corner")
	expect(not hud.player_tag.title_l.visible and hud.enemy_tag.title_l.visible, "your tag has no YOU title, the enemy tag has its name")
	expect(hud.foe_lives_view.position.x == c and hud.foe_lives_view.position.y >= hud.enemy_tag.position.y + hud.enemy_tag.size.y, "the enemy's lives are under the enemy tag")
	expect(hud.foe_lives_view.hearts() == g.foe.lives and g.foe.lives == 1, "the enemy has 1 life: 1 heart")
	expect(is_equal_approx(hud.lives_view.position.x + hud.lives_view.size.x, vp.x - c) and hud.lives_view.position.y >= hud.player_tag.position.y + hud.player_tag.size.y, "your lives are under your tag, on the right")
	expect(hud.lives_view.hearts() == 3, "3 lives are 3 hearts")
	expect(is_equal_approx(hud.energy_badge.position.x + hud.energy_badge.size.x, vp.x - c) and hud.energy_badge.position.y >= hud.lives_view.position.y + hud.lives_view.size.y, "your energy is under your lives, on the right")
	expect(hud.energy_badge.value == 7, "the energy circle shows your energy")
	expect(hud.info_window.position.y >= hud.foe_lives_view.position.y + hud.foe_lives_view.size.y, "the domino info is under the enemy's lives")
	expect(hud.hint_l.get_parent().name == "BottomBar" and hud.hint_l.visible, "the hint is in the bottom bar (bottom left)")
	expect(hud.get("gems_l") == null and hud.get("stats_l") == null and hud.get("energy_l") == null and hud.get("lives_l") == null, "no gems, stats, energy or lives text on the HUD")
	hud.place_tags(Vector2(100, 200), Vector2(300, 400))
	expect(hud.tag_top("c") == Vector2(100, 200) and hud.tag_top("p") == Vector2(300, 400), "floating numbers start above the characters, not at the tags")
	g.lives = 9
	g.foe.lives = 2
	main._refresh_ui()
	expect(hud.lives_view.hearts() == 1 and hud.lives_view.shows_number(), "9 lives: a heart and a number")
	expect(hud.foe_lives_view.hearts() == 2 and not hud.foe_lives_view.shows_number(), "an enemy with 2 lives has 2 hearts")
	g.gems = 7
	hud.inventory_window.open(g, true)
	expect(hud.inventory_window.slots_l.text.contains("Gems: 7"), "the inventory shows your gems")
	hud.inventory_window.close()
	hud.settings_window.open(g, true)
	expect(hud.settings_window.battle_l.visible and hud.settings_window.battle_l.text == "Battle %d, turn %d" % [g.battle_no, g.history.turn], "settings shows the battle and turn: %s" % hud.settings_window.battle_l.text)
	hud.settings_window.open(null, false)
	expect(not hud.settings_window.battle_l.visible, "no battle line without a battle")
	hud.settings_window.close()
	g.leave_battle()
	main._refresh_ui()
	expect(hud.lives_view.visible and not hud.foe_lives_view.visible and not hud.energy_badge.visible and not hud.enemy_tag.visible, "out of battle: your lives stay, the enemy's lives, energy and tags go")
	main.queue_free()


## The hand lowers while a domino is dragged, and the names under the dominoes (Settings.show_domino_names).
func test_hand_options() -> void:
	var Settings = load("res://scripts/settings.gd")
	var DominoView = load("res://scripts/domino_view.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	Settings.anim_speed = "instant"          # (after the scene started: the HUD loads the saved settings when it starts)
	Settings.show_domino_names = false
	var g = main.game
	var hud = main.hud
	g.start_battle()
	main._refresh_ui()
	await process_frame
	await process_frame
	var home: float = hud.tray_home_top()
	expect(is_equal_approx(hud.tray.position.y, home), "the hand starts up")
	var view = hud.views[0]
	main._on_drag_started(view)
	await process_frame
	expect(hud.tray.position.y > home + 50.0, "the hand is lowered while a domino is dragged")
	expect(hud.bottom_box.position.y > home - hud.bottom_box.size.y + 50.0 and hud.bottom_box.position.y + hud.bottom_box.size.y <= hud.tray.position.y + 0.5, "the button bar goes down with the hand and stays on top of it")
	hud.toast("Pips must match", "warn")
	await process_frame
	expect(hud.toast_stack.position.y <= hud.hint_l.global_position.y - hud.global_position.y, "the toasts stand on the hint line, which went down with the bar")
	hud.toast_stack.clear()
	expect(not hud.drag_over_board(Vector2(480, home + 20.0)), "a drag that never left the hand is still over the hand")
	expect(hud.drag_over_board(Vector2(480, home - 50.0)), "above the hand is the board")
	expect(hud.drag_over_board(Vector2(480, home + 20.0)), "after that the uncovered board takes the domino too")
	expect(not hud.drag_over_board(Vector2(480, hud.get_viewport_rect().size.y - 5.0)), "the strip of the lowered hand puts it back")
	main._on_drag_released(view, Vector2(480, hud.get_viewport_rect().size.y - 5.0))
	await process_frame
	expect(main.drag == null and is_equal_approx(hud.tray.position.y, home), "the hand comes back up on release")
	expect(is_equal_approx(hud.bottom_box.position.y, home - hud.bottom_box.size.y), "and the button bar with it")

	var short: float = view.custom_minimum_size.y
	Settings.show_domino_names = true
	main._refresh_ui()
	await process_frame
	await process_frame
	expect(view.custom_minimum_size.y > short, "names make room under the dominoes")
	var font: Font = view.get_theme_font("font", "CounterText")
	expect(DominoView.name_lines("Slash", font, 100.0) == ["Slash"], "a short name is one line")
	var long_lines: Array = DominoView.name_lines("Extraordinarily Long Domino Name Here", font, 50.0)
	expect(long_lines.size() == 2 and long_lines[1].ends_with(".."), "a long name is cut after two lines (%s)" % [long_lines])
	hud.open_settings()
	await process_frame
	expect(hud.settings_window.get_combined_minimum_size().y <= 540.0, "the settings window fits the screen (%s)" % [hud.settings_window.get_combined_minimum_size()])
	Settings.show_domino_names = false
	main.queue_free()
