extends SceneTree
## Overnight training of the simulated player (see scripts/sim/sim_train.gd). From the project folder:
##   godot --headless --path . -s tools/train_bot.gd -- hours=8
## or the "Train AI" button on the Player tab of the simulator. It uses the gauntlet, extra dominoes, intro and thinking effort
## set in the simulator. It can be stopped at any time (Ctrl+C, or the button) and started again: it carries on.
##   hours=8     how long            workers=N   players at once (default: processors - 4, at most 8)
##   seeds=24    gauntlets each      pop=16      players in a generation
##   check=60    gauntlets of a check, every=4   generations between checks
##   reset       forget what was learned
##   class=ranger which class plays (default: the one picked in the simulator); each class is learned by itself:
##                weights_<class>.json, and train/<class>/ for where it is

const SimTrain = preload("res://scripts/sim/sim_train.gd")
const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const Library = preload("res://scripts/library.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")

const DEFAULT_SEQ := ["battle", "battle", "shop", "battle", "event", "battle", "battle", "shop", "battle", "battle"]
const STUCK_MSEC := 1200000       # a player that has not finished a gauntlet for this long is stopped

var _args := {}
var _dir := SimTrain.DIR
var _cfg := {}
var _workers := 1
var _class := "swordmaster"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var parts := a.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "1"
	_dir = str(_args.get("dir", SimTrain.DIR))
	if _args.has("job"):
		await _work(str(_args.job))
	else:
		await _train()
	quit()


# ---- a player --------------------------------------------------------------------------------------------------------

## Plays the gauntlets of a job file and writes the fitness of each to <job>.out as soon as it is known.
func _work(path: String) -> void:
	var job := SimTrain.read_json(path)
	if job.is_empty():
		return
	Library.recording = false
	var done: Dictionary = SimTrain.read_json(path + ".out")        # (a player that is started again carries on)
	for s in job.seeds:
		var key := str(int(s))
		if done.has(key):
			continue
		var run = SimRun.new()
		run.extra = int(job.cfg.extra)
		run.character = str(job.cfg.get("character", "swordmaster"))
		run.bot.effort = str(job.cfg.effort)
		run.bot.strategy = str(job.strategy)
		if job.strategy == "trained":
			run.bot.weights = SimTrain.full(job.weights)
		run.policy.mode = "explore"
		var res: Dictionary = await run.play_gauntlet(job.cfg.seq, int(s), bool(job.cfg.intro), int(s))
		run.release()
		done[key] = SimTrain.fitness_of(res)
		SimTrain.write_json(path + ".out", done)


# ---- the teacher -----------------------------------------------------------------------------------------------------

func _config() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load("user://sim_settings.cfg")
	var seq: Array = cfg.get_value("sim", "seq", DEFAULT_SEQ)
	if _args.has("seq"):
		seq = Array(str(_args.seq).split(","))
	var out := {"seq": seq, "extra": int(_args.get("extra", cfg.get_value("sim", "extra", 10))),
			"intro": bool(cfg.get_value("sim", "intro", true)),
			"effort": str(_args.get("effort", ["fast", "normal", "deep"][clampi(int(cfg.get_value("sim", "effort", 1)), 0, 2)]))}
	_class = str(_args.get("class", cfg.get_value("sim", "character", "swordmaster")))
	if _class != "swordmaster":        # (no key for the swordmaster: what was learned before still counts)
		out["character"] = _class
	return out


func _say(text: String) -> void:
	print(text)
	var f := FileAccess.open(_dir + "/" + SimTrain.STATUS, FileAccess.WRITE)
	if f != null:
		f.store_string(text)


func _stop_asked() -> bool:
	return FileAccess.file_exists(_dir + "/" + SimTrain.STOP)


func _train() -> void:
	_cfg = _config()
	if not _args.has("dir"):
		_dir = SimTrain.dir_for(_class)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_dir + "/" + SimTrain.STOP))
	_workers = maxi(1, int(_args.get("workers", clampi(OS.get_processor_count() - 4, 1, 8))))
	var pop := maxi(4, int(_args.get("pop", 16)))
	var per := maxi(2, int(_args.get("seeds", 24)))
	var checks := maxi(2, int(_args.get("check", 60)))
	var every := maxi(1, int(_args.get("every", 4)))
	var until := Time.get_ticks_msec() + int(float(_args.get("hours", 8)) * 3600000.0)
	var state := SimTrain.read_json(_dir + "/" + SimTrain.STATE)
	if _args.has("reset") or state.is_empty() or not SimTrain.same_gauntlet(state.get("cfg", {}), _cfg):
		state = SimTrain.new_state()           # nothing learned yet, or learned for another gauntlet
		_keep_old_weights()
	SimTrain.upgrade(state)
	if str(state.get("version", SimStats.data_version())) != SimStats.data_version():
		# the game changed: what was learned is kept, but the marks to beat are played again
		_keep_old_weights()
		state.erase("adaptive")
		state["best_margin"] = -1.0e9
		state["checks"] = []
	state["version"] = SimStats.data_version()
	state["cfg"] = _cfg
	state["class"] = _class
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_say("Training the %s starts at generation %d, %d players at once." % [_class, int(state.generation), _workers])
	# what the normal player does on the check seeds: the mark to beat
	if not state.has("adaptive"):
		var base := await _play([{"strategy": "adaptive", "weights": {}}], _seeds(SimTrain.CHECK_SEED, checks))
		if base.is_empty():
			_say("Stopped.")
			return
		state["adaptive"] = base[0]
		SimTrain.write_json(_dir + "/" + SimTrain.STATE, state)
	while Time.get_ticks_msec() < until and not _stop_asked():
		var gen := int(state.generation)
		var pool := SimTrain.candidates(state, pop, rng)
		var fitness := await _play(pool.map(func(w): return {"strategy": "trained", "weights": w}), _seeds(1000000 + gen * 1000, per))
		if fitness.is_empty():
			break
		SimTrain.update(state, pool, fitness)
		var mean_fit := 0.0
		for f in fitness:
			mean_fit += f
		_say("Generation %d: players scored %.2f on average, best %.2f.%s" % [gen + 1, mean_fit / fitness.size(), fitness.max(), _last_check(state)])
		if int(state.generation) % every == 0 or gen == 0:
			await _check(state, checks)
		SimTrain.write_json(_dir + "/" + SimTrain.STATE, state)
	if not _stop_asked():
		await _check(state, checks)
		SimTrain.write_json(_dir + "/" + SimTrain.STATE, state)
	_say("Done after %d generations.%s" % [int(state.generation), _last_check(state)])


## The weights found so far are about to be replaced by new ones: keep a copy.
func _keep_old_weights() -> void:
	var path := str(_args.get("out", SimBot.weights_file(_class)))
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path.get_basename() + "_previous.json"))


func _last_check(state: Dictionary) -> String:
	if state.checks.is_empty():
		return ""
	return " Best check: %+.2f against the normal AI (%.2f)." % [float(state.best_margin), float(state.adaptive)]


## The mean on seeds it was not trained on. The best one so far is what the "trained" strategy uses.
func _check(state: Dictionary, checks: int) -> void:
	var got := await _play([{"strategy": "trained", "weights": state.mean}], _seeds(SimTrain.CHECK_SEED, checks))
	if got.is_empty():
		return
	var margin: float = got[0] - float(state.adaptive)
	state.checks.append([int(state.generation), margin])
	if margin > float(state.best_margin):
		state.best_margin = margin
		state.best = state.mean.duplicate()
		var path := str(_args.get("out", SimBot.weights_file(_class)))
		SimTrain.write_json(path, {"class": _class, "weights": state.best, "margin": margin, "generation": int(state.generation), "cfg": _cfg})
	_say("Check at generation %d: trained %.2f, normal AI %.2f (%+.2f)." % [int(state.generation), got[0], float(state.adaptive), margin])


static func _seeds(first: int, n: int) -> Array:
	return range(first, first + n)


## The average fitness of every player on these seeds, each in its own process (the seeds of one player are shared out when
## there are more processes than players). [] when training was stopped.
func _play(players: Array, seeds: Array) -> Array:
	var jobs := []
	var split := maxi(1, _workers / maxi(1, players.size()))
	for i in players.size():
		for part in split:
			var path := "%s/job_%d_%d.json" % [_dir, i, part]
			var share := seeds.filter(func(s): return (s - seeds[0]) % split == part)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".out"))
			SimTrain.write_json(path, {"strategy": players[i].strategy, "weights": players[i].weights, "seeds": share, "cfg": _cfg})
			jobs.append({"player": i, "path": path, "seeds": share.size(), "pid": -1, "tries": 0, "done": 0, "seen": 0})
	var waiting := jobs.duplicate()
	var running := []
	while not waiting.is_empty() or not running.is_empty():
		while running.size() < _workers and not waiting.is_empty():
			var j: Dictionary = waiting.pop_front()
			j.pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
					"-s", "tools/train_bot.gd", "--", "job=" + j.path])
			j.tries += 1
			j.seen = Time.get_ticks_msec()
			running.append(j)
		await create_timer(0.5).timeout
		if _stop_asked():
			for j in running:
				OS.kill(j.pid)
			return []
		for j in running.duplicate():
			var have := SimTrain.read_json(j.path + ".out").size()
			if have > j.done:
				j.done = have
				j.seen = Time.get_ticks_msec()
			if OS.is_process_running(j.pid):
				if Time.get_ticks_msec() - j.seen > STUCK_MSEC:
					OS.kill(j.pid)
				continue
			running.erase(j)
			if SimTrain.read_json(j.path + ".out").size() < j.seeds and j.tries < 3:
				waiting.append(j)          # it crashed: start it again, it carries on where it was
	var sums := []
	var counts := []
	for i in players.size():
		sums.append(0.0)
		counts.append(0)
	for j in jobs:
		for v in SimTrain.read_json(j.path + ".out").values():
			sums[j.player] += float(v)
			counts[j.player] += 1
	var out := []
	for i in players.size():
		out.append(sums[i] / counts[i] if counts[i] > 0 else 0.0)
	if counts.max() == 0:
		_say("No player could finish a gauntlet: training stopped (run the command in a terminal to see the errors).")
		return []
	return out
