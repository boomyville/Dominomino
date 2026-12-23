extends Node
## Plays gauntlets again and again in the background and feeds the results to sim_stats.gd.
##   config: {seq: [10 x "battle"/"shop"/"event"], strategy: one of SimBot.STRATEGIES or "rotate" (every cycle the next one),
##            policy: "explore" / "greedy" / "mixed", effort: "fast"/"normal"/"deep", intro: bool,
##            extra: random dominoes added to the starting stack,
##            horizon: turns the bot looks at (1, 3, 5), banned: a domino name the player never has (sim_removal.gd),
##            added: {title, level, copies} put in the starting stack (sim_addone.gd),
##            only: [cycle numbers] to play instead of 0, 1, 2 ... (max_cycles is their count),
##            max_cycles: 0 = until stopped, seed: first seed, fixed_seed: true = every cycle plays THE SAME seed (the same world, with
##            the player deciding differently each time), workers: number of threads (0 = no threads, the main loop plays in small
##            slices between frames),
##            journal: a file that every finished gauntlet is written to at once (sim_journal.gd). When the file already holds runs,
##            they are counted first and not played again}
## The best run so far (`best`: {rank, result}) is kept: result.log is the record of all its decisions (sim_log.gd).
## workers = 0: one SimRun plays between frames, in slices of SLICE_MS, so the screen stays smooth (the web build, slow).
## workers > 0 plays on that many threads at once (about 20 gauntlets a minute on 8 threads of a 12 thread desktop CPU). Each worker owns a
## SimRun and never yields. Godot 4.1 does not promise that GDScript is safe in several threads at once (in a test a search once
## read a half written value and printed a script error; the search now ignores it and goes on). Results are collected on the main
## thread, so SimStats is only ever touched by one thread. If the output shows script errors from search.gd, use fewer threads.
## stop() ends the cycles at once: the gauntlets in progress are thrown away (they would be biased towards short runs).

const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")
const Library = preload("res://scripts/library.gd")
const SimJournal = preload("res://scripts/sim/sim_journal.gd")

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
	if str(config.get("strategy", "")) == "trained":          # other numbers play differently: not to be added up
		stats.settings += ", trained %08x" % hash(str(SimBot.load_weights()))
	records = {}
	cycles = 0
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
	_runs = []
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
	_mutex.lock()
	for r in _runs:
		if r != null:
			r.abort = true
	_mutex.unlock()
	if _slow_run != null:
		_slow_run.abort = true


func _make_run():
	var run = SimRun.new()
	run.extra = int(config.get("extra", 0))
	run.bot.effort = str(config.get("effort", "normal"))
	run.bot.horizon = int(config.get("horizon", 1))
	run.banned = str(config.get("banned", ""))
	run.added = config.get("added", {})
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
		run_seed += n
		return {"seed": run_seed, "bot_seed": run_seed, "strategy": strategy, "policy": policy}
	return {"seed": run_seed, "bot_seed": hash("bot:%d:%d" % [run_seed, n]) & 0x7fffffff, "strategy": strategy, "policy": policy}


## Play cycle n on this SimRun and return its result (also used by the tests).
func play_cycle(run, n: int) -> Dictionary:
	var p := plan_for(n)
	run.bot.strategy = p.strategy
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


func _process(_delta: float) -> void:
	if not running:
		return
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
	if not _stopping:
		elapsed_msec = Time.get_ticks_msec() - started_msec
	var alive := _slow_run != null
	for t in _threads:
		if t.is_alive():
			alive = true
	if not alive and (_stopping or _no_more_cycles() or not _threads.is_empty() or _runs.size() > 0):
		_finish()


## Add one finished gauntlet to the numbers.
func _count(res: Dictionary) -> void:
	stats.add_run(res)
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
	running = false
	Library.recording = _library_was
	emit_signal("finished")


func _exit_tree() -> void:
	if running:
		stop()
		for t in _threads:
			t.wait_to_finish()
		_threads = []
		var journal := str(config.get("journal", ""))
		for res in _results:            # finished but not counted yet: keep them
			if journal != "":
				SimJournal.append(journal, res)
		_results = []
		Library.recording = _library_was
		running = false
