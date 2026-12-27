extends RefCounted
## Beam search over one turn of a simulated battle: which dominoes to play, in which order, where and with which choices.
## Every line it finds is finished with the real end of turn, so "taken" includes what the enemy does next. Work is done in
## small pieces (step) so the screen does not freeze.

const PipSpec = preload("res://scripts/pip_spec.gd")
const Game = preload("res://scripts/game.gd")

const RANKS := ["attack", "defend", "balanced", "tempo", "potential"]

## What a finished turn is worth, in points of damage (see value()). block: a point of block the enemy put up. disc / mill / junk:
## the enemy discarded your domino / put Garbage on your stack / shuffled Garbage in. The set-up statuses and "cards" (dominoes
## still in hand) are 0 here: only the trained strategy of the simulator counts them (tools/train_bot.gd finds the numbers).
## The situation numbers (also 0 here) change what the others are worth with how the battle stands:
##   low_hp     HP lost and healed count more the less HP the turn started with (1: twice as much when at 0)
##   brink      each HP the turn ends below a third of your maximum
##   fade       set-up statuses count less the nearer the enemy is to death (1: nothing when it is dead)
##   fade_block the same for the block the enemy put up
const WEIGHTS := {"taken": 1.5, "life": 30.0, "heal": 1.5, "shield": 0.2, "block": 0.8, "disc": 5.0, "mill": 4.0, "junk": 8.0,
		"cards": 0.0, "fury": 0.0, "power": 0.0, "boost": 0.0, "echo": 0.0, "enhance": 0.0, "vulnerable": 0.0, "poison": 0.0, "burn": 0.0,
		"low_hp": 0.0, "brink": 0.0, "fade": 0.0, "fade_block": 0.0}
const BRINK := 1.0 / 3.0
const OWN_SETUP := ["fury", "power", "boost", "echo", "enhance"]
const FOE_SETUP := ["vulnerable", "poison", "burn"]
const ENEMY_MOVES := ["foe_blk", "foe_disc", "foe_mill", "foe_junk"]

var sim
var root: Dictionary          # the save_point the search starts from
var base: Dictionary          # the numbers at the start, to measure from
var width := 40               # lines kept after each domino
var spots := 3                # places tried for each domino
var max_depth := 12
var node_limit := 6000        # plays tried before the search stops looking deeper
var lines: Array = []         # every finished line: {steps, m (numbers)}
var nodes := 0
var done := false
var cut_short := false        # it ran into node_limit
var weights: Dictionary = WEIGHTS

var _frontier: Array = []
var _next: Array = []
var _seen := {}
var _jobs: Array = []         # [node, sid] still to expand at this depth
var _depth := 0
var _ends := {}               # position -> the numbers of ending the turn there


## known: the sids of the dominoes the player can see and so plan with.
func begin(game_sim, start: Dictionary, known: Dictionary) -> void:
	sim = game_sim
	root = start
	sim.go_back(root)
	base = measure_base(sim)
	var node := {"save": root, "steps": [], "known": known, "random": false}
	lines.append({"steps": [], "m": _finish(node)})      # play nothing
	_frontier = [node]
	_queue_jobs()


static func foe_health(g) -> int:
	return (0 if g.foe.player_lives else maxi(0, g.foe.lives - 1) * g.foe.max_hp) + g.foe.hp


static func measure_base(g) -> Dictionary:
	var out := {"foe": foe_health(g), "hurt": g.stats.taken + g.stats.selfdmg, "lost": g.stats.lost,
			"healed": g.stats.healed, "spent": g.stats.spent, "played": g.stats.played, "blocked": g.stats.absorbed,
			"pl_st": status_values(g.pl), "foe_st": status_values(g.foe),
			"danger": 1.0 - clampf(float(g.pl.hp) / maxf(1.0, g.pl.max_hp), 0.0, 1.0)}
	for k in ENEMY_MOVES:
		out[k] = int(g.stats.get(k, 0))
	return out


## {status id: value} of a combatant, for what changed.
static func status_values(c) -> Dictionary:
	var out := {}
	for id in c.statuses:
		var v: int = c.statuses[id].value
		if v != 0:
			out[id] = v
	return out


## {status id: change} between two status_values: only what is different.
static func status_change(before: Dictionary, after: Dictionary) -> Dictionary:
	var out := {}
	for id in after:
		var d: int = after[id] - int(before.get(id, 0))
		if d != 0:
			out[id] = d
	for id in before:
		if not after.has(id):
			out[id] = -int(before[id])
	return out


## Do work for about msec milliseconds. True when the search is over.
func step(msec: int) -> bool:
	var until := Time.get_ticks_msec() + msec
	while not done:
		if _jobs.is_empty():
			_next_depth()
		else:
			_expand(_jobs.pop_back())
		if Time.get_ticks_msec() >= until:
			break
	return done


func _queue_jobs() -> void:
	_jobs.clear()
	for node in _frontier:
		sim.go_back(node.save)
		var alike := {}
		for d in sim.hand:
			var sid := int(d.get_meta("sid", -1))
			var key := "%d,%d,%d,%d,%d" % [d.data.id, d.level(), d.a, d.b, d.ang if not sim.can_rotate() else 0]
			if node.known.has(sid) and not alike.has(key):     # two identical dominoes: trying one is enough
				alike[key] = true
				_jobs.append([node, sid])
	_jobs.reverse()


func _next_depth() -> void:
	_depth += 1
	if _next.is_empty() or _depth >= max_depth or nodes >= node_limit:
		cut_short = cut_short or (not _next.is_empty() and nodes >= node_limit)
		done = true
		return
	# keep the best lines by each way of looking at them, so that a slow defence is not dropped for a fast attack
	var keep := {}
	var each := maxi(1, int(ceil(width / float(RANKS.size()))))
	for rank in RANKS:
		var sorted := _next.duplicate()
		sorted.sort_custom(_rank_before.bind(rank))      # (not a lambda: a lambda that captures a variable is not safe when the simulator runs several searches in threads)
		var added := 0
		for n in sorted:
			if added >= each:
				break
			if not keep.has(n.key):
				keep[n.key] = n
				added += 1
	_frontier = keep.values()
	_next = []
	_queue_jobs()


func _rank_before(p: Dictionary, q: Dictionary, rank: String) -> bool:
	var a = p.rank.get(rank)
	var b = q.rank.get(rank)
	if a == null or b == null:         # (a search running in a thread once read a half written node: do not stop for it)
		return false
	return better(a, b)


func _index_of(sid: int) -> int:
	for i in sim.hand.size():
		if int(sim.hand[i].get_meta("sid", -1)) == sid:
			return i
	return -1


func _expand(job: Array) -> void:
	var node: Dictionary = job[0]
	var sid: int = job[1]
	sim.go_back(node.save)
	var i := _index_of(sid)
	if i < 0 or not sim.cond_ok(i):
		return
	if not node.has("board"):
		node["board"] = {}
	var places := placements(sim, i, spots, node.board)
	for m in places:
		# try the play once, then once more for every other domino it could have chosen
		var tried := [[]]
		var t := 0
		while t < tried.size() and t < 14:
			var want: Array = tried[t]
			t += 1
			sim.go_back(node.save)
			var played := play(sim, sid, m, want, node.known)
			if played.is_empty():
				continue
			nodes += 1
			if want.is_empty() and sim.ui.asked.size() > 0:      # only the first choice of a domino is varied
				for other in _other_choices(sim.ui.asked[0]):
					tried.append([other])
			_record(node, played)


## What else could be answered to a choice (one of sim.ui.asked) than what was answered the first time: other dominoes (a sid),
## or for a choice of several other groups of them (an Array of sids). Dominoes that look the same count once.
static func _other_choices(asked: Dictionary) -> Array:
	var list: Array = asked.list
	var looks := list.map(func(d): return "%d,%d,%d,%d" % [d.data.id, d.level(), d.a, d.b])
	var sids := list.map(func(d): return int(d.get_meta("sid", -1)))
	var seen := {}
	var out := []
	if not (asked.sid is Array):
		seen[looks[maxi(0, sids.find(asked.sid))]] = true
		for i in list.size():
			if not seen.has(looks[i]):
				seen[looks[i]] = true
				out.append(sids[i])
		return out
	var first := []
	for sid in asked.sid:
		first.append(looks[maxi(0, sids.find(sid))])
	first.sort()
	seen[str(first)] = true
	# the most first, then the fewest, then what is between: only so many are tried
	var sizes := [asked.max, asked.min]
	for k in range(asked.max - 1, asked.min, -1):
		sizes.append(k)
	var done := {}
	for size in sizes:
		if done.has(size) or out.size() >= 13:
			continue
		done[size] = true
		if size == 0:
			if not seen.has("[]"):
				seen["[]"] = true
				out.append([])
			continue
		var at := range(size)
		var steps := 0
		while out.size() < 13 and steps < 200:
			steps += 1
			var look := []
			for i in at:
				look.append(looks[i])
			look.sort()
			if not seen.has(str(look)):
				seen[str(look)] = true
				var group := []
				for i in at:
					group.append(sids[i])
				out.append(group)
			var p: int = size - 1          # the next group of this size
			while p >= 0 and at[p] == list.size() - size + p:
				p -= 1
			if p < 0:
				break
			at[p] += 1
			for q in range(p + 1, size):
				at[q] = at[q - 1] + 1
	return out


func _record(node: Dictionary, played: Dictionary) -> void:
	var child := {"steps": node.steps + [played.step], "known": played.known, "random": node.random or played.random}
	if sim.turn_closed:          # the battle ended, or the domino ended your turn
		lines.append({"steps": child.steps, "m": _numbers(child.random)})
		return
	child["save"] = sim.save_point()
	var ids := []
	for s in child.steps:
		ids.append(s.sid)
	ids.sort()
	var potential := _potential(sim)
	var held := []
	for d in sim.hand:
		held.append("%d:%d:%d" % [int(d.get_meta("sid", -1)), d.a, d.b])
	child["key"] = str([ids, sim.energy, sim.pl.get_state(), sim.foe.hp, sim.foe.shield, sim.foe.get_state().statuses, held])
	# The same position reached by playing in another order ends the turn the same way, so work that out only once. (With
	# foresight the enemy also places dominoes, and where yours lie then matters.)
	var again := "%s %d" % [child.key, sim.rng.state]
	if not sim.foresight and _ends.has(again):
		var same: Dictionary = _ends[again].duplicate()
		same.random = child.random
		lines.append({"steps": child.steps, "m": same})
		return
	var numbers := _finish(child)       # ends the turn: the simulation is changed after this
	lines.append({"steps": child.steps, "m": numbers})
	_ends[again] = numbers
	if _seen.has(child.key):
		return
	_seen[child.key] = true
	var rank := {}
	for r in RANKS:
		rank[r] = score(numbers, r, 0.0, weights)
	rank["potential"] = [potential + numbers.dealt - numbers.taken]
	child["rank"] = rank
	_next.append(child)


## End the turn of a node and read the numbers.
func _finish(node: Dictionary) -> Dictionary:
	if not sim.turn_closed:
		sim.busy = 0
		sim.end_turn()
	return _numbers(node.random)


func _numbers(random: bool) -> Dictionary:
	var out := {
		"dealt": base.foe - foe_health(sim),
		"taken": sim.stats.taken + sim.stats.selfdmg - base.hurt,
		"lives": sim.stats.lost - base.lost,
		"healed": sim.stats.healed - base.healed,
		"blocked": sim.stats.absorbed - base.blocked,
		"spent": sim.stats.spent - base.spent,
		"played": sim.stats.played - base.played,
		"shield": sim.pl.shield,
		"won": sim.foe.hp <= 0,
		"dead": sim.ended or sim.pl.hp <= 0 or sim.lives <= 0,
		"random": random and not sim.foresight,          # with foresight nothing is a surprise
		"pl_change": status_change(base.pl_st, status_values(sim.pl)),
		"foe_change": status_change(base.foe_st, status_values(sim.foe)),
		"cards": sim.hand.size(),
		"danger": base.danger,
		"brink": maxf(0.0, BRINK * sim.pl.max_hp - sim.pl.hp),
		"foe_left": clampf(float(foe_health(sim)) / maxf(1.0, maxi(1, sim.foe.lives) * sim.foe.max_hp), 0.0, 1.0),
	}
	for k in ENEMY_MOVES:
		out[k] = int(sim.stats.get(k, 0)) - int(base[k])
	return out


## What a half finished turn has set up and not used yet: only for choosing which lines to look further into.
static func _potential(g) -> int:
	return g.pl.value("fury") * 4 + g.pl.value("power") * 5 + g.pl.value("boost") * 2 + g.pl.value("echo") * 6 \
			+ g.pl.value("enhance") * 3 + g.foe.value("vulnerable") * 4 + g.energy - g.foe.shield


## Plays the domino sid at m. Returns {} when it cannot be played there, else {step, known, random}.
static func play(g, sid: int, m: Dictionary, want: Array, known: Dictionary) -> Dictionary:
	var i := -1
	for k in g.hand.size():
		if int(g.hand[k].get_meta("sid", -1)) == sid:
			i = k
	if i < 0:
		return {}
	var d = g.hand[i]
	var move := {"x": m.x, "y": m.y, "rot": m.rot, "a": d.a, "b": d.b, "i": i}
	g.busy = 0
	var ck: Dictionary = g.check_p(move)
	if not ck.ok:
		return {}
	var step := {"sid": sid, "name": d.display_name(), "pips": d.pips_text(), "cost": ck.cost,
			"m": move, "want": [], "choices": [], "real": d.get_meta("real") if d.has_meta("real") else null, "title": d.data.title, "a": d.a, "b": d.b}
	var rng_before: int = g.rng.state
	var stack_before: int = g.stack.size()
	var pips_before := {}
	for h in g.hand:
		pips_before[h] = h.a * 16 + h.b
	g.ui.want = want
	g.ui.asked = []
	g.play_domino(move)
	var picked := {}
	for asked in g.ui.asked:
		step.want.append(asked.sid)
		var chosen: Array = asked.sid if asked.sid is Array else [asked.sid]
		for c in asked.list:
			if chosen.has(int(c.get_meta("sid", -1))):
				step.choices.append("%s %s" % [c.display_name(), c.pips_text()])
				picked[int(c.get_meta("sid", -1))] = true
	var rolled: bool = g.rng.state != rng_before
	var random: bool = rolled or (g.stack.size() != stack_before and picked.is_empty())
	var now := known.duplicate()
	now.erase(sid)
	if g.foresight:                    # the solver knows every domino that will come, and what a reroll makes of it
		now = {}
		for h in g.hand:
			if not h.has_meta("sid"):
				h.set_meta("sid", g.next_sid)
				g.next_sid += 1
			now[h.get_meta("sid")] = true
		return {"step": step, "known": now, "random": false}
	for h in g.hand:
		if not h.has_meta("sid"):              # a domino that was just made: you know what it is
			h.set_meta("sid", g.next_sid)
			g.next_sid += 1
			now[h.get_meta("sid")] = true
		elif picked.has(int(h.get_meta("sid"))):
			now[h.get_meta("sid")] = true
		elif rolled and pips_before.has(h) and pips_before[h] != h.a * 16 + h.b:
			now.erase(h.get_meta("sid"))       # rerolled: nobody knows what it will be
	return {"step": step, "known": now, "random": random}


## Up to n places for the hand domino i: the cheapest one with the most room around it, another cheap one somewhere else,
## and the dearest one you can pay (for spending energy). cache: keep one dictionary per board position, so what only depends
## on the board is worked out once for all the dominoes in the hand.
static func placements(g, i: int, n: int, cache: Dictionary = {}) -> Array:
	var d = g.hand[i]
	var turned := -1 if g.can_rotate() else posmod(int(d.ang / 90.0), 4)
	if not cache.has(turned):
		cache[turned] = _open_spots(g, [0, 1, 2, 3] if turned < 0 else [turned])
	var found := []
	for spot in cache[turned]:
		# most places fail on a wrong pip: see that first, the full check is much slower
		if (spot[3] >= 0 and d.a != PipSpec.WILD and spot[3] != d.a) or (spot[4] >= 0 and d.b != PipSpec.WILD and spot[4] != d.b):
			continue
		var m := {"x": spot[0], "y": spot[1], "rot": spot[2], "a": d.a, "b": d.b}
		var ck: Dictionary = g.check(m)
		if not ck.ok:
			continue
		if spot[5] < 0:
			spot[5] = _room(g, Game.cells_of(m))
		m["cost"] = ck.cost
		m["room"] = spot[5]
		found.append(m)
	if found.is_empty():
		return []
	found.sort_custom(func(p, q):
		if p.cost != q.cost:
			return p.cost < q.cost
		if p.room != q.room:
			return p.room > q.room
		return p.x * 1000 + p.y * 10 + p.rot < q.x * 1000 + q.y * 10 + q.rot)
	var out := [found[0]]
	if n >= 3 and found.back().cost > found[0].cost:
		out.append(found.back())
	# and the place where the tiles give the domino the most, if any does
	var best_tiles = null
	var most := 0
	for m in found:
		var bonus: Dictionary = g.tile_bonus(m)
		var sum: int = bonus.boost + bonus.fortitude + bonus.enhance * 3
		if sum > most:
			var move: Dictionary = m.duplicate()
			move["i"] = i
			if g.check_p(move).ok:       # (a pink tile refuses a skill, a green one an attack)
				best_tiles = m
				most = sum
	if best_tiles != null and not out.has(best_tiles):
		out.append(best_tiles)
		n += 1
	for m in found:
		if out.size() >= n:
			break
		var near := false
		for o in out:
			if absi(m.x - o.x) + absi(m.y - o.y) < 3:
				near = true
		if not near:
			out.append(m)
	return out


## Every place next to your own things where a domino could lie: [x, y, rot, pip a must be, pip b must be, room] (-1: any pip,
## room not counted yet). Places that are taken, or next to two different numbers, are left out.
static func _open_spots(g, rots: Array) -> Array:
	var edge := {}
	for pile in [g.chars, g.occ]:
		for c in pile:
			var mine: bool = (pile[c] == "p") if pile == g.chars else (pile[c].owner == "p")
			if not mine:
				continue
			for dir in Game.DIRS:
				var nb: Vector2 = c + dir
				if nb.x >= 0 and nb.y >= 0 and nb.x < Game.N and nb.y < Game.N and not g.occ.has(nb) and not g.chars.has(nb):
					edge[nb] = true
	var out := []
	var needs := {}
	var tried := {}
	for rot in rots:
		var zero: Array = Game.cells_of({"x": 0, "y": 0, "rot": rot})
		var size: Vector2 = Game.dims(rot)
		for cell in edge:
			for half in 2:
				var x := int(cell.x - zero[half].x)
				var y := int(cell.y - zero[half].y)
				var key := Vector3i(x, y, rot)
				if tried.has(key) or x < 0 or y < 0 or x + size.x > Game.N or y + size.y > Game.N:
					continue
				tried[key] = true
				var a := _need(g, Vector2(x, y) + zero[0], needs)
				if a == -2:
					continue
				var b := _need(g, Vector2(x, y) + zero[1], needs)
				if b == -2:
					continue
				out.append([x, y, rot, a, b, -1])
	return out


## The number a domino half on this cell has to show: -1 any, -2 none will do (taken, or two different numbers next to it).
static func _need(g, cell: Vector2, needs: Dictionary) -> int:
	if needs.has(cell):
		return needs[cell]
	var need := -1
	if g.occ.has(cell) or g.chars.has(cell):
		need = -2
	else:
		for dir in Game.DIRS:
			var o = g.occ.get(cell + dir)
			if o != null:
				if o.pip == PipSpec.WILD:      # anything fits next to a ?
					continue
				if o.pip == PipSpec.DEAD:      # nothing fits next to an X
					need = -2
					break
				if need >= 0 and need != o.pip:
					need = -2
					break
				need = o.pip
	needs[cell] = need
	return need


## The free cells around a domino lying on these two cells.
static func _room(g, cells: Array) -> int:
	var room := 0
	for c in cells:
		for dir in Game.DIRS:
			var nb: Vector2 = c + dir
			if nb.x >= 0 and nb.y >= 0 and nb.x < Game.N and nb.y < Game.N and nb != cells[0] and nb != cells[1] \
					and not g.occ.has(nb) and not g.chars.has(nb):
				room += 1
	return room


# ---- what "best" means --------------------------------------------------------

## The four ways of judging a finished turn, as lists compared left to right (bigger is better). Staying alive comes first
## and winning the battle second in all of them. future is what the next turn is expected to be worth.
static func score(m: Dictionary, mode: String, future: float = 0.0, w: Dictionary = WEIGHTS) -> Array:
	var head := [0 if m.dead else 1, 1 if m.won else 0]
	match mode:
		"attack":
			return head + [m.dealt - harm(m, w), -m.lives, -m.taken, future, -m.played]
		"defend":
			return head + [-m.lives, -m.taken, -harm(m, w), m.dealt, m.shield, future, -m.played]
		"tempo":
			return head + [-m.lives, m.spent + m.played, m.played, value(m, w) + future]
		_:
			return head + [value(m, w) + 0.7 * future, -m.played]


## What the enemy did apart from damage, as points against you.
static func harm(m: Dictionary, w: Dictionary = WEIGHTS) -> float:
	return w.block * _faded(m, w, "fade_block") * m.get("foe_blk", 0) + w.disc * m.get("foe_disc", 0) + w.mill * m.get("foe_mill", 0) + w.junk * m.get("foe_junk", 0)


## 1, less the nearer the enemy is to death by the weight `name`.
static func _faded(m: Dictionary, w: Dictionary, name: String) -> float:
	return clampf(1.0 - w.get(name, 0.0) * (1.0 - m.get("foe_left", 1.0)), 0.0, 1.0)


static func value(m: Dictionary, w: Dictionary = WEIGHTS) -> float:
	var hurts: float = 1.0 + w.get("low_hp", 0.0) * m.get("danger", 0.0)
	var out: float = m.dealt - hurts * w.taken * m.taken - w.life * m.lives + hurts * w.heal * m.healed + w.shield * m.shield - harm(m, w)
	out -= w.get("brink", 0.0) * m.get("brink", 0.0)
	out += w.cards * m.get("cards", 0)
	var setup := 0.0
	for id in OWN_SETUP:
		setup += w[id] * m.pl_change.get(id, 0)
	for id in FOE_SETUP:
		setup += w[id] * m.foe_change.get(id, 0)
	return out + setup * _faded(m, w, "fade")


static func better(p: Array, q: Array) -> bool:
	for i in mini(p.size(), q.size()):
		if p[i] != q[i]:
			return p[i] > q[i]
	return false
