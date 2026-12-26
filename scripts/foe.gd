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
const Dominoes = preload("res://scripts/dominoes.gd")
const PipSpec = preload("res://scripts/pip_spec.gd")
## Every enemy's HP is multiplied by this (the starter dominoes are weak on purpose). 1.0 = the full numbers.
const HP_SCALE := 0.5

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
var opened := false     # (real dominoes) the opening hand has been drawn
var death := ""


func _init(level: int = 1, enemy_id: String = "") -> void:
	var def: Dictionary = Enemies.by_id(enemy_id)
	var hit_points := 70 + (level - 1) * 10 + (level - 1) * (level - 1) * 5
	if not def.is_empty():
		hit_points = int(def.hp) + (level - 1) * 6
	super(roundi(hit_points * HP_SCALE))
	lv = level
	lives = int(LIVES_BY_LEVEL.get(level, 1))
	title = NAMES[level - 1] if level <= NAMES.size() else "Hare Lord %d" % level
	if not def.is_empty():
		id = enemy_id
		title = str(def.name)
		death = str(def.get("death", ""))
		gear = def.get("gear", []).duplicate(true)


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
	for row in Enemies.by_id(id).pool:
		for i in int(row[2]):
			stack.append(make_domino(str(row[0]), int(row[1])))
	_shuffle(stack, r)
	for g in gear:
		shield += int(g.get("shield", 0))
		if g.has("status"):
			add(str(g.status), 1)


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
	while hand.size() < int(def.hand):
		if stack.is_empty():
			if discard.is_empty():
				break
			stack = discard
			discard = []
			_shuffle(stack, r)
		hand.append(stack.pop_back())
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
	for g in gear:
		if g.has("top") and not stack.any(func(d): return d.get("temp", false)):
			var extra := make_domino(str(g.top.t), int(g.top.lv))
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
		var defensive: bool = not real.data.has_attack() and parts.any(func(p): return p.k == "blk")
		options.append({"d": d, "parts": parts, "cost": PipSpec.value(real.a) + PipSpec.value(real.b),
				"rank": (0 if defensive else (1 if real.data.ephemeral else 2)) * 100 + i})
	options.sort_custom(func(x, y): return x.rank < y.rank)

	var out := []
	var used := {}
	var left := int(def.energy)
	for o in options:
		if out.size() >= int(def.plays):
			break
		if o.parts.is_empty() or o.cost > left or (value("fidgety") > 0 and used.has(o.d.name)):
			continue
		left -= o.cost
		used[o.d.name] = true
		var it: Dictionary = o.parts[0].duplicate()
		it["name"] = o.d.name
		it["uid"] = o.d.uid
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
	death = str(s.get("death", ""))
