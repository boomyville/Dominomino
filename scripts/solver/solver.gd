extends RefCounted
## The hint: the best way to play this turn, judged four ways.
##   1. Search every line of this turn (search.gd) in a copy of the battle (sim_game.gd).
##   2. For the best few lines of each kind, play them again in a few possible futures (other draws) and look one turn
##      ahead. That is what makes Fury, Power, Burn, Poison, Vulnerable or holding a domino back count for something.
## Make one, call begin(game), then step(msec) every frame until it returns true. results() has the answers.

const SimGame = preload("res://scripts/solver/sim_game.gd")
const Search = preload("res://scripts/solver/search.gd")

const MODES := ["balanced", "attack", "defend", "tempo"]
const PER_MODE := 4           # lines of each kind that are looked at more closely
const SAMPLES := 3            # possible futures for each of them
const TIME_LIMIT := 10000     # ms: after this the answer is given with what has been looked at

var sim
var done := false
var progress := ""
var _search                   # the search of this turn
var _ahead = null             # the search of a next turn that is running
var _root: Dictionary
var _root_known := {}
var _candidates: Array = []
var _c := 0
var _s := 0
var _t0 := 0


func begin(game) -> void:
	_t0 = Time.get_ticks_msec()
	sim = SimGame.new()
	sim.load_from(game)
	sim.deal_sample(0)
	for d in sim.hand:
		_root_known[d.get_meta("sid")] = true
	_root = sim.keep_point()
	_search = Search.new()
	_search.begin(sim, _root, _root_known)
	progress = "Trying plays"


func step(msec: int) -> bool:
	var until := Time.get_ticks_msec() + msec
	while not done and Time.get_ticks_msec() < until:
		if not _search.done:
			# the first half of the time is for this turn, the rest is for looking ahead
			if Time.get_ticks_msec() - _t0 > TIME_LIMIT / 2:
				_search.node_limit = _search.nodes
			_search.step(maxi(1, until - Time.get_ticks_msec()))
			progress = "Trying plays: %d" % _search.nodes
			if _search.done:
				_pick_candidates()
		elif _ahead != null:
			if _ahead.step(maxi(1, until - Time.get_ticks_msec())):
				_end_look_ahead()
		elif _c >= _candidates.size() or Time.get_ticks_msec() - _t0 > TIME_LIMIT:
			done = true
		else:
			progress = "Looking ahead: %d of %d" % [_c + 1, _candidates.size()]
			_start_sample()
	return done


func _pick_candidates() -> void:
	var chosen := []
	for mode in MODES:
		var keyed := []
		for line in _search.lines:
			keyed.append([Search.score(line.m, mode), line])
		keyed.sort_custom(func(p, q): return Search.better(p[0], q[0]))
		var sorted := keyed.map(func(k): return k[1])
		var sets := {}
		for line in sorted:
			if sets.size() >= PER_MODE:
				break
			var ids := []
			for s in line.steps:
				ids.append(s.sid)
			ids.sort()
			if sets.has(str(ids)):
				continue
			sets[str(ids)] = true
			if not chosen.has(line):
				chosen.append(line)
	for line in chosen:
		line["samples"] = []
		line["ahead"] = []
		line["fails"] = 0
	_candidates = chosen


## Play candidate _c again in future number _s, end the turn and start searching the next one.
func _start_sample() -> void:
	var line: Dictionary = _candidates[_c]
	sim.go_back(_root)
	sim.deal_sample(_s + 1)
	var known := _root_known
	var random := false
	for step in line.steps:
		var played := Search.play(sim, step.sid, step.m, step.want, known)
		if played.is_empty():          # it needed a lucky draw or reroll
			line.fails += 1
			_next_sample()
			return
		known = played.known
		random = random or played.random
	if not sim.turn_closed:
		sim.busy = 0
		sim.end_turn()
	var m: Dictionary = _search._numbers(random)
	line.samples.append(m)
	if m.dead or m.won:
		line.ahead.append({"dealt": 0, "taken": 0, "value": 60.0 if m.won and not m.dead else -200.0})
		_next_sample()
		return
	sim.advance_turn()
	var keep := 0.0        # what lasts beyond the next turn
	keep += sim.pl.value("power") * 4.0 + sim.foe.value("poison") * 1.0 + sim.foe.value("burn") * 1.0
	var start: Dictionary = sim.keep_point()
	var all := {}
	for d in sim.hand:
		if not d.has_meta("sid"):
			d.set_meta("sid", sim.next_sid)
			sim.next_sid += 1
		all[d.get_meta("sid")] = true
	start = sim.keep_point()
	_ahead = Search.new()
	_ahead.width = 6
	_ahead.spots = 1
	_ahead.node_limit = 90
	_ahead.set_meta("keep", keep)
	_ahead.begin(sim, start, all)


func _end_look_ahead() -> void:
	var best = null
	for line in _ahead.lines:
		if best == null or Search.better(Search.score(line.m, "balanced"), Search.score(best.m, "balanced")):
			best = line
	var m: Dictionary = best.m
	var v: float = Search.value(m) + _ahead.get_meta("keep")
	if m.dead:
		v = -200.0
	elif m.won:
		v += 60.0
	_candidates[_c].ahead.append({"dealt": m.dealt, "taken": m.taken, "value": v})
	_ahead = null
	_next_sample()


func _next_sample() -> void:
	_s += 1
	if _s >= SAMPLES:
		_s = 0
		_c += 1


static func _mean(list: Array, key: String) -> float:
	var t := 0.0
	for e in list:
		t += float(e[key])
	return t / maxi(1, list.size())


## A candidate with its numbers over all its futures: the typical one, plus the range of dealt and taken.
func _summary(line: Dictionary) -> Dictionary:
	var samples: Array = line.samples if not line.samples.is_empty() else [line.m]
	var m: Dictionary = samples[0].duplicate()
	for key in ["dealt", "taken", "lives", "shield", "healed", "blocked"]:
		var lo: int = samples[0][key]
		var hi := lo
		for s in samples:
			lo = mini(lo, s[key])
			hi = maxi(hi, s[key])
		m[key] = int(round(_mean(samples, key)))
		m[key + "_lo"] = lo
		m[key + "_hi"] = hi
	for s in samples:
		m.won = m.won and s.won
		m.dead = m.dead or s.dead
		m.random = m.random or s.random
	m.random = m.random or line.fails > 0
	var out := {"steps": line.steps, "m": m, "future": _mean(line.ahead, "value"), "unsure": line.fails}
	if not line.ahead.is_empty():
		out["next_dealt"] = int(round(_mean(line.ahead, "dealt")))
		out["next_taken"] = int(round(_mean(line.ahead, "taken")))
	return out


## Has this turn been searched? (results() can be shown while the looking ahead still runs.)
func searched() -> bool:
	return _search != null and _search.done


## {mode: {steps, m, next_dealt, next_taken, unsure}} for each of MODES.
func results() -> Dictionary:
	var all := []
	for line in _candidates if done else []:
		if not line.samples.is_empty():
			all.append(_summary(line))
	if all.is_empty():                  # not (yet) looked ahead: judge by this turn only
		for line in _search.lines:
			all.append({"steps": line.steps, "m": line.m, "future": 0.0, "unsure": 0})
	var out := {}
	for mode in MODES:
		var best = null
		var best_score := []
		for c in all:
			var s := Search.score(c.m, mode, c.future)
			# a line that only works with luck goes behind one that always does, when they are as good
			s.append(-c.unsure)
			if best == null or Search.better(s, best_score):
				best = c
				best_score = s
		out[mode] = best
	return out
