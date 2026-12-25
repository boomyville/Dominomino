extends "res://tests/harness.gd"
## The simulator playing with several processes (sim_runner.gd, tools/sim_worker.gd). Run: godot --headless -s tests/test_processes.gd

const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const Game = preload("res://scripts/game.gd")


func _initialize() -> void:
	await process_frame          # until then the root is not in the tree, and nodes added to it have no get_tree()
	var cfg := {"seq": ["battle", "battle"], "strategy": "trained", "effort": "fast", "horizon": 1, "extra": 2, "intro": true,
			"max_cycles": 6, "seed": 77, "workers": 0}
	var alone: Dictionary = await play(cfg, false)
	cfg.workers = 3
	var many: Dictionary = await play(cfg, false)
	expect(many.size() == 6 and str(many) == str(alone), "3 processes play the same runs as one player (%d, %d)" % [many.size(), alone.size()])
	var crashed: Dictionary = await play(cfg, true)
	expect(crashed.size() == 6 and str(crashed) == str(alone), "a process that dies is started again (%d)" % crashed.size())
	var runner := SimRunner.new()
	root.add_child(runner)
	cfg.max_cycles = 0
	runner.start(cfg)
	var until := Time.get_ticks_msec() + 90000
	while runner.cycles < 2 and Time.get_ticks_msec() < until:
		await process_frame
	var pids: Array = runner._procs.map(func(p): return p.pid)
	runner.stop()
	while runner.running:
		await process_frame
	await create_timer(1.0).timeout
	expect(runner.cycles >= 2 and pids.size() == 3 and pids.all(func(p): return not OS.is_process_running(p)), "Stop ends the processes and keeps what was finished")
	runner.queue_free()
	finish()


## {cycle: [score, nodes, cleared]} in cycle order.
func play(cfg: Dictionary, crash: bool) -> Dictionary:
	var runner := SimRunner.new()
	root.add_child(runner)
	runner.start(cfg)
	if crash and not runner._procs.is_empty():
		OS.kill(runner._procs[0].pid)
	while runner.running:
		await process_frame
	var out := {}
	for n in range(6):
		if runner.records.has(n):
			var r: Dictionary = runner.records[n]
			out[n] = [snappedf(r.score, 0.0001), r.nodes, r.cleared]
	runner.queue_free()
	return out
