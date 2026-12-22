extends Node
## The removal test: what is one domino worth? After a simulation (the baseline) the runs that had a domino are played again
## without it (SimRun.banned), with the same seed and bot seed, one domino after the other. The result is the average of the
## differences, run by run. New seeds: every domino seen. One fixed seed: the dominoes of the best run, in that world only.
## The deck choices must be "explore": the learned scores of "greedy" change while it runs, so the runs would not match.

const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")

const DIR := "user://sim"
const MIN_RUNS := 5        # runs with a domino before a range is given

signal finished

var titles: Array = []        # the dominoes to leave out
var rows: Array = []          # one per domino done: {title, seeds, score, ci, nodes, cleared}: changes without it (ci: +- of score)
var base: Dictionary = {}     # the baseline: {runs, score, nodes, cleared}, averages
var current := ""             # the domino left out now
var running := false
var runner = null             # the SimRunner of the domino left out now
var save_dir := ""            # set: the table is written after every domino
var path := ""                # where it was written
var _records: Dictionary = {}
var _config: Dictionary = {}
var _stopping := false


## baseline: a SimRunner that has finished with policy "explore" and at least one cycle.
func start(baseline) -> void:
	_config = baseline.config.duplicate(true)
	_records = baseline.records.duplicate(true)
	var n := float(maxi(1, baseline.cycles))
	base = {"runs": baseline.cycles, "score": baseline.totals.score / n, "nodes": baseline.totals.nodes / n, "cleared": baseline.totals.cleared / n}
	var seen := {}
	if bool(_config.get("fixed_seed", false)):
		for b in baseline.best.result.battles:
			for key in b.deck:
				seen[SimKey.title(key)] = true
	else:
		for r in _records.values():
			seen.merge(r.titles)
	titles = seen.keys()
	titles.sort()
	rows = []
	path = ""
	_stopping = false
	running = true
	_next()


## Stop now: the dominoes already done are kept.
func stop() -> void:
	_stopping = true
	if runner != null:
		runner.stop()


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
	var had := _records.keys().filter(func(n): return _records[n].titles.has(current))
	had.sort()
	runner = SimRunner.new()
	add_child(runner)
	runner.finished.connect(_done, CONNECT_DEFERRED)
	var cfg := _config.duplicate(true)
	cfg.erase("journal")          # the journal is the main simulation's
	cfg["banned"] = current
	cfg["only"] = had
	runner.start(cfg)


func _done() -> void:
	if not _stopping:
		var diffs := {"score": [], "nodes": [], "cleared": []}
		for n in runner.records:
			for k in diffs:
				diffs[k].append(float(runner.records[n][k]) - float(_records[n][k]))
		var row := {"title": current, "seeds": runner.records.size()}
		for k in diffs:
			row[k] = _mean(diffs[k])
		row["ci"] = _half_range(diffs.score)
		rows.append(row)
		if save_dir != "":
			save(self, save_dir)
	_next()


static func _mean(list: Array) -> float:
	var t := 0.0
	for v in list:
		t += v
	return t / maxf(1.0, list.size())


## Half of the 95% range of an average (about: 1.96 standard errors). -1: fewer than MIN_RUNS numbers, too few to say.
static func _half_range(list: Array) -> float:
	if list.size() < MIN_RUNS:
		return -1.0
	var m := _mean(list)
	var sq := 0.0
	for v in list:
		sq += (v - m) * (v - m)
	return 1.96 * sqrt(sq / (list.size() - 1) / list.size())


## Most missed first: the biggest loss of battle score without it. Those with too few runs come last.
func sorted_rows() -> Array:
	var out := rows.duplicate()
	out.sort_custom(func(p, q):
		if (p.ci < 0.0) != (q.ci < 0.0):
			return q.ci < 0.0
		return p.score < q.score)
	return out


func text() -> String:
	var fixed := bool(_config.get("fixed_seed", false))
	var out := "%s, %d runs. All dominoes: score %.2f, %.1f nodes, %d%% cleared.\n" % [
			("Seed %d only" % int(_config.get("seed", 0))) if fixed else "Many seeds", base.runs, base.score, base.nodes, int(round(base.cleared * 100.0))]
	out += "Change without the domino (minus = it helps). Score = battle scores of a run added up.\n"
	out += "A range that includes 0 means you cannot tell.\n\n"
	for r in sorted_rows():
		out += "%s:  score %+.2f %s,  nodes %+.1f,  cleared %+d%%,  in %d runs\n" % [r.title, r.score,
				("(+-%.2f)" % r.ci) if r.ci >= 0.0 else "(too few runs)", r.nodes, int(round(r.cleared * 100.0)), r.seeds]
	return out


## Write the table (again to the same file, if it has been written before). Returns the path, "" if there is nothing to write.
static func save(removal, dir: String = DIR) -> String:
	if removal.rows.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	if removal.path == "":
		removal.path = "%s/sim_removal_%s.csv" % [dir, Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")]
	var f := FileAccess.open(removal.path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_csv_line(PackedStringArray(["removed", "runs", "score_change", "score_range", "nodes_change", "cleared_change"]))
	for r in removal.sorted_rows():
		f.store_csv_line(PackedStringArray([r.title, str(r.seeds), "%.4f" % r.score, "" if r.ci < 0.0 else "%.4f" % r.ci,
				"%.3f" % r.nodes, "%.3f" % r.cleared]))
	return removal.path
