extends "res://scripts/game.gd"
## A private copy of a battle that the hint solver can play in. It runs the REAL rules (effects, statuses, Thorns, Fury,
## artifacts, the enemy's turn), so its numbers are the game's numbers. Only these differ:
##   - nothing is shown, logged, saved or noted in the library, and winning gives no rewards
##   - it never peeks: the draw pile is shuffled again, the random numbers are its own and so are the enemy's later plans
##     (unless foresight is on, see load_from: then it uses the real draw pile, the real random numbers and the real plans)
##   - the computer places no domino, and the turn stops after the enemy has acted (advance_turn starts the next one)
##     (with foresight it does place them, because that is what uses up the random numbers in the real game)

const SilentUI = preload("res://scripts/solver/silent_ui.gd")

var turn_closed := false     # this turn is over (the enemy has acted, or the battle is won or lost)
var next_sid := 0
var foresight := false       # true: the simulation knows what the real game will do (see load_from)


func _init() -> void:        # (no new_game: everything is copied from the real battle by load_from)
	ui = SilentUI.new()


## foresight: the simulation peeks. It keeps the real order of the draw pile, continues from the real random numbers
## (every random effect, reroll, shuffle and the enemy's moves) and keeps the real seed, from which the enemy's plans of every
## later turn come. So what it shows is what will happen if you play in that order. Without it, all of these are made up.
func load_from(g, look := false) -> void:
	foresight = look
	data = g.data
	seed_value = g.seed_value
	tile_seed_override = g._tile_seed()
	battle_no = g.battle_no
	max_hp_bonus = g.max_hp_bonus
	in_battle = true
	ended = false
	busy = 0
	occ = g.occ.duplicate(true)
	chars = g.chars.duplicate(true)
	placed = g.placed.duplicate(true)
	specials = g.specials.duplicate(true)    # the effect tiles: a plan that steps on one gets what it does
	tiles = g.tiles.duplicate(true)          # the conditional tiles are rules of the board: a plan has to follow them too
	next_sid = 0
	var clone := _clone_domino.bind({})     # (one dictionary of copies for all the piles; not a lambda, see search.gd _rank_before)
	hand = g.hand.map(clone)
	stack = g.stack.map(clone)
	discard = g.discard.map(clone)
	battle_deck = g.battle_deck.map(clone)
	pl = Combatant.new(g.pl.max_hp)
	pl.set_state(g.pl.get_state())
	foe = Foe.new(g.foe.lv)
	foe.set_state(g.foe.get_state())
	relics = []
	for r in g.relics:
		var c = Relics.by_id(r.id)
		if c != null:
			c.set_state(r.get_state())
			relics.append(c)
	weapon = null
	if g.weapon != null:
		weapon = Relics.by_id(g.weapon.id)
		weapon.set_state(g.weapon.get_state())
	history = CombatLog.new()
	history.load_saved(g.history.save())
	energy = g.energy
	lives = g.lives
	uid = g.uid
	stats = g.stats.duplicate(true)
	bat = g.bat.duplicate(true)
	played_this_turn = g.played_this_turn
	end_turn_after_play = false
	turn_closed = false
	if foresight:
		rng.state = g.rng.state
	_cache.clear()


## A private copy of a real domino (the same copy every time it is asked for the same one).
func _clone_domino(d, copies: Dictionary):
	if not copies.has(d):
		var c = d.copy()
		c.mark = d.mark                  # a mark (Burned, Electrified ...) is part of the domino: the plan has to pay for it
		c.mark_n = d.mark_n
		c.set_meta("sid", next_sid)
		c.set_meta("real", d)
		next_sid += 1
		copies[d] = c
	return copies[d]


## One possible future: its own random numbers, its own order of the draw pile and its own enemy plans.
func deal_sample(n: int) -> void:
	if foresight:                # the one real future: nothing is shuffled and no numbers are made up
		_cache.clear()
		return
	rng.seed = hash("hint:%d" % n)
	seed_value = hash("hint-plan:%d" % n)
	stack.sort_custom(func(p, q): return int(p.get_meta("sid", 0)) < int(q.get_meta("sid", 0)))
	rshuffle(stack)
	_cache.clear()


## A point to come back to. The history only grows, so its length is enough.
func save_point() -> Dictionary:
	var relic_states := []
	for r in relics:
		relic_states.append(r.get_state())
	return {"hand": _light(hand), "stack": _light(stack), "discard": _light(discard), "occ": occ.duplicate(),
			"specials": specials.duplicate(), "placed": placed.duplicate(), "pl": pl.get_state(), "foe": foe.get_state(), "energy": energy, "lives": lives,
			"played": played_this_turn, "bat": bat.duplicate(), "events": history.events.size(), "turn": history.turn,
			"stats": stats.duplicate(), "rng": rng.state, "relics": relics.duplicate(), "relic_states": relic_states,
			"uid": uid, "ended": ended, "closed": turn_closed, "end_after": end_turn_after_play, "sid": next_sid}


## Only for a save_point of this same simulation, made earlier on the same line of play or a parent of it.
func go_back(s: Dictionary) -> void:
	hand = _unlight(s.hand)
	stack = _unlight(s.stack)
	discard = _unlight(s.discard)
	occ = s.occ.duplicate()
	specials = s.specials.duplicate()
	placed = s.placed.duplicate()
	pl.set_state(s.pl)
	foe.set_state(s.foe)
	energy = s.energy
	lives = s.lives
	played_this_turn = s.played
	bat = s.bat.duplicate()
	history.events = s.log.duplicate() if s.has("log") else history.events.slice(0, s.events)
	history.turn = s.turn
	stats = s.stats.duplicate()
	rng.state = s.rng
	relics = s.relics.duplicate()
	for i in relics.size():
		relics[i].set_state(s.relic_states[i])
	uid = s.uid
	ended = s.ended
	turn_closed = s.closed
	end_turn_after_play = s.end_after
	next_sid = s.sid
	busy = 0
	_drop_plays()
	_draining = false
	_cache.clear()


## A save_point that can be returned to from any other line of play (it keeps the whole history).
func keep_point() -> Dictionary:
	var s := save_point()
	s["log"] = history.events.duplicate()
	return s


func _light(pile: Array) -> Array:
	var out := []
	for d in pile:
		out.append([d, d.data, d.a, d.b, d.specs.duplicate(), d.origin, d.rolled, d.hand_turn, d.ang, d.mark, d.mark_n])
	return out


func _unlight(states: Array) -> Array:
	var out := []
	for s in states:
		var d = s[0]
		d.data = s[1]
		d.a = s[2]
		d.b = s[3]
		d.specs = s[4].duplicate()
		d.origin = s[5]
		d.rolled = s[6]
		d.hand_turn = s[7]
		d.ang = s[8]
		d.mark = s[9]
		d.mark_n = s[10]
		out.append(d)
	return out


## Start your next turn: energy, statuses, artifacts, the enemy's new plan and the dominoes you draw.
func advance_turn() -> void:
	turn_closed = false
	busy = 0
	_new_turn_state()
	for i in draws_per_turn():
		draw_one()
	_cache.clear()


# ---- what differs from the real game ----------------------------------------
func _note_enemy(_what: String) -> void:     # thinking about a move is not fighting
	pass



func _next_turn() -> void:
	turn_closed = true
	busy = 0


func battle_won() -> void:
	_drop_plays()
	turn_closed = true
	busy = 0


func finish(r: String) -> void:
	_drop_plays()
	reason = r
	ended = true
	turn_closed = true
	busy = 0


func say(_who: String, _text: String) -> void:
	pass


func cpu_play() -> bool:
	if foresight:                # the real game's enemy uses random numbers for this, so the real order has to be followed
		return super.cpu_play()
	return false


func _note_use(_d) -> void:
	pass
