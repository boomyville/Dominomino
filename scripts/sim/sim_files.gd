extends RefCounted
## The report files of the simulator.
##   save():       writes sim_dominoes_<date>_<time>.csv (the domino table) and sim_battles_<date>_<time>.csv (one line per battle) into user://sim/
##   list():       the saved domino tables, newest first (the old fixed name user://sim_dominoes.csv is found too)
##   parse():      reads a domino table back into rows (the same rows report() makes)
##   aggregate():  several tables made into one. The files only hold summaries, so the effects are added the way a meta-analysis does it:
##                 a weighted mean, each file weighted by 1 / (its standard error)^2, which is what the pooled data would give if the
##                 batches are independent (they are: every cycle has its own seed). Counts are added, rates are re-made from the counts.
##   add_compare(): a column "this table minus another" for the win rate of the battles with the domino and for its adjusted effect.

const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimLog = preload("res://scripts/sim/sim_log.gd")

const DIR := "user://sim"
const RUN_DIR := "user://sim/runs"
const TEXT_COLUMNS := ["title", "base", "rarity", "verdict", "version", "settings"]


static func stamp() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d_%02d-%02d-%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]


## Write both files. Returns the path of the domino table, "" if it could not be written.
static func save(stats, rep: Dictionary, when: String = "", dir: String = DIR) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var tag := when if when != "" else stamp()
	var path := "%s/sim_dominoes_%s.csv" % [dir, tag]
	var a := FileAccess.open(path, FileAccess.WRITE)
	var b := FileAccess.open("%s/sim_battles_%s.csv" % [dir, tag], FileAccess.WRITE)
	if a == null or b == null:
		return ""
	a.store_string(stats.domino_csv(rep))
	b.store_string(stats.battles_csv())
	return path


## [{path, name, time}] newest first.
static func list() -> Array:
	var out := []
	for dir in [DIR, "user://"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			if f.begins_with("sim_dominoes") and f.ends_with(".csv"):
				var path: String = dir.trim_suffix("/") + "/" + f
				out.append({"path": path, "name": f, "time": FileAccess.get_modified_time(path)})
	out.sort_custom(func(p, q): return int(p.time) > int(q.time))
	return out


## Delete a saved domino table and the battles file that was saved with it. Only files made by the simulator (sim_dominoes*.csv).
static func delete(path: String) -> bool:
	var name := path.get_file()
	if not (name.begins_with("sim_dominoes") and name.ends_with(".csv")) or not FileAccess.file_exists(path):
		return false
	var ok := DirAccess.remove_absolute(path) == OK
	var battles := path.get_base_dir() + "/" + name.replace("sim_dominoes", "sim_battles")
	if FileAccess.file_exists(battles):
		DirAccess.remove_absolute(battles)
	return ok


# ---- reading ------------------------------------------------------------------------------------------------------------

## One CSV line into cells (quotes and doubled quotes as written by SimStats._csv).
static func split_line(line: String) -> Array:
	var cells := []
	var cur := ""
	var quoted := false
	var i := 0
	while i < line.length():
		var c := line[i]
		if quoted:
			if c == "\"":
				if i + 1 < line.length() and line[i + 1] == "\"":
					cur += "\""
					i += 1
				else:
					quoted = false
			else:
				cur += c
		elif c == "\"":
			quoted = true
		elif c == ",":
			cells.append(cur)
			cur = ""
		else:
			cur += c
		i += 1
	cells.append(cur)
	return cells


## {rows, runs, battles, cleared, files}. A file from an older version (no level or win_with columns) is read as far as it goes.
static func parse(text: String) -> Dictionary:
	var lines := text.strip_edges().split("\n")
	var out := {"rows": [], "runs": 0, "battles": 0, "cleared": 0, "files": 1}
	if lines.size() < 2:
		return out
	var head := split_line(lines[0].strip_edges())
	for li in range(1, lines.size()):
		var cells := split_line(lines[li].strip_edges())
		if cells.size() < head.size():
			continue
		var r := {}
		for ci in head.size():
			var name: String = head[ci]
			var v: String = cells[ci]
			if name in TEXT_COLUMNS:
				r[name] = v
			elif v != "" and v.is_valid_float():
				r[name] = float(v)
		if not r.has("title"):
			continue
		if not r.has("base"):
			r["base"] = r.title
		if not r.has("level"):
			r["level"] = 1.0
		r["key"] = "%s|%d" % [r.base, int(r.level)]
		out.rows.append(r)
	if not out.rows.is_empty():
		out["runs"] = int(out.rows[0].get("sim_runs", 0))
		out["battles"] = int(out.rows[0].get("sim_battles", 0))
		out["cleared"] = int(out.rows[0].get("sim_cleared", 0))
		out["version"] = str(out.rows[0].get("version", ""))
		out["settings"] = str(out.rows[0].get("settings", ""))
	return out


static func load_file(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"rows": [], "runs": 0, "battles": 0, "cleared": 0, "files": 0}
	return parse(f.get_as_text())


## The tables (newest first) that can be added up: of this version of the game, and played with the same settings as the newest
## one of them.
static func matching(sets: Array, version: String) -> Array:
	var out := []
	var settings = null
	for st in sets:
		if st.rows.is_empty() or str(st.get("version", "")) != version:
			continue
		if settings == null:
			settings = str(st.get("settings", ""))
		if str(st.get("settings", "")) == settings:
			out.append(st)
	return out


# ---- adding tables up ----------------------------------------------------------------------------------------------------

## Several parsed tables as one: {rows, runs, battles, cleared, files}.
static func aggregate(sets: Array) -> Dictionary:
	var by_title := {}
	var out := {"rows": [], "runs": 0, "battles": 0, "cleared": 0, "files": sets.size()}
	for st in sets:
		out.runs += int(st.runs)
		out.battles += int(st.battles)
		out.cleared += int(st.cleared)
		for r in st.rows:
			if not by_title.has(r.title):
				by_title[r.title] = []
			by_title[r.title].append(r)
	for title in by_title:
		out.rows.append(_merge(by_title[title]))
	for r in out.rows:
		r["sim_runs"] = out.runs
		r["sim_battles"] = out.battles
		r["sim_cleared"] = out.cleared
	SimStats.finish_rows(out.rows)
	return out


static func _merge(list: Array) -> Dictionary:
	var first: Dictionary = list[0]
	var m := {"title": first.title, "base": first.get("base", first.title), "level": first.get("level", 1.0), "key": first.get("key", ""),
			"rarity": first.get("rarity", "")}
	for c in ["offered", "picked", "shop_offered", "shop_afforded", "shop_bought", "n1", "drawn", "played"]:
		var t := 0.0
		for r in list:
			t += float(r.get(c, 0.0))
		m[c] = t
	var expected := 0.0
	for r in list:
		if float(r.get("pick_lift", 0.0)) > 0.0:
			expected += float(r.get("picked", 0.0)) / float(r.pick_lift)
	m["pick_lift"] = float(m.picked) / expected if expected > 0.0 else 0.0
	m["play_rate"] = float(m.played) / float(m.drawn) if float(m.drawn) > 0.0 else 0.0
	var n_d := 0.0
	var wins_d := 0.0
	var wins_all := 0.0
	for r in list:
		n_d += float(r.get("n_drawn", 0.0))
		wins_d += float(r.get("n_drawn", 0.0)) * float(r.get("gih_win", 0.0)) / 100.0
		wins_all += float(r.get("n1", 0.0)) * float(r.get("win_with", 0.0)) / 100.0
	m["n_drawn"] = n_d
	SimStats.draw_columns(m, n_d, wins_d, float(m.n1), wins_all)
	for pair in [["win_with", "n1"], ["score_with", "n1"], ["dmg_play", "played"], ["shield_play", "played"], ["cost_play", "played"]]:
		var num := 0.0
		var den := 0.0
		for r in list:
			var w := float(r.get(pair[1], 0.0))
			num += w * float(r.get(pair[0], 0.0))
			den += w
		m[pair[0]] = num / den if den > 0.0 else 0.0
	for pair in [["d_score", "d_score_se"], ["d_win", "d_win_se"], ["beta", "beta_se"]]:
		var num := 0.0
		var den := 0.0
		for r in list:
			if r.has(pair[0]) and float(r.get(pair[1], 0.0)) > 0.0:
				var w := 1.0 / (float(r[pair[1]]) * float(r[pair[1]]))
				num += w * float(r[pair[0]])
				den += w
		if den > 0.0:
			m[pair[0]] = num / den
			m[pair[1]] = 1.0 / sqrt(den)
	# the effect on the loss and the win in the regression have no error of their own in the file: they take the one of their partner
	for pair in [["d_loss", "d_score_se"], ["beta_win", "beta_se"]]:
		var num := 0.0
		var den := 0.0
		for r in list:
			if r.has(pair[0]) and float(r.get(pair[1], 0.0)) > 0.0:
				var w := 1.0 / (float(r[pair[1]]) * float(r[pair[1]]))
				num += w * float(r[pair[0]])
				den += w
		if den > 0.0:
			m[pair[0]] = num / den
	return m


## Add to every row of `rows` how it differs from the row of the same domino in `other`:
## "c_<tag>_win" (win rate of the battles with it, points) and "c_<tag>_beta" (the adjusted effect, points).
static func add_compare(rows: Array, other: Array, tag: String) -> void:
	var index := {}
	for o in other:
		index[o.title] = o
	for r in rows:
		r.erase("c_%s_win" % tag)
		r.erase("c_%s_beta" % tag)
		if not index.has(r.title):
			continue
		var o: Dictionary = index[r.title]
		if float(r.get("n1", 0.0)) > 0.0 and float(o.get("n1", 0.0)) > 0.0:
			r["c_%s_win" % tag] = float(r.get("win_with", 0.0)) - float(o.get("win_with", 0.0))
		if r.has("beta") and o.has("beta"):
			r["c_%s_beta" % tag] = float(r.beta) - float(o.beta)


# ---- saved runs ------------------------------------------------------------------------------------------------------------
## A saved run is a JSON file: the seed and the settings it was played with, a short result, and every decision (sim_log.gd).
## SimRun.replay() plays it again exactly.

## The dictionary that is written for a result of SimRun.play_gauntlet.
static func run_to_dict(res: Dictionary) -> Dictionary:
	var total := 0.0
	for b in res.battles:
		total += float(b.score)
	return {"version": SimLog.VERSION, "seed": res.seed, "bot_seed": res.bot_seed, "seq": res.seq_list, "intro": res.intro,
			"extra": res.extra, "character": res.get("character", "swordmaster"), "effort": res.effort, "strategy": res.strategy, "policy": res.policy,
			"saved": Time.get_datetime_string_from_system(false, true),
			"banned": res.get("banned", ""), "added": res.get("added", {}), "scenario": res.get("scenario", ""), "game": SimStats.data_version(),
			"result": {"cleared": res.cleared, "nodes": res.nodes, "nodes_cleared": res.nodes_cleared, "battles": res.battles.size(),
					"battle_score": snappedf(total, 0.001), "died_in": res.died_in, "plays": res.log.plays()},
			"entries": res.log.entries}


## Write a run. Returns the path, "" if it could not be written.
static func save_run(res: Dictionary, when: String = "", dir: String = RUN_DIR) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var tag := when if when != "" else stamp()
	var path := "%s/run_seed%d_%s.json" % [dir, int(res.seed), tag]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(run_to_dict(res)))
	return path


## A saved run as a dictionary (see run_to_dict), {} when it cannot be read.
static func load_run(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary) or not d.has("entries") or not d.has("seed"):
		return {}
	return d


## [{path, name, time}] newest first.
static func list_runs(dir: String = RUN_DIR) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".json"):
			var path := dir + "/" + f
			out.append({"path": path, "name": f, "time": FileAccess.get_modified_time(path)})
	out.sort_custom(func(p, q): return int(p.time) > int(q.time))
	return out
