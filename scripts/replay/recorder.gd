extends RefCounted
## The record of a run a PERSON plays: every decision, in the same form as the simulator's (sim/sim_log.gd) plus what only a person
## can do (map choices, rewinding, restarting, changing gear, the debug buttons). With the seed it is the whole run, and
## replay/replay.gd plays it again. It lives on the game it records (game.recorder); the screens that act for the player add to it.
##
## One file per run in user://sim/runs ("Watch saved..." in the simulator lists them). `mark` is how many entries there were at the
## start of the turn: the saved game goes back to that point, so loading it cuts the record there.

const SimFiles = preload("res://scripts/sim/sim_files.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")

const KEEP := 30                  # files of each kind kept
static var dir := "user://sim/runs"

var entries: Array = []
var mark := 0
var seed_value := 0
var character := "swordmaster"
var kind := "player"              # "player": a normal game with its map. "versus": a gauntlet played against the AI
var seq: Array = []               # versus: the gauntlet
var extra := 0
var intro := true
var path := ""


func _init(run_kind: String = "player") -> void:
	kind = run_kind


func add(e: Dictionary) -> void:
	entries.append(e)


## Take the last entry back (the game refused the action).
func pop() -> void:
	entries.pop_back()


func mark_turn() -> void:
	mark = entries.size()


func to_dict() -> Dictionary:
	return {"version": 1, "kind": kind, "human": true, "map": kind == "player", "seed": seed_value, "character": character, "seq": seq, "extra": extra,
			"intro": intro, "mark": mark, "game": SimStats.data_version(), "entries": entries,
			"saved": Time.get_datetime_string_from_system(false, true)}


func save() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	if path == "":
		path = "%s/%s_%s_seed%d.json" % [dir, kind, SimFiles.stamp(), seed_value]
		_prune()
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(to_dict()))


func _prune() -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	var mine := []
	for f in d.get_files():
		if f.begins_with(kind + "_"):
			mine.append(f)
	mine.sort()                    # the names are dates
	for i in mine.size() - KEEP + 1:
		d.remove(mine[i])


## The record that goes with a loaded game (the newest player run with this seed), cut back to the start of its saved turn.
## null when there is none: a game saved before runs were recorded cannot be replayed.
static func load_for(run_seed: int):
	var d := DirAccess.open(dir)
	if d == null:
		return null
	var names := Array(d.get_files()).filter(func(f): return f.begins_with("player_") and f.ends_with("_seed%d.json" % run_seed))
	if names.is_empty():
		return null
	names.sort()
	var saved := SimFiles.load_run(dir + "/" + str(names.back()))
	if saved.is_empty():
		return null
	var r = load("res://scripts/replay/recorder.gd").new()
	r.seed_value = run_seed
	r.character = str(saved.get("character", "swordmaster"))
	r.mark = int(saved.get("mark", 0))
	r.entries = saved.entries.slice(0, r.mark)
	r.path = dir + "/" + str(names.back())
	return r
