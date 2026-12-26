extends RefCounted
## The AI playing the WHOLE gauntlet on its own, next to you (versus.gd, "entire run"). Same seed, same nodes, same class and extra dominoes,
## but everything after that is the AI's own: its own deck choices, its own HP that carries from battle to battle, its own lives. It is
## played in the background while you play, in small slices so that your screen does not stutter, and `progress` gets a line at the end of
## every one of its turns, so that when you finish turn 3 of battle 2 the window can say where the AI was at turn 3 of battle 2 of ITS run.
## (The other two comparisons start from your state: this turn from your start of turn, the battle from your start of battle.)

const SimRun = preload("res://scripts/sim/sim_run.gd")
const Search = preload("res://scripts/solver/search.gd")

const SLICE_MS := 4

var run = null
var tree: SceneTree = null
var progress: Array = []        # one line per turn: {battle, turn, hp, max_hp, foe_hp, lives, gems, deck, won, dead, turns}
var finished := false
var result: Dictionary = {}
var _slice_t0 := 0
var _turns := 0
var _stopped := false


## cfg: the one of versus.gd (seq, intro, extra, seed, effort, horizon, strategy, character, policy). Returns when the AI's run is over.
func start(scene_tree: SceneTree, cfg: Dictionary) -> void:
	tree = scene_tree
	run = SimRun.new()
	run.extra = int(cfg.get("extra", 0))
	run.character = str(cfg.get("character", "swordmaster"))
	run.bot.effort = str(cfg.get("effort", "normal"))
	run.bot.horizon = int(cfg.get("horizon", 1))
	var strategy := str(cfg.get("strategy", "adaptive"))
	run.bot.strategy = strategy if strategy != "rotate" else "adaptive"
	run.policy.mode = str(cfg.get("policy", "explore"))
	run.set_host(self)
	run.turn_hook = self
	result = await run.play_gauntlet(cfg.seq, int(cfg.seed), bool(cfg.get("intro", true)))
	finished = true


func stop() -> void:
	_stopped = true
	if run != null:
		run.abort = true
		run.turn_hook = null


## Lets the screen draw (called by the AI's bot and ui).
func breathe() -> void:
	if tree == null:
		return
	if Time.get_ticks_msec() - _slice_t0 >= SLICE_MS:
		await tree.process_frame
		_slice_t0 = Time.get_ticks_msec()


## The game tells the hook when a turn is over (also when the battle is won or the run is lost).
func turn_over(g) -> void:
	if _stopped:
		return
	_turns += 1
	var won: bool = g.foe.hp <= 0
	var dead: bool = g.ended or g.pl.hp <= 0 or g.lives <= 0
	progress.append({"battle": g.battle_no, "turn": g.history.turn, "hp": maxi(0, g.pl.hp), "max_hp": g.pl.max_hp,
			"foe_hp": maxi(0, Search.foe_health(g)), "foe_max": g.foe.max_hp, "lives": g.lives, "gems": g.gems, "deck": g.collection.size(),
			"won": won, "dead": dead, "turns": _turns, "battles_won": int(g.stats.battles) + (1 if won else 0)})


## The last node of the gauntlet is done (the game tells its hook; nothing to do, `finished` says it).
func run_over(_g) -> void:
	pass


## Is what the AI did in this battle up to this turn known? (False while it is still playing towards it.)
func covers(battle: int, turn: int) -> bool:
	if finished:
		return true
	for p in progress:
		if int(p.battle) > battle:
			return true
		if int(p.battle) == battle and (int(p.turn) >= turn or p.won or p.dead):
			return true
	return false


## Where the AI's own run was when you finished this turn of this battle:
## {state: "playing" | "battle_over" | "not_reached" | "dead" | "cleared", line: the progress line, ...}.
## "playing": it was in the same battle at the same turn. "battle_over": it had already won this battle on an earlier turn (line: that turn).
## "not_reached": it was in an earlier battle (cannot happen once covers() is true, except when the run ended). "dead": its run ended before.
func at(battle: int, turn: int) -> Dictionary:
	var last := {}
	var in_battle := {}
	for p in progress:
		if int(p.battle) > battle:
			break
		last = p
		if int(p.battle) == battle:
			if int(p.turn) <= turn:
				in_battle = p
			if int(p.turn) == turn:
				break
	if not in_battle.is_empty():
		var state := "playing"
		if in_battle.dead:
			state = "dead"
		elif in_battle.won and int(in_battle.turn) < turn:
			state = "battle_over"
		elif in_battle.won:
			state = "won_now"
		return {"state": state, "line": in_battle}
	if last.is_empty():
		return {"state": "not_reached", "line": {}}
	if last.dead:
		return {"state": "dead", "line": last}
	return {"state": "cleared" if finished and bool(result.get("cleared", false)) else "not_reached", "line": last}
