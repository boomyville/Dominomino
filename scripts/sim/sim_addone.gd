extends Node
## The add-one test: how strong is a domino? The gauntlet is played on many seeds as it is (the baseline), then the SAME seeds are played
## again with the domino added to the starting stack (SimRun.added), one domino after the other. Every domino gets the same number of
## runs, the rare ones too. A domino is judged against the typical domino of its own rarity in this test, not against zero: one more
## domino also thins the deck, so an average one can look slightly bad.
## The state is written after every domino (STATE), so a test that was stopped or crashed can be carried on.

const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimRemoval = preload("res://scripts/sim/sim_removal.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimFiles = preload("res://scripts/sim/sim_files.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimScenarios = preload("res://scripts/sim/sim_scenarios.gd")

const DIR := "user://sim"
const STATE := "addone_state.json"
const MIN_GROUP := 4            # dominoes of a rarity needed before they are each other's yardstick
const FDR := 0.10
const RARELY := 0.25            # played less than this share of the times it was drawn: the AI may not know how to use it

signal finished

var titles: Array = []          # the dominoes to add, one after the other
var rows: Array = []            # one per domino done: {title, rarity, seeds, score, ci, nodes, cleared, play_rate, drawn}
var base: Dictionary = {}       # the baseline: {runs, score, nodes, cleared, win_rate}
var level := 1                  # 1 = as found, 2 = upgraded
var copies := 1
var current := ""               # the domino being tested ("": the baseline)
var running := false
var runner = null
var last_records: Dictionary = {}      # the records of the domino done last (domino_bench.gd compares versions with them)
var save_dir := DIR             # "": nothing is written
var path := ""                  # the CSV table
var _records: Dictionary = {}   # seed number -> {score, nodes, cleared} of the baseline
var _config: Dictionary = {}
var _stopping := false


## The dominoes that can be tested: every one a player can be given. rarity: "c"/"u"/"r"/"l", "" = all of them.
static func candidates(owned: Array, rarity: String = "") -> Array:
	var out := []
	for row in Dominoes.TY:
		if not row.r in ["c", "u", "r", "l"] or row.get("ret", false):
			continue
		if rarity != "" and row.r != rarity:
			continue
		if Dominoes.can_offer(row.get("cat", []), owned, "reward"):
			out.append(row.n)
	return out


## The names typed by a person ("slash, Quick Draw"): {titles: [as in the game], unknown: [what was not found]}.
static func parse_names(text: String) -> Dictionary:
	var out := {"titles": [], "unknown": []}
	for part in text.split(",", false):
		var want := part.strip_edges().to_lower()
		if want == "":
			continue
		var found := ""
		for row in Dominoes.TY:
			if str(row.n).to_lower() == want:
				found = row.n
		if found == "":
			out.unknown.append(part.strip_edges())
		elif not out.titles.has(found):
			out.titles.append(found)
	return out


## config: as for SimRunner (seq, strategy, effort, horizon, extra, intro, workers, seed), max_cycles = seeds per domino.
func start(config: Dictionary, names: Array, add_level: int = 1, add_copies: int = 1) -> void:
	_config = config.duplicate(true)
	for k in ["journal", "banned", "only", "added", "fixed_seed"]:
		_config.erase(k)
	_config["policy"] = "explore"          # learned scores change while running, the runs would not match
	if str(_config.get("strategy", "")) == "trained":
		_config["weights"] = SimBot.load_weights(SimBot.weights_file(str(_config.get("character", "swordmaster"))))      # the same numbers for the baseline and every domino, also after Resume
	_config["max_cycles"] = maxi(1, int(_config.get("max_cycles", 100)))
	titles = names.duplicate()
	level = add_level
	copies = maxi(1, add_copies)
	rows = []
	base = {}
	_records = {}
	path = ""
	_stopping = false
	running = true
	_next()


## Carry on a test from its state (read_state). False: there is nothing to carry on.
func resume(state: Dictionary, workers: int) -> bool:
	if state.is_empty():
		return false
	_config = state.config
	_config["workers"] = workers
	titles = state.titles
	rows = state.rows
	base = state.base
	level = int(state.level)
	copies = int(state.copies)
	path = str(state.path)
	_records = {}
	for k in state.records:
		_records[int(k)] = state.records[k]
	_stopping = false
	running = true
	_next()
	return true


## The unfinished test in `dir` of this version of the game, {} if there is none.
static func read_state(dir: String = DIR) -> Dictionary:
	var file := dir + "/" + STATE
	if not FileAccess.file_exists(file):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (d is Dictionary) or str(d.get("version", "")) != SimStats.data_version():
		return {}
	if d.rows.size() >= d.titles.size():
		return {}
	return d


func stop() -> void:
	_stopping = true
	if runner != null:
		runner.stop()


func _next() -> void:
	if runner != null:
		runner.queue_free()
		runner = null
	if _stopping or (not base.is_empty() and rows.size() >= titles.size()):
		running = false
		current = ""
		emit_signal("finished")
		return
	current = "" if base.is_empty() else str(titles[rows.size()])
	runner = SimRunner.new()
	add_child(runner)
	runner.finished.connect(_done, CONNECT_DEFERRED)
	var cfg := _config.duplicate(true)
	if current != "":
		cfg["added"] = {"title": current, "level": level, "copies": copies}
	runner.start(cfg)


func _done() -> void:
	if not _stopping:
		if current == "":
			_take_baseline()
		else:
			_take_domino()
		_write()
	_next()


func _take_baseline() -> void:
	var n := float(maxi(1, runner.cycles))
	var rep: Dictionary = runner.stats.report()
	base = {"runs": runner.cycles, "score": runner.totals.score / n, "nodes": runner.totals.nodes / n,
			"cleared": runner.totals.cleared / n, "win_rate": rep.win_rate}
	if _mixed():
		base["by"] = {}
		var by := _by_scenario(runner.records.keys(), func(k): return float(runner.records[k].cleared))
		for id in by:
			base.by[id] = by[id]
	_records = {}
	for k in runner.records:
		var r: Dictionary = runner.records[k]
		_records[k] = {"score": r.score, "nodes": r.nodes, "cleared": r.cleared}


func _take_domino() -> void:
	last_records = runner.records
	var diffs := {"score": [], "nodes": [], "cleared": []}
	var both: Array = runner.records.keys().filter(func(n): return _records.has(n))
	for n in both:
		for k in diffs:
			diffs[k].append(float(runner.records[n][k]) - float(_records[n][k]))
	var row := {"title": current, "rarity": _rarity(current), "seeds": diffs.score.size()}
	for k in diffs:
		row[k] = SimRemoval._mean(diffs[k])
	if _mixed():
		row["by"] = _by_scenario(both, func(n): return float(runner.records[n].score) - float(_records[n].score))
	row["ci"] = SimRemoval._half_range(diffs.score)
	var k: int = runner.stats._kind("%s|%d" % [current, level])
	row["drawn"] = runner.stats.drawn[k] if k >= 0 else 0.0
	row["play_rate"] = runner.stats.played[k] / row.drawn if k >= 0 and row.drawn > 0.0 else 0.0
	rows.append(row)


func _mixed() -> bool:
	return bool(_config.get("scenarios", false))


## {scenario id: average of value(cycle) over its cycles}.
static func _by_scenario(cycles: Array, value: Callable) -> Dictionary:
	var lists := {}
	for n in cycles:
		var id: String = SimScenarios.for_cycle(int(n)).id
		if not lists.has(id):
			lists[id] = []
		lists[id].append(float(value.call(n)))
	var out := {}
	for id in lists:
		out[id] = SimRemoval._mean(lists[id])
	return out


static func _rarity(title: String) -> String:
	var i := Dominoes.index_of(title)
	return str(Dominoes.TY[i].r) if i >= 0 else ""


static func _median(list: Array) -> float:
	if list.is_empty():
		return 0.0
	var s := list.duplicate()
	s.sort()
	var m := s.size() / 2
	return float(s[m]) if s.size() % 2 == 1 else (float(s[m - 1]) + float(s[m])) / 2.0


## The rows with what they are worth against the others, strongest first: + vs (change minus the typical change of its rarity),
## q (chance that this is luck, over all the rows) and verdict.
func ranked() -> Array:
	var by_rarity := {}
	var all := []
	for r in rows:
		if not by_rarity.has(r.rarity):
			by_rarity[r.rarity] = []
		by_rarity[r.rarity].append(float(r.score))
		all.append(float(r.score))
	var out := []
	var p_values := []
	var with_p := []
	for r in rows:
		var row: Dictionary = r.duplicate()
		var yard := 0.0            # too few to compare with: against "no domino added"
		if by_rarity[r.rarity].size() >= MIN_GROUP:
			yard = _median(by_rarity[r.rarity])
		elif all.size() >= MIN_GROUP:
			yard = _median(all)
		row["vs"] = float(r.score) - yard
		if float(r.ci) > 0.0:
			p_values.append(SimStats.p_value(row.vs / (float(r.ci) / 1.96)))
			with_p.append(row)
		out.append(row)
	var q := SimStats.bh_q(p_values)
	for i in with_p.size():
		with_p[i]["q"] = q[i]
	for row in out:
		row["verdict"] = verdict_of(row)
	out.sort_custom(func(a, b): return a.vs > b.vs)
	return out


static func verdict_of(row: Dictionary) -> String:
	if float(row.ci) < 0.0:
		return "too few runs"
	var v := "-"
	if row.has("q") and float(row.q) < FDR:
		v = "OP" if float(row.vs) > 0.0 else "WEAK"
	elif float(row.ci) > 0.0 and absf(float(row.vs)) > float(row.ci) / 1.96:
		v = "strong?" if float(row.vs) > 0.0 else "weak?"
	if float(row.get("drawn", 0.0)) >= 10.0 and float(row.get("play_rate", 0.0)) < RARELY:
		v += " (AI rarely plays it)"
	return v


## One line about the baseline, with a warning when the gauntlet cannot tell strong from very strong.
func summary() -> String:
	if base.is_empty():
		return ""
	var out := "Without any added domino: score %.2f, %.1f nodes, %d%% cleared, %d%% of battles won (%d runs)." % [
			float(base.score), float(base.nodes), int(round(float(base.cleared) * 100.0)), int(round(float(base.win_rate) * 100.0)), int(base.runs)]
	if base.has("by"):
		var parts := []
		for s in SimScenarios.LIST:
			if base.by.has(s.id):
				parts.append("%s %d%%" % [s.id, int(round(float(base.by[s.id]) * 100.0))])
		return out + " Cleared by scenario: %s." % ", ".join(parts)
	if float(base.cleared) > 0.8 or float(base.win_rate) > 0.9:
		out += " EASY: most battles are won, so dominoes differ only in HP saved. Use more battles or fewer extra dominoes."
	elif float(base.cleared) < 0.05 and float(base.nodes) < 3.0:
		out += " Very hard: most runs end early, so a domino has little time to show."
	return out


func _write() -> void:
	if save_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_dir))
	var state := FileAccess.open(save_dir + "/" + STATE, FileAccess.WRITE)
	if state != null:
		state.store_string(JSON.stringify({"version": SimStats.data_version(), "config": _config, "titles": titles, "rows": rows,
				"base": base, "records": _records, "level": level, "copies": copies, "path": path if path != "" else _new_path()}))
	if rows.is_empty():
		return
	if path == "":
		path = _new_path()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var ids := SimScenarios.LIST.map(func(s): return s.id) if _mixed() else []
	f.store_csv_line(PackedStringArray(["domino", "rarity", "level", "copies", "runs", "score_change", "score_range", "vs_rarity", "q",
			"nodes_change", "cleared_change", "play_rate", "verdict", "class"] + ids.map(func(id): return "change_" + id)))
	for r in ranked():
		var by: Dictionary = r.get("by", {})
		f.store_csv_line(PackedStringArray([r.title, r.rarity, str(level), str(copies), str(int(r.seeds)), "%.4f" % r.score,
				"" if float(r.ci) < 0.0 else "%.4f" % r.ci, "%.4f" % r.vs, "%.4f" % r.q if r.has("q") else "",
				"%.3f" % r.nodes, "%.3f" % r.cleared, "%.3f" % r.play_rate, r.verdict, str(_config.get("character", "swordmaster"))]
				+ ids.map(func(id): return "%.4f" % by[id] if by.has(id) else "")))


func _new_path() -> String:
	if path == "":
		path = "%s/sim_addone_%s.csv" % [save_dir, SimFiles.stamp()]
	return path
