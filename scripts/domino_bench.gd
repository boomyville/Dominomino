extends Node
## The "Sim" button of the domino creator: how strong is the domino in the form, and is it stronger than it was before the last
## change? It is the simulator's add-one test (sim/sim_addone.gd) on one fixed short gauntlet: the computer plays the same seeds
## without the domino (the baseline, played once and kept) and with COPIES of it in the starting stack, and the two are compared.
## Every finished run is kept in a history (FILE), so versions of a domino can be compared with each other and with others.
## The domino does not have to be saved: it is added to the catalogue in memory, under "<name> (draft)", while the test runs.

const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const Characters = preload("res://scripts/characters.gd")
const SimAddone = preload("res://scripts/sim/sim_addone.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimRemoval = preload("res://scripts/sim/sim_removal.gd")

const FILE := "user://sim/creator_bench.json"
const DRAFT := " (draft)"
## Raise ID when anything here changes: older results are then not compared with new ones.
const ID := "b1"
const SEQ := ["battle", "battle", "battle"]
const COPIES := 3               # one more domino barely changes a run: three show up in the numbers
const EXTRA := 10
const SEED := 500000
const SIZES := {"Quick (20 runs)": 20, "Normal (60 runs)": 60, "Long (200 runs)": 200}
const KEEP_HISTORY := 300
const KEEP_BASELINES := 8

signal finished(entry: Dictionary)      # {} when it was stopped or nothing came out

var file := FILE                 # tests use another one
var seq: Array = SEQ             # tests use a shorter gauntlet
var addone = null
var running := false
var _cancelled := false
var _title := ""
var _entry := {}
var _key := ""


## Put a readable row into the catalogue of this process as a retired domino (no shop or reward offers it, so the baseline
## stays the same). Returns its name. tools/sim_worker.gd does the same in the simulator's other processes.
static func register_draft(row: Dictionary) -> String:
	var r: Dictionary = row.duplicate(true)
	r["name"] = str(r.get("name", "")) + DRAFT
	unregister_draft(r.name)
	var ty := DominoSchema.to_row(r)
	ty["ret"] = true
	ty["draft"] = true
	Dominoes.TY.append(ty)
	return r.name


static func unregister_draft(title: String) -> void:
	var i := Dominoes.index_of(title)
	if i >= 0 and title.ends_with(DRAFT):
		Dominoes.TY.remove_at(i)


## The class that plays it: the one whose categories it has.
static func character_for(categories: Array) -> String:
	for id in Characters.LIST:
		if Characters.categories(id).any(func(c): return categories.has(c)):
			return id
	return Characters.DEFAULT


static func default_workers() -> int:
	return 0 if OS.has_feature("web") else clampi(OS.get_processor_count() - 2, 0, 8)


static func config_for(character: String, runs: int, workers: int, gauntlet: Array = SEQ) -> Dictionary:
	return {"seq": gauntlet.duplicate(), "character": character, "strategy": "adaptive", "policy": "explore", "effort": "fast",
			"horizon": 1, "extra": EXTRA, "intro": false, "seed": SEED, "max_cycles": runs, "workers": workers}


## Everything but the domino that a baseline depends on. (A change to the CODE of the game is not noticed.)
static func baseline_key(character: String, runs: int, gauntlet: Array = SEQ) -> String:
	var enemies := FileAccess.get_file_as_string("res://data/enemies.json")
	return "%s|%s|%d|%s|%s|%08x" % [ID, character, runs, "-".join(PackedStringArray(gauntlet.map(func(s): return s.left(1)))),
			SimStats.data_version(), hash(enemies)]


func read() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if not d is Dictionary:
		d = {}
	if not d.get("history") is Array:
		d["history"] = []
	if not d.get("baselines") is Dictionary:
		d["baselines"] = {}
	return d


func _write(d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(file.get_base_dir()))
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))


## One run against an earlier one, seed by seed (far less noise than the two "without the domino" comparisons side by side):
## {change, ci (95% half range, -1: too few seeds), seeds, same (seeds where nothing differed)}. {} when they share no seed.
static func between(newer: Dictionary, older: Dictionary) -> Dictionary:
	if str(newer.get("character", "")) != str(older.get("character", "")):
		return {}
	var diffs := []
	var old: Dictionary = older.get("scores", {})
	for n in newer.get("scores", {}):
		if old.has(n):
			diffs.append(float(newer.scores[n]) - float(old[n]))
	if diffs.is_empty():
		return {}
	return {"change": SimRemoval._mean(diffs), "ci": SimRemoval._half_range(diffs), "seeds": diffs.size(),
			"same": diffs.count(0.0)}


## row: the readable row of the whole domino (with "levels"), level: the one to test, 1 = base. fresh: play the baseline again.
func start(row: Dictionary, level: int, runs: int, workers: int = default_workers(), fresh: bool = false) -> void:
	if running:
		return
	var character := character_for(row.get("categories", []))
	_key = baseline_key(character, runs, seq)        # before the draft is in the catalogue
	_entry = {"name": str(row.name), "level": level, "rarity": str(row.get("rarity", "")), "character": character, "runs": runs,
			"bench": ID, "version": SimStats.data_version(), "row": row.duplicate(true)}
	var cfg := config_for(character, runs, workers, seq)
	cfg["draft"] = row.duplicate(true)
	_title = register_draft(row)
	_cancelled = false
	running = true
	addone = SimAddone.new()
	addone.save_dir = ""                            # not the simulator's own saved test
	add_child(addone)
	addone.finished.connect(_done, CONNECT_DEFERRED)
	var known: Dictionary = {} if fresh else read().baselines.get(_key, {})
	_entry["baseline_reused"] = not known.is_empty()
	if known.is_empty():
		addone.start(cfg, [_title], level, COPIES)
	else:
		addone.resume({"config": cfg, "titles": [_title], "rows": [], "base": known.base, "records": known.records,
				"level": level, "copies": COPIES, "path": ""}, workers)


## What is going on, for a status line.
func status() -> String:
	if not running or addone == null or addone.runner == null:
		return ""
	var what := "without the domino (once, then kept)" if addone.current == "" else "with the domino"
	return "Playing %s: %d / %d runs" % [what, addone.runner.cycles, _entry.runs]


func stop() -> void:
	if running:
		_cancelled = true
		addone.stop()


func _done() -> void:
	var entry := {}
	var d := read()
	if not addone.base.is_empty() and not addone._records.is_empty():
		d.baselines.erase(_key)                     # newest last
		d.baselines[_key] = {"base": addone.base, "records": addone._records}
		while d.baselines.size() > KEEP_BASELINES:
			d.baselines.erase(d.baselines.keys()[0])
	if not _cancelled and not addone.rows.is_empty() and int(addone.rows[0].seeds) > 0:
		var r: Dictionary = addone.rows[0]
		entry = _entry.duplicate(true)
		entry.merge({"time": Time.get_datetime_string_from_system(false, true).left(16), "seeds": r.seeds, "score": r.score,
				"ci": r.ci, "nodes": r.nodes, "cleared": r.cleared, "play_rate": r.play_rate, "drawn": r.drawn,
				"base_cleared": addone.base.cleared})
		entry["scores"] = {}                        # battle score per seed, for between()
		for n in addone.last_records:
			entry.scores[str(n)] = snappedf(float(addone.last_records[n].score), 0.0001)
		d.history.append(entry)
		while d.history.size() > KEEP_HISTORY:
			d.history.pop_front()
	_write(d)
	_clean()
	finished.emit(entry)


func _clean() -> void:
	running = false
	unregister_draft(_title)
	if addone != null:
		addone.queue_free()
		addone = null


func _exit_tree() -> void:
	if running:
		addone.stop()
		running = false
		unregister_draft(_title)
