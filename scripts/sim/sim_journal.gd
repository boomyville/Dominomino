extends RefCounted
## The runs of a simulation on disk, each written the moment it is finished, so a crash loses only the runs that were still being
## played. A journal is one file: first the settings ({config, version}), then one record per finished gauntlet (the result of
## SimRun.play_gauntlet, its log as plain entries). Each is stored as its length and var_to_bytes, so a record that was only half
## written when the game died is simply left out.

const SimLog = preload("res://scripts/sim/sim_log.gd")

const DIR := "user://sim/journal"
const KEEP := 3             # journals kept (the newest ones)


static func new_path(tag: String, dir: String = DIR) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	return "%s/%s.simj" % [dir, tag]


static func _put(f: FileAccess, value) -> void:
	var bytes := var_to_bytes(value)
	f.store_32(bytes.size())
	f.store_buffer(bytes)


## Start a journal (writes the header). False when the file cannot be written.
static func create(path: String, header: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	_put(f, header)
	return true


## Add one finished gauntlet. It is on disk when this returns.
static func append(path: String, res: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		return
	f.seek_end()
	var plain := res.duplicate()
	plain["log"] = res.log.entries
	_put(f, plain)
	f.close()


## {config, version, results: [...], good: bytes that hold whole records}; {} when it cannot be read.
static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var header = null
	var results := []
	var good := 0
	while f.get_position() + 4 <= f.get_length():
		var size := f.get_32()
		if size <= 0 or f.get_position() + size > f.get_length():
			break
		var value = bytes_to_var(f.get_buffer(size))
		if not (value is Dictionary):
			break
		if header == null:
			header = value
		else:
			var l := SimLog.new()
			l.entries = value.log
			value["log"] = l
			results.append(value)
		good = f.get_position()
	if header == null or not header.has("config"):
		return {}
	return {"config": header.config, "version": str(header.get("version", "")), "results": results, "good": good}


## The whole records added since `offset` (0: from the start, the header is skipped): {results, offset to go on from}.
static func read_new(path: String, offset: int) -> Dictionary:
	var out := {"results": [], "offset": offset}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	f.seek(offset)
	while f.get_position() + 4 <= f.get_length():
		var header: bool = f.get_position() == 0
		var size := f.get_32()
		if size <= 0 or f.get_position() + size > f.get_length():
			break
		var value = bytes_to_var(f.get_buffer(size))
		if not (value is Dictionary):
			break
		if not header:
			var l := SimLog.new()
			l.entries = value.log
			value["log"] = l
			out.results.append(value)
		out.offset = f.get_position()
	return out


## Cut off a half written record at the end, so that new ones are not added after it.
static func repair(path: String, good: int) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() <= good:
		return
	var bytes := f.get_buffer(good)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)


## Journal paths, newest first.
static func list(dir: String = DIR) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".simj"):
			out.append(dir + "/" + f)
	out.sort()
	out.reverse()          # the names are dates
	return out


static func remove(path: String) -> void:
	for p in [path, path + ".report"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


static func prune(dir: String = DIR) -> void:
	var all := list(dir)
	for i in range(KEEP, all.size()):
		remove(all[i])
