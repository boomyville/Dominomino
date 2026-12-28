extends SceneTree
## One process of the simulator (scripts/sim/sim_runner.gd starts it): plays its share of the gauntlets and writes each to its file
## the moment it is finished. It ends when its share is done, or when the game that started it is gone.

const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimJournal = preload("res://scripts/sim/sim_journal.gd")
const Library = preload("res://scripts/library.gd")
const GameScript = preload("res://scripts/game.gd")
const DominoBench = preload("res://scripts/domino_bench.gd")

const ORPHAN_SEC := 180.0


func _initialize() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("job="):
			path = a.substr(4)
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		quit(1)
		return
	var job: Dictionary = f.get_var()
	f.close()
	await _work(job)
	quit()


func _work(job: Dictionary) -> void:
	Library.recording = false
	if job.config.has("draft"):          # the domino creator's Sim button: a domino that is not saved
		DominoBench.register_draft(job.config.draft)
	var rules: Dictionary = job.rules
	GameScript.starter_gear = rules.starter_gear
	GameScript.starter_names = rules.starter_names
	GameScript.board_tiles = rules.board_tiles
	GameScript.custom_foes = rules.custom_foes
	var runner = SimRunner.new()
	runner.config = job.config
	SimRunner.list_enemy(job.config)
	var done := {}
	for n in job.done:
		done[int(n)] = true
	var max_cycles := int(job.config.get("max_cycles", 0))
	var only: Array = job.config.get("only", [])
	var i := int(job.index)
	while max_cycles <= 0 or i < max_cycles:
		var n: int = int(only[i]) if not only.is_empty() else i
		i += int(job.count)
		if done.has(n):
			continue
		if not _wanted(job.dir):
			runner.free()
			return
		var s := FileAccess.open(job.dir + "/scores", FileAccess.READ)
		if s != null:
			runner.scores = s.get_var()
		var run = runner._make_run()
		var res: Dictionary = await runner.play_cycle(run, n)
		run.release()
		if _wanted(job.dir):
			SimJournal.append(job.out, res)
	runner.free()
	FileAccess.open("%s/w%d.done" % [job.dir, int(job.index)], FileAccess.WRITE).store_string("done")


## The game that asked is still there.
func _wanted(dir: String) -> bool:
	var path := dir + "/alive"
	return FileAccess.file_exists(path) and Time.get_unix_time_from_system() - float(FileAccess.get_modified_time(path)) < ORPHAN_SEC
