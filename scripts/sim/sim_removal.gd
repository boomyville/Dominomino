extends Node
## The removal test of a fixed seed: what is one domino worth in THIS world? After a simulation (the baseline) the same attempts
## (same seed, same bot seeds) are played again without one domino, for every domino of the best run in turn (SimRun.banned).
## The deck choices must be "explore": the learned scores of "greedy" change while it runs, so the attempts would not match.

const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")

const DIR := "user://sim"

signal finished

var titles: Array = []        # the dominoes to leave out
var rows: Array = []          # one per domino done: {title, attempts, score, nodes, cleared, best_score}: changes without it
var base: Dictionary = {}     # the baseline: {attempts, score, nodes, cleared, best_score}
var current := ""             # the domino left out now
var running := false
var runner = null             # the SimRunner of the domino left out now
var _config: Dictionary = {}
var _stopping := false


## baseline: a SimRunner that has finished with fixed_seed, policy "explore" and at least one cycle.
func start(baseline) -> void:
	_config = baseline.config.duplicate(true)
	_config["max_cycles"] = baseline.cycles
	base = _numbers(baseline)
	var seen := {}
	for b in baseline.best.result.battles:
		for key in b.deck:
			seen[SimKey.title(key)] = true
	titles = seen.keys()
	titles.sort()
	rows = []
	_stopping = false
	running = true
	_next()


## Stop now: the dominoes already done are kept.
func stop() -> void:
	_stopping = true
	if runner != null:
		runner.stop()


static func _numbers(r) -> Dictionary:
	var n := float(maxi(1, r.cycles))
	return {"attempts": r.cycles, "score": r.totals.score / n, "nodes": r.totals.nodes / n, "cleared": r.totals.cleared / n,
			"best_score": SimRunner.run_score(r.best.result) if not r.best.is_empty() else 0.0}


func _next() -> void:
	if runner != null:
		runner.queue_free()
		runner = null
	if _stopping or rows.size() >= titles.size():
		running = false
		current = ""
		emit_signal("finished")
		return
	current = titles[rows.size()]
	runner = SimRunner.new()
	add_child(runner)
	runner.finished.connect(_done, CONNECT_DEFERRED)
	var cfg := _config.duplicate(true)
	cfg["banned"] = current
	runner.start(cfg)


func _done() -> void:
	if not _stopping:
		var now := _numbers(runner)
		var row := {"title": current, "attempts": now.attempts}
		for k in ["score", "nodes", "cleared", "best_score"]:
			row[k] = float(now[k]) - float(base[k])
		rows.append(row)
	_next()


## Most missed first: the biggest loss of battle score without it.
func sorted_rows() -> Array:
	var out := rows.duplicate()
	out.sort_custom(func(p, q): return p.score < q.score)
	return out


func text() -> String:
	var out := "Seed %d, %d attempts each. All dominoes: score %.2f, %.1f nodes, %d%% cleared.\n" % [int(_config.get("seed", 0)),
			base.attempts, base.score, base.nodes, int(round(base.cleared * 100.0))]
	out += "Change without the domino (minus = it helps). Score = battle scores of a run added up.\n\n"
	for r in sorted_rows():
		out += "%s:  average score %+.2f,  nodes %+.1f,  cleared %+d%%,  best run score %+.2f\n" % [r.title, r.score, r.nodes,
				int(round(r.cleared * 100.0)), r.best_score]
	return out


## Write the table. Returns the path, "" if there is nothing or it could not be written.
static func save(removal, dir: String = DIR) -> String:
	if removal.rows.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/sim_removal_%s.csv" % [dir, Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_csv_line(PackedStringArray(["seed", "removed", "attempts", "score_change", "nodes_change", "cleared_change", "best_score_change"]))
	for r in removal.sorted_rows():
		f.store_csv_line(PackedStringArray([str(int(removal._config.get("seed", 0))), r.title, str(r.attempts), "%.4f" % r.score,
				"%.3f" % r.nodes, "%.3f" % r.cleared, "%.4f" % r.best_score]))
	return path
