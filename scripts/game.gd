extends RefCounted
## Game state, rules and turn flow. No nodes in here, so it can run headless (see tests/test_rules.gd).
## Everything the player would see or wait for goes through the ui object (main.gd, or NullUI in tests).
##
## The pieces it is built from:
##   Dominoes (table) -> DominoData (a kind of domino) -> Effect / Condition objects (what it does)
##   Domino            one domino you hold: its kind plus its own pips
##   Combatant / Foe   HP, shield and statuses (Fury, Power, Boost) for the player and the enemy
##   Status            one status; children of status.gd
## Relics, statuses and dominoes are all models (model.gd). active_models() lists them and dispatch()
## calls a hook on each. Changes to HP, shield and statuses go through scripts/cmd/. What has
## happened this battle is in `history` (combat_log.gd), not in counters.
## Ported from the web build (index.html).

const Characters = preload("res://scripts/characters.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Domino = preload("res://scripts/domino.gd")
const PipSpec = preload("res://scripts/pip_spec.gd")
const Combatant = preload("res://scripts/combatant.gd")
const Foe = preload("res://scripts/foe.gd")
const Enemies = preload("res://scripts/enemies.gd")
const PowerCmd = preload("res://scripts/cmd/power_cmd.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")
const EffectFactory = preload("res://scripts/effects/effect_factory.gd")
const NullUI = preload("res://scripts/null_ui.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Library = preload("res://scripts/library.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const DescText = preload("res://scripts/desc_text.gd")
const Boons = preload("res://scripts/boons.gd")
const Rewards = preload("res://scripts/rewards.gd")
const RunMap = preload("res://scripts/run_map.gd")
const Events = preload("res://scripts/events.gd")
const Shop = preload("res://scripts/shop.gd")
const BattleLog = preload("res://scripts/battle_log.gd")
const AbstractModel = preload("res://scripts/model.gd")
const CombatLog = preload("res://scripts/combat_log.gd")
const Marks = preload("res://scripts/marks.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const CreatureCmd = preload("res://scripts/cmd/creature_cmd.gd")
const Special = preload("res://scripts/special_tiles.gd")
const StatusEqualisation = preload("res://scripts/status/status_equalisation.gd")
const FxCursor = preload("res://scripts/anim/fx_cursor.gd")

const N := 16
const MAXE := 10            # energy per turn
const MAXH := 12            # most dominoes your hand can hold
const START_LIVES := 3
const START_GEMS := 9
const PLAYER_HP := 50
const EQUIP_SLOTS := 8      # artifacts you can have equipped at once; the rest wait in the inventory
const RELIC_CHANCE := 0.2   # chance that a victory offers "a domino or a random artifact"
const START_HAND := 6
var start_size := 0           # dominoes in the starting deck, 0 = one of each starter (the simulator changes it)
const DRAW_PER_TURN := 4
const DIRS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
## Each character stands on CHAR_SIZE x CHAR_SIZE cells. CH is the top-left cell of each footprint: they mirror each
## other through the board centre, on the same row (the same y) with a gap between them.
const CHAR_SIZE := 2
const CH := {"p": Vector2(11, 7), "c": Vector2(3, 7)}
## Conditional tiles: squares of the board that only take one kind of domino. "skill" tiles (light green) only take skill
## dominoes, "attack" tiles (pink) only take attack dominoes. TILES_EACH of each kind appear at the start of a battle.
const TILES_EACH := 6
const TILE_NAMES := {"skill": "Green tile: skills only", "attack": "Pink tile: attacks only"}

var ui = NullUI.new()
var sandbox := false       # a battle sandbox fight (battle_sandbox.gd): it ends with the battle, no rewards
## What happened in this run, in words (see battle_log.gd): {b: battle, t: turn, who: "p" / "c" / "", text}.
var battle_log: Array = []
## Every random choice in the game goes through rng, so a run is repeatable from its seed: the stack
## order and the enemy's plans of a battle come out the same if you restart the battle.
var seed_value := 0
var play_time := 0.0      # seconds this run has been on screen (the HUD counts, the save keeps it)
var rng := RandomNumberGenerator.new()
## A new game starts with the Short Sword and the Piece of Time. (Tests turn this off.)
const STARTER_COPIES := 2
static var starter_gear := true
static var starter_names: Array = []      # tests: a fixed starting deck instead of the starter dominoes

var character := Characters.DEFAULT      # who you play (characters.gd): set it before new_game
## false: no conditional or effect tiles are scattered (the tests turn them off so a random tile never gets in the way of a
## domino they place; test_tiles.gd and test_effect_tiles.gd turn them on)
static var board_tiles := true
var data: Array = Dominoes.build()    # the catalogue: one DominoData per kind of domino

# board
var occ := {}          # Vector2 cell -> {id, owner, pip}
var tiles := {}        # Vector2 cell -> "skill" | "attack": the conditional tiles of this battle (see TILES_EACH)
var specials := {}     # Vector2 cell -> kind of special_tiles.gd: the effect tiles lying on the board right now
var tile_seed_override = null   # set in the hint's simulation, which changes seed_value but plays on the same tiles
var chars := {}        # Vector2 cell -> "p" | "c"
var placed := []       # every domino on the board: {x, y, rot, a, b, owner}
# dominoes. Played dominoes stay on the board and discarded ones stay in the discard pile:
# neither comes back during a battle. Each battle the stack is rebuilt from your collection.
var collection := []   # every Domino you own
var stack := []        # draw pile (top = last)
var discard := []
var hand := []
## What the effect that just ran produced (see Effect.produce), kept by the FxCursor for the effects chained to it.
var play_vars := {"last": 0}
var battle_deck := []     # every domino this battle started with (the stack window lists these)
# artifacts (Relic objects, see relics/relics.gd)
var weapon = null         # the ONE equipped weapon (a Relic with weapon true); it cannot be unequipped, only replaced
var stored_weapons := []  # weapons you own but do not use
var gems := START_GEMS
var shop := []            # [{kind: domino | relic | weapon | upgrade, item, price, sold}] while a shop is open
var shop_note := ""       # what the last purchase did (for the shop window)
var end_turn_after_play := false   # a domino that "ends your turn" sets this; play_domino then ends the turn
var map = null            # RunMap: this act's map and where you are on it (see run_map.gd). You pick the next node on it between battles
var event: Dictionary = {}   # the event you are in (see events.gd), empty on the map and in battle
var next_event := ""         # an event id: the next event node is this event (tests and debugging), then it is cleared
var reward_ids: Array = []  # the kinds of domino the last victory offered: the shop does not sell them again
var victory_summary := {} # {dealt, lost, gems, battle} for the victory screen
var battle_snap := {}     # the start of this battle (for Restart battle)
var turn_snap := {}       # the start of this turn (for the Piece of Time)
var recorder = null       # replay/recorder.gd: a person's run is written down (null: not)
var turn_hook = null      # replay/versus.gd: told when a turn of yours is over (null: nobody)
var relics := []          # equipped artifacts (only these do anything), at most EQUIP_SLOTS
var stored_relics := []   # owned but not equipped
var max_hp_bonus := 0     # extra max HP for the whole run (a boon)
var relic_chance := RELIC_CHANCE
var artifact_offered := false   # this victory offers the choice of a domino or an artifact
var reward_note := ""           # what the last reward was, shown on the screen between battles
# battle
var pl                 # Combatant: you
var foe                # Foe: the enemy
var history = CombatLog.new()   # what has happened this battle: query it instead of keeping counters
var contact_attack := true      # is the domino being played a contact attack? (Thorns, see DominoData.contact)
var strike_played := false      # is the domino resolving (or previewed) one with "Strike" in its name?
var bat := {}          # only state that is not history: {extra_draw}
var energy := MAXE
## Your lives. They are also copied into pl.lives, so you and the enemy are both read the same way.
var lives := START_LIVES:
	set(n):
		lives = n
		if pl != null:
			pl.lives = n
var battle_no := 1
var played_this_turn := false
var uid := 0
var stats := {}
# flow
var busy := 0          # 0 free, 1 computer turn, 2 resolving effects, 3 reward screen
## Dominoes you played while another was still resolving. A played domino is placed and paid for at once, but its effects (and its
## animation) wait their turn: the first entry is the one resolving now. [{d: the Domino, ctx: the domino_played event}]
var play_queue: Array = []
var end_turn_requested := false   # End turn was pressed while plays were resolving: the turn ends when the queue is done
var _draining := false            # _drain_queue is running
var ended := false
## Is a battle going? False on the title screen, during the boon and the starting rewards, and from the victory screen until the next
## battle starts: then there is no board, hand, stack or enemy (see leave_battle) and nothing on screen shows battle numbers.
var in_battle := false
var reason := ""
var _cache := {}


func _init() -> void:
	new_game()


## seed_override: a seed to replay (a negative number picks a new one).
## begin = false is for the title screen flow: the run is set up but the first battle waits for run_intro() (the boon and the
## starting rewards).
func new_game(seed_override: int = -1, begin: bool = true) -> void:
	seed_value = seed_override if seed_override >= 0 else 100000000 + randi() % 900000000
	play_time = 0.0
	rng.seed = hash("run:%d" % seed_value)
	collection = starter_collection()
	weapon = null
	stored_weapons.clear()
	gems = START_GEMS
	shop = []
	shop_note = ""
	reward_ids = []
	event = {}
	map = RunMap.generate(seed_value, 1)
	victory_summary = {}
	battle_snap = {}
	turn_snap = {}
	relics.clear()
	stored_relics.clear()
	artifact_offered = false
	reward_note = ""
	battle_log.clear()
	battle_no = 1
	stats = new_stats()
	lives = START_LIVES
	ended = false
	reason = ""
	_drop_plays()
	_draining = false
	max_hp_bonus = 0
	pl = Combatant.new(PLAYER_HP)
	pl.lives = lives
	foe = make_foe()
	if starter_gear:
		weapon = Relics.by_id(hero().weapon)
		add_relic(Relics.by_id("piece_of_time"))
	if begin:
		map.go(map.available()[0])      # (no map screen: the first battle is the first node of the map)
		start_battle()


## The start of a run (after new_game(-1, false)): choose 1 of 3 random boons, then 3 reward screens that only offer common
## dominoes, then the map: you choose the first node (a battle) and the first battle begins.
func run_intro() -> void:
	reseed("intro")
	var boons: Array = Boons.pick(rng, 3, self)
	var slots := []
	for b in boons:
		slots.append(Boons.slot_of(b))
	await Rewards.offer(self, "Choose a boon", "Pick one boon to start your run, or skip.", slots)
	var taken := []        # the three starting rewards never offer the same domino twice
	for round in 3:
		await Rewards.offer(self, "Starting reward %d of 3" % (round + 1), "", [{"k": "domino", "n": 1, "of": 3, "rarity": "c", "taken": taken,
				"title": "Starting reward %d of 3" % (round + 1), "sub": "Choose a common domino to add to your stack, or skip."}])
	await travel(true)


static func new_stats() -> Dictionary:
	return {"played": 0, "wasted": 0, "turn": 1, "spent": 0, "pips": 0, "doubles": 0, "free": 0,
			"max_cost": 0, "cpu": 0, "lost": 0, "battles": 0, "selfdmg": 0, "dealt": 0, "taken": 0,
			"absorbed": 0, "shield": 0, "healed": 0, "drawn": 0, "rerolls": 0,
			"t0": Time.get_ticks_msec(), "t1": 0}


## Close the battle: the board, the hand, the stack, the discard pile, the enemy and every domino made during the battle are
## gone, and the player has no statuses or shield. What is left is the run: collection, artifacts, gems, HP. Dominoes you own
## were never rolled (a battle plays copies), so they show their pip ranges again.
func leave_battle() -> void:
	_drop_plays()
	_draining = false
	in_battle = false
	_strip_temporary_dominoes()
	occ.clear()
	tiles.clear()
	specials.clear()
	chars.clear()
	placed.clear()
	stack.clear()
	discard.clear()
	hand.clear()
	battle_deck.clear()
	played_this_turn = false
	end_turn_after_play = false
	pl = fresh_player()
	foe = Foe.new(battle_no)        # a plain enemy: it has no statuses, shield or plan to change a number
	_cache.clear()


# ---- making dominoes ------------------------------------------------------

## A domino of this kind with the kind's own pips (see pip_spec.gd). Give pips_a / pips_b (0 to 6) to
## force a stable pip of that value on that half.
func make_domino(type_id: int, pips_a: int = PipSpec.NONE, pips_b: int = PipSpec.NONE):
	return Domino.new(data[type_id], pips_a, pips_b)


## A random domino of a random kind (never Garbage) with the kind's pips.
func new_domino(exclude: Array = [], source: String = "reward"):
	return make_domino(Dominoes.rand_type(rng, exclude, player_categories(), source))


## The class you play (scripts/classes/).
func hero():
	return Characters.hero(character)


func player_categories() -> Array:
	return hero().categories


## A domino of this kind by name, at level 1 (for effects that make dominoes).
func make_named(title: String):
	return make_domino(Dominoes.index_of(title))


func garbage():
	return make_domino(Dominoes.GARBAGE)


## How many times you have been attacked this battle (even when it was blocked).
func times_attacked() -> int:
	return int(bat.get("attacked", 0))


## The starting deck is STARTER_COPIES of each kind with the "starter" category that the character can use (its class
## categories, see characters.gd; not a retired one). start_size changes how many: the first ones
## of that list, starting again from the top when it is longer than the list.
func starter_collection() -> Array:
	var kinds := []
	var named: Array = starter_names if not starter_names.is_empty() else hero().deck_names()
	for i in Dominoes.TY.size():
		var row: Dictionary = Dominoes.TY[i]
		if not named.is_empty():
			continue
		if row.get("cat", []).has("starter") and not row.get("ret", false) \
				and Dominoes.can_offer(row.cat, player_categories(), "battle"):
			kinds.append(i)
	var copies := STARTER_COPIES if named.is_empty() else 1
	for n in named:
		kinds.append(Dominoes.TY.find(Dominoes.TY.filter(func(r): return r.n == n)[0]))
	var out := []
	for n in (start_size if start_size > 0 else kinds.size() * copies):
		out.append(make_domino(kinds[n % kinds.size()]))
	return out


## Restart the random stream for one part of the run (the reward after a battle, a shop, an event, the intro). They come
## from the seed and the place only, so the same seed always offers the same things however the last battle was played.
func reseed(tag: String, n: int = 0) -> void:
	rng.seed = hash("%s:%d:%d:%d" % [tag, seed_value, map.act if map != null else 0, n])


## Set to false to make every enemy the plain random Hare (the tests do, unless they are about the custom enemies).
static var custom_foes := true
## Set to an id of enemies.gd to make every battle that enemy (for testing one); "" picks one that fits the act.
static var only_foe := ""
var own_foe := ""          # the same for this game only (the difficulty rating)


## The enemy of this battle: one of the custom enemies (enemies.gd) that can appear in this act, picked from the seed and
## the battle, with its stack of dominoes shuffled the same way every time; the plain Hare when none fits.
func make_foe():
	var ids: Array = Enemies.for_act(map.act if map != null else 1) if custom_foes else []
	if custom_foes and only_foe != "":
		ids = [only_foe]
	if own_foe != "":
		ids = [own_foe]
	if ids.is_empty():
		return Foe.new(battle_no)
	var r := RandomNumberGenerator.new()
	r.seed = hash("foe:%d:%d" % [seed_value, battle_no])
	var f = Foe.new(battle_no, ids[r.randi() % ids.size()])
	f.build_pool(r)
	f.vary(r)
	return f


## Make the enemy discard dominoes from its hand: the ones it plans to play first ("planned") or at random. The plan for
## a domino that is gone does nothing. Returns how many were discarded (0 for an enemy with no dominoes of its own).
func foe_discard(n: int, planned: bool = true) -> int:
	if not foe.has_pool():
		return 0
	var done := 0
	for i in n:
		var uid := -1
		if planned:
			for it in foe.intent:
				if it.has("uid"):
					uid = int(it.uid)
					break
		if uid < 0:
			if foe.hand.is_empty():
				break
			uid = int(foe.hand[rng.randi() % foe.hand.size()].uid)
		var d: Dictionary = foe.discard_uid(uid)
		if d.is_empty():
			break
		done += 1
		say("p", "%s's %s is discarded." % [foe.title, d.name])
		ui.float_text("c", "%s discarded" % d.name)
	if done > 0:
		history.add("foe_discarded", {"n": done})
		_cache.clear()
		ui.refresh()
	return done


func start_battle() -> void:
	_drop_plays()
	_draining = false
	in_battle = true
	_strip_temporary_dominoes()
	rng.seed = hash("battle:%d:%d" % [seed_value, battle_no])    # the same stack and plans every time
	occ.clear()
	chars.clear()
	placed.clear()
	_cache.clear()
	for who in CH:
		for i in CHAR_SIZE:
			for j in CHAR_SIZE:
				chars[CH[who] + Vector2(i, j)] = who
	roll_tiles()
	roll_specials()
	energy = energy_cap()
	played_this_turn = false
	bat = {"extra_draw": 0, "attacked": 0, "dealt0": stats.dealt, "taken0": stats.taken, "self0": stats.selfdmg}
	history.clear()
	history.add("battle_started")
	stack.clear()
	var top := []
	var bottom := []
	for d in collection:
		var c = d.copy()
		c.base_level = c.level()
		if c.data.top or c.pin == "top":
			top.append(c)            # a domino with "top": true (or one blessed with the top of the stack) starts on top
		elif c.pin == "bottom" or c.data.bottom:
			bottom.append(c)         # one pinned to the bottom (or a kind with "starts_on_bottom") starts at the bottom
		else:
			stack.append(c)
	for w in _weapon_dominoes("battle"):
		match w.pos:
			"bottom":
				bottom.append(w.d)
			"top":
				top.append(w.d)
			_:
				stack.append(w.d)
	rshuffle(stack)
	rshuffle(top)                # the top dominoes are one pool: drawn first, in a random order
	rshuffle(bottom)
	for d in bottom:
		stack.insert(0, d)       # the bottom of the stack: drawn last
	for d in top:
		stack.append(d)          # the top of the stack: drawn first
	for d in stack:
		d.roll_all(rng)          # unstable and volatile pips get their value for this battle
	battle_deck = stack.duplicate()
	discard.clear()
	hand.clear()
	_weapon_top()
	draw(START_HAND)
	new_intent()
	say("", "Battle %d begins: %s (%d HP)." % [battle_no, foe.title, foe.max_hp])
	say("p", "Turn 1: Player draws %d dominoes and has %d energy." % [hand.size(), energy])
	_say_plan()
	dispatch("on_battle_start")
	_weapon_turn()
	emit("turn_started", "on_turn_start")
	draw(bat.extra_draw)
	battle_snap = capture_battle_state()
	busy = 0
	snapshot_turn()


# ---- the hand, stack and discard pile -------------------------------------

## Draws one domino from the stack. Nothing is drawn if the hand is full (max 12) or the stack is empty.
func draw_one() -> bool:
	if hand.size() >= MAXH:
		ui.hand_full()
		return false
	if stack.is_empty():
		return false
	var d = stack.pop_back()
	_enter_hand(d, "stack")
	stats.drawn += 1
	emit("card_drawn", "after_card_drawn", {"title": d.data.title}, {"card": d})
	return true


## Draw a random domino of one type ("attack" or "skill") from the stack into your hand. False if there is none.
func draw_matching(type_id: String) -> bool:
	if hand.size() >= MAXH:
		ui.hand_full()
		return false
	var found := []
	for i in stack.size():
		if stack[i].type() == type_id:
			found.append(i)
	if found.is_empty():
		return false
	var d = stack.pop_at(found[rng.randi() % found.size()])
	_enter_hand(d, "stack")
	stats.drawn += 1
	emit("card_drawn", "after_card_drawn", {"title": d.data.title}, {"card": d})
	return true


## Play a domino from your hand again for free: its effects run `times` times, it does not go on the board, and then it
## is discarded (Dual Wield, Barrage).
func replay_domino(d, times: int, from_pile: Array = []) -> void:
	var pile: Array = from_pile if not from_pile.is_empty() else hand      # (a domino from your draw or discard pile: Resolution, Revelation)
	var i := pile.find(d)
	if i < 0:
		return
	pile.remove_at(i)
	_cache.clear()
	ui.refresh()
	for t in times:
		if foe.hp <= 0 or pl.hp <= 0:
			break
		history.add("domino_replayed", {"title": d.data.title})
		await run_fx(d)           # (run_fx ends the attack: Fury ticks down for every play)
		ui.refresh()
		await ui.pause(0.3)
	discard.append(d)
	history.add("card_discarded", {"title": d.data.title})
	ui.card_discarded(d)
	_cache.clear()
	ui.refresh()


## The one way a domino gets into the hand. source says where the UI shows it coming from:
## "stack" (the Stack button) or "top" (the top of the screen).
func _enter_hand(d, source: String) -> void:
	d.ang = 0
	d.hand_turn = history.turn
	hand.append(d)
	_cache.clear()
	ui.card_entered(d, source)


## Put a domino that was made by an effect straight into your hand (nothing happens if the hand is
## full: returns false). In the UI it flies in from the top of the screen unless source says "stack".
func add_to_hand(d, source: String = "top") -> bool:
	if hand.size() >= MAXH:
		ui.hand_full()
		return false
	_enter_hand(d, source)
	history.add("card_added", {"title": d.data.title, "source": source})
	return true


func draw(n: int) -> int:
	var k := 0
	for i in n:
		if draw_one():
			k += 1
	return k


func rshuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


## The dominoes your weapon adds when: "battle" or "turn". [{d: the domino, pos}].
func _weapon_dominoes(when: String) -> Array:
	var out := []
	if weapon == null:
		return out
	for add in weapon.adds:
		if add.when != when:
			continue
		var kind := Dominoes.index_of(add.t)
		for i in add.n:
			var d = make_domino(kind)
			d.origin = "equipment"          # it belongs to the weapon: gone when the battle is over
			d.set_level(weapon.level)       # the weapon's level (as far as this domino goes)
			d.roll_all(rng)
			out.append({"d": d, "pos": "bottom" if d.data.bottom and add.pos == "stack" else add.pos, "unless_played": add.get("unless_played", false)})
	return out


## Start of a turn: dominoes with volatile pips get new values wherever they are (stack, hand or discard
## pile). Dominoes already played on the board keep the pips they were played with.
func _roll_volatile_pips() -> void:
	for pile in [stack, hand, discard]:
		for d in pile:
			if d != null and d.has_volatile():
				d.roll_volatile(rng)
	_cache.clear()


## The weapon's start-of-turn dominoes go straight into your hand (if there is room).
func _weapon_turn() -> void:
	for w in _weapon_dominoes("turn"):
		if w.pos == "top":
			continue                     # (see _weapon_top)
		if hand.size() >= MAXH:
			ui.hand_full()
			continue
		_enter_hand(w.d, "top")
		battle_deck.append(w.d)
		announce_new_card()


## The weapon's temporary dominoes that go on top of the stack, before you draw. Used or discarded ones are gone for good.
func _weapon_top() -> void:
	for w in _weapon_dominoes("turn"):
		if w.pos != "top":
			continue
		var title: String = w.d.data.title
		if w.unless_played and history.has_previous_turn() \
				and history.has("domino_played", {"turn": history.prev(), "title": title}):
			continue
		var same := func(d): return d.origin == "equipment" and d.data.title == title
		discard = discard.filter(func(d): return not same.call(d))
		if not stack.any(same):
			stack.append(w.d)
			battle_deck.append(w.d)


## Ephemeral dominoes still in your hand when the turn ends go to the discard pile.
func _discard_ephemeral() -> void:
	for d in hand.duplicate():
		if d != null and (d.data.ephemeral or d.extra_ephemeral):
			hand.erase(d)
			discard.append(d)
			history.add("card_discarded", {"title": d.data.title})
			ui.card_discarded(d)


## Tell the UI which card was just added to the hand. Kept as its own function because arithmetic
## written inline right after an await hit a Godot 4.1 to 4.4 bug (it read a stale temporary).
func announce_new_card() -> void:
	ui.fresh(hand.size() - 1)


## Discard a random domino from the hand. Returns false if the hand is empty.
func discard_random_from_hand() -> bool:
	if hand.is_empty():
		return false
	var d = hand.pop_at(rng.randi() % hand.size())
	discard.append(d)
	history.add("card_discarded", {"title": d.data.title})
	_cache.clear()
	ui.card_discarded(d)
	return true


func discard_hand_card(index: int) -> void:
	if index < 0 or index >= hand.size():      # -1 is a cancelled choice: do nothing
		return
	var d = hand.pop_at(index)
	discard.append(d)
	history.add("card_discarded", {"title": d.data.title})
	_cache.clear()
	ui.card_discarded(d)
	ui.refresh()


## Reroll effects change only the current pips, so they end with the battle (see domino.gd).
## A window then shows each rerolled domino before and after (the list scrolls when the whole hand was rerolled).
func reroll_hand() -> void:
	var shown := []
	for d in hand:
		shown.append(_reroll_one(d))
	stats.rerolls += hand.size()
	_cache.clear()
	ui.float_text("p", "Rerolled hand")
	await _show_rerolled(shown)


func reroll_card(index: int) -> void:
	if index < 0 or index >= hand.size():
		return
	var shown := [_reroll_one(hand[index])]
	stats.rerolls += 1
	_cache.clear()
	await _show_rerolled(shown)


## Reroll one domino: the entry for the window ({d, before, was, label}).
func _reroll_one(d) -> Dictionary:
	var was = d.copy()
	d.reroll(rng)
	return {"d": d, "before": was.display_name(), "was": was,
			"label": "%s %s to %s" % [d.display_name(), was.pips_text(), d.pips_text()]}


func _show_rerolled(shown: Array) -> void:
	if shown.is_empty():
		return
	history.add("dominoes_rerolled", {"n": shown.size()})
	ui.refresh()
	await ui.show_upgrades(shown, "REROLLED")


## Uptick: both current pips of a domino in hand go up by 1 (max 6) until the battle ends.
func uptick_card_by(index: int, n: int) -> void:
	if index < 0 or index >= hand.size():
		return
	for i in n:
		hand[index].uptick()
	_cache.clear()
	ui.float_text("p", "Uptick +%d" % n)


func uptick_card(index: int) -> void:
	if index < 0 or index >= hand.size():
		return
	hand[index].uptick()
	_cache.clear()
	ui.float_text("p", "Uptick")


func generate_into_stack(n: int) -> void:
	for i in n:
		var d = new_domino([], "battle")
		d.roll_all(rng)
		stack.insert(rng.randi() % (stack.size() + 1), d)


## Indices of the stack, sorted by domino name (so the stack order is not revealed).
func stack_order_by_title() -> Array:
	var idx := range(stack.size())
	idx.sort_custom(func(p, q): return stack[p].data.title < stack[q].data.title)
	return idx


## Move the chosen domino (position c in the sorted list) from the stack into the hand.
func tutor_take(order: Array, c: int) -> void:
	if c < 0 or c >= order.size() or order[c] >= stack.size():
		return
	var got = stack.pop_at(order[c])
	_enter_hand(got, "stack")
	announce_new_card()
	ui.refresh()
	await ui.pause(0.3)
	ui.fresh(-1)


## Put the chosen domino (position c in the sorted list) on top of the draw pile (Seek).
func tutor_to_top(order: Array, c: int) -> void:
	if c < 0 or c >= order.size() or order[c] >= stack.size():
		return
	var got = stack.pop_at(order[c])
	stack.append(got)
	ui.float_text("p", "Seek")
	ui.refresh()


## Dominoes of the draw pile go to the discard pile (Annihilate, Obliterate).
func discard_from_stack(gone: Array) -> void:
	for d in gone:
		var at := stack.find(d)
		if at < 0:
			continue
		stack.remove_at(at)
		discard.append(d)
		history.add("card_discarded", {"title": d.data.title})
	_cache.clear()


## You put a status on the enemy: dominoes of the discard pile that wait for it (effect_return_on.gd) come back to your
## hand, as many as fit.
func status_applied(status_id: String) -> void:
	for d in discard.duplicate():
		if d.data.effects.any(func(e): return e.kind == "returnOn" and e.status == status_id):
			if hand.size() >= MAXH:
				ui.hand_full()
				break
			discard.erase(d)
			add_to_hand(d, "top")
			say("p", "%s returns from the discard pile." % d.display_name())
	ui.refresh()


## A domino of the discard pile goes back into the draw pile: on top, or at a random place (Strategem).
func discard_to_stack(d, on_top: bool = false) -> void:
	var at := discard.find(d)
	if at < 0:
		return
	discard.remove_at(at)
	if on_top:
		stack.append(d)
	else:
		stack.insert(rng.randi() % (stack.size() + 1), d)
	_cache.clear()
	ui.float_text("p", "Back in the draw pile")


## One chosen domino of the draw pile goes into your hand (Rummage, Snowball, Cutting Edge). False if the hand is full.
func draw_specific(d) -> bool:
	var at := stack.find(d)
	if at < 0:
		return false
	if hand.size() >= MAXH:
		ui.hand_full()
		return false
	stack.remove_at(at)
	_enter_hand(d, "stack")
	stats.drawn += 1
	emit("card_drawn", "after_card_drawn", {"title": d.data.title}, {"card": d})
	return true


## Dominoes of your hand (or discard pile) are shuffled into the draw pile (Reset, Mulligan, Landslide).
func shuffle_into_stack(list: Array) -> void:
	for d in list:
		var h := hand.find(d)
		if h >= 0:
			hand.remove_at(h)
		else:
			var x := discard.find(d)
			if x < 0:
				continue
			discard.remove_at(x)
		stack.append(d)
	rshuffle(stack)
	_cache.clear()
	ui.float_text("p", "Shuffled into the draw pile")


## Downtick: both current pips of a domino go down by n (never below 0) until the battle ends (Sudden Raid).
func downtick_card(d, n: int) -> void:
	for i in n:
		d.downtick()
	_cache.clear()
	ui.float_text("p", "Downtick -%d" % n)


# ---- relics ---------------------------------------------------------------

func has_relic(relic_id: String) -> bool:
	for r in relics:
		if r.id == relic_id:
			return true
	return false


## You got an artifact: it is equipped if a slot is free, otherwise it waits in the inventory.
## Returns true when it was equipped.
func add_relic(relic) -> bool:
	if relics.size() < EQUIP_SLOTS:
		relics.append(relic)
		return true
	stored_relics.append(relic)
	return false


func equip_relic(relic) -> bool:
	if not stored_relics.has(relic) or relics.size() >= EQUIP_SLOTS:
		return false
	stored_relics.erase(relic)
	relics.append(relic)
	return true


func unequip_relic(relic) -> void:
	if relics.has(relic):
		relics.erase(relic)
		stored_relics.append(relic)


## Ids of every artifact you own, equipped or not.
func relic_ids() -> Array:
	var out := []
	for r in relics + stored_relics + stored_weapons:
		out.append(r.id)
	if weapon != null:
		out.append(weapon.id)
	return out


## Make another weapon your equipped one. The old one goes back to your inventory. A weapon can never
## be put away without replacing it.
func equip_weapon(w) -> bool:
	if not stored_weapons.has(w):
		return false
	stored_weapons.erase(w)
	if weapon != null:
		stored_weapons.append(weapon)
	weapon = w
	return true


## The Piece of Time is equipped: the Rewind turn button exists.
func has_rewind() -> bool:
	return relic_sum("rewind") > 0


func can_rewind_turn() -> bool:
	return has_rewind() and in_battle and not ended and busy == 0 and lives > 1 and not turn_snap.is_empty() and turn_snap.lives > 1


## Remember the start of this turn (hand, stack, board, both fighters, the random numbers ...).
func snapshot_turn() -> void:
	turn_snap = {
		"hand": _states(hand), "stack": _states(stack), "discard": _states(discard),
		"deck": battle_deck.duplicate(),
		"occ": occ.duplicate(true), "placed": placed.duplicate(true), "specials": specials.duplicate(true),
		"pl": pl.get_state(), "foe": foe.get_state(),
		"energy": energy, "lives": lives, "played": played_this_turn,
		"bat": bat.duplicate(true), "history": history.save(), "stats": stats.duplicate(true), "rng": rng.state,
	}
	if recorder != null:
		recorder.mark_turn()
	ui.autosave_point()


func _states(pile: Array) -> Array:
	var out := []
	for d in pile:
		out.append({"d": d, "a": d.a, "b": d.b, "rolled": d.rolled, "ang": d.ang, "lv": d.level(), "s": d.get_state()} if d != null else null)
	return out


func _restore_pile(states: Array) -> Array:
	var out := []
	for st in states:
		if st == null:
			out.append(null)
			continue
		var d = st.d
		if st.has("s"):
			d.set_state(st.s)       # everything a turn can change: pips, pip specs, level (an upgrade is undone too), origin, hand turn
		else:
			d.a = st.a
			d.b = st.b
			d.rolled = st.rolled
			d.ang = st.ang
			d.set_level(st.lv)
		out.append(d)
	return out


## Piece of Time: go back to the start of this turn and pay 1 life for it. Returns false if it cannot.
func restart_turn() -> bool:
	if not can_rewind_turn():
		return false
	var t: Dictionary = turn_snap
	hand = _restore_pile(t.hand)
	stack = _restore_pile(t.stack)
	discard = _restore_pile(t.discard)
	battle_deck = t.deck.duplicate()
	occ = t.occ.duplicate(true)
	placed = t.placed.duplicate(true)
	specials = t.get("specials", specials).duplicate(true)
	pl.set_state(t.pl)
	foe.set_state(t.foe)
	energy = t.energy
	played_this_turn = t.played
	bat = t.bat.duplicate(true)
	history.load_saved(t.history)
	stats = t.stats.duplicate(true)
	rng.state = t.rng
	_reset_counters()
	lives = t.lives - 1
	stats.lost += 1
	say("p", "Player rewinds the turn and loses a life (%d left)." % lives)
	busy = 0
	_cache.clear()
	ui.flash()
	ui.refresh()
	return true


## Capture one complete battle at the point it becomes playable. Stateful classes expose get_state/set_state;
## this function coordinates them, so new battle systems should only add their own state methods and register
## themselves here instead of changing Restart Battle call by call.
func capture_battle_state() -> Dictionary:
	var relic_states := []
	for r in relics:
		relic_states.append(r.get_state())
	var weapon_state: Dictionary = weapon.get_state() if weapon != null else {}
	var pool := []
	var indices := {}
	var register = func(d):
		if d == null:
			return -1
		if not indices.has(d):
			indices[d] = pool.size()
			pool.append(d.get_state())
		return indices[d]
	var snapshot_pile = func(pile: Array):
		var out := []
		for d in pile:
			out.append(-1 if d == null else register.call(d))
		return out
	return {
		"hp": pl.hp,
		"lives": lives,
		"stats": stats.duplicate(true),
		"pl": pl.get_state(),
		"foe": foe.get_state(),
		"dominoes": pool,
		"hand": snapshot_pile.call(hand),
		"stack": snapshot_pile.call(stack),
		"discard": snapshot_pile.call(discard),
		"deck": snapshot_pile.call(battle_deck),
		"occ": occ.duplicate(true),
		"placed": placed.duplicate(true),
		"specials": specials.duplicate(true),
		"chars": chars.duplicate(true),
		"uid": uid,
		"energy": energy,
		"played_this_turn": played_this_turn,
		"bat": bat.duplicate(true),
		"history": history.save(),
		"rng": rng.state,
		"relics": relic_states,
		"weapon": weapon_state,
		"end_turn_after_play": end_turn_after_play,
		"ended": ended,
		"reason": reason,
	}


func restore_domino_pile(saved: Array, pool: Array) -> Array:
	var out := []
	for i in saved:
		if i < 0:
			out.append(null)
			continue
		out.append(pool[i])
	return out


func restore_battle_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	# Legacy snapshots created before the full-state format retain enough to restart the battle old-style.
	if not state.has("pl"):
		lives = int(state.get("lives", lives))
		stats = state.get("stats", stats).duplicate(true)
		pl.hp = int(state.get("hp", pl.hp))
		pl = fresh_player()
		foe = make_foe()
		ended = false
		reason = ""
		start_battle()
		return

	var pl_state: Dictionary = state.pl
	pl = Combatant.new(int(pl_state.max_hp))
	pl.set_state(pl_state)
	var foe_state: Dictionary = state.foe
	foe = Foe.new(int(foe_state.get("lv", battle_no)))
	foe.set_state(foe_state)

	var domino_pool := []
	for st in state.dominoes:
		var d = make_domino(int(st.id))
		d.set_state(st)
		domino_pool.append(d)
	hand = restore_domino_pile(state.hand, domino_pool)
	stack = restore_domino_pile(state.stack, domino_pool)
	discard = restore_domino_pile(state.discard, domino_pool)
	battle_deck = restore_domino_pile(state.deck, domino_pool)
	occ = state.occ.duplicate(true)
	placed = state.placed.duplicate(true)
	chars = state.get("chars", {}).duplicate(true)
	roll_tiles()                 # the tiles come from the battle seed, so a loaded battle has the same ones
	specials = state.get("specials", {}).duplicate(true)       # effect tiles change during a battle: they are saved
	uid = int(state.get("uid", 0))
	energy = int(state.energy)
	played_this_turn = bool(state.played_this_turn)
	bat = state.bat.duplicate(true)
	history.load_saved(state.history)
	stats = state.stats.duplicate(true)
	lives = int(state.lives)
	rng.state = int(state.rng)

	var restored_relics := []
	for st in state.get("relics", []):
		var r = Relics.by_id(str(st.id))
		if r != null:
			r.set_state(st)
			restored_relics.append(r)
	relics = restored_relics

	var weapon_state = state.get("weapon", {})
	weapon = null
	if weapon_state is Dictionary and not weapon_state.is_empty():
		var restored_weapon = Relics.by_id(str(weapon_state.get("id", "")))
		if restored_weapon != null:
			restored_weapon.set_state(weapon_state)
			weapon = restored_weapon

	end_turn_after_play = bool(state.get("end_turn_after_play", false))
	ended = bool(state.get("ended", false))
	reason = str(state.get("reason", ""))
	busy = 0
	_cache.clear()


## Start this battle over: restore the independent snapshot captured after the initial battle setup.
func restart_battle() -> bool:
	if not in_battle or battle_snap.is_empty() or (busy != 0 and not ended):
		return false
	if not SaveGame.battle_state_ok(self, battle_snap):      # a hand-edited or damaged save: leave the battle as it is
		push_warning("Restart Battle refused: the saved battle is broken")
		return false
	restore_battle_state(battle_snap)
	say("", "The battle is restarted.")
	turn_snap = {}
	snapshot_turn()
	ui.refresh()
	return true


# ---- the shop (the work is in shop.gd) ------------------------------------

func shop_price(i: int) -> int:
	return Shop.price(self, i)


## Can shop item i be bought right now? (An upgrade also needs a domino that is not at its top level.)
func can_buy(i: int) -> bool:
	return Shop.can_buy(self, i)


## Buy shop item i. An upgrade of mode "pick" needs target: the domino in your collection to upgrade.
## Nothing is paid when this returns false.
func buy(i: int, target = null) -> bool:
	if recorder == null:
		return Shop.buy(self, i, target)
	var at := -1
	if target != null:
		var pool: Array = upgradable_weapons() if str(shop[i].get("mode", "")) == "weapon" else upgradable_dominoes()
		at = pool.find(target)
	var bought: bool = Shop.buy(self, i, target)
	if bought:
		recorder.add({"t": "buy", "i": i, "target": at, "equip": false})
	return bought


## The dominoes in your collection that can still go up a level.
func upgradable_dominoes() -> Array:
	return Shop.upgradable_dominoes(self)


## The weapons (the equipped one and the ones in your inventory) that can still go up a level.
func upgradable_weapons() -> Array:
	return Shop.upgradable_weapons(self)


func generate_shop() -> Array:
	return Shop.generate(self)


## You are leaving the shop: everything you could have afforded but did not buy counts as skipped in the library.
func leave_shop() -> void:
	Shop.leave(self)


# ---- the run: gems, your player, your collection --------------------------

## What happened in the battle you just won, for the victory screen.
func _victory_numbers() -> Dictionary:
	return {
		"dealt": stats.dealt - bat.dealt0,
		"lost": (stats.taken - bat.taken0) + (stats.selfdmg - bat.self0),
		"gems": rng.randi_range(2, 3) + relic_sum("gems"),
		"battle": battle_no,
	}


## Max HP at the start of a battle: the base plus artifacts that raise it.
func base_max_hp() -> int:
	return PLAYER_HP + max_hp_bonus + relic_sum("max_hp")


## A fresh Combatant for the next battle: no shield, no statuses, max shield back to normal, max HP
## from your equipped artifacts. HP is NOT restored: you keep what you have (at most the new max).
func fresh_player():
	var keep: int = pl.hp
	var c = Combatant.new(base_max_hp())
	c.hp = mini(keep, c.max_hp)
	c.lives = lives
	return c


## The whole deck of this battle, alphabetical: [{d, state}] where state is "stack" (not drawn yet),
## "hand" or "drawn" (played or discarded).
func battle_deck_entries() -> Array:
	var all := battle_deck.duplicate()
	for pile in [stack, hand, discard]:
		for d in pile:
			if d != null and not all.has(d):
				all.append(d)
	all.sort_custom(_domino_before)
	var out := []
	for d in all:
		var state := "drawn"
		if hand.has(d):
			state = "hand"
		elif stack.has(d):
			state = "stack"
		out.append({"d": d, "state": state})
	return out


## Every domino you own, alphabetical, all "stack" (for between battles).
func collection_entries() -> Array:
	var all := collection.duplicate()
	all.sort_custom(_domino_before)
	var out := []
	for d in all:
		out.append({"d": d, "state": "stack"})
	return out


static func _domino_before(x, y) -> bool:
	var a: String = x.data.title.to_lower()
	var b: String = y.data.title.to_lower()
	if a != b:
		return a < b
	if x.total() != y.total():
		return x.total() < y.total()
	return x.a < y.a


# ---- models, events and the battle log -------------------------------------

## Total of a passive number from every relic ("max_energy", "rewards").
func relic_sum(key: String) -> int:
	var n := 0
	for r in relics:
		n += r.passive_value(key)
	return n


## Every model that can react right now: relics, the statuses on both combatants and the dominoes in
## your hand. p / f replace you / the enemy (previews pass copies).
func active_models(p = null, f = null) -> Array:
	var out := []
	out.append_array(relics)
	out.append_array((p if p != null else pl).models())
	out.append_array((f if f != null else foe).models())
	out.append_array(hand)
	return out


## Call a hook (one of AbstractModel.HOOKS) on every active model, lowest priority first. The list
## is copied first, so a hook that changes the hand or the board cannot upset the loop.
func dispatch(hook: String, ctx: Dictionary = {}) -> void:
	assert(AbstractModel.HOOKS.has(hook), "unknown hook: " + hook)
	for m in AbstractModel.in_order(active_models()):
		m.call(hook, self, ctx)


## Write an event to the combat history and, if hook is not "", dispatch it. The hook gets the event
## data plus anything in extra (live objects such as source, target, card).
func emit(type: String, hook: String = "", data: Dictionary = {}, extra: Dictionary = {}) -> void:
	var ev := history.add(type, data)
	if hook != "":
		var ctx := ev.duplicate()
		ctx.merge(extra)
		dispatch(hook, ctx)


## "p" for you, "c" for the enemy (the side names the UI uses).
func side_of(creature) -> String:
	return "p" if creature == pl else "c"


## Write a line of the battle log ("p" you, "c" the enemy, "" the game) and show it at the top of the screen for a moment.
func say(who: String, text: String) -> void:
	battle_log.append({"b": battle_no, "t": history.turn, "who": who, "text": text})
	if battle_log.size() > BattleLog.MAX:
		battle_log = battle_log.slice(battle_log.size() - BattleLog.MAX)
	ui.log_added(battle_log.back())


## "Player" or the enemy's name.
func who_name(side: String) -> String:
	return "Player" if side == "p" else foe.title


## What an enemy plan does, as a sentence for the battle log ("attack for 10").
func plan_text(it: Dictionary) -> String:
	if it.k in ["draw", "drawattack", "drawUntil", "tutor", "lookPick", "gain", "maxs", "heal"]:
		return intent_text(it)
	match it.k:
		"atk":
			return "attack for %d" % it.v
		"lifeatk":
			return "attack for %d (you lose a life if it hurts)" % it.v
		"blk":
			return "block %d" % it.v
		"discH":
			return "make you discard a domino"
		"mill":
			return "put Garbage on your stack"
		"junk":
			return "shuffle 3 Garbage into your stack"
	if StatusEffect.knows(it.k):
		var row: Dictionary = StatusEffect.KINDS[it.k]
		var label: String = DamageCmd.status_name(row.status, row.sign)
		return ("put %s %d on you" if row.get("enemy", false) else "gain %s %d") % [label, int(it.v)]
	return str(it.k)


func _say_plan() -> void:
	var parts := PackedStringArray()
	for it in foe.intent:
		parts.append(plan_text(it))
		for extra in it.get("extra", []):
			parts.append(plan_text(extra))
	if not parts.is_empty():
		say("c", "%s plans to %s." % [foe.title, " and ".join(parts)])


# ---- energy, shield, lives, draws and counting pips -----------------------

## Energy you start each turn with.
func energy_cap() -> int:
	return MAXE + relic_sum("max_energy")


## Damage from a status (Burn, Poison) to its owner. blockable: shield soaks it (Burn); otherwise it is lost HP (Poison).
func status_damage(target, n: int, label: String, blockable: bool) -> void:
	if n <= 0:
		return
	say(side_of(target), "%s takes %d damage from %s." % [who_name(side_of(target)), n, label])
	if blockable:
		DamageCmd.deal(self, target, target, n, false, "status")
	else:
		DamageCmd.lose_hp(self, target, n)
	_cache.clear()
	ui.refresh()


## Frozen: no turning a domino in your hand.
func can_rotate() -> bool:
	return pl.value("frozen") <= 0


func gain_energy(n: int) -> void:
	energy += n
	ui.float_status("p", "energy", "+%d Energy" % n)
	say("p", "Player gains %d energy (%d now)." % [n, energy])


func lose_energy(n: int) -> void:
	energy = maxi(0, energy - n)
	_cache.clear()
	ui.float_status("p", "energy", "-%d Energy" % n)
	say("p", "Player loses %d energy (%d left)." % [n, energy])


func gain_shield(n: int) -> void:
	CreatureCmd.gain_shield(self, pl, n)


func gain_life(n: int) -> void:
	lives += n
	ui.float_text("p", "+%d li%s" % [n, "fe" if n == 1 else "ves"])
	say("p", "Player gains %d li%s (%d now)." % [n, "fe" if n == 1 else "ves", lives])


## Draw right now because of a relic (nothing is drawn if the hand is full or the stack is empty).
func relic_draw(n: int) -> void:
	for i in n:
		if draw_one():
			announce_new_card()
			ui.float_text("p", "+1 domino")


## Shuffle n random discarded dominoes back into the stack. Returns how many moved.
func restack_random(n: int = 1) -> int:
	var moved := 0
	for i in n:
		if discard.is_empty():
			break
		var d = discard.pop_at(rng.randi() % discard.size())
		stack.insert(rng.randi() % (stack.size() + 1), d)
		moved += 1
	if moved > 0:
		_cache.clear()
		ui.float_text("p", "Domino back in stack")
	return moved


## How many dominoes you draw at the start of a turn.
func draws_per_turn() -> int:
	return maxi(0, DRAW_PER_TURN + bat.extra_draw + pl.value("haste") - pl.value("encumbered"))


## How many pips with this number are on the board ("board") or in your hand ("hand").
func count_pips(pip: int, where: String) -> int:
	var n := 0
	if where == "board":
		for c in occ:
			if occ[c].pip == pip:
				n += 1
	else:
		for d in hand:
			if d.a == pip:
				n += 1
			if d.b == pip:
				n += 1
	return n


# ---- geometry -------------------------------------------------------------

## rot even -> 2 wide x 1 tall, rot odd -> 1 wide x 2 tall (x, y is the min corner)
static func dims(rot: int) -> Vector2:
	return Vector2(2, 1) if rot % 2 == 0 else Vector2(1, 2)


## Returns [cell of pip a, cell of pip b]
static func cells_of(m: Dictionary) -> Array:
	var x: int = m.x
	var y: int = m.y
	match m.rot & 3:
		0:
			return [Vector2(x, y), Vector2(x + 1, y)]
		1:
			return [Vector2(x, y), Vector2(x, y + 1)]
		2:
			return [Vector2(x + 1, y), Vector2(x, y)]
		_:
			return [Vector2(x, y + 1), Vector2(x, y)]


static func clamp_m(m: Dictionary) -> void:
	var d := dims(m.rot)
	m.x = clampi(m.x, 0, N - int(d.x))
	m.y = clampi(m.y, 0, N - int(d.y))


# ---- board rules ----------------------------------------------------------

## Cells where an effect tile may appear: empty, not under a character or near one, no conditional tile on it, no effect tile yet.
func special_spots() -> Array:
	var out := []
	for y in N:
		for x in N:
			var c := Vector2(x, y)
			if occ.has(c) or chars.has(c) or tiles.has(c) or specials.has(c):
				continue
			var near := false
			for who in CH:
				var o: Vector2 = CH[who]
				if c.x >= o.x - Special.MARGIN and c.x < o.x + CHAR_SIZE + Special.MARGIN and c.y >= o.y - Special.MARGIN and c.y < o.y + CHAR_SIZE + Special.MARGIN:
					near = true
			if not near:
				out.append(c)
	return out


## The effect tiles of the start of a battle: START_MIN to START_MAX of them, from a generator of their own (seeded by the
## battle, so the main random numbers are untouched).
func roll_specials() -> void:
	specials.clear()
	if not board_tiles:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash("specials:%d:%d" % [seed_value, battle_no])
	var spots := special_spots()
	var n := r.randi_range(Special.START_MIN, Special.START_MAX)
	for i in n:
		if spots.is_empty():
			break
		var c: Vector2 = spots.pop_at(r.randi() % spots.size())
		specials[c] = Special.ORDER[r.randi() % Special.ORDER.size()]


## Add an effect tile (false if the cell is not free or the kind is unknown).
func add_special(cell: Vector2, kind: String) -> bool:
	if not Special.valid(kind) or not special_spots().has(cell):
		return false
	specials[cell] = kind
	return true


## At the start of each turn there is a small chance that a new effect tile appears on a free square. The game waits while the
## camera pans to the square, the tile appears, and the camera goes back to the middle.
func _maybe_spawn_special() -> void:
	if specials.size() >= Special.MAX_ON_BOARD or rng.randf() >= Special.TURN_CHANCE:
		return
	var spots := special_spots()
	if spots.is_empty():
		return
	var cell: Vector2 = spots[rng.randi() % spots.size()]
	var kind: String = Special.ORDER[rng.randi() % Special.ORDER.size()]
	say("", "A %s appears on the board." % Special.KINDS[kind].name.to_lower())
	if ui.has_method("spawn_special"):
		await ui.spawn_special(cell, kind)
	specials[cell] = kind
	_cache.clear()
	ui.refresh()


## The number of the effect tile of this kind on this square.
func special_n(cell: Vector2, kind: String) -> int:
	var k: Dictionary = Special.KINDS[kind]
	if k.has("n"):
		return int(k.n)
	return Special.roll(k.lo, k.hi, _tile_seed(), battle_no, cell)


## The Boost (pink tile) or Fortitude (green tile) of the conditional tile on this square, 0 if it has no bonus.
func condition_n(cell: Vector2) -> int:
	if Special.roll(0, 99, _tile_seed(), battle_no, cell, "tile_bonus") >= Special.BONUS_CHANCE:
		return 0
	return Special.roll(Special.BONUS_LO, Special.BONUS_HI, _tile_seed(), battle_no, cell)


func _tile_seed() -> int:
	return seed_value if tile_seed_override == null else int(tile_seed_override)


## What the tiles under a move give the domino itself. Boost and Fortitude add up over both halves; Enhance is 1 at most.
func tile_bonus(m: Dictionary) -> Dictionary:
	var out := {"boost": 0, "fortitude": 0, "enhance": 0}
	for c in cells_of(m):
		if tiles.has(c):
			out["boost" if tiles[c] == "attack" else "fortitude"] += condition_n(c)
		if specials.get(c, "") == "enhance":
			out.enhance = 1
	return out


## "Pink tile: attacks only" for the tooltip, with ", +3 Boost" when the tile has a bonus.
func condition_text(cell: Vector2) -> String:
	if not tiles.has(cell):
		return ""
	var n := condition_n(cell)
	if n == 0:
		return TILE_NAMES[tiles[cell]]
	return "%s, +%d %s" % [TILE_NAMES[tiles[cell]], n, "Boost" if tiles[cell] == "attack" else "Fortitude"]


## Put the effect of every effect tile under a domino that was just played by the player; the tile is used up.
## (A normal function on purpose, see announce_new_card.)
func _trigger_specials(m: Dictionary) -> void:
	for c in cells_of(m):
		if not specials.has(c):
			continue
		var kind: String = specials[c]
		specials.erase(c)
		var k: Dictionary = Special.KINDS[kind]
		var n := special_n(c, kind)
		say("p", "Player steps on a %s." % k.name.to_lower())
		match kind:
			"heal":
				CreatureCmd.heal(self, pl, n)
			"fury":
				load("res://scripts/effects/effect_status.gd").give(self, "fury", n)
			"impair":
				load("res://scripts/effects/effect_status.gd").give(self, "impS", n)
			"hurt":
				ui.float_text("p", "Spike tile")
				DamageCmd.deal(self, pl, pl, maxi(1, roundi(pl.max_hp * n / 100.0)), false, "tile")
			"draw":
				if draw_one():
					announce_new_card()
			"discard":
				if discard_random_from_hand():
					ui.float_text("p", "Domino discarded")
	_cache.clear()


## Scatter the conditional tiles for this battle. They come from their own generator seeded by the battle, so the main
## random numbers are untouched and the same battle always gets the same tiles (a saved battle needs no extra data).
## Never on or right next to a character, so the first domino of a turn is never held back by a tile.
func roll_tiles() -> void:
	tiles.clear()
	if not board_tiles:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash("tiles:%d:%d" % [seed_value, battle_no])
	var free := []
	for y in N:
		for x in N:
			var c := Vector2(x, y)
			var near := false
			for who in CH:
				var o: Vector2 = CH[who]
				if c.x >= o.x - 1 and c.x <= o.x + CHAR_SIZE and c.y >= o.y - 1 and c.y <= o.y + CHAR_SIZE:
					near = true
			if not near:
				free.append(c)
	for i in range(free.size() - 1, 0, -1):          # Fisher-Yates with the tiles' own generator
		var j := r.randi_range(0, i)
		var t = free[i]
		free[i] = free[j]
		free[j] = t
	for i in TILES_EACH * 2:
		tiles[free[i]] = "skill" if i < TILES_EACH else "attack"
	_cache.clear()

## Returns {ok, cost, why}. who is "p" or "c". free ignores the energy limit (CPU).
func check(m: Dictionary, free := false, who := "p") -> Dictionary:
	var cs := cells_of(m)
	var pips := [m.a, m.b]
	var touches := {}
	var cost := 0
	var stem := false
	var domino_touch := false      # does any half touch a domino?
	var wild_touch := false        # does a ? half touch a domino?
	var mark := str(m.get("mark", "")) if who == "p" else ""
	var mark_n := int(m.get("mark_n", 0)) if mark != "" else 0
	for c in cs:
		if occ.has(c) or chars.has(c):
			return {"ok": false, "why": "Space taken"}
	var ty := str(m.get("type", "")) if who == "p" else ""      # "attack" / "skill" of the hand domino ("" = unknown: no tile rule)
	if ty != "":
		for c in cs:
			if tiles.has(c) and tiles[c] != ty:
				return {"ok": false, "why": TILE_NAMES[tiles[c]]}
	for k in 2:
		var matched := false      # a real number match: this half costs no energy
		for d in DIRS:
			var nb: Vector2 = cs[k] + d
			if chars.has(nb):
				if chars[nb] == who:
					stem = true
				elif who == "p":
					return {"ok": false, "why": "Cannot touch the enemy's base"}
				continue
			if not occ.has(nb):
				continue
			var o: Dictionary = occ[nb]
			if o.owner == who:
				stem = true
			if pips[k] == PipSpec.DEAD or o.pip == PipSpec.DEAD:
				return {"ok": false, "why": "X matches nothing"}
			if pips[k] != PipSpec.WILD and o.pip != PipSpec.WILD and o.pip != pips[k]:
				return {"ok": false, "why": "Pips must match"}
			domino_touch = true
			if pips[k] == PipSpec.WILD:
				wild_touch = true
			if o.pip != PipSpec.WILD:
				matched = true    # touching only a ? fits, but takes nothing off the cost
			touches[o.id] = touches.get(o.id, 0) + 1
			if touches[o.id] > 1:
				return {"ok": false, "why": "Touches same domino twice"}
		if not matched:
			cost += PipSpec.value(pips[k])
	if not stem:
		return {"ok": false, "why": "Connect to your character"}
	if pips.has(PipSpec.DEAD) and not domino_touch:
		return {"ok": false, "why": "X dominoes must touch a domino"}
	if pips.has(PipSpec.WILD) and not wild_touch and not (who == "p" and relic_sum("free_wild") > 0):
		return {"ok": false, "why": "A ? must touch a domino"}
	if mark == "frostbite" and touches.size() > 1:
		return {"ok": false, "why": "Frostbite: touches 1 domino at most"}
	var burn_in := 0       # the numbers of the burned dominoes it touches
	var elec_in := 0       # the numbers of the electrified dominoes it touches
	for id in touches:
		var pm: Dictionary = placed_mark(id)
		if pm.k == "frostbite":
			return {"ok": false, "why": "Cannot go next to a frostbitten domino"}
		elif pm.k == "burned":
			burn_in += pm.n
		elif pm.k == "electrified":
			elec_in += pm.n
	if who == "p" and pl.value("equalisation") > 0:
		cost = StatusEqualisation.COST       # Equalisation: every domino costs the same, whatever it touches (the pips still had to match above)
	if who == "p" and m.get("i", -1) >= 0 and m.i < hand.size() and hand[m.i].made_free:
		cost = 0
	var unlock := mark_n if mark == "electrified" else 0     # electrified: this much extra energy to play it
	cost += unlock
	if cost > energy and not free:
		return {"ok": false, "why": "Needs %d energy" % cost, "cost": cost}
	return {"ok": true, "cost": cost, "unlock": unlock, "burn_in": burn_in, "elec_in": elec_in, "touches": touches.keys()}


## The mark of a domino on the board, by its id: {k, n} ("" and 0 when it has none).
func placed_mark(id: int) -> Dictionary:
	for p in placed:
		if p.get("id", -1) == id:
			return {"k": str(p.get("mark", "")), "n": int(p.get("mark_n", 0))}
	return {"k": "", "n": 0}


## Mark a domino with a kind (see marks.gd) and a number. A domino that already has a mark keeps it (the new one does not
## apply), and so does a number of 0 or less. d is a Domino (in hand, stack or discard). Returns true if it was marked.
func mark_domino(d, kind: String, n: int) -> bool:
	if d == null or n <= 0 or not Marks.valid(kind) or d.mark != "":
		return false
	d.mark = kind
	d.mark_n = n
	say("", "%s is %s %d." % [d.display_name(), Marks.NAMES[kind], n])
	_cache.clear()
	ui.refresh()
	return true


## The same for a domino that is on the board (by its id). Not for one that already has a mark.
func mark_placed(id: int, kind: String, n: int) -> bool:
	if n <= 0 or not Marks.valid(kind):
		return false
	for p in placed:
		if p.get("id", -1) == id and str(p.get("mark", "")) == "":
			p["mark"] = kind
			p["mark_n"] = n
			_cache.clear()
			return true
	return false


## The start of your turn: every mark goes down by 1 (dominoes in your hand and on the board), and is gone at 0.
func _tick_marks() -> void:
	for d in hand:
		if d != null and d.mark != "":
			d.mark_n -= 1
			if d.mark_n <= 0:
				d.mark = ""
				d.mark_n = 0
	for p in placed:
		if str(p.get("mark", "")) != "":
			p["mark_n"] = int(p.get("mark_n", 0)) - 1
			if p["mark_n"] <= 0:
				p["mark"] = ""
				p["mark_n"] = 0


## Board check plus the domino's own play condition. m.i is the index of the domino in hand.
func check_p(m: Dictionary) -> Dictionary:
	if m.has("i") and m.i >= 0 and m.i < hand.size():
		var wait := queue_block(hand[m.i])
		if wait != "":
			return {"ok": false, "why": wait}
		if not cond_ok(m.i):
			return {"ok": false, "why": block_reason(m.i)}
		m = m.duplicate()
		m["type"] = hand[m.i].type()
		if not m.has("mark"):
			m["mark"] = hand[m.i].mark
			m["mark_n"] = hand[m.i].mark_n
	return check(m)


## Fidgety: you already played a domino of this kind this turn.
func _fidgets(d) -> bool:
	return pl.value("fidgety") > 0 and history.count("domino_played", {"turn": history.turn, "title": d.data.title}) > 0


## Restraint: you already played all the attacks it allows this turn.
func _restrained(d) -> bool:
	return pl.value("restraint") > 0 and d.type() == "attack" \
			and history.count("domino_played", {"turn": history.turn, "attack": true}) >= pl.value("restraint")


## Why the hand domino at index i cannot be played whatever the board looks like ("" if it can).
func block_reason(i: int) -> String:
	var d = hand[i]
	if d.mark == "petrified":
		return "Petrified: cannot be played"
	if pl.value("stun") > 0:
		return "Stunned: no dominoes this turn"
	if pl.value("berserk") > 0 and d.type() != "attack":
		return "Berserk: attacks only"
	if _fidgets(d):
		return "Fidgety: already played this turn"
	if _restrained(d):
		return "Restraint: no more attacks this turn"
	var c = d.data.condition
	if c != null and not cond_ok(i):
		return "Needs: " + c.text
	return ""


## Does the hand domino at index i meet its play condition right now?
func cond_ok(i: int) -> bool:
	if hand[i].mark == "petrified":
		return false          # Petrified: cannot be played
	if pl.value("berserk") > 0 and hand[i].type() != "attack":
		return false          # Berserk: only attack dominoes this turn
	if pl.value("stun") > 0:
		return false          # Stun: no dominoes this turn
	if _fidgets(hand[i]) or _restrained(hand[i]):
		return false
	var c = hand[i].data.condition
	if c != null and c.hand_size and relic_sum("ignore_hand") > 0:
		return true           # Eye Patch: "you must hold N dominoes" does not matter
	return c == null or c.met(self, i)


## Is there a legal spot on the board for these pips? Cached until the board or energy changes.
func _board_can(a: int, b: int, mark := "", mark_n := 0, type := "") -> bool:
	var key := "%d,%d,%s,%d,%s" % [a, b, mark, mark_n, type]
	if _cache.has(key):
		return _cache[key]
	var result := false
	for r in 4:
		var dm := dims(r)
		for x in range(0, N - int(dm.x) + 1):
			for y in range(0, N - int(dm.y) + 1):
				if check({"x": x, "y": y, "rot": r, "a": a, "b": b, "mark": mark, "mark_n": mark_n, "type": type}).ok:
					result = true
					break
			if result:
				break
		if result:
			break
	_cache[key] = result
	return result


## Can the hand domino at index i be played at all right now?
func can_play(i: int) -> bool:
	return queue_block(hand[i]) == "" and cond_ok(i) and _board_can(hand[i].a, hand[i].b, hand[i].mark, hand[i].mark_n, hand[i].type())


## Is there a legal spot where the hand domino at index i costs no energy? (Only meaningful when can_play(i).)
func can_play_free(i: int) -> bool:
	var d = hand[i]
	var key := "free,%d,%d,%s,%d,%s" % [d.a, d.b, d.mark, d.mark_n, d.type()]
	if not _cache.has(key):
		_cache[key] = _free_spot(d)
	return _cache[key]


func _free_spot(d) -> bool:
	for r in 4:
		var dm := dims(r)
		for x in range(0, N - int(dm.x) + 1):
			for y in range(0, N - int(dm.y) + 1):
				var ck := check({"x": x, "y": y, "rot": r, "a": d.a, "b": d.b, "mark": d.mark, "mark_n": d.mark_n, "type": d.type()})
				if ck.ok and ck.cost == 0:
					return true
	return false


## Can the player play a domino or end the turn now? Yes while the game waits for you, and also while earlier plays are only
## resolving (the new play joins the queue). Not once End turn has been pressed, or on the computer's turn.
func can_queue() -> bool:
	return not ended and not end_turn_requested and (busy == 0 or busy == 2)


## Why this domino cannot be played while earlier plays are still resolving, or "" if it can. A play condition looks at the
## shield, the hand and so on, which the queue has not finished changing, so a domino with one waits. A skill also waits
## while a queued Berserk is about to make it unplayable.
func queue_block(d) -> String:
	if busy != 2:
		return ""
	if d.data.condition != null:
		return "Wait for your last domino"
	if d.type() != "attack":
		for job in play_queue:
			if job.d.data.has_effect("berserk"):
				return "Berserk: attacks only"
	return ""


func playable_any() -> bool:
	for i in hand.size():
		if can_play(i):
			return true
	return false


func place(m: Dictionary, who: String, d = null) -> void:
	uid += 1
	var cs := cells_of(m)
	var pips := [m.a, m.b]
	for k in 2:
		occ[cs[k]] = {"id": uid, "owner": who, "pip": pips[k]}
	var entry := {"x": m.x, "y": m.y, "rot": m.rot, "a": m.a, "b": m.b, "owner": who, "id": uid}
	if d != null and who == "p":
		entry["pk"] = [d.pip_kind(0), d.pip_kind(1)]         # orange / green pips stay coloured on the board
	if d != null and d.mark != "":
		entry["mark"] = d.mark                     # a marked domino keeps its mark on the board
		entry["mark_n"] = d.mark_n
	placed.append(entry)
	_cache.clear()


# ---- text for the UI ------------------------------------------------------

## One line of text per effect, with your current Power / Boost / Fury already added to damage.
func fx_lines(d) -> Array:
	var out := []
	for e in d.data.effects:
		out.append(e.shown_text(self, d))
	return out


## The same lines, each with the kind of effect (for its icon): [{k, text}].
func fx_entries(d) -> Array:
	var out := []
	for e in d.data.effects:
		out.append({"k": e.icon(), "text": e.shown_text(self, d)})
	return out


## Icon + number chips shown under a hand domino, from its short text (desc_text.gd): [{k, num, fx}].
## When it cannot be played the effects turn into one red X ("x") and marker icons such as "first" stay.
## Garbage is only an X.
func caps(i: int) -> Array:
	var d = hand[i]
	if d.data.is_garbage():
		return [{"k": "x", "num": ""}]
	var ok := cond_ok(i)
	var make := func(): return DescText.short_chips(self, d, ok)
	var plain: Array = with_enhance(0, make)
	var n := next_enhance()
	if n <= 0:
		return plain
	var out: Array = with_enhance(n, make)
	for k in out.size():
		if k >= plain.size() or out[k].num != plain[k].num:
			out[k]["up"] = true            # a number Enhance raised: drawn highlighted
	return out


## The Enhance the next domino you play will get (0 while a play that has not started yet is going to take it).
func next_enhance() -> int:
	if play_queue.any(func(job): return not job.get("started", false)):
		return 0
	return pl.value("enhance")


## Call fn with every effect number raised by n (previews and card text), then put things back.
func with_enhance(n: int, fn: Callable):
	var effect_script = load("res://scripts/effects/effect.gd")
	var keep: int = effect_script.enhance
	effect_script.enhance = n
	var out = fn.call()
	effect_script.enhance = keep
	return out


func intent_text(it: Dictionary) -> String:
	match it.k:
		"atk":
			return "Attack %d" % DamageCmd.attack_value(self, foe, pl, it.v)
		"lifeatk":
			return "Attack %d (lose a life if unblocked)" % DamageCmd.attack_value(self, foe, pl, it.v)
		"blk":
			return "Block %d" % it.v
		"discH":
			return "Discard a domino from your hand"
		"mill":
			return "Discard your top stack domino, add Garbage"
	var more: String = {"draw": "Draw %d", "drawattack": "Draw %d attacks", "drawUntil": "Draw up to %d",
			"tutor": "Search its stack for %d", "lookPick": "Look at its top %d and draw", "gain": "Gain %d energy",
			"maxs": "Max shield +%d", "heal": "Heal %d"}.get(it.k, "")
	if more != "":
		return more % int(it.v)
	if it.k == "junk":
		return "Shuffle 3 Garbage into your stack"
	return _sentence(plan_text(it))


func _sentence(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


## What the intent card calls a plan: its domino's name (a plain enemy has no dominoes: what it does).
func intent_name(it: Dictionary) -> String:
	if it.has("name"):
		return str(it.name)
	return {"atk": "Attack", "lifeatk": "Life Attack", "blk": "Block", "discH": "Discard", "mill": "Mill",
			"junk": "Garbage"}.get(it.k, str(it.k).capitalize())


## The number beside an intent's icon ("" for one that has none).
func _intent_number(it: Dictionary) -> String:
	match it.k:
		"atk", "lifeatk":
			return str(DamageCmd.attack_value(self, foe, pl, it.v))
		"discH", "mill":
			return ""
		"junk":
			return "3"
	return str(int(it.v))


## What the hand domino at index i would do to the enemy's HP if you played it now:
## {attack, hp (HP the enemy would lose), absorbed (damage its shield would soak)}. Statuses that
## the domino gives itself first (Fury before a hit ...) are counted, relics are not.
## m: where it is waiting to be placed ({} if nowhere yet), so that the tiles under it count.
func preview_player_attack(i: int, m: Dictionary = {}) -> Dictionary:
	strike_played = i >= 0 and i < hand.size() and "strike" in hand[i].data.title.to_lower()
	var out := _preview_player_attack(i, m)
	strike_played = false
	return out


func _preview_player_attack(i: int, m: Dictionary) -> Dictionary:
	var out := {"attack": false, "hp": 0, "absorbed": 0}
	if i < 0 or i >= hand.size():
		return out
	var d = hand[i]
	if not d.data.has_attack() or not cond_ok(i):
		return out
	var sim := {"pl": pl.snapshot(), "foe": foe.snapshot()}
	var enhance := next_enhance()
	if not m.is_empty():
		var bonus := tile_bonus(m)
		var status_effect = load("res://scripts/effects/effect_status.gd")
		if bonus.boost > 0:
			status_effect.give_to_copies(sim, "boost", bonus.boost)
		for c in cells_of(m):
			if specials.get(c, "") in ["fury", "impair"]:
				status_effect.give_to_copies(sim, "fury" if specials[c] == "fury" else "impS", special_n(c, specials[c]))
		enhance += bonus.enhance
	with_enhance(enhance, func():
		for e in d.data.effects:
			e.preview_linked(self, d, sim))
	out.attack = true
	out.hp = foe.hp - sim.foe.hp
	out.absorbed = foe.shield - sim.foe.shield
	return out


## The enemy's planned actions with what each one would do to you if the turn ended now (your
## current shield soaks first, one attack after another, and its Fury / Impair ticks down after each):
## {entries: [{k, text}], loss (total HP you would lose), attacks (how many attacks), absorbed}.
## With with_loss false the texts only say how hard each attack is (the "show damage taken" option).
func preview_intents(with_loss: bool = true) -> Dictionary:
	var sim_pl = pl.snapshot()
	var sim_foe = foe.snapshot()
	var out := {"entries": [], "loss": 0, "attacks": 0, "absorbed": 0}
	for it in foe.intent:
		var text := intent_text(it)
		var num := _intent_number(it)
		var blocked := false
		if it.k == "atk" or it.k == "lifeatk":
			var dmg: int = DamageCmd.attack_value(self, sim_foe, sim_pl, it.v)
			var r: Dictionary = DamageCmd.deal(self, sim_foe, sim_pl, dmg, true, "attack")     # ("attack": Invincibility counts)
			DamageCmd.finish_attack(self, sim_foe, true)
			out.attacks += 1
			out.loss += r.taken
			out.absorbed += r.absorbed
			num = str(dmg)
			blocked = with_loss and dmg > 0 and r.taken == 0
			text = "Attack %d" % dmg
			if not with_loss:
				if it.k == "lifeatk":
					text += " (lose a life if unblocked)"
			elif r.taken > 0:
				text += ": -%d HP" % r.taken
				if it.k == "lifeatk":
					text += " and a life"
			elif dmg > 0:
				text += ": blocked"
			else:
				text += ": no damage"
		elif StatusEffect.knows(it.k):
			# (a status changes the numbers of the attacks planned after it)
			var fx = EffectFactory.make({"k": it.k})
			var row: Dictionary = StatusEffect.KINDS[fx.kind]
			PowerCmd.apply(null, sim_pl if row.get("enemy", false) else sim_foe, row.status, row.sign * int(it.v), true)
		var parts := [{"k": it.k, "num": num, "blocked": blocked}]
		for part in it.get("extra", []):
			parts.append({"k": part.k, "num": _intent_number(part), "blocked": false})
			text += ", " + intent_text(part)
			if StatusEffect.knows(part.k):
				var row2: Dictionary = StatusEffect.KINDS[part.k]
				PowerCmd.apply(null, sim_pl if row2.get("enemy", false) else sim_foe, row2.status, row2.sign * int(part.v), true)
		if it.has("name"):
			text = "%s: %s" % [it.name, text]
		out.entries.append({"k": it.k, "name": intent_name(it), "text": text, "parts": parts})
	return out


# ---- combat ---------------------------------------------------------------

## "" while you are alive. At 0 HP or 0 lives artifacts get one chance to save you (the on_death hook:
## the Jade Pendant gives lives and heals you); if they do not, this says why the run is over.
func _death_reason() -> String:
	if pl.hp > 0 and lives > 0:
		return ""
	dispatch("on_death")
	if pl.hp > 0 and lives > 0:
		ui.refresh()
		return ""
	return "You were defeated" if pl.hp <= 0 else "You ran out of lives"


## An artifact that breaks (a row with "breaks": true) leaves your inventory for good.
func break_relic(r) -> void:
	relics.erase(r)
	stored_relics.erase(r)
	history.add("relic_broken", {"relic": r.id})
	ui.toast("%s crumbles to dust" % r.title)


func lose_life() -> void:
	lives -= 1
	stats.lost += 1
	ui.flash()
	ui.float_text("p", "Lost a life")
	say("p", "Player loses a life (%d left)." % lives)


## The enemy plans 1 or 2 dominoes per turn and shows each one as its intent.
## Attacks and blocks are common; the other intents are uncommon.
func new_intent() -> void:
	# planned from the seed, the battle and the turn only: restarting gives the same plans
	var r_in := RandomNumberGenerator.new()
	r_in.seed = hash("intent:%d:%d:%d" % [seed_value, battle_no, history.turn])
	if foe.has_pool():
		foe.intent = foe.plan(r_in, self)
		return
	var n := 1 if r_in.randf() < 0.5 else 2
	var lv := battle_no - 1
	var out := []
	for i in n:
		var r := r_in.randf()
		if r < 0.62:
			out.append({"k": "atk", "v": 4 + lv + r_in.randi() % (8 + lv)})
		elif r < 0.75:
			out.append({"k": "blk", "v": 4 + lv + r_in.randi() % 5})
		elif r < 0.82:
			out.append({"k": "lifeatk", "v": 5 + lv + r_in.randi() % (6 + lv)})
		elif r < 0.88:
			out.append({"k": "discH"})
		elif r < 0.94:
			out.append({"k": "mill"})
		else:
			out.append({"k": "junk"})
	foe.intent = out


## The computer plays one domino built to match the board. Returns true on success.
func cpu_play() -> bool:
	var rare := rng.randf() < 0.12      # rarely plays a domino that touches no other domino
	var own := false
	for p in placed:
		if p.owner == "c":
			own = true
			break
	for _attempt in 500:
		var m := {"x": rng.randi() % N, "y": rng.randi() % N, "rot": rng.randi() % 4, "a": 0, "b": 0}
		clamp_m(m)
		var cs := cells_of(m)
		var req := [-1, -1]
		var touch := false
		var bad := false
		var stem := false
		for k in 2:
			for d in DIRS:
				var nb: Vector2 = cs[k] + d
				if chars.has(nb):
					if chars[nb] == "c":
						stem = true
					continue
				if occ.has(nb):
					var o: Dictionary = occ[nb]
					touch = true
					if o.owner == "c":
						stem = true
					if o.pip == PipSpec.DEAD:
						bad = true
					elif o.pip != PipSpec.WILD:      # a ? takes whatever goes next to it
						if req[k] != -1 and req[k] != o.pip:
							bad = true
						req[k] = o.pip
		if bad or not stem:
			continue
		if own and not rare and not touch:
			continue
		if rare and touch:
			continue
		m.a = req[0] if req[0] != -1 else rng.randi() % 7
		m.b = req[1] if req[1] != -1 else rng.randi() % 7
		if not check(m, true, "c").ok:
			continue
		place(m, "c")
		stats.cpu += 1
		ui.swing("c")
		return true
	return false


## The cheapest place on the board for an enemy domino with these pips: {m, cost}, or {} if it fits nowhere. Among equally
## cheap places the one touching the most dominoes wins, then the first found.
func foe_spot(pips: Array) -> Dictionary:
	var near := {}
	for cell in occ.keys() + chars.keys().filter(func(c): return chars[c] == "c"):
		for d in DIRS:
			near[cell + d] = true
	var cells := near.keys()
	cells.sort()            # the same board gives the same spot, however it was built up (a load, a rewind, the hint)
	var best := {}
	for cell in cells:
		for rot in 4:
			# either half may be the one next to the cell
			for back in 2:
				var m := {"x": int(cell.x), "y": int(cell.y), "rot": rot, "a": pips[0], "b": pips[1]}
				if back == 1:
					var other: Vector2 = cells_of(m)[0] * 2 - cells_of(m)[1]
					m.x = int(other.x)
					m.y = int(other.y)
				var fitted := m.duplicate()
				clamp_m(fitted)
				if fitted.x != m.x or fitted.y != m.y:
					continue
				var ck := check(m, true, "c")
				if not ck.ok:
					continue
				var touches: int = ck.touches.size()
				if best.is_empty() or ck.cost < best.cost or (ck.cost == best.cost and touches > best.touches):
					best = {"m": m, "cost": ck.cost, "touches": touches}
	return best


## The energy the enemy needs for these dominoes, placed one after another. The board is left as it was. A domino that
## fits nowhere costs all its pips.
func foe_cost(list: Array) -> int:
	var total := 0
	var added := []
	for pips in list:
		var spot := foe_spot(pips)
		if spot.is_empty():
			total += PipSpec.value(pips[0]) + PipSpec.value(pips[1])
			continue
		total += spot.cost
		var cs := cells_of(spot.m)
		for k in 2:
			occ[cs[k]] = {"id": -1 - added.size(), "owner": "c", "pip": [spot.m.a, spot.m.b][k]}
			added.append(cs[k])
	for cell in added:
		occ.erase(cell)
	return total


## Put the enemy's domino on the board (nothing is placed if there is no room; its effect still happens).
func foe_place(pips: Array) -> void:
	var spot := foe_spot(pips)
	if spot.is_empty():
		return
	place(spot.m, "c")
	stats.cpu += 1
	ui.swing("c")


# ---- playing a domino -----------------------------------------------------

## Plays the pending domino m (m.i is its index in hand): place it, pay the energy and put it in the play queue. Dominoes
## resolve one at a time (_drain_queue), so while one is animating the player can play more: they wait in play_queue, already
## on the board and paid for, and their effects and animation start when the ones before them are done. The first call
## returns when the whole queue is done; a call made while the queue is running just adds to it and returns at once.
func play_domino(m: Dictionary) -> void:
	if not can_queue():
		return
	var ck := check_p(m)
	if not ck.ok:
		ui.toast(ck.why, "warn")
		return
	var played_d = hand[m.i]
	place(m, "p", played_d)
	energy -= ck.cost
	stats.played += 1
	stats.spent += ck.cost
	stats.pips += PipSpec.value(m.a) + PipSpec.value(m.b)
	if m.a == m.b and m.a >= 0:
		stats.doubles += 1
	if ck.cost == 0:
		stats.free += 1
	stats.max_cost = maxi(stats.max_cost, ck.cost)
	played_this_turn = true
	ui.swing("p")
	ui.camera_event("play")
	# the played domino stays on the board: it does not go to the discard pile
	var d = hand[m.i]
	hand.remove_at(m.i)
	d.made_free = false
	_play_marks(d, ck)
	d.played_first = history.count("domino_played", {"turn": history.turn}) == 0       # the first domino of the turn?
	say("p", "Player plays %s (%s|%s) for %d energy (%d left)." % [d.display_name(), PipSpec.symbol(m.a), PipSpec.symbol(m.b), ck.cost, energy])
	_note_use(d)
	var bonus := tile_bonus(m)      # (before the effect tiles under it are used up)
	_trigger_specials(m)
	var played := history.add("domino_played", {"a": m.a, "b": m.b, "cost": ck.cost,
			"attack": d.data.has_attack(), "title": d.data.title})
	var ctx := played.duplicate()
	ctx["domino"] = d
	ctx["tile_bonus"] = bonus       # given when this domino resolves, so a domino still ahead of it in the queue cannot take it
	busy = 2
	_cache.clear()
	play_queue.append({"d": d, "ctx": ctx})
	ui.note_play()
	ui.refresh()
	if _draining:
		return
	await _drain_queue()


## The library notes how long the domino waited in your hand. (The hint solver overrides this: thinking is not playing.)
func _note_use(d) -> void:
	Library.use(d.data.title, history.turn - d.hand_turn)


## What the marks do when a domino is played: Burned costs HP (its own number and its burned neighbours'), and an unmarked
## domino catches the burn of its neighbours; electrified neighbours drain energy afterwards (never below 0).
func _play_marks(d, ck: Dictionary) -> void:
	var burn_total: int = ck.get("burn_in", 0) + (d.mark_n if d.mark == "burned" else 0)
	if d.mark == "" and ck.get("burn_in", 0) > 0:
		mark_placed(uid, "burned", ck.burn_in)       # (uid: the domino just placed)
	if burn_total > 0:
		say("p", "Burned: Player pays %d HP to play %s." % [burn_total, d.display_name()])
		DamageCmd.deal(self, pl, pl, burn_total, false, "burned")
	var tax: int = ck.get("elec_in", 0)
	if tax > 0:
		say("p", "Electrified: Player loses %d energy for playing next to it." % tax)
		lose_energy(tax)


## Resolve the queued plays one after another, then do what the last of them leaves to do (see _after_plays).
func _drain_queue() -> void:
	_draining = true
	var dead := ""
	while play_queue.size() > 0 and not ended:
		await _resolve_play(play_queue[0])
		_pop_play()
		dead = _death_reason()
		if dead != "" or foe.hp <= 0:
			break
	_draining = false
	await _after_plays(dead)


## One queued play: the domino lands, its play hooks run, then its effects with its animation (ui.choreograph, see run_fx).
func _resolve_play(job: Dictionary) -> void:
	var d = job.d
	var ctx: Dictionary = job.ctx
	await ui.pause(0.25)
	var bonus: Dictionary = ctx.get("tile_bonus", {})
	var status_effect = load("res://scripts/effects/effect_status.gd")
	for kind in ["boost", "fortitude", "enhance"]:
		if bonus.get(kind, 0) > 0:
			status_effect.give(self, kind, bonus[kind])
	dispatch("on_domino_played", ctx)
	job["started"] = true          # it has taken its Enhance: previews no longer count on it
	var effect_script = load("res://scripts/effects/effect.gd")       # (load, not preload: effect.gd uses cmd scripts that use Game)
	effect_script.enhance = int(ctx.get("enhance", 0))     # Enhance: every number of this domino is higher
	contact_attack = d.data.contact
	strike_played = "strike" in d.data.title.to_lower()
	var echoes: bool = pl.value("echo") > 0                # Echo: this domino is played twice (it is used up before the effects run)
	if echoes:
		pl.add("echo", -1)
		say("p", "Echo: %s is played twice." % d.data.title)
	await run_fx(d)
	if echoes and foe.hp > 0 and _death_reason() == "":
		await run_fx(d)
	effect_script.enhance = 0
	contact_attack = true
	strike_played = false
	if bonus.get("fortitude", 0) > 0:        # the Fortitude of a green tile is for this skill only
		pl.add("fortitude", -bonus.fortitude)


func _pop_play() -> void:
	if play_queue.size() > 0:
		play_queue.pop_front()


## Forget the plays that are still waiting (the run ended or the battle was won).
func _drop_plays() -> void:
	play_queue.clear()
	end_turn_requested = false


## The queue is empty (or somebody died or won): end the run, win the battle, or end the turn if the player asked for that.
func _after_plays(dead: String) -> void:
	busy = 0
	ui.note_play()
	if ended:
		_drop_plays()
		return
	if dead != "":
		_drop_plays()
		finish(dead)
		return
	if foe.hp <= 0:
		_drop_plays()
		await battle_won()
		return
	if end_turn_after_play or end_turn_requested:       # the domino said "ends your turn", or the player pressed End turn
		end_turn_after_play = false
		end_turn_requested = false
		ui.refresh()
		await end_turn()
		return
	ui.refresh()


## Play a domino: the ui plays its action sequence (scripts/anim/actions.gd) and the cursor runs the effects at the steps
## that ask for it. Without a real ui (tests) every effect just runs, one after another. The effects themselves live in
## scripts/effects/.
func run_fx(d) -> void:
	play_vars = {"last": 0}
	if d.data.has_attack():
		pl.fury_spent = pl.value("fury")
	if not d.data.effects.is_empty():
		var first = d.data.effects[0]
		await first.choose_first(self, d)
	await ui.choreograph(d, FxCursor.new(self, d))
	if d.data.has_attack():
		DamageCmd.finish_attack(self, pl)     # Fury / Impair tick down, Boost is used up (Power stays until the battle ends)
		pl.fury_spent = null
	_cache.clear()


## The cursor calls this after each effect.
func fx_step_done() -> void:
	_cache.clear()
	ui.refresh()


# ---- turn flow ------------------------------------------------------------

func end_turn() -> void:
	if ended:
		return
	if busy == 2:
		end_turn_requested = true       # plays are still resolving: the turn ends when the last of them is done
		ui.refresh()
		return
	if busy != 0:
		return
	busy = 1
	_discard_ephemeral()
	var was_stunned: bool = pl.value("stun") > 0
	emit("turn_ended", "on_turn_end", {"hand_empty": hand.is_empty()})
	var burnt := _death_reason()                  # Poison can finish you (or the enemy) as the turn ends
	if burnt != "":
		finish(burnt)
		return
	if foe.hp <= 0:
		await battle_won()
		return
	say("p", "Player ends the turn with %d energy unused." % energy)
	stats.wasted += energy
	energy = 0
	_cache.clear()
	ui.refresh()
	if not played_this_turn and not was_stunned:
		# skipped the turn: lose a life
		ui.flash()
		lives -= 1
		stats.lost += 1
		say("p", "Player played no domino and loses a life (%d left)." % lives)
		ui.refresh()
		await ui.pause(1.1)
		var skipped_dead := _death_reason()
		if skipped_dead != "":
			finish(skipped_dead)
			return
	foe.shield = 0
	var foe_stunned: bool = foe.value("stun") > 0
	if foe_stunned:
		ui.float_text("c", "Stunned")
		say("c", "%s is stunned and skips its action." % foe.title)
		await ui.pause(0.6)
	var foe_played := 0
	foe.played_last = []
	for it in foe.intent.duplicate():
		if foe_stunned:
			break
		await ui.pause(0.5)
		if it.has("uid"):
			if not foe.in_hand(int(it.uid)):
				say("c", "%s has lost its %s and does nothing." % [foe.title, it.name])
				continue
			foe.discard_uid(int(it.uid))          # played: it goes to the discard pile
			foe.played_last.append(str(it.name))
		foe_played += 1
		_count_enemy_move(it)
		if it.has("pips"):
			foe_place(it.pips)
		else:
			cpu_play()
		await ui.foe_act(it, _run_enemy_effect.bind(it))
		_cache.clear()
		ui.refresh()
		var down := _death_reason()
		if down != "":
			finish(down)
			return
	for st in foe.statuses.values():              # the enemy's Enfeeble, Vulnerable and Stun wear off once it has acted
		if st.has_method("foe_turn_end"):
			st.foe_turn_end()
	if foe.player_lives and foe_played == 0 and not foe_stunned:
		foe.lives -= 1          # the same rule as yours: a turn without a domino costs a life
		ui.float_text("c", "Lost a life")
		say("c", "%s played no domino and loses a life (%d left)." % [foe.title, foe.lives])
		if foe.lives <= 0:
			foe.hp = 0
	if foe.player_lives and foe.hp <= 0:
		await battle_won()
		return
	await _next_turn()


## The enemy is done: your next turn starts. (The hint solver stops here, see solver/sim_game.gd.)
func _next_turn() -> void:
	await ui.pause(0.45)
	if turn_hook != null:
		await turn_hook.turn_over(self)
	_new_turn_state()
	ui.refresh()
	await _maybe_spawn_special()
	var drawn := 0
	for i in draws_per_turn():
		if draw_one():
			drawn += 1
			announce_new_card()
		ui.refresh()
		await ui.pause(0.38)
	say("p", "Player draws %d domino%s." % [drawn, "" if drawn == 1 else "es"])
	ui.fresh(-1)
	busy = 0
	snapshot_turn()
	ui.note_play()
	ui.refresh()
	await stuck_check()


## What the enemy really did to you apart from damage, added up in stats: the AI of the hint and the simulator judges a turn
## by it, so that stopping a block or a trick (Sabotage, Stun) is worth something to it.
func _count_enemy_move(it: Dictionary) -> void:
	var key: String = {"blk": "foe_blk", "discH": "foe_disc", "mill": "foe_mill", "junk": "foe_junk"}.get(str(it.k), "")
	if key != "":
		stats[key] = int(stats.get(key, 0)) + (int(it.v) if key == "foe_blk" else 1)


## One planned enemy action. A normal function (no waiting) on purpose, see announce_new_card.
## An enemy's domino as a real one, to read its effects. It takes no domino number from yours.
func foe_domino(dname: String, level: int):
	var keep := uid
	var d = make_domino(Dominoes.index_of(dname))
	uid = keep
	d.set_level(level)
	return d


## One enemy intent, done with the same effects your dominoes use, with the enemy as the user. A domino with more than
## one effect carries the others in "extra".
func _run_enemy_effect(it: Dictionary) -> void:
	for part in [it] + it.get("extra", []):
		# the effect of its real domino, with everything that effect was set up with
		var e = foe_domino(str(it.name), int(it.lv)).data.effects[int(part.e)] if part.has("e") \
				else EffectFactory.make({"k": Enemies.effect_kind(part.k)})
		e.act(self, foe, pl, int(part.get("v", 0)))
		if e.is_attack():
			DamageCmd.finish_attack(self, foe)


## Start-of-turn bookkeeping, in a normal function for the same reason.
func _new_turn_state() -> void:
	stats.turn += 1
	history.next_turn()
	_tick_marks()
	bat.extra_draw = 0
	_roll_volatile_pips()
	energy = energy_cap()
	played_this_turn = false
	_weapon_turn()
	_weapon_top()
	emit("turn_started", "on_turn_start")        # before the excess shield is cut, so relics can look at it
	if pl.shield > pl.max_shield:
		pl.shield = pl.max_shield
		ui.float_text("p", "Excess shield lost")
	new_intent()
	_cache.clear()
	say("", "Turn %d begins. Player has %d energy." % [history.turn, energy])
	_say_plan()
	ui.camera_event("turn")


## At the start of a battle or a turn, if nothing in hand can be played you lose a life and the turn passes.
func stuck_check() -> void:
	if ended or busy != 0 or not in_battle or playable_any():
		return
	busy = 1
	ui.toast("No playable dominoes: you lose a life", "alert")
	ui.refresh()
	await ui.pause(1.3)
	busy = 0
	await end_turn()


## Heal fully, clear every status, offer 3 dominoes (take one or skip), then start the next battle.
## The work after the wait is kept in normal (non-coroutine) helpers on purpose: a longer version of
## this function hit a Godot 4.1 to 4.4 compiler bug that corrupted battle_no after the await.
## Debug (Settings): win the battle right now.
func debug_end_battle() -> void:
	if ended or busy != 0 or not in_battle or foe.hp <= 0:
		return
	say("", "Debug: the battle is ended.")
	foe.hp = 0
	await battle_won()


## Debug (Settings): put a domino of this kind, at this level, into the hand. It is a created domino, so it is gone after
## the battle and never joins your collection.
## Debug (Settings): mark every unmarked domino in the hand.
func debug_mark_hand(kind: String, n: int) -> void:
	for d in hand:
		mark_domino(d, kind, n)


func debug_add_to_hand(type_id: int, level: int = 1) -> void:
	if ended or busy != 0 or not in_battle or type_id < 0 or type_id >= data.size():
		return
	var d = make_domino(type_id)
	d.set_level(level)
	d.origin = "created"
	d.roll_all(rng)
	if add_to_hand(d, "top"):
		say("", "Debug: %s (level %d) was added to your hand." % [d.data.title, d.level()])
	ui.refresh()


var death_pause := 1.0     # the wait before the victory screen: shorter when the death animation played

## Play the enemy's death and set how long the victory screen waits after it. (A helper of its own, see battle_won.)
func _foe_death() -> void:
	death_pause = 1.0
	if await ui.foe_died(foe.death_type()):
		death_pause = 0.4


func battle_won() -> void:
	_drop_plays()
	busy = 3
	say("p", "Victory! %s is defeated." % foe.title)
	_note_enemy("killed")
	if turn_hook != null:
		await turn_hook.turn_over(self)
	await _foe_death()       # its death plays first (a shader, see scripts/anim/death_fx.gd)
	_strip_temporary_dominoes()
	ui.refresh()
	await ui.pause(death_pause)      # a moment for the last animations before the victory screen
	if sandbox:
		finish("The sandbox fight is won.")
		return
	var opts := _begin_reward()
	leave_battle()           # the victory, reward, shop and between-battle screens are not part of the battle
	ui.refresh()
	await ui.victory(self, victory_summary)
	await _reward_step(opts)
	await ui.intermission(self)
	await travel()
	await stuck_check()


## Your record against the enemy, for the Library.
func _note_enemy(what: String) -> void:
	if foe.id != "":
		Library.enemy_result(foe.id, what)
		Library.flush()


## Dominoes made by equipment or by other dominoes belong to what made them: they never stay in your collection.
func _strip_temporary_dominoes() -> void:
	collection = collection.filter(func(d): return d.origin == "collection")


## Counters that count up (and reset every turn) start from 0 again when a turn is restarted.
func _reset_counters() -> void:
	for r in relics:
		r.reset_up_counter()


## The reward of a victory is a REWARD window (see rewards.gd): a slot with the new dominoes (pick 1 of them, or skip)
## and, with RELIC_CHANCE, a slot with an artifact. You take one. With only the dominoes the window is not shown: you
## just pick a domino.
func _reward_step(opts: Array) -> void:
	await Rewards.offer(self, "Victory!", "Choose your reward.", victory_slots(opts))


## The slots of a victory. opts: the dominoes already rolled for it (see _begin_reward).
func victory_slots(opts: Array) -> Array:
	var slots := [{"k": "domino", "n": 1, "of": opts.size(), "opts": opts, "title": "Victory!",
			"sub": "Choose a domino to add to your stack, or skip."}]
	if artifact_offered:
		slots.append({"k": "relic", "n": 1, "of": 1, "title": "Victory!", "sub": "Take this artifact. It is equipped if a slot is free, or skip.",
				"text": "Gain a random artifact. It is equipped if a slot is free."})
	return slots


func _begin_reward() -> Array:
	reseed("reward", battle_no)
	stats.battles += 1
	victory_summary = _victory_numbers()
	gems += victory_summary.gems
	dispatch("on_victory")
	pl = fresh_player()      # statuses and shield are cleared, HP is kept
	shop = []
	shop_note = ""
	ui.refresh()
	var opts := []
	var taken := []        # the choices are all different
	for i in 3 + relic_sum("rewards"):
		var d = new_domino(taken)
		taken.append(d.data.id)
		opts.append(d)
	reward_ids = taken.duplicate()      # a shop on the map does not sell these again (see Shop.generate)
	for d in opts:
		Library.offer("domino", d.data.title, "reward")
	reward_note = ""
	artifact_offered = rng.randf() < relic_chance and not Relics.roll(relic_ids(), 1, rng, character).is_empty()
	return opts


## Take opts[c] into your collection (a copy), or nothing when c is -1 (skipped) or past the end. What was offered
## and not taken is noted in the Library. Used by the reward and boon windows (rewards.gd).
func take_domino(c: int, opts: Array) -> void:
	if c >= opts.size():
		c = -1
	for i in opts.size():
		if i != c:
			Library.skip("domino", opts[i].data.title, "reward")      # offered and not taken
	if c >= 0:
		var d = opts[c].copy()
		collection.append(d)
		reward_note = "New domino: %s %s" % [d.display_name(), d.pips_text()]
	else:
		reward_note = "You skipped the reward."


## Take several of the dominoes offered (picked: their indexes). The others are noted as offered and not taken.
func take_dominoes(picked: Array, opts: Array) -> void:
	for i in opts.size():
		if not picked.has(i):
			Library.skip("domino", opts[i].data.title, "reward")
	var names := []
	for i in picked:
		if i >= 0 and i < opts.size():
			var d = opts[i].copy()
			collection.append(d)
			names.append("%s %s" % [d.display_name(), d.pips_text()])
	reward_note = ("New dominoes: %s" % ", ".join(names)) if not names.is_empty() else "You took no dominoes."


## The map: you choose where to go next. A shop opens, and when you leave it you are back at the map; a battle starts and
## the map waits for the next victory. A map that is finished (you were on a node of its last column) is replaced by the
## next act's. first: this is the first battle of the run (battle 1 is already counted).
func travel(first: bool = false) -> void:
	var fighting := false
	while not fighting and not ended:           # (an event can end the run)
		if map.finished():
			map = RunMap.generate(seed_value, map.act + 1)
		var id: int = await ui.choose_node(self)
		fighting = await _visit(id, first)


## Go to the node you chose. True when it was a battle (it has started), false for a shop (you have been to it) or when you
## cannot go there (the map is shown again).
func _visit(id: int, first: bool) -> bool:
	if not map.go(id):
		return false
	if map.type_of(id) == RunMap.SHOP:
		reseed("shop", id)
		enter_shop()
		await ui.shop(self)
		leave_shop()
		shop = []
		return false
	if map.type_of(id) == RunMap.EVENT:
		reseed("eventrun", id)
		await _run_event(id)
		return false
	await _begin_battle(first)
	return true


## What a node of the map does (a battle is the default; it is the only node that is not a place you come back from).
func enter_shop() -> void:
	shop = generate_shop()
	shop_note = ""


## An event node: the screen shows the event and returns the option you took, the rewards of that option are carried out (their
## windows open over the event screen), and what happened is told in the dialogue box. An option may lead to a new choice (the
## options come back, changed); the screen closes when the event is over and you are back at the map.
func _run_event(id: int) -> void:
	var which: String = next_event if next_event != "" else Events.pick(self, id)
	next_event = ""
	event = Events.make(self, which, id)
	var first := true
	while not ended:
		var c: int = await ui.event(self, first)
		first = false
		if c < 0 or c >= event.options.size():
			break
		var res: Dictionary = await Events.claim(self, event.options[c])
		if ended:
			break
		if res.next.is_empty():
			if str(res.text) != "":
				await ui.event_say(self, str(res.text))
			break
		event.options = res.next
		event.say = str(res.text)
	await ui.event_end(self)
	event = {}


## Every battle opens through here. enemy: fight this one instead of picking one (the battle sandbox).
func _begin_battle(first: bool = false, enemy = null) -> void:
	if not first:
		battle_no += 1
	pl = fresh_player()      # again: you may have changed your artifacts since the reward
	foe = enemy if enemy != null else make_foe()
	start_battle()
	if ui.has_method("battle_intro"):       # the screen's opening: the battlers walk on, then the board appears
		busy = 1                             # nothing can be played until it is over
		await ui.battle_intro()
		busy = 0
	ui.refresh()


func finish(r: String) -> void:
	_drop_plays()
	if in_battle and not ended and foe.hp > 0:
		_note_enemy("killed_by")
	say("", r if sandbox else "The run ends: %s" % r)
	reason = r
	ended = true
	busy = 0
	stats.t1 = Time.get_ticks_msec()
	ui.autosave_point()      # a run that ends is saved too (at the start of the turn you lost in)
	ui.finished()
	if turn_hook != null:
		turn_hook.turn_over(self)
