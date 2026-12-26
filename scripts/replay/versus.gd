extends Node

const PipSpec = preload("res://scripts/pip_spec.gd")
## You against the AI: you play a gauntlet of the simulator yourself, and after each of your turns a window shows what you did, what
## the AI would have done and which of the two left the battle in a better state.
##
## Two comparisons, both in private copies of the battle (solver/sim_game.gd with foresight, so the dice are the game's own):
##   this turn     the AI starts from exactly your start of turn. It plans without seeing the draw pile, like you, and its moves
##                 are then played out with the real luck.
##   whole battle  the AI plays the battle on its own from the first turn, next to yours (it starts from YOUR HP at the start of the battle).
## And a third one, in a run of its own:
##   entire run    the AI plays the whole gauntlet alone from the start (ai_run.gd), in the background: its own deck, its own HP that carries from
##                 battle to battle, its own lives. After each of your turns the window says where it was at the same battle and turn.

const SimRun = preload("res://scripts/sim/sim_run.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimGame = preload("res://scripts/solver/sim_game.gd")
const Search = preload("res://scripts/solver/search.gd")
const Recorder = preload("res://scripts/replay/recorder.gd")
const AiRun = preload("res://scripts/replay/ai_run.gd")
const CompareWindow = preload("res://scripts/replay/compare_window.gd")
const Library = preload("res://scripts/library.gd")

const SLICE_MS := 12

signal closed

var main = null
var run = null
var bot = null
var window = null
var last: Dictionary = {}          # the last comparison (also for the tests)
var _start = null                  # copy of your battle at the start of this turn
var _from := 0                     # where this turn starts in your record
var _turn_base: Dictionary = {}
var _line = null                   # the AI's own battle
var _line_base: Dictionary = {}
var _line_over := 0                # the turn on which the AI's own battle ended (0: still going)
var _battle_base: Dictionary = {}
var _wins := {"you": 0, "ai": 0, "even": 0}
var _pending := false              # a turn has started and is not compared yet
var _slice_t0 := 0
var ai_run = null                  # the AI playing the whole gauntlet on its own (ai_run.gd)
var _old_game = null
var _old_active := false
var _library_was := true


## cfg: {seq, intro, extra, seed, effort, horizon, strategy}
func start(main_node, cfg: Dictionary) -> void:
	main = main_node
	_old_game = main.game
	_old_active = main.run_active
	_library_was = Library.recording
	Library.recording = false          # practice: not the player's history
	main.run_active = false            # ... and the saved game is not touched
	window = CompareWindow.new()
	add_child(window)
	bot = SimBot.new()
	bot.effort = str(cfg.get("effort", "normal"))
	bot.horizon = int(cfg.get("horizon", 1))
	var strategy := str(cfg.get("strategy", "adaptive"))
	bot.strategy = strategy if strategy != "rotate" else "adaptive"
	bot.host = self
	run = SimRun.new()
	run.ui.release()
	run.ui = main                      # you answer everything, on the real screens
	run.watched = true
	run.extra = int(cfg.get("extra", 0))
	run.character = str(cfg.get("character", "swordmaster"))
	bot.character = run.character
	var rec = Recorder.new("versus")
	rec.seq = cfg.seq.duplicate()
	rec.extra = run.extra
	rec.character = run.character
	rec.intro = bool(cfg.get("intro", true))
	main.hud.cancel_animations()
	main.hud.hide_title()
	main._clear_input()
	main.game = run
	run.recorder = rec
	run.turn_hook = self
	run.prepare(cfg.seq, int(cfg.seed), null)
	rec.seed_value = run.seed_value
	main._refresh_ui()
	ai_run = AiRun.new()
	ai_run.start(get_tree(), cfg)         # (plays on its own in the background)
	_begin(rec.intro)


func _begin(intro: bool) -> void:
	var player = run
	if intro:
		await player.run_intro()
	else:
		await player.travel(true)
	if player != run:
		return
	main._refresh_ui()
	player.stuck_check()


func close() -> void:
	if run == null:
		return
	if run.recorder.entries.size() > 0:
		run.recorder.save()
	run.turn_hook = null
	run.abort = true
	if ai_run != null:
		ai_run.stop()
		ai_run = null
	bot.host = null
	main.hud.cancel_animations()
	main.game = _old_game
	main.run_active = _old_active
	Library.recording = _library_was
	run.ui = null
	run = null
	main._clear_input()
	main._refresh_ui()
	closed.emit()
	queue_free()


## Lets the screen draw while the AI thinks (called by the bot).
func breathe() -> void:
	if Time.get_ticks_msec() - _slice_t0 >= SLICE_MS:
		await get_tree().process_frame
		_slice_t0 = Time.get_ticks_msec()


# ---- the hooks of the game ------------------------------------------------------------------------------------------

## A turn of yours begins (the game is at its save point).
func turn_started(g) -> void:
	_pending = true
	_from = g.recorder.entries.size()
	_start = _copy(g)
	_turn_base = _base(g)
	if g.history.turn <= 1:            # a new battle (or a restarted one)
		_line = _copy(g)
		_line_base = _base(g)
		_battle_base = _turn_base
		_line_over = 0
		_wins = {"you": 0, "ai": 0, "even": 0}


## Your turn is over: the enemy has acted, or the battle is won or lost. Returns when the window has been closed.
func turn_over(g) -> void:
	if not _pending or run == null or g != run:
		return
	_pending = false
	var turn: int = g.history.turn
	var yours := _numbers(g, _turn_base)
	var your_battle := _numbers(g, _battle_base)
	var your_moves := _moves_since(g.recorder.entries, _from)
	window.thinking()
	_slice_t0 = Time.get_ticks_msec()
	var ai_game = _start
	var ai_moves: Array = await _ai_turn(ai_game)
	var ai := _numbers(ai_game, _turn_base)
	var line_moves := []
	if _line_over == 0:
		if _line.turn_closed:
			await _next_line_turn(_line)
		if not _line.ended:
			line_moves = await _ai_turn(_line)
		if _line.ended or _line.foe.hp <= 0:
			_line_over = turn
	var line := _numbers(_line, _line_base)
	var entire := await _entire_run(g, turn)
	if run == null:
		return
	var diff: float = yours.score - ai.score
	_wins["even" if absf(diff) < 0.5 else ("you" if diff > 0.0 else "ai")] += 1
	last = {"turn": turn, "you": yours, "ai": ai, "you_moves": your_moves, "ai_moves": ai_moves, "line_moves": line_moves, "you_battle": your_battle,
			"ai_battle": line, "ai_battle_over": _line_over, "wins": _wins.duplicate(), "entire": entire}
	await window.show_turn(last)


## Where the AI's own run was at this battle and turn, next to where yours is: {you: {...}, ai: at() of ai_run.gd, ai_turns, ai_won}.
## It waits (with the window saying so) when the AI has not got that far yet.
func _entire_run(g, turn: int) -> Dictionary:
	if ai_run == null:
		return {}
	if not ai_run.covers(g.battle_no, turn):
		window.thinking("The AI is playing its own run, up to battle %d, turn %d ..." % [g.battle_no, turn])
		while run != null and ai_run != null and not ai_run.covers(g.battle_no, turn):
			await get_tree().process_frame
		if run == null or ai_run == null:
			return {}
	var you := {"battle": g.battle_no, "turn": turn, "hp": maxi(0, g.pl.hp), "max_hp": g.pl.max_hp, "foe_hp": maxi(0, Search.foe_health(g)),
			"lives": g.lives, "gems": g.gems, "deck": g.collection.size(), "turns": int(g.stats.turn), "battles_won": int(g.stats.battles) + (1 if g.foe.hp <= 0 else 0)}
	return {"you": you, "ai": ai_run.at(g.battle_no, turn), "ai_over": ai_run.finished}


## The last node of the gauntlet is done.
func run_over(g) -> void:
	g.recorder.save()
	await window.show_message("Gauntlet cleared! Your run is saved (Watch saved... in the simulator).")
	close()


# ---- the AI -------------------------------------------------------------------------------------------------------------

func _copy(g):
	var s = SimGame.new()
	s.load_from(g, true)
	_tag(s)
	return s


## Every domino of a copy needs a number, so that a choice can name it.
func _tag(s) -> void:
	for pile in [s.hand, s.stack, s.discard, s.battle_deck]:
		for d in pile:
			if not d.has_meta("sid"):
				d.set_meta("sid", s.next_sid)
				s.next_sid += 1


## Play one turn of the copy s the way the simulator's player would, and end it. Returns the dominoes it played.
func _ai_turn(s) -> Array:
	var moves := []
	var rounds := 0
	while not s.turn_closed and not s.ended and rounds < 30:
		rounds += 1
		s.busy = 0
		if s.hand.is_empty() or not s.playable_any():
			break
		var p: Dictionary = await bot.plan(s)
		var done := 0
		for step in p.line.steps:
			if s.turn_closed or s.ended or run == null:
				break
			var real = step.real
			var i: int = s.hand.find(real) if real != null else -1
			if i < 0:
				break
			var d = s.hand[i]
			if d.a != step.a or d.b != step.b:
				break
			var m := {"x": step.m.x, "y": step.m.y, "rot": step.m.rot, "a": d.a, "b": d.b, "i": i}
			s.busy = 0
			if not s.check_p(m).ok:
				break
			_tag(s)
			var want := []
			for sid in step.want:
				if sid is Array:
					want.append(sid.map(func(one): return _sid_in_copy(p, one)))
				else:
					want.append(_sid_in_copy(p, sid))
			s.ui.want = want
			s.ui.asked = []
			moves.append("%s %s" % [d.display_name(), d.pips_text()])
			s.play_domino(m)
			done += 1
		if done == 0:
			break
	if not s.turn_closed and not s.ended:
		s.busy = 0
		s.end_turn()
	return moves


## The number in the copy being played of the domino that has number sid in the plan.
func _sid_in_copy(p: Dictionary, sid: int) -> int:
	var real = SimBot._real_of(p, sid)
	return int(real.get_meta("sid", -1)) if real != null else -1


## The AI's own battle goes to its next turn (what game._next_turn does, without the screen).
func _next_line_turn(s) -> void:
	s.turn_closed = false
	s.busy = 0
	s._new_turn_state()
	await s._maybe_spawn_special()
	for i in s.draws_per_turn():
		s.draw_one()
	s._cache.clear()
	_tag(s)


# ---- the numbers --------------------------------------------------------------------------------------------------------

static func _base(g) -> Dictionary:
	var out: Dictionary = Search.measure_base(g)
	out["setup"] = _setup(g)
	out["foe_hp"] = out.foe
	out["hp"] = g.pl.hp
	out["lives"] = g.lives
	return out


## What is set up for later turns (points).
static func _setup(g) -> float:
	return g.pl.value("fury") * 4.0 + g.pl.value("power") * 5.0 + g.pl.value("boost") * 2.0 + g.pl.value("echo") * 6.0 \
			+ g.pl.value("enhance") * 3.0 + g.foe.value("vulnerable") * 4.0


## What the enemy did apart from damage (block, Garbage, discards), in points.
static func _harm(g, base: Dictionary) -> float:
	var m := {}
	for k in Search.ENEMY_MOVES:
		m[k] = int(g.stats.get(k, 0)) - int(base.get(k, 0))
	return Search.harm(m)


## How the battle stands compared with base, and its score:
## damage dealt - 1.5 x HP lost - 30 x lives lost + 1.5 x HP healed + 0.2 x shield left + change of set-up - enemy block and tricks, +50 won, -100 died.
static func _numbers(g, base: Dictionary) -> Dictionary:
	var won: bool = g.foe.hp <= 0
	var dead: bool = g.ended or g.pl.hp <= 0 or g.lives <= 0
	var n := {"dealt": base.foe - Search.foe_health(g), "taken": g.stats.taken + g.stats.selfdmg - base.hurt,
			"lost": g.stats.lost - base.lost, "healed": g.stats.healed - base.healed, "shield": g.pl.shield,
			"harm": _harm(g, base), "setup": _setup(g) - base.setup, "won": won, "dead": dead, "foe_hp": maxi(0, Search.foe_health(g)), "hp": g.pl.hp,
			"lives": g.lives, "start_foe_hp": base.foe_hp, "start_hp": base.hp, "start_lives": base.lives}
	n["score"] = n.dealt - 1.5 * n.taken - 30.0 * n.lost + 1.5 * n.healed + 0.2 * n.shield + n.setup - n.harm \
			+ (50.0 if won else 0.0) - (100.0 if dead else 0.0)
	return n


static func _moves_since(entries: Array, from: int) -> Array:
	var out := []
	for i in range(from, entries.size()):
		var e: Dictionary = entries[i]
		if str(e.t) == "play":
			out.append("%s %s|%s" % [str(e.key).get_slice("|", 0), PipSpec.symbol(int(e.m.a)), PipSpec.symbol(int(e.m.b))])
		elif str(e.t) == "rewind":
			out.append("(rewind)")
	return out
