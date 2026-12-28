extends "res://scripts/game.gd"
## A run of the real game that plays itself through a GAUNTLET: a fixed list of nodes (battle, shop, event) one after the other,
## with no map. Everything is the real game: the rules, the enemies, the shops, the rewards, the events. Only the player is not a
## person: sim_ui.gd answers the questions, sim_policy.gd builds the deck, sim_bot.gd plays the battles.
##
## What it writes down (the statistics are made from this, see sim_stats.gd):
##   for every battle (`battles`): the deck it started with, the enemy, whether it was won, the damage taken, and for each domino how
##   many times it was drawn and played and what its plays did.
## One SimRun can play any number of gauntlets one after the other (play_gauntlet starts a new run each time).

const SimScenarios = preload("res://scripts/sim/sim_scenarios.gd")
const SimUI = preload("res://scripts/sim/sim_ui.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")
const SimLog = preload("res://scripts/sim/sim_log.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const SimPolicy = preload("res://scripts/sim/sim_policy.gd")

const NODE_KINDS := ["battle", "shop", "event"]

var seq: Array = []             # the gauntlet: "battle" / "shop" / "event"
var pos := 0                    # how many nodes of it have been entered
var sequence_done := false      # the last node is over
var abort := false              # stop as soon as possible (the person pressed Stop)
var watched := false            # somebody is watching this run being played again (replay/): write the battle log
var map_run := false            # a normal game with its map is being played again (a person's run), not a gauntlet
var battle_serial := 0          # counts the battles of this run, so a plan knows when its battle is over
var where := ""                 # "intro" / "victory" / "shop" / "event": where the player is (for the notes about offers)
var extra := 0                  # random dominoes added to the starting stack (see starter_collection)

var added: Dictionary = {}       # {title, level, copies}: a domino put in the starting stack, for the add-one test
var scenario: Dictionary = {}   # sim_scenarios.gd, {}: the gauntlet as it is
var banned := ""                # a domino (its name, every level) this run never has in a battle, for the removal test
var battles: Array = []         # one record per battle, see _open_record
var cur: Dictionary = {}        # the record of the battle in progress ({} between battles)
var bot = null
var policy = null
var runlog = SimLog.new()          # every decision of the run (sim_log.gd): the run can be played again from it


func _init() -> void:
	ui = SimUI.new()
	ui.game = self
	bot = SimBot.new()
	bot.ui = ui
	policy = SimPolicy.new()
	ui.policy = policy


## Hand the work to the runner (which lets the screen breathe): call this once after making the SimRun.
func set_host(h) -> void:
	ui.host = h
	bot.host = h


## Free the cycle between this game and its ui.
func release() -> void:
	ui.release()
	bot.host = null
	bot.ui = null


## Play one gauntlet from a new run with this seed and return what happened:
##   {seed, cleared, nodes_cleared, died_in, battles: [records], offers, shops, strategy, policy, deck: [titles at the end]}
## sequence: Array of NODE_KINDS. intro: also play the start of a run (the boon and the three starting rewards).
## bot_seed: the random numbers of the player's own choices (default: the seed of the run). The SAME run_seed with different bot_seeds is
## the same world (enemies, shops, rewards on offer) played with different decisions.
## replay: a SimLog to play again instead of deciding (the seed and the settings must be the ones it was recorded with).
func play_gauntlet(sequence: Array, run_seed: int, intro: bool = true, bot_seed: int = -1, replay = null) -> Dictionary:
	prepare(sequence, run_seed, replay)
	policy.seed_with(run_seed if bot_seed < 0 else bot_seed)
	if intro:
		await run_intro()
	else:
		await travel(true)
	var guard := 0
	while not ended and in_battle and not abort and guard < 5000:
		guard += 1
		await bot.play_turn(self)
	if abort and not ended:
		finish("The simulation was stopped.")
	var cleared := sequence_done and not (ended and reason != "")
	return {"seed": run_seed, "cleared": cleared, "aborted": abort, "nodes": seq.size(),
			"nodes_cleared": seq.size() if cleared else maxi(0, pos - 1), "died_in": "" if cleared else str(reason),
			"battles": battles, "offers": ui.offers, "shops": ui.shops, "strategy": bot.strategy,
			"policy": policy.mode, "deck": _deck_titles(), "gems": gems, "log": runlog, "broken": runlog.broken,
			"bot_seed": run_seed if bot_seed < 0 else bot_seed, "intro": intro, "extra": extra, "character": character,
			"effort": bot.effort, "seq_list": seq.duplicate(), "banned": banned, "added": added.duplicate(),
			"scenario": str(scenario.get("id", ""))}


## A new run of this gauntlet with this seed, ready for its intro. replay: the record to take decisions from (null: a new one).
func prepare(sequence: Array, run_seed: int, replay) -> void:
	bot.character = character            # the trained strategy has its own numbers for each class
	runlog = replay if replay != null else SimLog.new()
	if replay != null:
		runlog.replaying = true
		runlog.cursor = 0
		runlog.broken = false
	bot.plans = 0
	bot.replans = 0
	bot.mode_log = {}
	in_battle = false      # a run that ended in a battle leaves this set: the intro of the next one would be answered as if in a battle
	seq = sequence.duplicate()
	pos = 0
	sequence_done = false
	abort = false
	battle_serial = 0
	where = "intro"
	battles = []
	cur = {}
	if ui.has_method("reset_run"):          # (not when a person plays: the ui is the screen)
		ui.reset_run()
	uid = 0                # the counter of domino ids is not reset by new_game, and ids feed the random numbers
	new_game(run_seed, false)
	_apply_scenario(run_seed)


## What the scenario changes at the start of a run (the enemies and your max HP: make_foe and base_max_hp below). The artifacts
## have their own random numbers, so the rest of the world is the one of this seed.
func _apply_scenario(run_seed: int) -> void:
	if scenario.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash("scenario:%d" % run_seed)
	for relic in Relics.roll(relic_ids(), int(scenario.get("artifacts", 0)), r, character):
		relics.append(relic)          # past the equip slots: the starter artifact does not count against them
	lives = int(scenario.get("lives", lives))
	pl.max_hp = base_max_hp()
	pl.hp = maxi(1, roundi(pl.max_hp * float(scenario.get("start_hp", 1.0))))
	pl.lives = lives
	foe = make_foe()


func base_max_hp() -> int:
	return maxi(1, roundi(super.base_max_hp() * float(scenario.get("hp", 1.0))))


func make_foe():
	var f = super.make_foe()
	var scale := float(scenario.get("foe_hp", 1.0))
	f.max_hp = maxi(1, roundi(f.max_hp * scale))
	f.hp = clampi(roundi(f.hp * scale), 1, f.max_hp)      # an injured enemy starts injured
	f.damage_scale = float(scenario.get("foe_dmg", 1.0))
	return f


## Play a saved run (SimFiles.load_run) again from its record. The result is the one the run had when it was recorded, as long as the game is
## the same; result.broken says the record did not fit (the game changed since).
func replay(saved: Dictionary) -> Dictionary:
	extra = int(saved.get("extra", 0))
	character = str(saved.get("character", "swordmaster"))
	bot.effort = str(saved.get("effort", "normal"))
	bot.strategy = str(saved.get("strategy", "adaptive"))
	banned = str(saved.get("banned", ""))
	added = saved.get("added", {})
	scenario = SimScenarios.by_id(str(saved.get("scenario", "")))
	policy.mode = str(saved.get("policy", "explore"))
	var l := SimLog.new()
	l.entries = saved.entries
	return await play_gauntlet(saved.seq, int(saved.seed), bool(saved.get("intro", true)), int(saved.get("bot_seed", saved.seed)), l)


func _deck_titles() -> Array:
	var out := []
	for d in collection:
		out.append(SimKey.of(d))
	return out


# ---- the gauntlet instead of the map ---------------------------------------------------------------------------------

## The start of a run uses travel(); here it walks the gauntlet instead of the map. Shops and events are played at once (the
## policy decides), and the call ends when a battle has started or the gauntlet is over.
func travel(_first: bool = false) -> void:
	if map_run:
		await super.travel(_first)
		return
	var fighting := false
	while not fighting and not ended and not abort:
		if pos >= seq.size():
			sequence_done = true
			if turn_hook != null:
				turn_hook.run_over(self)
			return
		var kind := str(seq[pos])
		pos += 1
		match kind:
			"shop":
				where = "shop"
				reseed("shop", pos)
				enter_shop()
				await ui.shop(self)
				leave_shop()
				shop = []
			"event":
				where = "event"
				reseed("eventrun", pos)
				await _run_event(pos)
			_:
				where = "battle"
				_begin_battle(battle_serial == 0)
				fighting = true


func _reward_step(opts: Array) -> void:
	where = "victory"
	await super._reward_step(opts)


## The starting stack: the game's own (two of each starter), plus `extra` random ones. The random ones are different kinds (until
## they run out) from the common, uncommon and rare dominoes this character can be offered as a reward. They are what lets the
## statistics tell what a domino does: the starters are in every run.
func starter_collection() -> Array:
	var out: Array = super.starter_collection()
	var pool := []
	for i in Dominoes.TY.size():
		var row: Dictionary = Dominoes.TY[i]
		if row.r in ["c", "u", "r"] and not row.get("ret", false) and Dominoes.can_offer(row.get("cat", []), player_categories(), "reward"):
			pool.append(i)
	var left := []
	for n in int(scenario.get("extra", extra)):
		if left.is_empty():
			left = pool.duplicate()
		out.append(make_domino(left.pop_at(rng.randi() % left.size())))
	if not added.is_empty():          # after the random ones, and it takes no random number: the world stays the same
		for n in int(added.get("copies", 1)):
			var d = make_domino(Dominoes.index_of(str(added.title)))
			d.set_level(int(added.get("level", 1)))
			out.append(d)
	return out


# ---- the records -----------------------------------------------------------------------------------------------------

func start_battle() -> void:
	if banned != "":          # taken out before the battle, however it got in; offers and shops stay as they were
		collection = collection.filter(func(d): return SimKey.title(SimKey.of(d)) != banned)
	_open_record()
	super.start_battle()


## A record per battle:
##   n (battle number), node (place in the gauntlet), foe, foe_hp, hp0, max_hp, lives0, deck {title: copies},
##   won, loss (HP lost minus HP healed as a part of max HP, below 0 when you healed more; 1 when it was lost),
##   score (won ? 1 - loss : 0, so 0 to 2), hp_lost, healed, lives_lost, turns,
##   drawn {title: n}, played {title: n}, dealt_by, shield_by, cost_by {title: sum over its plays}, timeout
func _open_record() -> void:
	battle_serial += 1
	var deck := {}
	for d in collection:
		var k := SimKey.of(d)
		deck[k] = int(deck.get(k, 0)) + 1
	cur = {"n": battle_no, "node": pos, "foe": foe.title, "foe_hp": foe.max_hp, "hp0": pl.hp, "max_hp": pl.max_hp, "lives0": lives,
			"deck": deck, "won": false, "loss": 1.0, "score": 0.0, "hp_lost": 0, "lives_lost": 0, "turns": 0,
			"drawn": {}, "played": {}, "dealt_by": {}, "shield_by": {}, "cost_by": {}, "timeout": false,
			"t_taken": stats.taken, "t_self": stats.selfdmg, "t_lost": stats.lost, "t_healed": stats.healed}
	if battles == null:
		battles = []


## The battle is over: fill in how it went. (Called once; a second call does nothing.)
func _close_record(won: bool) -> void:
	if cur == null or cur.is_empty():
		return
	var lost: int = (int(stats.taken) - int(cur.t_taken)) + (int(stats.selfdmg) - int(cur.t_self))
	var healed: int = int(stats.healed) - int(cur.t_healed)
	cur["healed"] = healed
	cur["won"] = won
	cur["hp_lost"] = lost
	cur["lives_lost"] = int(stats.lost) - int(cur.t_lost)
	cur["turns"] = history.turn
	cur["loss"] = clampf(float(lost - healed) / maxf(1.0, float(cur.max_hp)), -1.0, 1.0) if won else 1.0      # net: healing counts
	cur["score"] = (1.0 - float(cur.loss)) if won else 0.0
	for k in ["t_taken", "t_self", "t_lost", "t_healed"]:
		cur.erase(k)
	battles.append(cur)
	cur = {}


func battle_won() -> void:
	_close_record(true)
	await super.battle_won()


func finish(r: String) -> void:
	_close_record(false)
	super.finish(r)


## A domino of the stack went into the hand (ui.card_entered).
func note_draw(card, source: String) -> void:
	if source != "stack" or cur == null or cur.is_empty():
		return
	var t: String = SimKey.of(card)
	cur.drawn[t] = int(cur.drawn.get(t, 0)) + 1


## The bot played a domino. rec is the record of the battle it was played in (the battle may be over by now).
func note_play(rec: Dictionary, title: String, dealt: int, shield: int, cost: int) -> void:
	rec.played[title] = int(rec.played.get(title, 0)) + 1
	rec.dealt_by[title] = int(rec.dealt_by.get(title, 0)) + maxi(0, dealt)
	rec.shield_by[title] = int(rec.shield_by.get(title, 0)) + maxi(0, shield)
	rec.cost_by[title] = int(rec.cost_by.get(title, 0)) + cost


# ---- nobody reads the battle log ---------------------------------------------------------------------------------------

func say(who: String, text: String) -> void:
	if watched:
		super.say(who, text)
