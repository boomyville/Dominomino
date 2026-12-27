extends "res://scripts/combatant.gd"
## The enemy: a Combatant with a level, a name and the intents it has planned for its next turn.

const NAMES := ["Gruff Hare", "Bone Rabbit", "Iron Hare", "Void Rabbit", "Warlord Hare"]
## Lives by enemy level (a level that is not listed has 1). With more than one the enemy comes back at full HP each time
## it is brought to 0, and is only defeated on its last life.
const LIVES_BY_LEVEL := {}

## How each enemy dies (a type of scripts/anim/death_fx.gd: fade, red_wipe, dust, burn, implode, pixelate, glitch or soul).
## An enemy that is not listed fades out.
const DEATH := {"Gruff Hare": "fade", "Bone Rabbit": "dust", "Iron Hare": "burn", "Void Rabbit": "soul", "Warlord Hare": "red_wipe"}
const DEFAULT_DEATH := "fade"

const Enemies = preload("res://scripts/enemies.gd")
const Behaviours = preload("res://scripts/enemy_behaviours.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const PipSpec = preload("res://scripts/pip_spec.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")
## Every enemy's HP is multiplied by this (the starter dominoes are weak on purpose). 1.0 = the full numbers.
const HP_SCALE := 0.5
## Each fight an enemy of enemies.gd has up to this much more or less HP (start and max alike).
const HP_SPREAD := 0.1

var lv := 1
var title := ""
var intent := []     # [{k: "atk" | "blk" | "lifeatk" | "discH" | "mill" | "junk", v}] (a custom enemy's also have name and uid)

## A custom enemy (enemies.gd) plays from dominoes of its own: a stack it draws from, a hand and a discard pile. Each
## domino is {uid, name, k, lv}. A plain enemy has no id and no dominoes.
var id := ""
var stack := []
var hand := []
var discard := []
var gear := []
var next_uid := 1
var player_lives := false    # lives are lost one by one like yours, not extra HP bars
var played_last: Array = []  # names of the dominoes it played in its last turn
var opened := false     # (real dominoes) the opening hand has been drawn
var death := ""


func _init(level: int = 1, enemy_id: String = "") -> void:
	var def: Dictionary = Enemies.by_id(enemy_id)
	var hit_points := 70 + (level - 1) * 10 + (level - 1) * (level - 1) * 5      # (the plain Hare)
	super(roundi(hit_points * HP_SCALE))
	lv = level
	lives = int(LIVES_BY_LEVEL.get(level, 1))
	title = NAMES[level - 1] if level <= NAMES.size() else "Hare Lord %d" % level
	if not def.is_empty():
		id = enemy_id
		title = str(def.name)
		death = str(def.get("death", ""))
		gear = def.get("gear", []).duplicate(true)
		max_hp = int(def.max_hp)
		hp = int(def.hp)
		lives = int(def.lives)
		player_lives = bool(def.get("player_lives", false))


## This fight's HP: the defined numbers, up to HP_SPREAD more or less.
func vary(r: RandomNumberGenerator) -> void:
	var f := r.randf_range(1.0 - HP_SPREAD, 1.0 + HP_SPREAD)
	max_hp = maxi(1, roundi(max_hp * f))
	hp = clampi(roundi(hp * f), 1, max_hp)


func has_pool() -> bool:
	return id != ""


func death_type() -> String:
	if death != "":
		return death
	return str(DEATH.get(title, DEFAULT_DEATH))


## Fill the stack from the enemy's pool, shuffled with r.
func build_pool(r: RandomNumberGenerator) -> void:
	stack.clear()
	hand.clear()
	discard.clear()
	intent = []
	opened = false
	played_last = []
	for row in Enemies.by_id(id).pool:
		for i in int(row[2]):
			stack.append(make_domino(str(row[0]), int(row[1])))
	_shuffle(stack, r)
	for relic in _relics():
		if relic.hook == "battle":
			_gear_action(relic.act, relic.amount)
			if relic.also_act != "":
				_gear_action(relic.also_act, relic.also_amount)


func _relics() -> Array:
	return Enemies.by_id(id).get("relics", []).map(func(rid): return Relics.by_id(rid))


## What an artifact does for an enemy when the battle starts (shield and statuses so far).
func _gear_action(act: String, n: int) -> void:
	if act == "shield":
		shield += n
	elif StatusEffect.knows(act):
		var row: Dictionary = StatusEffect.KINDS[act]
		add(str(row.status), int(row.sign) * n)
	else:
		push_error("An enemy cannot use the artifact action '%s' yet" % act)


func make_domino(dname: String, level: int) -> Dictionary:
	var uid := next_uid
	next_uid += 1
	var k := str(Enemies.DOMINOES[dname].k) if Enemies.DOMINOES.has(dname) else ""
	return {"uid": uid, "name": dname, "k": k, "lv": level}


static func _shuffle(a: Array, r: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## The number of an enemy domino now: its level, the gear and how far into the run the fight is.
func number_of(d: Dictionary) -> int:
	var v := Enemies.value_of(str(d.name), int(d.lv))
	match str(d.k):
		"atk", "lifeatk":
			v += lv - 1
			for g in gear:
				v += int(g.get("atk", 0))
		"blk":
			v += (lv - 1) / 2
			for g in gear:
				v += int(g.get("blk", 0))
	return v


## A new turn: draw up to the size of the hand (the discard pile is shuffled back in when the stack runs out), then plan to
## play the first dominoes of the hand. No choices: the same hand always makes the same plan.
func plan(r: RandomNumberGenerator, game = null) -> Array:
	var def: Dictionary = Enemies.by_id(id)
	if def.has("energy"):
		return _plan_real(r, game, def)
	if not opened:
		opened = true
		_draw(r, int(def.opening), int(def.hand))
	_draw(r, int(def.draw), int(def.hand))
	var out := []
	for d in hand.slice(0, int(def.plays)):
		out.append({"k": d.k, "v": number_of(d), "name": d.name, "uid": d.uid})
	return out


## Take up to n dominoes from the stack (the discard pile is shuffled back in when it runs out).
func _draw(r: RandomNumberGenerator, n: int, max_hand: int) -> void:
	for i in n:
		if hand.size() >= max_hand:
			return
		if stack.is_empty():
			if discard.is_empty():
				return
			stack = discard
			discard = []
			_shuffle(stack, r)
		hand.append(stack.pop_back())


## A turn with real dominoes (see enemies.gd).
func _plan_real(r: RandomNumberGenerator, game, def: Dictionary) -> Array:
	# last turn's unplayed ephemeral dominoes go; temporary ones are gone for good
	for d in hand.duplicate():
		var kind = Dominoes.index_of(str(d.name))
		var probe = game.make_domino(kind)
		probe.set_level(int(d.lv))
		if probe.data.ephemeral:
			discard_uid(int(d.uid))
	if not opened:
		opened = true
		_draw(r, int(def.opening), int(def.hand))
	for relic in _relics():
		for add_row in relic.adds:
			if add_row.get("unless_played", false) and played_last.has(str(add_row.t)):
				continue
			if add_row.when == "turn" and not stack.any(func(d): return d.get("temp", false)):
				var extra := make_domino(str(add_row.t), relic.level)
				extra["temp"] = true
				stack.append(extra)
	_draw(r, int(def.draw), int(def.hand))

	var options := []
	for i in hand.size():
		var d: Dictionary = hand[i]
		var real = game.make_domino(Dominoes.index_of(str(d.name)))
		real.set_level(int(d.lv))
		var parts := []
		for e in real.data.effects:
			var v: int = e.value(e.size_for(real))
			if v > 0:
				parts.append({"k": Enemies.intent_kind(e.kind), "v": v})
		if parts.is_empty():
			continue
		var attack: bool = real.data.has_attack()
		var defensive: bool = not attack and parts.any(func(p): return p.k == "blk")
		var kind := "defence" if defensive else ("attack" if attack else "buff")
		var debuff: bool = parts.any(func(p): return p.k in ["discH", "mill", "junk"] \
				or (StatusEffect.knows(p.k) and StatusEffect.KINDS[p.k].get("enemy", false)))
		var group: int = Behaviours.rank(def, self, {"kind": kind, "debuff": debuff,
				"top": real.data.top or d.get("temp", false), "ephemeral": real.data.ephemeral})
		options.append({"d": d, "parts": parts, "attack": attack, "pips": [real.a, real.b],
				"order": 0 if defensive else (2 if attack else 1), "rank": group * 100000 + r.randi_range(0, 999) * 100 + i})
	options.sort_custom(func(x, y): return x.rank < y.rank)

	var chosen := []
	var used := {}
	var attacks := 0
	for o in options:
		if chosen.size() >= int(def.plays):
			break
		if value("fidgety") > 0 and used.has(o.d.name):
			continue
		if o.attack and value("restraint") > 0 and attacks >= value("restraint"):
			continue
		var trial := chosen + [o]
		trial.sort_custom(func(x, y): return x.order * 1000 + x.rank < y.order * 1000 + y.rank)
		if game.foe_cost(trial.map(func(t): return t.pips)) > int(def.energy):
			continue
		chosen = trial
		used[o.d.name] = true
		attacks += 1 if o.attack else 0

	var out := []
	for o in chosen:
		var it: Dictionary = o.parts[0].duplicate()
		it["name"] = o.d.name
		it["uid"] = o.d.uid
		it["pips"] = o.pips
		if o.parts.size() > 1:
			it["extra"] = o.parts.slice(1)
		out.append(it)
	return out


func in_hand(uid: int) -> bool:
	for d in hand:
		if int(d.uid) == uid:
			return true
	return false


## A domino of the hand goes to the discard pile (played, or taken from it): the plan for it is dropped. Returns it.
func discard_uid(uid: int) -> Dictionary:
	for i in hand.size():
		if int(hand[i].uid) == uid:
			var d: Dictionary = hand.pop_at(i)
			if not d.get("temp", false):
				discard.append(d)
			for j in range(intent.size() - 1, -1, -1):
				if int(intent[j].get("uid", -1)) == uid:
					intent.remove_at(j)
			return d
	return {}


func get_state() -> Dictionary:
	var st := super()
	st["lv"] = lv
	st["title"] = title
	st["intent"] = intent.duplicate(true)
	st["enemy"] = id
	st["stack"] = stack.duplicate(true)
	st["hand"] = hand.duplicate(true)
	st["discard"] = discard.duplicate(true)
	st["gear"] = gear.duplicate(true)
	st["next_uid"] = next_uid
	st["opened"] = opened
	st["played_last"] = played_last.duplicate()
	st["player_lives"] = player_lives
	st["death"] = death
	return st


func set_state(s: Dictionary) -> void:
	super(s)
	lv = int(s.get("lv", lv))
	title = str(s.get("title", title))
	intent = s.get("intent", []).duplicate(true)
	id = str(s.get("enemy", ""))
	stack = s.get("stack", []).duplicate(true)
	hand = s.get("hand", []).duplicate(true)
	discard = s.get("discard", []).duplicate(true)
	gear = s.get("gear", []).duplicate(true)
	next_uid = int(s.get("next_uid", 1))
	opened = bool(s.get("opened", false))
	played_last = s.get("played_last", []).duplicate()
	player_lives = bool(s.get("player_lives", false))
	death = str(s.get("death", ""))
