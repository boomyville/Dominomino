extends Node
## Plays gauntlets again and again in the background and feeds the results to sim_stats.gd.
##   config: {seq: [10 x "battle"/"shop"/"event"], strategy: one of SimBot.STRATEGIES or "rotate" (every cycle the next one),
##            policy: "explore" / "greedy" / "mixed", effort: "fast"/"normal"/"deep", intro: bool,
##            extra: random dominoes added to the starting stack,
##            horizon: turns the bot looks at (1, 3, 5), banned: a domino name the player never has (sim_removal.gd),
##            added: {title, level, copies} put in the starting stack (sim_addone.gd),
##            scenarios: true = cycle n is played in scenario n of sim_scenarios.gd (the add-one test),
##            weights: what the trained strategy judges by (read from its file when missing),
##            only: [cycle numbers] to play instead of 0, 1, 2 ... (max_cycles is their count),
##            max_cycles: 0 = until stopped, seed: first seed, fixed_seed: true = every cycle plays THE SAME seed (the same world, with
##            the player deciding differently each time), workers: number of threads (0 = no threads, the main loop plays in small
##            slices between frames),
##            journal: a file that every finished gauntlet is written to at once (sim_journal.gd). When the file already holds runs,
##            they are counted first and not played again}
## The best run so far (`best`: {rank, result}) is kept: result.log is the record of all its decisions (sim_log.gd).
## workers = 0: one SimRun plays between frames, in slices of SLICE_MS, so the screen stays smooth (the web build, slow).
## workers > 0 plays that many at once, each in its own PROCESS (tools/sim_worker.gd): a headless Godot that writes its finished
## gauntlets to a file, which is read here. Threads are not used when processes can be: GDScript in several threads corrupts memory
## in Godot 4.1 and takes the game down. A process that does die is started again and carries on. (Without the editor binary,
## e.g. an exported game, it is still threads.)
## stop() ends the cycles at once: the gauntlets in progress are thrown away (they would be biased towards short runs).

const GameScript = preload("res://scripts/game.gd")
const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimScenarios = preload("res://scripts/sim/sim_scenarios.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")
const Library = preload("res://scripts/library.gd")
const SimJournal = preload("res://scripts/sim/sim_journal.gd")
const Enemies = preload("res://scripts/enemies.gd")
const EnemyRating = preload("res://scripts/sim/enemy_rating.gd")

const PROC_DIR := "user://sim/procs"
const POLL_MS := 500
const MAX_CRASHES := 3            # of one process in a row without finishing a gauntlet: it is given up

const SLICE_MS := 10
const SCORE_EVERY := 25           # cycles between new numbers for the greedy policy

signal progress(cycles: int)
signal finished

var config: Dictionary = {}
var stats = null                   # SimStats of this simulation
var cycles := 0                    # gauntlets finished and counted
var running := false
var started_msec := 0
var elapsed_msec := 0
var scores: Dictionary = {}        # for the greedy policy (copied by the workers at the start of every gauntlet)
var best: Dictionary = {}          # the best run so far: {rank, result}
var totals := {"cleared": 0, "nodes": 0, "score": 0.0}     # sums over the counted gauntlets

var records: Dictionary = {}       # cycle number -> {score, nodes, cleared, titles}
var resumed := 0                   # gauntlets taken from the journal
var fights: Array = []             # when rating an enemy: {extra, won, loss, turns} per fight
var _done: Dictionary = {}         # ... their cycle numbers (not changed while the workers run)

var _mutex := Mutex.new()
var _threads: Array = []
var _runs: Array = []              # one SimRun per worker (to abort)
var _results: Array = []           # finished gauntlets waiting to be counted
var _next_cycle := 0               # the number of the next gauntlet to start
var _stopping := false
var _slice_t0 := 0
var _slow_run = null
var _library_was := true
var _last_scores_at := 0
var _procs: Array = []             # {pid, index, out, offset, tries, over}
var _proc_dir := ""
var _proc_count := 0
var _polled := 0
var _got: Dictionary = {}          # cycles that have arrived from the processes


## A good number of threads for this machine: some cores are left for the game and the system (12 logical cores: 8, which works;
## more than 8 is not offered, 10 made a 12 thread machine unusable). Web: none.
static func default_threads() -> int:
	if OS.has_feature("web"):
		return 0
	return clampi(OS.get_processor_count() - 4, 0, 8)


func start(cfg: Dictionary) -> void:
	if running:
		return
	config = cfg.duplicate(true)
	if config.has("only"):
		config["max_cycles"] = config.only.size()
	stats = SimStats.new()
	stats.settings = "starters+%d, look %d, %s" % [int(config.get("extra", 0)), int(config.get("horizon", 1)),
			str(config.get("effort", "normal"))]
	if str(config.get("character", "swordmaster")) != "swordmaster":      # tables of different classes are not added up
		stats.settings += ", " + str(config.character)
	if str(config.get("strategy", "")) == "trained":          # other numbers play differently: not to be added up
		if not config.has("weights"):
			config["weights"] = SimBot.load_weights(SimBot.weights_file(str(config.get("character", "swordmaster"))))        # the same numbers for every gauntlet, even if training goes on
		stats.settings += ", trained %08x" % hash(str(config.weights))
	records = {}
	fights = []
	cycles = 0
	list_enemy(config)
	_results = []
	_next_cycle = 0
	_stopping = false
	scores = {}
	best = {}
	totals = {"cleared": 0, "nodes": 0, "score": 0.0}
	_last_scores_at = 0
	_done = {}
	resumed = 0
	_open_journal()
	running = true
	started_msec = Time.get_ticks_msec()
	elapsed_msec = 0
	_library_was = Library.recording
	Library.recording = false          # a simulation is not the player's history (library.gd)
	var workers := int(config.get("workers", default_threads()))
	if OS.has_feature("web"):
		workers = 0                    # the web export is built without threads
	_runs = []
	_procs = []
	if workers > 0 and OS.has_feature("editor") and _start_processes(workers):
		return
	for i in workers:
		_runs.append(null)
	for i in workers:
		var t := Thread.new()
		if t.start(_worker.bind(i)) != OK:
			continue
		_threads.append(t)
	if _threads.is_empty():
		_slow_loop()


## Count the runs that are already in the journal, or start a new journal.
func _open_journal() -> void:
	var path := str(config.get("journal", ""))
	if path == "":
		return
	var old := SimJournal.read(path) if FileAccess.file_exists(path) else {}
	if old.is_empty():
		var header := config.duplicate(true)
		header.erase("journal")
		SimJournal.create(path, {"config": header, "version": SimStats.data_version()})
		return
	SimJournal.repair(path, int(old.good))
	for res in old.results:
		_count(res)
		_done[int(res.cycle)] = true
	resumed = cycles
	_last_scores_at = cycles
	if str(config.get("policy", "explore")) != "explore":
		scores = stats.learned_scores()


## Stop now. The report can be read at once; finished is emitted when the workers are done.
func stop() -> void:
	_stopping = true
	for p in _procs:
		if not p.over:
			OS.kill(p.pid)
			p.over = true
	_mutex.lock()
	for r in _runs:
		if r != null:
			r.abort = true
	_mutex.unlock()
	if _slow_run != null:
		_slow_run.abort = true


## The enemy being rated (config.enemy) is listed for the battles to find. Also called by each sim process.
static func list_enemy(cfg: Dictionary) -> void:
	if cfg.has("enemy"):
		Enemies.LIST[EnemyRating.ID] = cfg.enemy


func _make_run():
	var run = SimRun.new()
	if config.has("enemy"):
		run.own_foe = EnemyRating.ID
	run.extra = int(config.get("extra", 0))
	run.character = str(config.get("character", "swordmaster"))
	run.bot.effort = str(config.get("effort", "normal"))
	run.bot.horizon = int(config.get("horizon", 1))
	run.banned = str(config.get("banned", ""))
	run.added = config.get("added", {})
	if config.has("weights"):
		run.bot.weights = config.weights.duplicate()
	return run


## How good a run was, to find the best one: the nodes cleared count most (a cleared gauntlet most of all), then how well the battles went.
static func run_rank(res: Dictionary) -> float:
	return (1000.0 if res.cleared else 0.0) + 100.0 * int(res.nodes_cleared) + 10.0 * run_score(res)


## The battle scores of one gauntlet added up.
static func run_score(res: Dictionary) -> float:
	var score := 0.0
	for b in res.battles:
		score += float(b.score)
	return score


## The settings of cycle n: {seed, bot_seed, strategy, policy}. With a fixed seed every cycle is the same world; what differs is the
## player's own random numbers (bot_seed).
func plan_for(n: int) -> Dictionary:
	var strategy := str(config.get("strategy", "adaptive"))
	if strategy == "rotate":
		strategy = SimBot.STRATEGIES[n % SimBot.STRATEGIES.size()]
	var policy := str(config.get("policy", "explore"))
	if policy == "mixed":
		policy = "greedy" if n % 2 == 1 else "explore"
	var run_seed := int(config.get("seed", 100000))
	if not bool(config.get("fixed_seed", false)):
		run_seed += n / maxi(1, config.get("extras", [0]).size())      # every deck size meets the same seeds
		return {"seed": run_seed, "bot_seed": run_seed, "strategy": strategy, "policy": policy}
	return {"seed": run_seed, "bot_seed": hash("bot:%d:%d" % [run_seed, n]) & 0x7fffffff, "strategy": strategy, "policy": policy}


## Play cycle n on this SimRun and return its result (also used by the tests).
func play_cycle(run, n: int) -> Dictionary:
	var p := plan_for(n)
	run.bot.strategy = p.strategy
	var extras: Array = config.get("extras", [])
	if not extras.is_empty():
		run.extra = int(extras[n % extras.size()])
	run.scenario = SimScenarios.for_cycle(n) if bool(config.get("scenarios", false)) else {}
	run.policy.mode = p.policy
	_mutex.lock()
	run.policy.scores = scores
	_mutex.unlock()
	var res: Dictionary = await run.play_gauntlet(config.get("seq", []), int(p.seed), bool(config.get("intro", true)), int(p.bot_seed))
	res["cycle"] = n
	return res


func _claim_cycle() -> int:
	_mutex.lock()
	while _done.has(_next_cycle):
		_next_cycle += 1
	var n := _next_cycle
	var max_cycles := int(config.get("max_cycles", 0))
	if _stopping or (max_cycles > 0 and n >= max_cycles):
		n = -1
	else:
		_next_cycle += 1
		if config.has("only"):
			n = int(config.only[n])
	_mutex.unlock()
	return n


## Every gauntlet is played by a NEW SimRun: a game object that has played one run does not start the next one exactly like a new
## object (some state of the game is not reset by new_game), and a seed must always play the same run.
func _worker(idx: int) -> void:
	while true:
		var n := _claim_cycle()
		if n < 0:
			break
		var run = _make_run()
		_mutex.lock()
		_runs[idx] = run
		run.abort = _stopping
		_mutex.unlock()
		var res = await play_cycle(run, n)
		run.release()
		if res == null or res.aborted:
			break
		_mutex.lock()
		_results.append(res)
		_mutex.unlock()


func _slow_loop() -> void:
	while true:
		var n := _claim_cycle()
		if n < 0:
			break
		_slice_t0 = Time.get_ticks_msec()
		_slow_run = _make_run()
		_slow_run.set_host(self)
		_slow_run.abort = _stopping
		var res = await play_cycle(_slow_run, n)
		_slow_run.release()
		if res == null or res.aborted:
			break
		_mutex.lock()
		_results.append(res)
		_mutex.unlock()
		await get_tree().process_frame
	_slow_done()


func _slow_done() -> void:
	_slow_run = null


## Called by the game inside a gauntlet (the time-sliced mode only): let the screen draw when the slice is used up.
func breathe() -> void:
	if Time.get_ticks_msec() - _slice_t0 >= SLICE_MS:
		await get_tree().process_frame
		_slice_t0 = Time.get_ticks_msec()


# ---- processes ----------------------------------------------------------------------------------------------------------

func _start_processes(count: int) -> bool:
	_proc_dir = "%s/%d_%d" % [PROC_DIR, OS.get_process_id(), get_instance_id()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_proc_dir))
	_clear_proc_dir()
	_proc_count = count
	_got = {}
	_polled = 0
	_beat()
	_write_scores()
	for i in count:
		var p := {"pid": -1, "index": i, "out": "%s/w%d.simj" % [_proc_dir, i], "offset": 0, "tries": 0, "over": false}
		SimJournal.create(p.out, {"config": {}})
		if _spawn(p):
			_procs.append(p)
	return not _procs.is_empty()


func _spawn(p: Dictionary) -> bool:
	var job := "%s/w%d.job" % [_proc_dir, p.index]
	var f := FileAccess.open(job, FileAccess.WRITE)
	if f == null:
		return false
	var plain := config.duplicate(true)
	plain.erase("journal")
	f.store_var({"config": plain, "index": p.index, "count": _proc_count, "done": _done.keys() + _got.keys(), "out": p.out,
			"dir": _proc_dir,
			# the rules switches of this game: a new process starts with the defaults
			"rules": {"starter_gear": GameScript.starter_gear, "starter_names": GameScript.starter_names,
					"board_tiles": GameScript.board_tiles, "custom_foes": GameScript.custom_foes}})
	f.close()
	p.pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "tools/sim_worker.gd", "--", "job=" + job])
	return p.pid > 0


## A sign of life: the processes stop by themselves when it stops (the game was closed or crashed).
func _beat() -> void:
	var f := FileAccess.open(_proc_dir + "/alive", FileAccess.WRITE)
	if f != null:
		f.store_string(str(Time.get_unix_time_from_system()))


func _write_scores() -> void:
	var f := FileAccess.open(_proc_dir + "/scores.tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_var(scores)
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(_proc_dir + "/scores.tmp"), ProjectSettings.globalize_path(_proc_dir + "/scores"))


func _take(p: Dictionary) -> void:
	var got := SimJournal.read_new(p.out, p.offset)
	p.offset = got.offset
	for res in got.results:
		var n := int(res.cycle)
		if not _got.has(n):
			_got[n] = true
			p.tries = 0
			_results.append(res)


## Read what the processes finished and start the dead ones again.
func _poll() -> void:
	if Time.get_ticks_msec() - _polled < POLL_MS:
		return
	_polled = Time.get_ticks_msec()
	_beat()
	for p in _procs:
		var alive: bool = not p.over and OS.is_process_running(p.pid)
		_take(p)                  # (after the check: nothing written before it ended is missed)
		if alive or p.over:
			continue
		if FileAccess.file_exists("%s/w%d.done" % [_proc_dir, p.index]):
			p.over = true
			continue
		p.tries += 1
		if p.tries > MAX_CRASHES or not _spawn(p):
			push_warning("A simulation process kept failing and was given up.")
			p.over = true


func _clear_proc_dir() -> void:
	var d := DirAccess.open(_proc_dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)


func _process(_delta: float) -> void:
	if not running:
		return
	if not _procs.is_empty():
		_poll()
	_mutex.lock()
	var batch := _results
	_results = []
	_mutex.unlock()
	var journal := str(config.get("journal", ""))
	for res in batch:
		if journal != "":
			SimJournal.append(journal, res)
		_count(res)
	if not batch.is_empty():
		emit_signal("progress", cycles)
		if str(config.get("policy", "explore")) != "explore" and cycles - _last_scores_at >= SCORE_EVERY:
			_last_scores_at = cycles
			var fresh: Dictionary = stats.learned_scores()
			_mutex.lock()
			scores = fresh
			_mutex.unlock()
			if not _procs.is_empty():
				_write_scores()
	if not _stopping:
		elapsed_msec = Time.get_ticks_msec() - started_msec
	var alive := _slow_run != null
	for t in _threads:
		if t.is_alive():
			alive = true
	if not _procs.is_empty():
		if _procs.all(func(p): return p.over) and _results.is_empty():
			_finish()
		return
	if not alive and (_stopping or _no_more_cycles() or not _threads.is_empty() or _runs.size() > 0):
		_finish()


## Add one finished gauntlet to the numbers.
func _count(res: Dictionary) -> void:
	stats.add_run(res)
	if config.has("enemy"):
		for b in res.battles:
			fights.append({"extra": int(res.extra), "won": b.won, "loss": b.loss, "turns": b.turns})
	cycles += 1
	var titles := {}
	for b in res.battles:
		for key in b.deck:
			titles[SimKey.title(key)] = true
	records[int(res.cycle)] = {"score": run_score(res), "nodes": int(res.nodes_cleared), "cleared": 1 if res.cleared else 0,
			"titles": titles}
	totals.cleared += 1 if res.cleared else 0
	totals.nodes += int(res.nodes_cleared)
	totals.score += run_score(res)
	var rank := run_rank(res)
	if best.is_empty() or rank > float(best.rank):
		best = {"rank": rank, "result": res}


func _no_more_cycles() -> bool:
	var max_cycles := int(config.get("max_cycles", 0))
	_mutex.lock()
	while _done.has(_next_cycle):
		_next_cycle += 1
	var done := max_cycles > 0 and _next_cycle >= max_cycles and _results.is_empty()
	_mutex.unlock()
	return done


func _finish() -> void:
	for t in _threads:
		t.wait_to_finish()
	_threads = []
	_runs = []
	if not _procs.is_empty():
		_procs = []
		_clear_proc_dir()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_proc_dir))
	running = false
	Library.recording = _library_was
	Enemies.LIST.erase(EnemyRating.ID)
	emit_signal("finished")


func _exit_tree() -> void:
	if running:
		stop()
		for t in _threads:
			t.wait_to_finish()
		_threads = []
		var journal := str(config.get("journal", ""))
		for p in _procs:
			_take(p)
		_procs = []
		for res in _results:            # finished but not counted yet: keep them
			if journal != "":
				SimJournal.append(journal, res)
		_results = []
		Library.recording = _library_was
		running = false
