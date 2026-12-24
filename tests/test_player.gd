extends "res://tests/harness.gd"
## A person's run is recorded and can be watched again (also after Save / Load), and "you against the AI". A robot clicks the real
## windows and plays through main.gd the way a person does. Run: godot --headless -s tests/test_player.gd

const Game = preload("res://scripts/game.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const Recorder = preload("res://scripts/replay/recorder.gd")
const SimFiles = preload("res://scripts/sim/sim_files.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")

var main = null
var bot = null
var shopped := 0
var events := 0
var take_events := false
var compared: Array = []      # the comparisons of the versus mode


func _initialize() -> void:
	Game.starter_names = []
	SaveGame.path = "user://test_save.dat"
	Recorder.dir = "user://test_player_runs"
	_clear_runs()
	SaveGame.delete()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.time_scale = 0.01
	bot = SimBot.new()
	bot.effort = "fast"
	await test_record_and_watch()
	await test_load_keeps_the_record()
	await test_versus()
	await test_versus_shop_and_event()
	_clear_runs()
	SaveGame.delete()
	finish()


func _clear_runs() -> void:
	var d := DirAccess.open(Recorder.dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)


## Answer whatever window is open. True when there was one.
func _click() -> bool:
	var hud = main.hud
	if main.versus != null and main.versus.window.visible:
		if main.versus.window.ok_b.disabled:
			return true
		compared.append(main.versus.last)
		main.versus.window.ok_b.pressed.emit()
		return true
	for w in [hud.reward_window, hud.pick_window]:
		if w.visible:
			w.visible = false
			w.chosen.emit([0] if w.get("multi") == true else 0)
			return true
	if hud.upgrade_window.visible:
		hud.upgrade_window.visible = false
		hud.upgrade_window.closed.emit()
		return true
	if hud.shop_window.visible:
		var g = main.game
		for i in g.shop.size():
			if g.can_buy(i) and g.shop[i].kind == "domino":
				g.buy(i)
				shopped += 1
				break
		hud.shop_window._on_leave()
		return true
	if hud.victory_window.visible:
		hud.victory_window.visible = false
		hud.victory_window.continue_pressed.emit()
		return true
	if hud.intermission_window.visible:
		hud.intermission_window.visible = false
		hud.intermission_window.next_pressed.emit()
		return true
	if hud.map_window.visible:
		hud.map_window.visible = false
		hud.map_window.chosen.emit(main.game.map.available()[0])
		return true
	if hud.event_window.visible:
		if take_events and events == 0:
			events += 1
			hud.event_window.chosen.emit(0)
		else:
			hud.event_window.chosen.emit(-1)
		hud.event_window._next.emit()
		return false
	return false


## Wait until it is your move (or the run is over).
func _until_my_turn() -> void:
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until:
		await process_frame
		if _click():
			continue
		var g = main.game
		if g.in_battle and g.busy == 0 and not g.ended and (main.versus == null or not main.versus.window.visible):
			await process_frame
			if g.busy == 0:
				return
		if g.ended:
			return


## One turn played like a person: place a domino, OK ... End turn.
func _turn() -> void:
	var g = main.game
	for n in 12:
		if not g.in_battle or g.busy != 0 or g.ended or g.hand.is_empty() or not g.playable_any():
			break
		var p: Dictionary = await bot.plan(g)
		if p.line.steps.is_empty():
			break
		var step: Dictionary = p.line.steps[0]
		var i: int = g.hand.find(step.real)
		if i < 0:
			break
		main.pending = {"x": step.m.x, "y": step.m.y, "rot": step.m.rot, "a": g.hand[i].a, "b": g.hand[i].b, "i": i}
		if not g.check_p(main.pending).ok:
			main.pending = null
			break
		main._commit_pending()
		await _until_my_turn()
		if main.game.history.turn != g.history.turn:
			break
	if g.in_battle and g.busy == 0 and not g.ended:
		main._on_end_pressed()
	await _until_my_turn()


## What a run looks like, to see that the replay is the same game.
func _shape(g) -> Array:
	return [g.battle_no, g.history.turn, g.pl.hp, g.lives, g.foe.hp, g.gems, g.collection.map(func(d): return d.data.title), g.rng.state]


func _watch(path: String) -> Dictionary:
	var saved := SimFiles.load_run(path)
	var mine = main.game
	var replay = load("res://scripts/replay/replay.gd").new()
	main.add_child(replay)
	replay.start(main, saved)
	var until := Time.get_ticks_msec() + 90000
	while replay.result == null and Time.get_ticks_msec() < until:
		await process_frame
	var out := {"result": replay.result, "shape": _shape(replay.run) if replay.run != null else []}
	replay.close()
	await process_frame
	expect(main.game == mine, "leaving the replay puts your game back")
	return out


func test_record_and_watch() -> void:
	main._start_new_run(4242)
	await _until_my_turn()
	for t in 14:
		if main.game.ended:
			break
		await _turn()
	var g = main.game
	expect(g.recorder != null and g.recorder.entries.size() > 10, "a run of yours is recorded (%d entries, battle %d)" % [g.recorder.entries.size(), g.battle_no])
	if g.can_rewind_turn():
		main._on_rewind_turn()
		await _until_my_turn()
		await _turn()
		expect(g.recorder.entries.any(func(e): return e.t == "rewind"), "rewinding the turn is recorded")
	g.recorder.save()
	var shape := _shape(g)
	var got: Dictionary = await _watch(g.recorder.path)
	expect(got.result != null and not got.result.broken, "your run replays to the end")
	expect(str(got.shape) == str(shape), "... and ends in the same state %s / %s" % [str(got.shape).left(60), str(shape).left(60)])


func test_load_keeps_the_record() -> void:
	main._start_new_run(777)
	await _until_my_turn()
	for t in 3:
		await _turn()
	var g = main.game
	var path: String = g.recorder.path
	# leave in the middle of a turn, as with the menu button
	if not g.hand.is_empty() and g.playable_any():
		var p: Dictionary = await bot.plan(g)
		if not p.line.steps.is_empty():
			var s: Dictionary = p.line.steps[0]
			var i: int = g.hand.find(s.real)
			main.pending = {"x": s.m.x, "y": s.m.y, "rot": s.m.rot, "a": g.hand[i].a, "b": g.hand[i].b, "i": i}
			main._commit_pending()
			await _until_my_turn()
	main._open_menu()
	main._load_run()
	await _until_my_turn()
	g = main.game
	expect(g.recorder != null and g.recorder.path == path and g.recorder.entries.size() == g.recorder.mark + 1 and g.recorder.entries.back().t == "load", "loading cuts the record back to the saved turn")
	for t in 4:
		if main.game.ended:
			break
		await _turn()
	g.recorder.save()
	var shape := _shape(g)
	var got: Dictionary = await _watch(g.recorder.path)
	expect(got.result != null and not got.result.broken and str(got.shape) == str(shape), "a run that was loaded replays the same %s / %s" % [str(got.shape).left(60), str(shape).left(60)])


func test_versus() -> void:
	main._open_menu()
	var mine = main.game
	main.hud.open_simulator()
	var win = main.hud.sim_window
	win.intro_c.button_pressed = true
	win.effort_b.select(0)
	win.horizon_b.select(0)
	for b in win.kind_buttons:
		b.select(0)                   # every node a battle
	var settings := "user://sim_settings.cfg"       # (playing saves the settings: put the person's back afterwards)
	var before_text := FileAccess.get_file_as_string(settings) if FileAccess.file_exists(settings) else ""
	win._play_yourself()
	if before_text != "":
		FileAccess.open(settings, FileAccess.WRITE).store_string(before_text)
	await process_frame
	expect(main.versus != null and main.game != mine and not win.visible, "Play it yourself opens the battle screen")
	await _until_my_turn()
	compared.clear()
	var same := 0
	var same_moves := 0
	for t in 8:
		if main.versus == null or main.game.ended:
			break
		# the player thinks exactly like the AI: the comparison must come out even
		main.versus.bot.plans = bot.plans
		var before := compared.size()
		await _turn()
		if compared.size() > before:
			var c: Dictionary = compared.back()
			if c.you_moves == c.ai_moves:
				same_moves += 1
				if absf(c.you.score - c.ai.score) < 0.01 and c.you.foe_hp == c.ai.foe_hp and c.you.hp == c.ai.hp:
					same += 1
				else:
					print(c)
	expect(compared.size() >= 4, "a comparison after each turn (%d)" % compared.size())
	expect(compared.any(func(c): return not c.line_moves.is_empty()), "the AI's own battle lists its dominoes")
	var shown: String = load("res://scripts/replay/compare_window.gd").describe(compared.back())
	expect(compared.back().ai_moves.all(func(m): return m in shown) and compared.back().line_moves.all(func(m): return m in shown), "the window names every domino of the AI")
	expect(same_moves >= 2 and same == same_moves, "the same moves from the same start give the same numbers (%d of %d)" % [same, same_moves])
	expect(compared.size() > 0 and compared.back().has("ai_battle") and compared.back().wins.size() == 3, "with the totals of the battle")
	if main.versus != null:
		var path_dir := DirAccess.open(Recorder.dir)
		while main.game.busy != 0 and not main.game.ended:
			await process_frame
			_click()
		var at = main.game.recorder
		main._open_menu()
		await process_frame
		expect(main.versus == null and main.game == mine and win.visible, "Menu leaves, back to the simulator")
		var got: Dictionary = await _watch(at.path)
		expect(got.result != null and not got.result.broken, "the run you played against the AI can be watched")
	win.close()


## A gauntlet with a shop and an event, played and watched.
func test_versus_shop_and_event() -> void:
	shopped = 0
	take_events = true
	main.play_versus({"seq": ["battle", "shop", "event", "battle"], "intro": true, "extra": 4, "seed": 12, "effort": "fast", "horizon": 1, "strategy": "adaptive"})
	await _until_my_turn()
	var rec = main.game.recorder
	var until := Time.get_ticks_msec() + 120000
	while main.versus != null and not main.game.ended and not main.game.sequence_done and Time.get_ticks_msec() < until:
		await _turn()
	expect(events == 1 and rec.entries.any(func(e): return e.t == "event"), "an event is played and recorded")
	expect(rec.entries.any(func(e): return e.t == "shop_end"), "so is the shop (%d bought)" % shopped)
	while main.game.busy != 0 and not main.game.ended and not main.game.sequence_done:
		await process_frame
		_click()
	for i in 200:              # the closing message, if the gauntlet was cleared
		await process_frame
		_click()
	if main.versus != null:
		main._open_menu()
		await process_frame
	var shape := _shape_of_record(rec)
	var got: Dictionary = await _watch(rec.path)
	expect(got.result != null and not got.result.broken, "the run with shop and event replays (%s)" % str(shape))
	main.hud.sim_window.close()


func _shape_of_record(rec) -> Array:
	return [rec.entries.size(), rec.entries.filter(func(e): return e.t == "choose").size()]
