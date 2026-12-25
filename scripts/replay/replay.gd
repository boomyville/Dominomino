extends Node
## Watch a saved run on the real battle screen. A run is the dictionary of SimFiles.run_to_dict: the seed, the settings and every
## decision. For now these are runs of the simulator; a player's run can be watched the same way once the game records its
## decisions in the same form (sim_log.gd) - that needs the map choices, rewinds and restarts as well.
##
## main.gd's game is swapped for one that plays the record, and swapped back on exit.

const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimLog = preload("res://scripts/sim/sim_log.gd")
const ReplayUI = preload("res://scripts/replay/replay_ui.gd")
const ReplayBar = preload("res://scripts/replay/replay_bar.gd")
const Library = preload("res://scripts/library.gd")
const SaveGame = preload("res://scripts/save_game.gd")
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
	if bool(saved.get("human", false)):
		_play_human(saved)
	else:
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


## A person's run: the game plays itself on from each decision, we give it the next one.
func _play_human(saved: Dictionary) -> void:
	var player = run
	var log_ = SimLog.new()
	log_.entries = saved.entries
	log_.side = _gear
	player.map_run = bool(saved.get("map", true))
	player.extra = int(saved.get("extra", 0))
	player.character = str(saved.get("character", "swordmaster"))
	player.prepare(saved.get("seq", []), int(saved.seed), log_)
	if bool(saved.get("intro", true)):
		await player.run_intro()
	else:
		await player.travel(true)
	if player != run:
		return
	await player.stuck_check()
	while player == run and not ui.dead:
		await _settle(player, log_)
		if player != run or ui.dead or log_.broken:
			break
		var e: Dictionary = log_.peek()
		if e.is_empty() or not str(e.t) in ["play", "end", "rewind", "restart", "load", "debug_win", "debug_add", "debug_mark"]:
			break
		if not bool(e.get("q", false)):
			await ui.before_step(player, e)
			if player != run or ui.dead:
				return
		log_.take(str(e.t))
		match str(e.t):
			"play":
				var m: Dictionary = SimLog.move(e.m)
				if m.i >= player.hand.size() or not player.can_queue() or not player.check_p(m).ok:
					log_.broken = true
					break
				player.play_domino(m)
			"end":
				player.end_turn()
			"rewind":
				if not player.restart_turn():
					log_.broken = true
				main._refresh_ui()
			"restart":
				if player.restart_battle():
					main._refresh_ui()
					player.stuck_check()
				else:
					log_.broken = true
			"load":
				if SaveGame.read_text(player, str(e.save)):
					main._clear_input()
					main._refresh_ui()
					player.stuck_check()
				else:
					log_.broken = true
			"debug_win":
				player.debug_end_battle()
			"debug_add":
				player.debug_add_to_hand(int(e.type), int(e.level))
			"debug_mark":
				player.debug_mark_hand(str(e.kind), int(e.n))
	if player != run or ui.dead:
		return
	result = {"broken": log_.broken, "battle_no": player.battle_no, "ended": player.ended}
	var text := "Replay over: the record ends in battle %d%s." % [player.battle_no, " (run lost)" if player.ended else ""]
	if log_.broken or (saved.has("game") and str(saved.game) != SimStats.data_version()):
		text = "The game has changed or the record does not fit, so the replay may stop early. " + text
	bar.say(text)
	main._refresh_ui()


## Wait until the game wants the next decision (at once when the next one was made while the last was still resolving).
func _settle(player, log_) -> void:
	while player == run and not ui.dead:
		var e: Dictionary = log_.peek()
		if bool(e.get("q", false)) and player.busy == 2:
			return
		if player.busy == 0 or player.ended or player.sequence_done or player.abort or log_.broken:
			return
		await get_tree().process_frame


func _gear(e: Dictionary) -> void:
	var i := int(e.i)
	var list: Array = run.stored_weapons if str(e.op) == "weapon" else (run.relics if str(e.op) == "unequip" else run.stored_relics)
	if i < 0 or i >= list.size():
		return
	match str(e.op):
		"weapon":
			run.equip_weapon(list[i])
		"unequip":
			run.unequip_relic(list[i])
		_:
			run.equip_relic(list[i])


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
