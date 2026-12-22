extends Node
## Watch a saved run on the real battle screen. A run is the dictionary of SimFiles.run_to_dict: the seed, the settings and every
## decision. For now these are runs of the simulator; a player's run can be watched the same way once the game records its
## decisions in the same form (sim_log.gd) - that needs the map choices, rewinds and restarts as well.
##
## main.gd's game is swapped for one that plays the record, and swapped back on exit.

const SimRun = preload("res://scripts/sim/sim_run.gd")
const ReplayUI = preload("res://scripts/replay/replay_ui.gd")
const ReplayBar = preload("res://scripts/replay/replay_bar.gd")
const Library = preload("res://scripts/library.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")

signal closed

var main = null
var run = null
var ui = null
var bar = null
var result = null           # what the replayed run did, once it is over
var _old_game = null
var _old_speed := 1.0
var _old_active := false
var _library_was := true


func start(main_node, saved: Dictionary) -> void:
	main = main_node
	_old_game = main.game
	_old_speed = main.time_scale
	_old_active = main.run_active
	_library_was = Library.recording
	Library.recording = false          # watching is not playing
	main.run_active = false            # ... and the player's saved game is not touched
	bar = ReplayBar.new()
	add_child(bar)
	run = SimRun.new()
	run.watched = true
	run.ui.release()
	ui = ReplayUI.new()
	ui.game = run
	ui.policy = run.policy
	ui.view = main
	ui.bar = bar
	run.ui = ui
	bar.play_toggled.connect(ui.play)
	bar.next_pressed.connect(ui.next)
	bar.speed_chosen.connect(func(s): main.time_scale = _old_speed * s)
	bar.exit_pressed.connect(close)
	main.hud.cancel_animations()
	main.hud.hide_title()
	main._clear_input()
	main.game = run
	_play(saved)


func _play(saved: Dictionary) -> void:
	var player = run          # (kept: close() may forget it while we wait)
	var res: Dictionary = await player.replay(saved)
	if player != run or ui.dead:
		return
	result = res
	var text := "Replay over: %s, %d of %d nodes cleared." % ["cleared" if res.cleared else "lost", res.nodes_cleared, res.nodes]
	if res.broken or (saved.has("game") and str(saved.game) != SimStats.data_version()):
		text = "The game has changed since this run was saved, so the replay may stop early or differ. " + text
	bar.say(text)
	main.refresh()


func close() -> void:
	if run == null:
		return
	run.abort = true
	ui.stop()
	main.hud.cancel_animations()
	main.game = _old_game
	main.time_scale = _old_speed
	main.run_active = _old_active
	Library.recording = _library_was
	ui.release()
	run.release()
	run = null
	main._clear_input()
	main.refresh()
	closed.emit()
	queue_free()
