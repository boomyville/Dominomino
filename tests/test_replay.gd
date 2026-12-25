extends "res://tests/harness.gd"
## The journal of a simulation (a crash loses only unfinished runs, and it can be resumed) and watching a saved run on the real
## battle screen. Run: godot --headless -s tests/test_replay.gd

const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimJournal = preload("res://scripts/sim/sim_journal.gd")
const SimFiles = preload("res://scripts/sim/sim_files.gd")
const Game = preload("res://scripts/game.gd")

const SEQ := ["battle", "shop", "event", "battle"]
const DIR := "user://test_journal"


func _initialize() -> void:
	await process_frame          # until then the root is not in the tree, and nodes added to it have no get_tree()
	Game.starter_names = []
	await test_journal()
	await test_resume_button()
	await test_watch()
	finish()


func _wait(r) -> void:
	while r.running:
		await process_frame


func _with(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	out.merge(b, true)
	return out


func _run(cfg: Dictionary):
	var r = SimRunner.new()
	root.add_child(r)
	r.start(cfg)
	await _wait(r)
	return r


func test_journal() -> void:
	for p in SimJournal.list(DIR):
		SimJournal.remove(p)
	var path := SimJournal.new_path("a", DIR)
	var cfg := {"seq": SEQ, "effort": "fast", "seed": 500, "max_cycles": 4, "extra": 5, "workers": 0, "strategy": "adaptive", "policy": "explore"}
	var whole = await _run(cfg)
	var part = await _run(_with(cfg, {"max_cycles": 2, "journal": path}))
	expect(part.cycles == 2 and SimJournal.read(path).results.size() == 2, "every finished run is in the journal")
	# the game dies in the middle of writing a record
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	f.seek_end()
	f.store_32(5000)
	f.store_32(1234)
	f.close()
	var j := SimJournal.read(path)
	expect(j.results.size() == 2, "a half written record is left out")
	var again: Dictionary = j.config.duplicate(true)
	again["journal"] = path
	again["max_cycles"] = 4
	again["workers"] = 0
	var res = await _run(again)
	expect(res.resumed == 2 and res.cycles == 4, "resuming counts the old runs and plays only the others")
	expect(SimJournal.read(path).results.size() == 4, "the new runs are added after the good records")
	expect(res.stats.runs == whole.stats.runs and res.stats.battles == whole.stats.battles
			and absf(res.totals.score - whole.totals.score) < 1e-6, "a resumed simulation gives the numbers of an uninterrupted one")
	for r in [whole, part, res]:
		r.queue_free()


## The window finds the interrupted simulation and carries it on.
func test_resume_button() -> void:
	for p in SimJournal.list(DIR):
		SimJournal.remove(p)
	var path := SimJournal.new_path("b", DIR)
	var cfg := {"seq": SEQ, "effort": "fast", "seed": 700, "max_cycles": 2, "extra": 3, "workers": 0, "strategy": "adaptive", "policy": "explore", "journal": path}
	var first = await _run(cfg)
	first.queue_free()
	var header: Dictionary = SimJournal.read(path).config
	header["max_cycles"] = 3
	var results: Array = SimJournal.read(path).results
	SimJournal.create(path, {"config": header, "version": load("res://scripts/sim/sim_stats.gd").data_version()})
	SimJournal.append(path, results[0])
	var win = load("res://scenes/sim_window.tscn").instantiate()
	root.add_child(win)
	win.journal_dir = DIR
	win.open()
	win.autosave_c.button_pressed = false        # no report files from a test
	win._sync_resume()
	expect(win.resume_b.visible and win.resume_b.text == "Resume (1 done)", "the window offers to resume (%s)" % win.resume_b.text)
	win._resume()
	await _wait(win.runner)
	await process_frame
	expect(win.runner.cycles == 3 and win.runner.resumed == 1 and SimJournal.read(path).results.size() == 3, "resume plays the rest")
	win.queue_free()


func test_watch() -> void:
	var runner = await _run({"seq": SEQ, "effort": "fast", "seed": 900, "max_cycles": 1, "extra": 8, "workers": 0, "strategy": "adaptive", "policy": "explore"})
	var original: Dictionary = runner.best.result
	var saved: Dictionary = JSON.parse_string(JSON.stringify(SimFiles.run_to_dict(original)))
	runner.queue_free()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var mine = main.game
	main.time_scale = 0.01
	var replay = load("res://scripts/replay/replay.gd").new()
	main.add_child(replay)
	replay.start(main, saved)
	expect(main.game != mine, "the screen shows the replayed game")
	# pause, step, play on
	replay.ui.play(false)
	for i in 30:
		await process_frame
	var at: int = replay.run.runlog.cursor
	for i in 30:
		await process_frame
	expect(replay.run.runlog.cursor == at, "paused: nothing happens")
	replay.ui.next()
	for i in 200:
		await process_frame
	expect(replay.run.runlog.cursor == at + 1 or replay.run.runlog.cursor == at + 2, "Next plays one step (%d -> %d)" % [at, replay.run.runlog.cursor])
	replay.ui.play(true)
	var until := Time.get_ticks_msec() + 90000
	while replay.result == null and Time.get_ticks_msec() < until:
		await process_frame
	var got = replay.result
	expect(got != null and not got.broken, "the replay runs to the end")
	if got != null:
		expect(got.cleared == original.cleared and got.nodes_cleared == original.nodes_cleared
				and JSON.stringify(got.battles) == JSON.stringify(original.battles), "... with the same battles as the run that was recorded")
	replay.close()
	await process_frame
	expect(main.game == mine, "leaving puts your own game back")
	# leaving in the middle
	replay = load("res://scripts/replay/replay.gd").new()
	main.add_child(replay)
	replay.start(main, saved)
	for i in 40:
		await process_frame
	replay.close()
	for i in 60:
		await process_frame
	expect(main.game == mine and main.time_scale == 0.01, "leaving in the middle puts everything back")
	# the Watch button of the simulator window leads here, and leaving goes back to the window
	main.hud.open_simulator()
	main.hud.sim_window._watch(saved)
	await process_frame
	expect(main.game != mine and not main.hud.sim_window.visible, "Watch in the simulator window starts the replay")
	for c in main.get_children():
		if c.has_method("close") and c.get("run") != null:
			c.close()
	await process_frame
	expect(main.game == mine and main.hud.sim_window.visible, "Exit goes back to the simulator")
	main.queue_free()
