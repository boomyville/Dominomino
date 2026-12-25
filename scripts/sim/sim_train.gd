extends RefCounted
## Teaches the simulated player by playing: finds the numbers (Search.WEIGHTS) it judges a turn by. The method is the
## cross-entropy method, a simple kind of reinforcement learning for a handful of numbers:
##   1. a generation is the current best guess (the mean) and POP - 1 random variations of it
##   2. every one plays the same gauntlets (the same seeds); its fitness is how well they went
##   3. the mean moves to the best quarter, and the variations get as wide as that quarter is spread
## Now and then the mean plays a fixed set of seeds it was not trained on, next to the normal player ("adaptive"). The best mean
## of those checks is written to user://sim/weights.json (other classes: weights_<class>.json), which the strategy "trained" uses.
## tools/train_bot.gd runs it; each player is a separate process (threads can crash Godot, a process cannot take the others down).

const Search = preload("res://scripts/solver/search.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimRunner = preload("res://scripts/sim/sim_runner.gd")

const DIR := "user://sim/train"
const STATE := "state.json"
const STATUS := "status.txt"
const STOP := "stop"
const CHECK_SEED := 900000       # the seeds of the checks: never used for training
const PARAMS := SimBot.PARAMS


static func new_state() -> Dictionary:
	var mean := {}
	var sd := {}
	for k in PARAMS:
		mean[k] = float(PARAMS[k][0])
		sd[k] = float(PARAMS[k][1])
	return {"generation": 0, "mean": mean, "sd": sd, "best": {}, "best_margin": -1.0e9, "checks": []}


## A state saved by an earlier version may not have every number yet: the new ones start at their beginning, the rest is kept.
static func upgrade(state: Dictionary) -> void:
	for k in PARAMS:
		if not state.mean.has(k):
			state.mean[k] = float(PARAMS[k][0])
			state.sd[k] = float(PARAMS[k][1])


## Each class keeps what it learned in its own folder. (The swordmaster's is the one from before there were classes.)
static func dir_for(id: String, base: String = DIR) -> String:
	return base if id == "swordmaster" else base + "/" + id


## Whether a saved gauntlet is the one asked for. (Read back from JSON, every number is a float: compare after the same trip.)
static func same_gauntlet(saved: Dictionary, asked: Dictionary) -> bool:
	return JSON.stringify(saved) == JSON.stringify(JSON.parse_string(JSON.stringify(asked)))


static func candidates(state: Dictionary, pop: int, rng: RandomNumberGenerator) -> Array:
	var out := [state.mean.duplicate()]
	for i in pop - 1:
		var c := {}
		for k in PARAMS:
			c[k] = maxf(0.0, rng.randfn(float(state.mean[k]), float(state.sd[k])))
		out.append(c)
	return out


## Move the mean to the best quarter (better ones count more). fitness[i] belongs to pool[i].
static func update(state: Dictionary, pool: Array, fitness: Array) -> void:
	var order := range(pool.size())
	order.sort_custom(func(a, b): return fitness[a] > fitness[b])
	var n := maxi(2, pool.size() / 4)
	for k in PARAMS:
		var sum := 0.0
		var total := 0.0
		for i in n:
			var w := float(n - i)
			sum += w * float(pool[order[i]][k])
			total += w
		var mean := sum / total
		var spread := 0.0
		for i in n:
			spread += pow(float(pool[order[i]][k]) - mean, 2.0)
		spread = sqrt(spread / n)
		state.mean[k] = 0.3 * float(state.mean[k]) + 0.7 * mean
		state.sd[k] = maxf(0.15 * float(PARAMS[k][1]), 0.5 * float(state.sd[k]) + 0.5 * spread)      # never stop trying new things
	state.generation = int(state.generation) + 1


## All the numbers of a player: the trained ones over the normal ones.
static func full(weights: Dictionary) -> Dictionary:
	var out: Dictionary = Search.WEIGHTS.duplicate()
	for k in weights:
		out[k] = float(weights[k])
	return out


## How well one gauntlet went: the battle scores added up, and 1 more for getting through.
static func fitness_of(res: Dictionary) -> float:
	return SimRunner.run_score(res) + (1.0 if res.cleared else 0.0)


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


## Written to another file first, so a crash cannot leave half a file.
static func write_json(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var target := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(target)
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), target)
