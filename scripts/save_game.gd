extends RefCounted
## The saved run (user://save.dat). It is written at the start of every turn (Game.snapshot_turn), and when you die, and
## it holds everything needed to carry on from the start of that turn: your collection, artifacts and weapons (with their
## levels and counters), and the battle as it was when the turn began (piles, board, both fighters, the random numbers).
## Saving mid-turn is not needed: Load game puts you back at the start of the turn you were in.
## Tests set `path` to another file so they never touch the player's save.

const PipSpec = preload("res://scripts/pip_spec.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Foe = preload("res://scripts/foe.gd")
const Combatant = preload("res://scripts/combatant.gd")
const BattleLog = preload("res://scripts/battle_log.gd")
const RunMap = preload("res://scripts/run_map.gd")

static var path := "user://save.dat"
const VERSION := 2      # 2: the board is 16 x 16 with 2 x 2 characters (a version 1 save does not fit it), and the battle log is saved


static func exists() -> bool:
	return FileAccess.file_exists(path)


static func delete() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Save the run. False if there is nothing to save (no battle turn has started).
static func write(g) -> bool:
	if g.turn_snap.is_empty():
		return false
	var t: Dictionary = g.turn_snap
	var objs := []
	var index := {}
	var reg := func(d) -> int:
		if not index.has(d):
			index[d] = objs.size()
			objs.append(d)
		return index[d]
	var coll := []
	for d in g.collection:
		coll.append(reg.call(d))
	var deck := []
	for d in t.deck:
		deck.append(reg.call(d))
	var piles := {}
	for name in ["hand", "stack", "discard"]:
		var out := []
		for st in t[name]:
			if st == null:
				out.append(null)
			else:
				out.append({"i": reg.call(st.d), "a": st.a, "b": st.b, "rolled": st.rolled, "ang": st.ang, "lv": st.lv})
		piles[name] = out
	var doms := []
	for d in objs:
		doms.append(_dom(d))
	var data := {
		"version": VERSION, "character": g.character, "seed": g.seed_value, "play_time": g.play_time, "battle_no": g.battle_no, "gems": g.gems, "uid": g.uid,
		"max_hp_bonus": g.max_hp_bonus, "relic_chance": g.relic_chance, "foe_lv": g.foe.lv,
		"doms": doms, "collection": coll,
		"weapon": g.weapon.get_state() if g.weapon != null else null,
		"stored_weapons": g.stored_weapons.map(func(r): return r.get_state()),
		"relics": g.relics.map(func(r): return r.get_state()),
		"stored_relics": g.stored_relics.map(func(r): return r.get_state()),
		"battle_snap": g.battle_snap,
		"battle_log": g.battle_log.duplicate(true),
		"map": g.map.get_state(),
		"snap": {
			"deck": deck, "hand": piles.hand, "stack": piles.stack, "discard": piles.discard,
			"occ": t.occ, "placed": t.placed, "specials": t.get("specials", {}), "pl": t.pl, "foe": t.foe, "energy": t.energy, "lives": t.lives,
			"played": t.played, "bat": t.bat, "history": t.history, "stats": t.stats, "rng": t.rng,
		},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(data))
	f.close()
	return true


## Put the saved run into g (a Game) and start from the beginning of the saved turn. False if there is no usable save.
## The save is checked and rebuilt into temporary objects first (_parse); g is only touched once all of it is good, so a
## broken or outdated save leaves the game exactly as it was.
static func read_into(g) -> bool:
	if not exists():
		return false
	var run := _parse(g, str_to_var(FileAccess.get_file_as_string(path)))
	if run.is_empty():
		return false
	_apply(g, run)
	return true


## The same from the text of a save file (a replay loads where the player loaded).
static func read_text(g, text: String) -> bool:
	var run := _parse(g, str_to_var(text))
	if run.is_empty():
		return false
	_apply(g, run)
	return true


## Can Game.restore_battle_state use this saved battle (Game.capture_battle_state) without crashing? An empty one is
## fine (Restart Battle is just not offered), and so is the old short form without "pl". Nothing of g is changed.
static func battle_state_ok(g, st) -> bool:
	if not (st is Dictionary):
		return false
	if st.has("stats") and not (st.stats is Dictionary):
		return false
	if st.is_empty() or not st.has("pl"):
		return true
	if not _has_all(st, ["pl", "foe", "dominoes", "hand", "stack", "discard", "deck", "occ", "placed", "energy",
			"played_this_turn", "bat", "history", "stats", "lives", "rng"]):
		return false
	if not _fighter_ok(st.pl, false) or not _fighter_ok(st.foe, true):
		return false
	if not _is_int(st.energy) or not _is_int(st.lives) or not _is_int(st.rng) or typeof(st.played_this_turn) != TYPE_BOOL:
		return false
	if not (st.bat is Dictionary) or not (st.occ is Dictionary) or not (st.placed is Array):
		return false
	for cell in st.occ:
		if typeof(cell) != TYPE_VECTOR2 or not (st.occ[cell] is Dictionary):
			return false
	for pd in st.placed:
		if not (pd is Dictionary):
			return false
	if (st.has("chars") and not (st.chars is Dictionary)) or (st.has("uid") and not _is_int(st.uid)):
		return false
	if not _has_all(st.history, ["turn", "events"]) or not _is_int(st.history.turn) or not (st.history.events is Array):
		return false
	if not (st.dominoes is Array):
		return false
	for d in st.dominoes:
		if not _domino_state_ok(g, d):
			return false
	for name in ["hand", "stack", "discard", "deck"]:
		if not (st[name] is Array):
			return false
		for i in st[name]:
			if not _is_int(i) or i < -1 or i >= st.dominoes.size():      # -1 is an empty slot
				return false
	if st.has("relics"):
		if not (st.relics is Array):
			return false
		for r in st.relics:
			if _make_relic(r) == null:
				return false
	if st.has("weapon"):
		if not (st.weapon is Dictionary) or (not st.weapon.is_empty() and _make_relic(st.weapon) == null):
			return false
	return true


## A domino state (Domino.get_state): a saved domino, or one of a saved battle. Its pip specs are {lo, hi, stability} dictionaries.
static func _domino_state_ok(g, st) -> bool:
	if not _has_all(st, ["id", "specs"]) or not _is_int(st.id) or st.id < 0 or st.id >= g.data.size() or g.data[st.id] == null:
		return false
	for k in ["lv", "a", "b", "ht"]:
		if st.has(k) and not _is_int(st[k]):
			return false
	if (st.has("rolled") and typeof(st.rolled) != TYPE_BOOL) or (st.has("ang") and not _is_num(st.ang)) or (st.has("origin") and not (st.origin is String)):
		return false
	if not (st.specs is Array) or st.specs.size() != 2:
		return false
	for sp in st.specs:
		if not _has_all(sp, ["lo", "hi", "stability"]) or not _is_int(sp.lo) or not _is_int(sp.hi):
			return false
		if not (sp.stability is String) or not (sp.stability in [PipSpec.STABLE, PipSpec.UNSTABLE, PipSpec.VOLATILE]):
			return false
	return true


static func _bad(why: String) -> Dictionary:
	push_warning("save.dat ignored: " + why)
	return {}


static func _is_int(v) -> bool:
	return typeof(v) == TYPE_INT


static func _is_num(v) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _has_all(d, keys: Array) -> bool:
	if not (d is Dictionary):
		return false
	for k in keys:
		if not d.has(k):
			return false
	return true


## A saved fighter: the numbers, and only statuses that exist (a status is a {value} dictionary, or a plain number in old saves).
static func _fighter_ok(f, foe: bool) -> bool:
	if not _has_all(f, ["hp", "max_hp", "shield", "max_shield", "statuses"]):
		return false
	for k in ["hp", "max_hp", "shield", "max_shield"]:
		if not _is_int(f[k]):
			return false
	if not (f.statuses is Dictionary):
		return false
	for id in f.statuses:
		if not (id is String) or not (id in Combatant.STATUS_ORDER) or not (f.statuses[id] is Dictionary or _is_int(f.statuses[id])):
			return false
	if foe and f.has("intent") and not (f.intent is Array):
		return false
	return true


## Check the whole save and rebuild it. Returns the new things (nothing of g is changed), or {} if anything is wrong.
static func _parse(g, data) -> Dictionary:
	if not (data is Dictionary) or data.get("version", 0) != VERSION:
		return {}
	if not _has_all(data, ["seed", "battle_no", "gems", "uid", "max_hp_bonus", "relic_chance", "foe_lv", "doms", "collection",
			"weapon", "stored_weapons", "relics", "stored_relics", "battle_snap", "snap"]):
		return _bad("a field is missing")
	for k in ["seed", "battle_no", "gems", "uid", "max_hp_bonus", "foe_lv"]:
		if not _is_int(data[k]):
			return _bad("%s is not a whole number" % k)
	if data.foe_lv < 1 or not _is_num(data.relic_chance):
		return _bad("bad foe level or relic chance")
	for k in ["doms", "collection", "stored_weapons", "relics", "stored_relics"]:
		if not (data[k] is Array):
			return _bad("%s is not a list" % k)
	if not (data.battle_snap is Dictionary) or not (data.snap is Dictionary):
		return _bad("battle data is not a dictionary")
	if not battle_state_ok(g, data.battle_snap):      # Restart Battle trusts it, so a broken one is refused now, not at the click
		return _bad("the restart-battle data is broken")
	var s: Dictionary = data.snap
	if not _has_all(s, ["deck", "hand", "stack", "discard", "occ", "placed", "pl", "foe", "energy", "lives", "played", "bat",
			"history", "stats", "rng"]):
		return _bad("the turn data is missing a field")
	for k in ["deck", "hand", "stack", "discard", "placed"]:
		if not (s[k] is Array):
			return _bad("snap.%s is not a list" % k)
	if not (s.occ is Dictionary) or not (s.bat is Dictionary) or not (s.stats is Dictionary):
		return _bad("snap has a field of the wrong kind")
	for cell in s.occ:
		if typeof(cell) != TYPE_VECTOR2 or not (s.occ[cell] is Dictionary):
			return _bad("a board cell is broken")
	for pd in s.placed:
		if not (pd is Dictionary):
			return _bad("a placed domino is broken")
	if not _is_int(s.energy) or not _is_int(s.lives) or typeof(s.played) != TYPE_BOOL or not _is_int(s.rng):
		return _bad("energy, lives, played or rng is broken")
	if not _fighter_ok(s.pl, false) or not _fighter_ok(s.foe, true):
		return _bad("a fighter is broken")
	if not _has_all(s.history, ["turn", "events"]) or not _is_int(s.history.turn) or not (s.history.events is Array):
		return _bad("the history is broken")

	var objs := []
	for d in data.doms:
		var made = _make_dom(g, d)
		if made == null:
			return _bad("a domino is broken")
		objs.append(made)
	var collection := []
	for i in data.collection:
		if not _is_int(i) or i < 0 or i >= objs.size():
			return _bad("the collection points at a domino that is not there")
		collection.append(objs[i])
	var deck := []
	for i in s.deck:
		if not _is_int(i) or i < 0 or i >= objs.size():
			return _bad("the deck points at a domino that is not there")
		deck.append(objs[i])
	var piles := {}
	for name in ["hand", "stack", "discard"]:
		var pile = _pile(objs, s[name])
		if pile == null:
			return _bad("the %s is broken" % name)
		piles[name] = pile

	var weapon = null
	if data.weapon != null:
		weapon = _make_relic(data.weapon)
		if weapon == null:
			return _bad("the weapon is broken")
	var lists := {}
	for k in ["stored_weapons", "relics", "stored_relics"]:
		var out := []
		for r in data[k]:
			var made = _make_relic(r)
			if made == null:
				return _bad("an item in %s is broken" % k)
			out.append(made)
		lists[k] = out

	var stats: Dictionary = g.new_stats()      # an older save may lack counters that were added later
	stats.merge(s.stats.duplicate(true), true)
	return {"data": data, "snap": s, "collection": collection, "deck": deck, "piles": piles, "weapon": weapon,
			"lists": lists, "stats": stats, "log": BattleLog.clean(data.get("battle_log", [])), "map": _map(data)}


## The saved map. A save from before the map existed (or with a broken one) gets the first act's map with the first battle
## as the node you are on: the run goes on and the next victory shows the map.
static func _map(data: Dictionary):
	if RunMap.state_ok(data.get("map")):
		return RunMap.from_state(data.map)
	var m = RunMap.generate(data.seed, 1)
	m.go(m.available()[0])
	return m


## Put a parsed save (see _parse) into g.
static func _apply(g, run: Dictionary) -> void:
	var data: Dictionary = run.data
	var s: Dictionary = run.snap
	g.character = str(data.get("character", "fighter"))     # (saves from before characters have none)
	g.seed_value = data.seed
	g.play_time = float(data.get("play_time", 0.0))      # (older saves have none)
	g.battle_no = data.battle_no
	g.gems = data.gems
	g.uid = data.uid
	g.max_hp_bonus = data.max_hp_bonus
	g.relic_chance = data.relic_chance
	g.collection = run.collection
	g.weapon = run.weapon
	g.stored_weapons = run.lists.stored_weapons
	g.battle_log = run.log
	g.relics = run.lists.relics
	g.stored_relics = run.lists.stored_relics
	g.battle_snap = data.battle_snap
	g.battle_deck = run.deck
	g.hand = run.piles.hand
	g.stack = run.piles.stack
	g.discard = run.piles.discard
	g.occ = s.occ.duplicate(true)
	g.placed = s.placed.duplicate(true)
	g.specials = s.get("specials", {}).duplicate(true)
	g.chars.clear()
	for who in g.CH:
		for i in g.CHAR_SIZE:
			for j in g.CHAR_SIZE:
				g.chars[g.CH[who] + Vector2(i, j)] = who
	g.roll_tiles()           # the conditional tiles come from the battle seed
	g.pl = g.fresh_player()
	g.pl.set_state(s.pl)
	g.foe = Foe.new(data.foe_lv)
	g.foe.set_state(s.foe)
	g.energy = s.energy
	g.lives = s.lives
	g.played_this_turn = s.played
	g.bat = s.bat.duplicate(true)
	g.history.load_saved(s.history)
	g.stats = run.stats
	g.rng.seed = hash("battle:%d:%d" % [g.seed_value, g.battle_no])
	g.rng.state = s.rng
	g.shop = []
	g.reward_ids = []
	g.shop_note = ""
	g.map = run.map
	g.artifact_offered = false
	g.victory_summary = {}
	g.ended = false
	g.reason = ""
	g.in_battle = true       # a save is always the start of a turn of a battle
	g.busy = 0
	g.end_turn_after_play = false
	g._cache.clear()
	g._reset_counters()          # you are at the start of a turn: counters that count a turn start from 0
	g.snapshot_turn()


## The dominoes of a saved pile (the same objects as in objs, with the pips they had). null if the pile is broken.
static func _pile(objs: Array, saved: Array):
	var out := []
	for st in saved:
		if st == null:
			out.append(null)
			continue
		if not _has_all(st, ["i", "a", "b", "rolled", "ang", "lv"]) or not _is_int(st.i) or st.i < 0 or st.i >= objs.size():
			return null
		if not _is_int(st.a) or not _is_int(st.b) or typeof(st.rolled) != TYPE_BOOL or not _is_num(st.ang) or not _is_int(st.lv):
			return null
		var d = objs[st.i]
		d.set_current(0, st.a)
		d.set_current(1, st.b)
		d.rolled = st.rolled
		d.ang = st.ang
		d.set_level(st.lv)
		out.append(d)
	return out


static func _dom(d) -> Dictionary:
	return d.get_state()


## A domino from its saved form, or null if the save says something that cannot be (a kind that does not exist, bad pips).
static func _make_dom(g, st):
	if not (st is Dictionary):
		return null
	if st.get("specs") is Array:      # the first saves wrote each pip spec as [lo, hi, stability]
		st["specs"] = st.specs.map(func(sp): return {"lo": sp[0], "hi": sp[1], "stability": sp[2]} if sp is Array and sp.size() == 3 else sp)
	if not _has_all(st, ["id", "lv", "specs", "a", "b", "rolled", "ang", "origin", "ht"]) or not _domino_state_ok(g, st):
		return null
	var d = g.make_domino(st.id)
	d.set_state(st)
	return d


## An artifact or weapon from its saved form, or null if it is not in the catalogue any more or the numbers are wrong.
static func _make_relic(st):
	if not _has_all(st, ["id", "level", "counter"]) or not (st.id is String) or not _is_int(st.level) or not _is_int(st.counter):
		return null
	var r = Relics.by_id(st.id)
	if r == null:
		return null
	r.level = st.level
	r.counter = st.counter
	return r
