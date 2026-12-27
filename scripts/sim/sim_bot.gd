extends RefCounted
## The simulated player's battles. It plays like a person at the table:
##   - it sees what a person sees: its hand, the board, the enemy's plan for this turn, its own statuses. It does NOT see the
##     order of the draw pile, nor what random effects will roll, nor the enemy's plans for later turns. To look ahead it plays
##     the turn in a private copy of the battle (solver/sim_game.gd, built with foresight = false) in which the draw pile is
##     shuffled again, so a plan that needs a lucky draw is not a plan it can count on.
##   - it searches the turns it could play (solver/search.gd, a beam search over which dominoes to play, in which order and where)
##     and then chooses one of them. WHICH one depends on the strategy.
##   - with horizon 3 or 5 it uses the look ahead of the hint button (solver/solver.gd) instead: the best few turns are played on
##     for the next turns, so a buff, Poison or a domino held back counts. No foresight, and no time limit (a seed must repeat).
##   - it plays the chosen turn on the real battle, domino by domino. If something it could not know changes the picture (a domino
##     it drew, a reroll, an enemy that reacts) it looks again before the next domino.
##
## Strategies (they differ in how a finished turn is judged, see Search.score):
##   aggressive    the most damage first, then the least damage taken
##   conservative  the least damage taken first (and lives), then damage, then shield
##   balanced      damage dealt minus 1.5 x damage taken, with lives counted heavily
##   tempo         spend energy and play many dominoes (build up statuses, thin the hand)
##   trained       like balanced, with the numbers found by the overnight training (tools/train_bot.gd, user://sim/weights.json)
##   adaptive      switches by the situation: kills the enemy when it can, defends when low on HP or when the enemy's plan
##                 would hurt, attacks when the enemy is nearly dead or its own HP is high, otherwise balanced.

const SimKey = preload("res://scripts/sim/sim_key.gd")
const SimGame = preload("res://scripts/solver/sim_game.gd")
const Search = preload("res://scripts/solver/search.gd")
const Solver = preload("res://scripts/solver/solver.gd")

const STRATEGIES := ["balanced", "aggressive", "conservative", "tempo", "adaptive"]
const WEIGHTS_FILE := "user://sim/weights.json"
## The numbers that are trained: name -> [where it starts, how far the first variations go]
const PARAMS := {"taken": [1.5, 0.6], "shield": [0.2, 0.2], "heal": [1.5, 0.6], "block": [0.8, 0.4], "disc": [5.0, 3.0],
		"mill": [4.0, 3.0], "junk": [8.0, 4.0], "cards": [1.0, 1.0], "fury": [2.0, 1.5], "power": [4.0, 3.0], "boost": [1.0, 0.8],
		"echo": [4.0, 3.0], "enhance": [2.0, 1.5], "vulnerable": [2.0, 1.5], "poison": [1.0, 1.0], "burn": [1.0, 1.0],
		"low_hp": [0.0, 0.8], "brink": [0.0, 0.8], "fade": [0.0, 0.4], "fade_block": [0.0, 0.4]}
const MODE_OF := {"trained": "balanced", "balanced": "balanced", "aggressive": "attack", "conservative": "defend", "tempo": "tempo"}
## How hard it thinks about a turn: the beam width, the places tried for each domino and how many plays it tries before it stops.
const EFFORT := {
	"fast": {"width": 12, "spots": 2, "nodes": 150},
	"normal": {"width": 24, "spots": 3, "nodes": 500},
	"deep": {"width": 40, "spots": 3, "nodes": 2500},
}
const MAX_TURNS := 60          # a battle that is still going after this many turns is given up (the run ends)

var strategy := "adaptive"
var effort := "normal"
var horizon := 1               # turns it looks at, this one included (Solver.HORIZONS)
var weights: Dictionary = {}   # what the trained strategy judges by ({}: read from the class's file when first needed)
var character := "swordmaster" # the class it plays: each one is trained by itself
var host = null                # whoever lets the screen breathe (the runner): `await host.breathe()`
var ui = null                  # the SimUI of the game: the bot tells it which dominoes to choose when a domino asks
var sim = null                 # the private copy of the battle (one object, loaded again for every plan)
var plans := 0                 # how many plans it has made (also the number of the possible future it plays in)
var replans := 0               # plans made because the first one stopped working
var mode_log := {}             # mode -> how many turns it was used (what "adaptive" did)


func _breathe() -> void:
	if host != null:
		await host.breathe()


func _live(g, serial: int) -> bool:
	return not g.ended and g.in_battle and g.battle_serial == serial and not g.abort


## One whole turn: plan, play, plan again while it can do more, then end the turn.
func play_turn(g) -> void:
	var serial: int = g.battle_serial
	if g.runlog.replaying:
		await replay_turn(g)
		return
	if g.history.turn > MAX_TURNS:
		g.cur["timeout"] = true
		g.runlog.add({"t": "giveup"})
		g.finish("The simulation gave up: the battle took more than %d turns." % MAX_TURNS)
		return
	var rec: Dictionary = g.cur
	var rounds := 0
	while _live(g, serial) and rounds < 30:
		rounds += 1
		if g.hand.is_empty() or not g.playable_any():
			break
		var p: Dictionary = await plan(g)
		var steps: Array = p.line.steps
		if steps.is_empty():
			break
		var done: int = await _run_steps(g, p, serial, rec)
		if done == 0:
			break
		if rounds > 1:
			replans += 1
	if _live(g, serial):
		g.runlog.add({"t": "end"})
		await g.end_turn()


## A turn from the record: play what was played, in the order it was played, until the turn ends.
func replay_turn(g) -> void:
	var serial: int = g.battle_serial
	var rec: Dictionary = g.cur
	while _live(g, serial):
		var e: Dictionary = g.runlog.peek()
		if g.watched:
			await g.ui.before_step(g, e)          # waits while paused
			if not _live(g, serial):
				return
		match str(e.get("t", "")):
			"play":
				g.runlog.take("play")
				var m: Dictionary = g.runlog.move(e.m)
				if m.i >= g.hand.size() or not g.can_queue():
					g.runlog.broken = true
					g.abort = true
					return
				var title: String = SimKey.of(g.hand[m.i])
				var ck: Dictionary = g.check_p(m)
				if not ck.ok:
					g.runlog.broken = true
					g.abort = true
					return
				var dealt0: int = g.stats.dealt
				var shield0: int = g.stats.shield
				await g.play_domino(m)
				g.note_play(rec, title, int(g.stats.dealt) - dealt0, int(g.stats.shield) - shield0, int(ck.cost))
				await _breathe()
			"end":
				g.runlog.take("end")
				await g.end_turn()
				return
			"giveup":
				g.runlog.take("giveup")
				g.cur["timeout"] = true
				g.finish("The simulation gave up: the battle took more than %d turns." % MAX_TURNS)
				return
			_:
				g.runlog.broken = true
				g.abort = true
				return


## The best turn the bot can find from the real state, as {line: {steps, m}, by_sid}.
func plan(g) -> Dictionary:
	if horizon > 1:
		return await _plan_ahead(g)
	if sim == null:
		sim = SimGame.new()
	sim.load_from(g, false)               # false: no foresight, the copy does not know the real draw pile
	sim.deal_sample(plans)                # ... it shuffles the draw pile again, and rolls its own random numbers
	plans += 1
	var by_sid := {}
	for pile in [sim.hand, sim.stack, sim.discard, sim.battle_deck]:
		for d in pile:
			if d.has_meta("sid"):
				by_sid[int(d.get_meta("sid"))] = d
	var known := {}
	for d in sim.hand:
		known[int(d.get_meta("sid"))] = true
	var cfg: Dictionary = EFFORT.get(effort, EFFORT.normal)
	var s = Search.new()
	s.weights = _weights()
	s.width = int(cfg.width)
	s.spots = int(cfg.spots)
	s.node_limit = int(cfg.nodes)
	s.begin(sim, sim.keep_point(), known)
	while not s.done:
		s.step(8)
		await _breathe()
	var mode := _mode_for(g, s)
	mode_log[mode] = int(mode_log.get(mode, 0)) + 1
	var best = null
	var best_score := []
	for line in s.lines:
		var sc: Array = Search.score(line.m, mode, 0.0, s.weights)
		if best == null or Search.better(sc, best_score):
			best = line
			best_score = sc
	return {"line": best, "by_sid": by_sid, "mode": mode}


func _weights() -> Dictionary:
	if strategy != "trained":
		return Search.WEIGHTS
	if weights.is_empty():
		weights = load_weights(weights_file(character))
	return weights


## Where the trained numbers of a class are. (The swordmaster's keep the name they had before there were classes.)
static func weights_file(id: String) -> String:
	return WEIGHTS_FILE if id == "swordmaster" else "%s_%s.json" % [WEIGHTS_FILE.get_basename(), id]


## The trained numbers. Before any training (or for what the file does not have) they are where the training starts (PARAMS).
static func load_weights(path: String = WEIGHTS_FILE) -> Dictionary:
	var out: Dictionary = Search.WEIGHTS.duplicate()
	for k in PARAMS:
		out[k] = float(PARAMS[k][0])
	if FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary and d.get("weights") is Dictionary:
			for k in out:
				out[k] = float(d.weights.get(k, out[k]))
	return out


## plan() with the solver: it judges the best lines of this turn by where the next turns lead.
func _plan_ahead(g) -> Dictionary:
	var solver = Solver.new()
	solver.begin(g, horizon, false)
	solver.time_limit = 1 << 50       # the node limits decide how far it looks, not the clock
	var cfg: Dictionary = EFFORT.get(effort, EFFORT.normal)
	solver._search.weights = _weights()
	solver._search.width = int(cfg.width)
	solver._search.spots = int(cfg.spots)
	solver._search.node_limit = int(cfg.nodes)
	plans += 1
	while not solver.step(8):
		await _breathe()
	var mode := _mode_for(g, solver._search)
	mode_log[mode] = int(mode_log.get(mode, 0)) + 1
	var by_sid := {}
	for pile in [solver.sim.hand, solver.sim.stack, solver.sim.discard, solver.sim.battle_deck]:
		for d in pile:
			if d.has_meta("sid"):
				by_sid[int(d.get_meta("sid"))] = d
	return {"line": solver.results()[mode], "by_sid": by_sid, "mode": mode}


## The domino of the real game behind a sid of a plan (null: it was made in the simulation).
static func _real_of(p: Dictionary, sid: int):
	var c = p.by_sid.get(sid)
	return c.get_meta("real") if c != null and c.has_meta("real") else null

## Which way of judging a turn the strategy uses now.
func _mode_for(g, s) -> String:
	if MODE_OF.has(strategy):
		return MODE_OF[strategy]
	return adaptive_mode(g, s.lines)


## "adaptive": look at the situation. lines[0] is the turn in which nothing is played, so its numbers are what the enemy
## would do to us if we did nothing.
static func adaptive_mode(g, lines: Array) -> String:
	for line in lines:
		if line.m.won and not line.m.dead:
			return "attack"                         # a turn that kills the enemy without dying: take it
	var max_hp := float(maxi(1, g.pl.max_hp))
	var hp := float(g.pl.hp) / max_hp
	var threat := float(lines[0].m.taken) / max_hp
	if hp < 0.35 or hp - threat < 0.2:
		return "defend"
	var foe_max := float(maxi(1, g.foe.max_hp * (1 if g.foe.player_lives else maxi(1, g.foe.lives))))
	if float(Search.foe_health(g)) / foe_max < 0.3 or hp > 0.8:
		return "attack"
	return "balanced"


## Play the steps of a plan on the real battle. Returns how many dominoes it played. It stops (and the caller plans again) when
## the plan no longer fits: the domino is gone, its pips changed, or it cannot be put there any more.
func _run_steps(g, p: Dictionary, serial: int, rec: Dictionary) -> int:
	var done := 0
	for step in p.line.steps:
		if not _live(g, serial):
			break
		var real = step.real
		var i: int = g.hand.find(real) if real != null else -1
		if i < 0:
			break
		var d = g.hand[i]
		if d.a != step.a or d.b != step.b:
			break
		var m := {"x": step.m.x, "y": step.m.y, "rot": step.m.rot, "a": d.a, "b": d.b, "i": i}
		if not g.can_queue():
			break
		var ck: Dictionary = g.check_p(m)
		if not ck.ok:
			break
		var wanted := []
		for sid in step.want:
			if sid is Array:          # a choice of several
				var group := []
				for one in sid:
					group.append(_real_of(p, one))
				wanted.append(group)
			else:
				wanted.append(_real_of(p, sid))
		ui.want_reals = wanted
		g.runlog.add({"t": "play", "m": m.duplicate(), "key": SimKey.of(d)})
		var title: String = SimKey.of(d)
		var dealt0: int = g.stats.dealt
		var shield0: int = g.stats.shield
		await g.play_domino(m)
		done += 1
		g.note_play(rec, title, int(g.stats.dealt) - dealt0, int(g.stats.shield) - shield0, int(ck.cost))
		await _breathe()
	return done
