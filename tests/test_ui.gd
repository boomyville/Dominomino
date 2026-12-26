extends "res://tests/harness.gd"
## Smoke test for the screen: tag fade, HP previews, relic bar, relic cards. Run:
##   godot --headless -s tests/test_ui.gd
const Relics = preload("res://scripts/relics/relics.gd")
const Settings = preload("res://scripts/settings.gd")
const Rewards = preload("res://scripts/rewards.gd")
const RunMap = preload("res://scripts/run_map.gd")
const Events = preload("res://scripts/events.gd")



func Dominoes_index(g, title: String) -> int:
	for i in g.data.size():
		if g.data[i].title == title:
			return i
	return -1


func _initialize() -> void:
	install_test_dominoes()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var g = main.game
	var hud = main.hud
	g.start_battle()      # the game starts with no battle (title screen): these tests need one
	main._refresh_ui()
	# the board is zoomed and can be dragged
	expect(main.scale == Vector2(main.ZOOM, main.ZOOM), "the board is drawn twice as big")
	expect((main.to_local(main.to_global(Vector2(5, 7))) - Vector2(5, 7)).length() < 0.01, "board and screen positions convert both ways")
	var home: Vector2 = main.position
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(500, 300)
	main.sel = -1
	main._unhandled_input(ev)
	var mv := InputEventMouseMotion.new()
	mv.position = Vector2(540, 320)
	main._unhandled_input(mv)
	expect(main.pan == Vector2(40, 20) and main.position == home + Vector2(40, 20), "dragging an empty part of the screen moves the board")
	mv.position = Vector2(2000, 2000)
	main._unhandled_input(mv)
	expect(main.pan == main.PAN_LIMIT, "but only a little")
	ev.pressed = false
	main._unhandled_input(ev)
	expect(main.panning == null, "letting go ends it")
	main.pan = Vector2.ZERO
	main._place_board()
	main.sel = 0
	ev.pressed = true
	main._unhandled_input(ev)
	expect(main.panning == null, "with a domino selected a drag does not move the board")
	ev.pressed = false
	main._unhandled_input(ev)
	main.sel = -1
	# the camera: recentre when asked, a double click, a round button that shows only when the board is off centre
	var old_speed: String = Settings.anim_speed
	Settings.anim_speed = "instant"
	main.pan = Vector2(90, 40)
	main._place_board()
	Settings.camera_recentre = "never"
	main.camera_event("turn")
	main.camera_event("play")
	expect(main.pan == Vector2(90, 40), "camera never: it stays where you put it")
	Settings.camera_recentre = "turn"
	main.camera_event("play")
	expect(main.pan == Vector2(90, 40), "camera at the start of a turn: a played domino does not move it")
	main.camera_event("turn")
	expect(main.pan == Vector2.ZERO and main.position == home, "the start of a turn brings it back")
	Settings.camera_recentre = "play"
	main.pan = Vector2(-60, 30)
	main._place_board()
	main.camera_event("play")
	expect(main.pan == Vector2.ZERO, "camera when a domino is played: it comes back")
	main.pan = Vector2(30, 30)
	main._place_board()
	var dbl := InputEventMouseButton.new()
	dbl.button_index = MOUSE_BUTTON_LEFT
	dbl.pressed = true
	dbl.double_click = true
	dbl.position = Vector2(400, 200)
	main._unhandled_input(dbl)
	expect(main.pan == Vector2.ZERO, "a double click brings it back")
	main.pan = Vector2(50, 0)
	main._process(0.0)
	expect(main.hud.recentre_b.visible, "the round button shows while the board is off centre")
	main.hud.recentre_b.pressed.emit()
	expect(main.pan == Vector2.ZERO, "and brings it back")
	main._process(0.0)
	expect(not main.hud.recentre_b.visible, "then it hides")
	Settings.camera_recentre = "turn"
	Settings.anim_speed = old_speed
	# round buttons with a picture each, the counts on the stack and discard buttons
	var rb = main.hud.stack_b
	expect(rb.get_script().resource_path.ends_with("round_button.gd") and rb.badge == str(main.game.stack.size()), "the stack button is round and shows its count")
	expect(rb.icon_texture("stack") != null and rb.icon_texture("settings") != null and rb.icon_texture("no_such_icon") == null, "the pictures are res://images/ui_buttons/<name>.png, a missing one is null")
	expect(main.hud.settings_b.custom_minimum_size == Vector2(44, 44) and main.hud.rewind_b.icon_name == "rewind" and main.hud.restart_b.icon_name == "restart", "settings, rewind and restart are round too")
	# battle log lines and refusals are toasts above the hint; the hint stays
	var ts = main.hud.toast_stack
	ts.clear()
	var hint_before: String = main.hud.hint_l.text
	main.hud.show_action("Player deals 5 damage")
	expect(ts._items.size() == 1 and ts._items[0].text == "Player deals 5 damage" and main.hud.hint_l.text == hint_before, "a log line is a toast and the hint stays")
	main.hud.show_action("Enemy attacks")
	expect(ts._items.size() == 2 and ts._items[1].text == "Enemy attacks", "a newer line stacks on top of it")
	main.hud.toast("Pips must match", "warn")
	main.hud.toast("Pips must match", "warn")
	expect(ts._items.size() == 3 and ts._items[2].count == 2, "the same text again starts the old toast over, with a count")
	for i in 12:
		main.hud.toast("message %d" % i)
	expect(ts._items.size() == ts.MAX_ITEMS, "more than 10 toasts: the oldest are dropped at once")
	ts._items[ts._items.size() - 1].born -= 1500
	ts._process(0.0)
	expect(ts._items[ts._items.size() - 1].fade_t0 >= 0, "crowded toasts fade after 1s instead of 2s")
	ts._items[0].fade_t0 = Time.get_ticks_msec() - 500
	ts._process(0.0)
	expect(ts._items[0].rise > 0.0 and ts._items[0].rise < ts.RISE, "a fading toast floats up")
	ts.clear()
	expect(ts._items.is_empty(), "clear() empties the stack")
	# what a tile or a marked domino does is said in the hint line, in place of the hint (no tooltip on the board any more)
	var cell := Vector2(7, 7)
	main.game.specials[cell] = "draw"
	main.game.tiles.erase(cell)
	expect(main._cell_info(cell) == "Draw tile: Draw 1 domino", "an effect tile says what it does")
	main.game.specials.erase(cell)
	main.game.tiles[cell] = "skill"
	var rule: String = main.game.condition_text(cell)
	expect(main._cell_info(cell) == rule, "a conditional tile says its rule")
	expect(rule.begins_with("Green tile: skills only"), "and which tile it is")
	expect(main._info_under({"x": 6, "y": 7, "rot": 0}) == rule, "and so does a domino dragged over it")
	main.game.tiles.erase(cell)
	expect(main._cell_info(cell) == "", "a plain square says nothing")
	var plain: String = main.hud.hint_l.text
	main.hud.set_tile_info("Green tile: skills only")
	expect(main.hud.hint_l.text == "Green tile: skills only", "the hint line says it")
	main.hud.set_tile_info("")
	expect(main.hud.hint_l.text == plain, "and the hint comes back")
	main.hud.settings_window.open(main.game, true)
	expect(main.hud.settings_window.run_row.visible, "the Settings window has Battle log, Reset game and Menu during a run")
	main.hud.settings_window.open(main.game, false)
	expect(not main.hud.settings_window.run_row.visible, "but not on the title screen")
	main.hud.settings_window.close()
	main.hud.settings_window.open(main.game)
	main.hud.settings_window.log_b.pressed.emit()
	expect(main.hud.log_window.visible and not main.hud.settings_window.visible, "Battle log opens the log")
	main.hud.log_window.close()
	expect(main.hud.info_window.get_parent() == main.hud, "the info card is outside the layout, so showing it cannot move the screen")
	g.foe.intent = [{"k": "atk", "v": 8}]
	g.pl.shield = 3
	g.hand[0] = g.make_domino(Dominoes_index(g, "Slash"), 3, 4)        # Slash: 7 damage
	g.hand[1] = g.make_domino(3, 3, 3)        # Iron Guard
	main.sel = -1
	main._refresh_ui()
	expect(hud.enemy_tag.modulate.a == 1.0 and hud.player_tag.modulate.a == 1.0, "tags fully visible with nothing selected")
	expect(hud.enemy_tag.preview.loss == 0, "no damage marked on the enemy bar")
	expect(hud.player_tag.preview.loss == 5 and hud.player_tag.hp_text.text.contains("-5"), "your bar marks the 5 HP the enemy attack would take (8 - 3 shield)")
	main.sel = 0
	main._refresh_ui()
	expect(is_equal_approx(hud.enemy_tag.modulate.a, 0.3) and is_equal_approx(hud.player_tag.modulate.a, 0.3), "tags go to 30% when a domino is selected")
	expect(hud.enemy_tag.preview.loss == 7 and hud.enemy_tag.hp_text.text.contains("-7"), "enemy bar marks 7 HP for the selected attack")
	main.sel = 1
	main._refresh_ui()
	expect(hud.enemy_tag.preview.loss == 0 and is_equal_approx(hud.enemy_tag.modulate.a, 0.3), "a shield domino marks nothing but still fades the tags")
	main.sel = -1
	main._refresh_ui()
	expect(hud.enemy_tag.modulate.a == 1.0, "tags come back when nothing is selected")
	expect(hud.enemy_tag.intent.get_parsed_text().contains("Attack 8: -5 HP"), "enemy intent line shows the HP you lose")
	g.add_relic(Relics.by_id("obsidian"))
	g.add_relic(Relics.by_id("ceramic_shield"))
	main._refresh_ui()
	hud.inventory_b.pressed.emit()
	var buttons := 0
	var inv_text := ""
	for row in hud.inventory_window.rows.get_children():
		for c in row.get_children():
			if c is Button:
				buttons += 1
			if c is RichTextLabel:
				inv_text += c.get_parsed_text()
	expect(hud.inventory_window.visible and hud.inventory_window.read_only and buttons == 0, "the Inventory button shows your equipment, and in a battle you cannot change it")
	expect(inv_text.contains("Short Sword") and inv_text.contains("Obsidian") and inv_text.contains("Ceramic Shield"), "the weapon and the artifacts are listed")
	hud.inventory_window.close()
	hud.open_inventory(g)
	expect(not hud.inventory_window.read_only, "between battles the inventory can be changed")
	hud.inventory_window.close()
	expect(hud.get_node_or_null("%RelicBar") == null and hud.inventory_b.icon_name == "inventory", "the artifact icons are gone from the battle screen, the round button is there")
	expect(hud.recentre_b.get_parent() == hud.settings_b.get_parent(), "the recentre button is in the row of the round buttons")
	# the dominoes of the hand are as big as on the board (2), smaller only when the hand is too long for the screen
	expect(hud.hand_zoom(5) == 2.0 and hud.hand_zoom(7) == 2.0, "the hand is drawn at the zoom of the board")
	expect(hud.hand_zoom(11) < 2.0 and hud.hand_zoom(11) > 1.0 and hud.hand_zoom(40) == 1.0, "a long hand shrinks to fit the screen")
	main._refresh_ui()
	var zoom_ok := true
	for v in hud.views:
		zoom_ok = zoom_ok and v.zoom == hud.hand_zoom(hud.views.size()) and v.custom_minimum_size.x == 48.0 * v.zoom + 8.0
	expect(zoom_ok and not hud.views.is_empty(), "every tile of the hand has that zoom and is as wide as its domino")
	# right click with nothing dragged cancels the selection, the middle button drags the board
	var rc := InputEventMouseButton.new()
	rc.button_index = MOUSE_BUTTON_RIGHT
	rc.pressed = true
	rc.position = Vector2(400, 200)
	main.sel = 0
	main._unhandled_input(rc)
	expect(main.sel == -1 and main.pending == null, "a right click cancels the selection")
	main.sel = 0
	main.drag = {"index": 0}
	main._unhandled_input(rc)
	expect(main.sel == 0, "but not while a domino is being dragged (it turns it)")
	main.drag = null
	main.sel = 0
	var mid := InputEventMouseButton.new()
	mid.button_index = MOUSE_BUTTON_MIDDLE
	mid.pressed = true
	mid.position = Vector2(300, 300)
	main._unhandled_input(mid)
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(330, 310)
	main._unhandled_input(mm)
	expect(main.panning != null and main.pan == Vector2(30, 10), "the middle button drags the board even with a domino selected")
	mid.pressed = false
	main._unhandled_input(mid)
	expect(main.panning == null, "and letting go ends it")
	main.pan = Vector2.ZERO
	main._place_board()
	main.sel = -1
	var got := [-5]
	hud.pick_window.chosen.connect(func(i): got[0] = i)
	hud.pick_window.ask(g, "Choose a relic", "x", Relics.roll([], 3), "Skip")
	await process_frame
	var cards = hud.pick_window.card_row
	expect(hud.pick_window.cards_mode and cards.get_child_count() == 3 and not cards.get_child(0).get_child(0).pic_box.visible, "relic choices: a card each, no domino picture")
	expect(cards.get_child(0).get_child(0).text.get_parsed_text().contains("artifact"), "each relic card has the rarity line")
	cards.get_child(1).pressed.emit()
	hud.pick_window.choose_b.pressed.emit()
	await process_frame
	expect(got[0] == 1, "choosing a relic card answers its index")
	# ---- settings
	Settings.show_status_names = false
	Settings.show_status_cards = false
	Settings.show_damage_taken = true
	g.pl.add("fury", 3)
	g.pl.add("fury", -5)
	main._refresh_ui()
	var st_txt: String = hud.player_tag.status.get_parsed_text()
	expect(not st_txt.contains("Impair") and st_txt.contains("2"), "status names off: icon and number only (%s)" % st_txt.strip_edges())
	Settings.show_status_names = true
	main._refresh_ui()
	expect(hud.player_tag.status.get_parsed_text().contains("Impair 2"), "status names on: Impair 2")
	Settings.show_damage_taken = false
	main._refresh_ui()
	expect(hud.player_tag.preview.loss == 0 and not hud.enemy_tag.intent.get_parsed_text().contains("HP"), "damage estimate off: no HP loss on the bar or the intent")
	Settings.show_damage_taken = true
	hud.open_settings()
	expect(hud.modal_layer.visible and hud.settings_window.visible and hud.settings_window.list.get_child_count() == Settings.KEYS.size(), "settings window opens on the modal layer with a toggle per setting")
	var first = hud.settings_window.list.get_child(0)
	first.button_pressed = false
	expect(not Settings.show_damage_taken and first.text.ends_with("OFF"), "toggling a button changes the setting")
	first.button_pressed = true
	hud.settings_window.close()
	expect(not hud.modal_layer.visible, "closing the last window hides the modal layer")
	# ---- domino info + status cards
	g.hand[0] = g.make_domino(Dominoes_index(g, "Test Ritual"), 3, 3)
	main._refresh_ui()  # let main see the new hand first, or it drops the selection
	main.sel = 0
	Settings.show_status_cards = false
	main._refresh_ui()
	expect(hud.info_window.visible and hud.info_window.cards.get_child_count() == 0, "info cards off: just the domino info")
	Settings.show_status_cards = true
	main._refresh_ui()
	await process_frame
	expect(hud.info_window.cards.get_child_count() == 3, "info cards on: a card each for Lives, Fury, Power")
	expect(hud.info_window.cards.get_child(1).get_child(0).get_parsed_text().contains("Fury"), "the card describes the status")
	Settings.show_status_cards = false
	main.sel = -1
	main._refresh_ui()
	# ---- stack window
	g.hand = [g.hand[0], g.hand[1]]
	hud.open_stack(g, true)
	var sw = hud.stack_window
	var entries: Array = g.battle_deck_entries()
	expect(sw.visible and sw.grid.get_child_count() == entries.size(), "stack window lists every domino of the deck")
	var framed := 0
	var faded := 0
	var full := 0
	for i in entries.size():
		var a: float = sw.grid.get_child(i).modulate.a
		if entries[i].state == "hand":
			framed += 1
			expect(is_equal_approx(a, 0.6), "hand domino: low opacity")
		elif entries[i].state == "stack":
			full += 1
		else:
			faded += 1
	expect(framed == 2 and full == g.stack.size(), "2 in hand, the rest of the stack at full opacity")
	var hand_i := -1
	for i in entries.size():
		if entries[i].state == "hand":
			hand_i = i
	expect(sw.grid.get_child(hand_i).get_theme_stylebox("normal").border_width_left == 2, "a hand domino has a border")
	expect(not sw.info.visible, "no info until you click")
	sw.grid.get_child(0).pressed.emit()
	expect(sw.info.visible and sw.info.title.text.contains(entries[0].d.data.title), "clicking a domino shows its info (its name is the title of the card)")
	Settings.show_status_cards = true
	sw.grid.get_child(0).pressed.emit()
	Settings.show_status_cards = false
	sw.close()
	hud.open_stack(g, false)
	var all_full := true
	for c in sw.grid.get_children():
		if not is_equal_approx(c.modulate.a, 1.0):
			all_full = false
	expect(all_full and sw.grid.get_child_count() == g.collection.size(), "between battles every domino is at full opacity")
	sw.close()
	# ---- inventory window
	for id in ["obsidian", "safety_glasses"]:
		g.add_relic(Relics.by_id(id))
	g.add_relic(Relics.by_id("pyrite"))
	hud.open_inventory(g)
	var iw = hud.inventory_window
	expect(iw.visible and iw.slots_l.text.contains("/ 8"), "inventory shows the slots")
	var before: int = g.relics.size()
	var btn = iw.rows.get_child(iw.rows.get_child_count() - 1)
	for c in iw.rows.get_children():
		if c is HBoxContainer and c.get_child(2).text == "Unequip":
			btn = c.get_child(2)
			break
	btn.pressed.emit()
	expect(g.relics.size() == before - 1 and g.stored_relics.size() == 1, "Unequip moves the artifact to the unequipped list")
	var eq_btn = null
	for c in iw.rows.get_children():
		if c is HBoxContainer and c.get_child(2).text == "Equip":
			eq_btn = c.get_child(2)
	eq_btn.pressed.emit()
	expect(g.relics.size() == before and g.stored_relics.is_empty(), "Equip puts it back")
	iw.close()
	# ---- the screen between battles
	g.reward_note = "New domino: Test 1|2"
	g.pl.hp = 33
	var done := [false]
	var run := func():
		await hud.intermission(g)
		done[0] = true
	run.call()
	await process_frame
	var iwin = hud.intermission_window
	expect(iwin.visible and hud.modal_layer.visible and not hud.dim.visible, "between battles: a blank screen over the game")
	expect(iwin.title_l.text.begins_with("BATTLE") and iwin.note_l.text.contains("Test") and iwin.hp_bar.value == 33, "it shows the reward and your HP")
	iwin.stack_b.pressed.emit()
	expect(hud.stack_window.visible and hud.stack_window.title_l.text.begins_with("DOMINO STACK"), "its stack button opens the stack window")
	hud.stack_window.close()
	iwin.inv_b.pressed.emit()
	expect(hud.inventory_window.visible, "its inventory button opens the inventory")
	hud.inventory_window.close()
	expect(not done[0] and iwin.visible and iwin.next_b.text == "CHOOSE PATH", "still waiting for Choose path")
	iwin.next_b.pressed.emit()
	await process_frame
	expect(done[0] and not iwin.visible and not hud.modal_layer.visible, "Choose path closes the screen and carries on")
	# ---- choice card (domino or artifact)
	got[0] = -5
	g.artifact_offered = true
	hud.reward_window.ask(g, "Victory!", "x", Rewards.cards(g.victory_slots([g.new_domino(), g.new_domino(), g.new_domino()])), "Skip")
	await process_frame
	expect(hud.reward_window.list.get_child_count() == 2 and hud.reward_window.list.get_child(1).get_child(0).get_child(0).text.contains("artifact"), "the reward window lists a domino slot and an artifact slot")
	hud.reward_window.list.get_child(1).pressed.emit()
	hud.reward_window.choose_b.pressed.emit()
	await process_frame
	# ---- seed, restart battle, rewind turn
	main._clear_input()
	g.hand = g.hand
	hud.open_settings()
	expect(hud.settings_window.seed_edit.text == str(g.seed_value) and not hud.settings_window.seed_edit.editable, "settings show the seed, read only")
	hud.settings_window.close()
	main._refresh_ui()
	expect(hud.rewind_b.visible and not hud.rewind_b.disabled and hud.restart_b.visible, "Rewind turn (pendant) and Restart battle buttons are there")
	var lives0: int = g.lives
	hud.rewind_b.pressed.emit()
	expect(g.lives == lives0 - 1, "the Rewind button costs a life")
	g.lives = 1
	main._refresh_ui()
	expect(hud.rewind_b.disabled, "Rewind is disabled with 1 life")
	g.lives = 3
	var pendant = null
	for r in g.relics:
		if r.id == "piece_of_time":
			pendant = r
	g.unequip_relic(pendant)
	main._refresh_ui()
	expect(not hud.rewind_b.visible, "no pendant equipped: the button disappears")
	g.equip_relic(pendant)
	g.pl.hp = 10
	g.energy = 2
	var first_hand := []
	hud.restart_b.pressed.emit()
	await process_frame
	expect(g.pl.hp == g.battle_snap.hp and g.energy == 10, "the Restart battle button starts the battle over")
	# ---- victory screen
	var vdone := [false]
	var vrun := func():
		await hud.victory(g, {"dealt": 31, "lost": 7, "gems": 3, "battle": 1})
		vdone[0] = true
	vrun.call()
	await process_frame
	var vw = hud.victory_window
	expect(vw.visible and hud.modal_layer.visible and vw.rows.get_child(1).text == "31" and vw.rows.get_child(3).text == "7" and vw.rows.get_child(5).text.begins_with("+3"), "victory screen: damage dealt, HP lost, gems earned")
	vw.continue_b.pressed.emit()
	await process_frame
	expect(vdone[0] and not vw.visible and not hud.modal_layer.visible, "Continue closes the victory screen")
	# ---- the map between nodes
	var mdone := [false]
	var mchosen := [-99]
	var mrun := func():
		mchosen[0] = await hud.choose_node(g)
		mdone[0] = true
	mrun.call()
	await process_frame
	var mw = hud.map_window
	expect(mw.visible and hud.modal_layer.visible and not hud.dim.visible, "the map is a screen of its own over the game")
	expect(mw.buttons.size() == g.map.nodes.size(), "the map has a picture for every node (%d)" % g.map.nodes.size())
	expect(mw.title_l.text.contains("ACT 1") and mw.info_l.text.contains("Gems"), "it shows the act, your HP, lives and gems")
	expect(mw.canvas.custom_minimum_size.x > mw.canvas.custom_minimum_size.y, "the map is landscape: wider than tall (%s)" % [mw.canvas.custom_minimum_size])
	var left_most: float = 1e9
	var right_most: float = -1.0
	for id in mw.buttons:
		left_most = minf(left_most, mw.buttons[id].position.x)
		right_most = maxf(right_most, mw.buttons[id].position.x)
	expect(mw.buttons[g.map.in_col(0)[0]].position.x == left_most and mw.buttons[g.map.in_col(RunMap.COLS - 1)[0]].position.x == right_most, "the first column is on the left, the last on the right")
	expect(mw.legend.get_child_count() == 3 * RunMap.TYPES.size(), "the legend names every kind of node")
	mw.stack_b.pressed.emit()
	expect(hud.stack_window.visible, "the map has the stack button")
	hud.stack_window.close()
	mw.inv_b.pressed.emit()
	expect(hud.inventory_window.visible, "and the inventory button")
	hud.inventory_window.close()
	expect(mw.get_combined_minimum_size().y <= 540.0 and mw.get_combined_minimum_size().x <= 960.0, "the map screen fits the 960 x 540 screen with its debug buttons (%s)" % [mw.get_combined_minimum_size()])
	# debug: randomise the nodes after the one you are on, or make them all one kind. The nodes behind and under you stay.
	g.map.current = -1
	g.map.visited = []
	g.map.go(g.map.in_col(0)[0])
	g.map.go(g.map.available()[0])
	mw.show_map(g)
	var here: Dictionary = g.map.nodes[g.map.current].duplicate(true)
	var before_walk: Array = g.map.visited.duplicate()
	var behind: Array = g.map.nodes.filter(func(n): return n.col <= here.col).map(func(n): return [n.col, n.row, n.type])
	behind.sort()
	mw.all_shops_b.pressed.emit()
	var shops_ok := true
	for n in g.map.nodes:
		if n.col > here.col and n.type != RunMap.SHOP:
			shops_ok = false
	expect(shops_ok and mw.buttons.size() == g.map.nodes.size(), "debug: All shops makes every later node a shop")
	mw.all_events_b.pressed.emit()
	mw.all_battles_b.pressed.emit()
	var battles_ok := true
	for n in g.map.nodes:
		if n.col > here.col and n.type != RunMap.BATTLE:
			battles_ok = false
	expect(battles_ok, "debug: All battles")
	mw.reroll_b.pressed.emit()
	var behind_after: Array = g.map.nodes.filter(func(n): return n.col <= here.col).map(func(n): return [n.col, n.row, n.type])
	behind_after.sort()
	expect(behind_after == behind and g.map.nodes[g.map.current].col == here.col and g.map.nodes[g.map.current].row == here.row and g.map.visited.size() == before_walk.size() and mw.buttons.size() == g.map.nodes.size() and not g.map.available().is_empty(), "debug: Randomise the rest keeps the nodes behind you and the one you are on, and the screen shows the new map")
	g.map.current = -1
	g.map.visited = []
	mw.show_map(g)
	var avail: Array = g.map.available()
	var blocked := -1
	for n in g.map.nodes:
		if not avail.has(n.id):
			blocked = n.id
	mw.buttons[blocked].pressed.emit()
	await process_frame
	expect(not mdone[0] and mw.visible, "a node you cannot go to does nothing")
	mw.buttons[avail[0]].pressed.emit()
	await process_frame
	expect(mdone[0] and mchosen[0] == avail[0] and not mw.visible and not hud.modal_layer.visible, "clicking a node you can go to chooses it and closes the map")
	# ---- a shop node: the shop opens from the map and Leave shop gives the map back
	g.enter_shop()
	g.gems = 50
	g.stats.dealt = 0
	var sdone := [false]
	var srun := func():
		await hud.shop(g)
		sdone[0] = true
	srun.call()
	await process_frame
	var sh = hud.shop_window
	expect(sh.visible and sh.grid.get_child_count() >= 9 and sh.gems_l.text == "Gems: 50", "the shop shows 9 things and your gems")
	var buy_b: Button = sh.buy_button(0)
	expect(buy_b.text.begins_with("Buy for") and not buy_b.disabled, "each thing has a buy button with its price in its row")
	var dom_n: int = g.collection.size()
	Settings.quick_select = true
	buy_b.pressed.emit()
	Settings.quick_select = false
	expect(g.collection.size() == dom_n + 1 and sh.buy_button(0).text == "Sold" and g.gems < 50, "buying takes gems and the thing shows Sold")
	g.gems = 0
	sh._rebuild()
	expect(sh.buy_button(1).disabled, "too expensive: the button is disabled")
	expect(not sdone[0], "still in the shop")
	sh.leave_b.pressed.emit()
	await process_frame
	expect(sdone[0] and not sh.visible and not hud.modal_layer.visible, "Leave shop closes it and carries on")
	# ---- an event node: splash, busts and a dialogue box; description first, then the options
	g.pl.hp = 20
	g.event = Events.make(g, "woods_shrine", 3)
	var edone := [false]
	var epick := [-99]
	var erun := func():
		epick[0] = await hud.event(g)
		edone[0] = true
	erun.call()
	await process_frame
	var ew = hud.event_window
	expect(ew.visible and not hud.modal_layer.visible, "the event is a screen of its own, below the windows a reward opens")
	# the pick and reward windows must be drawn over the event, or an option that opens one (an artifact, a domino) freezes the game
	expect(ew.get_parent() == hud.pick_window.get_parent().get_parent() and ew.get_index() < hud.pick_window.get_parent().get_index() and ew.get_index() < hud.modal_layer.get_index(), "the pick and reward windows are drawn over the event")
	expect(ew.splash.texture != null and ew.player_bust.texture != null and not ew.npc_bust.visible, "a splash picture and your bust, no NPC in this event")
	expect(ew.title_l.text == g.event.title and ew.text_l.text == g.event.text, "the dialogue box shows the description first")
	expect(ew.continue_b.visible and ew.option_buttons.is_empty(), "with Continue, and no options yet")
	ew.continue_b.pressed.emit()
	await process_frame
	expect(not ew.continue_b.visible and ew.option_buttons.size() == g.event.options.size() and g.event.options.size() == 2, "after the description come the 2 options")
	expect(ew.option_buttons[0].text == g.event.options[0].name, "each option shows its name")
	ew.option_buttons[1].pressed.emit()
	await process_frame
	expect(edone[0] and epick[0] == 1 and ew.visible, "taking an option returns its index and the screen stays for the rewards")
	hud.event_end(g)
	expect(not ew.visible, "event_end closes the screen")
	g.event = {}
	# a choice that comes back (an option with a follow-up): the text says what happened, then the new options
	g.pl.hp = 30
	g.event = Events.make(g, "spiny_treasure", 3)
	g.event.say = "Under the thorns you see it."
	var edone3 := [false]
	var erun3 := func():
		await hud.event(g, false)
		edone3[0] = true
	erun3.call()
	await process_frame
	expect(ew.visible and ew.text_l.text == "Under the thorns you see it." and not ew.continue_b.visible and ew.option_buttons.size() == g.event.options.size(), "asking again shows what happened and the options, without the description")
	ew.option_buttons[0].pressed.emit()
	await process_frame
	expect(edone3[0], "and an option can be taken")
	var said := [false]
	var srun2 := func():
		await hud.event_say(g, "You lost: Slash, Block.")
		said[0] = true
	srun2.call()
	await process_frame
	expect(ew.text_l.text == "You lost: Slash, Block." and ew.continue_b.visible and ew.option_buttons.is_empty() and not said[0], "what happened is told in the dialogue box, with Continue")
	ew.continue_b.pressed.emit()
	await process_frame
	expect(said[0], "Continue goes on")
	hud.event_end(g)
	g.event = {}
	# an option that would kill is red
	g.pl.hp = 2
	g.pl.max_hp = 50
	g.event = Events.make(g, "woods_shrine", 3)
	var deadly_i := -1
	for node in 200:
		g.seed_value = node
		g.event = Events.make(g, "woods_shrine", 3)
		for i in g.event.options.size():
			if g.event.options[i].lethal:
				deadly_i = i
		if deadly_i >= 0:
			break
	var edone2 := [false]
	var erun2 := func():
		await hud.event(g)
		edone2[0] = true
	erun2.call()
	await process_frame
	ew.continue_b.pressed.emit()
	await process_frame
	expect(deadly_i >= 0 and ew.option_buttons[deadly_i].get_theme_color("font_color") == ew.DEADLY, "an option that would kill you is shown in red")
	var calm_i := 1 - deadly_i
	expect(ew.option_buttons[calm_i].get_theme_color("font_color") != ew.DEADLY, "and the other is not")
	ew.option_buttons[calm_i].pressed.emit()
	await process_frame
	hud.event_end(g)
	g.event = {}
	g.pl.hp = g.pl.max_hp

	# ---- inventory shows the weapon
	g.stored_weapons.append(Relics.by_id("killing_edge"))
	hud.open_inventory(g)
	var w_btns := []
	for c in hud.inventory_window.rows.get_children():
		if c is HBoxContainer:
			w_btns.append(c.get_child(2))
	expect(w_btns[0].text == "Equipped" and w_btns[0].disabled and w_btns[1].text == "Equip", "inventory: the weapon in use cannot be unequipped, another one can be equipped")
	w_btns[1].pressed.emit()
	expect(g.weapon.title == "Killing Edge" and g.stored_weapons[0].title == "Short Sword", "equipping a weapon replaces the old one")
	hud.inventory_window.close()
	finish()
