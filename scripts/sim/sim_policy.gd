extends RefCounted
## How the simulated player builds its deck: which domino to take, what to buy, which card of a reward window, which option
## of an event. (How it plays a battle is sim_bot.gd.)
##
## The goal of the simulator is to MEASURE dominoes, so by default the player does not try to be clever here:
##   "explore"   every offered domino is equally likely to be taken (and now and then none). Because the deck is then made by
##               chance and not by taste, the statistics (sim_stats.gd) can say what a domino does, and not just that good
##               players like it. This is what a randomised trial does, and it is the way to rank dominoes.
##   "greedy"    takes the domino with the best score so far (`scores`: domino title -> expected change of the battle score,
##               filled in by the runner from the statistics) and explores with chance `epsilon`. Use it to check a ranking:
##               does a deck made of the highest ranked dominoes really do better than a deck made by chance?
## Everything that is not a domino (artifacts, weapons, events, HP) is chosen by simple rules of thumb with some chance in them,
## the same for both.

const Rewards = preload("res://scripts/rewards.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")

## What a reward card (a slot of the REWARD window) is worth before looking at the player's HP.
const SLOT_WEIGHT := {"domino": 6.0, "domino_many": 6.0, "upgrade_random": 4.0, "upgrade_pick": 4.5, "relic": 4.0, "equip": 3.0,
		"give_relic": 4.0, "give_equip": 3.0, "give_domino": 4.0, "maxhp": 3.0, "uptick_pick": 3.0, "reroll_pick": 1.0,
		"reroll_random": 1.0, "pin_pick": 1.0}
const RARITY_RANK := {"c": 1, "u": 2, "r": 3}

var mode := "explore"          # "explore" or "greedy"
var scores: Dictionary = {}    # domino key (sim_key.gd, kind and level) -> expected change of the battle score (greedy only)
var epsilon := 0.2             # greedy: the chance of choosing by chance anyway
var skip_chance := 0.08        # the chance of taking nothing when a reward allows it
var rng := RandomNumberGenerator.new()


func seed_with(n: int) -> void:
	rng.seed = hash("sim-policy:%d" % n)


## A Domino (not an artifact, a weapon or a reward card).
static func is_domino(x) -> bool:
	return x is Object and x.get("specs") is Array


## What the policy thinks a domino is worth (greedy). A domino it has no number for is worth nothing yet.
func value_of(d) -> float:
	return float(scores.get(SimKey.of(d), scores.get(SimKey.of(d).get_slice("|", 0) + "|1", 0.0)))


## 0 .. n-1 in a random order (the policy's own random numbers, so a seed repeats a run).
func _shuffled(n: int) -> Array:
	var out := range(n)
	for i in range(n - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


func _weighted(weights: Array) -> int:
	var total := 0.0
	for w in weights:
		total += maxf(0.0, float(w))
	if total <= 0.0:
		return rng.randi() % weights.size()
	var x := rng.randf() * total
	for i in weights.size():
		x -= maxf(0.0, float(weights[i]))
		if x <= 0.0:
			return i
	return weights.size() - 1


# ---- the choice windows (ui.choose) ---------------------------------------------------------------------------------

## The answer to a choice outside a battle: an Array of indexes ([] = none / Skip). spec: see options.gd.
func choose(g, spec: Dictionary) -> Array:
	var items: Array = spec.items
	if items.is_empty():
		return []
	var can_skip: bool = int(spec.min) == 0
	if str(spec.get("window", "pick")) == "reward":
		return [_pick_card(g, items)]
	if items[0] is Dictionary:
		return [rng.randi() % items.size()]
	if not is_domino(items[0]):
		return _choose_relic(spec, items, can_skip)
	var kind := str(spec.get("kind", ""))
	if int(spec.max) > 1:
		return _choose_many(spec, items, kind)
	if str(spec.get("title", "")).begins_with("Starting reward"):
		can_skip = false          # the three starting dominoes are always taken
	var c := -1
	match kind:
		"domino", "give_domino":
			c = _gain(items, can_skip)
		"upgrade_pick":
			c = _best(items) if mode == "greedy" and rng.randf() >= epsilon else rng.randi() % items.size()
		"downgrade_pick", "remove_pick":
			c = _worst(items) if mode == "greedy" and rng.randf() >= epsilon else rng.randi() % items.size()
		_:
			c = rng.randi() % items.size()
	if c < 0:
		return []
	return [c]


## A new domino. -1: take none.
func _gain(items: Array, can_skip: bool) -> int:
	if can_skip and rng.randf() < skip_chance:
		return -1
	if mode == "greedy" and rng.randf() >= epsilon:
		var best := _best(items)
		if can_skip and value_of(items[best]) < -0.03:
			return -1
		return best
	return rng.randi() % items.size()


func _best(items: Array) -> int:
	var at := 0
	var top := -INF
	for i in items.size():
		var v := value_of(items[i]) + rng.randf() * 0.0001      # (chance breaks a tie)
		if v > top:
			top = v
			at = i
	return at


func _worst(items: Array) -> int:
	var at := 0
	var low := INF
	for i in items.size():
		var v := value_of(items[i]) + rng.randf() * 0.0001
		if v < low:
			low = v
			at = i
	return at


## Several at once (the dominoes of a cache, or dominoes to remove). Gaining: each is taken by chance (greedy: when it is not
## bad); the minimum is always reached.
func _choose_many(spec: Dictionary, items: Array, kind: String) -> Array:
	var least := mini(int(spec.min), items.size())
	var most := mini(int(spec.max), items.size())
	var order := _shuffled(items.size())
	var out := []
	if kind == "domino_many":
		for i in order:
			if out.size() >= most:
				break
			var take := rng.randf() < 0.5
			if mode == "greedy" and rng.randf() >= epsilon:
				take = value_of(items[i]) >= 0.0
			if take:
				out.append(i)
		if out.size() < least:
			if mode == "greedy":
				order.sort_custom(func(p, q): return value_of(items[p]) > value_of(items[q]))
			for i in order:
				if out.size() >= least:
					break
				if not out.has(i):
					out.append(i)
		return out
	for i in order:
		if out.size() >= least:
			break
		out.append(i)
	return out


## An artifact or a weapon: by chance, a rarer one a bit more often.
func _choose_relic(spec: Dictionary, items: Array, can_skip: bool) -> Array:
	if can_skip and rng.randf() < skip_chance:
		return []
	var w := []
	for r in items:
		w.append(1.0 + 0.5 * int(RARITY_RANK.get(str(r.get("rarity")), 1)))
	return [_weighted(w)]


# ---- the REWARD window -----------------------------------------------------------------------------------------------

func _pick_card(g, cards: Array) -> int:
	var w := []
	for c in cards:
		var s: Dictionary = c.get("slot", {})
		w.append(slot_value(g, s) if not s.is_empty() else 1.0)
	return _weighted(w)


## What a reward slot is worth to the player now. Negative: it hurts more than it helps (events and the reward window share this).
func slot_value(g, s: Dictionary) -> float:
	var k := str(s.get("k", ""))
	var v := float(s.get("hp", s.get("v", s.get("lo", 0))))
	var n := float(s.get("n", 1))
	var max_hp := float(maxi(1, g.pl.max_hp))
	match k:
		"heal":
			var missing := 1.0 - float(g.pl.hp) / max_hp
			return 0.3 + 8.0 * missing * minf(1.0, v / (max_hp * 0.3))
		"gems":
			return 0.4 * v
		"gems_loss":
			return -0.4 * v
		"hurt":
			return -20.0 * v / max_hp
		"maxhp_loss":
			return -4.0
		"remove_random", "remove_pick":
			return -1.5 * n
		"downgrade_random", "downgrade_pick":
			return -2.0 * n
	return float(SLOT_WEIGHT.get(k, 1.0))


# ---- events ----------------------------------------------------------------------------------------------------------

## The option of the event the player takes (an index of g.event.options), -1 for none. A bit of chance, so every option is tried.
func event_option(g) -> int:
	var options: Array = g.event.get("options", [])
	if options.is_empty():
		return -1
	var w := []
	for o in options:
		var total := 0.0
		for s in o.slots:
			total += slot_value(g, s)
		if bool(o.get("lethal", false)):
			total = -50.0
		w.append(exp(clampf(total, -8.0, 8.0) / 2.0))
	return _weighted(w)


# ---- the shop --------------------------------------------------------------------------------------------------------

## Spend the gems. Returns what happened: {offered: [{title, price, afforded}], bought: [titles]}.
func shop(g) -> Dictionary:
	var rec := {"offered": [], "bought": []}
	for i in g.shop.size():
		var it: Dictionary = g.shop[i]
		if it.kind == "domino":
			rec.offered.append({"title": SimKey.of(it.item), "price": g.shop_price(i), "afforded": g.gems >= g.shop_price(i)})
	if g.runlog.replaying:
		_shop_replay(g, rec)
		return rec
	var guard := 0
	while guard < 14:
		guard += 1
		var ids := []
		var w := []
		for i in g.shop.size():
			if not g.can_buy(i):
				continue
			ids.append(i)
			w.append(_shop_weight(g, g.shop[i]))
		if ids.is_empty():
			break
		if not rec.bought.is_empty() and rng.randf() < 0.12:        # sometimes it keeps a few gems
			break
		var i: int = ids[_weighted(w)]
		var it: Dictionary = g.shop[i]
		var title := ""
		if it.kind == "domino":
			title = SimKey.of(it.item)
		var target = _upgrade_target(g, it) if it.kind == "upgrade" else null
		if it.kind == "upgrade" and str(it.get("mode", "")) in ["pick", "weapon"] and target == null:
			it.sold = true                  # nothing to upgrade: forget it
			continue
		var target_at := _target_index(g, it, target)
		if g.buy(i, target):
			if title != "":
				rec.bought.append(title)
			var equipped := false
			if it.kind == "weapon":
				equipped = _maybe_equip(g, it.item)
			g.runlog.add({"t": "buy", "i": i, "target": target_at, "equip": equipped})
		else:
			it.sold = true
	g.runlog.add({"t": "shop_end"})
	return rec


## Where in the list of what can be upgraded the target of an upgrade is (the list the game makes again when it is played again).
func _target_index(g, it: Dictionary, target) -> int:
	if target == null:
		return -1
	if str(it.get("mode", "")) == "weapon":
		return g.upgradable_weapons().find(target)
	return g.upgradable_dominoes().find(target)


## The same visit to the shop, from the record.
func _shop_replay(g, rec: Dictionary) -> void:
	while g.runlog.peek().get("t", "") == "buy":
		var e = g.runlog.take("buy")
		var i := int(e.i)
		var it: Dictionary = g.shop[i]
		var title := ""
		if it.kind == "domino":
			title = SimKey.of(it.item)
		var target = null
		if int(e.target) >= 0:
			var pool: Array = g.upgradable_weapons() if str(it.get("mode", "")) == "weapon" else g.upgradable_dominoes()
			target = pool[int(e.target)] if int(e.target) < pool.size() else null
		if g.buy(i, target):
			if title != "":
				rec.bought.append(title)
			if bool(e.equip) and it.kind == "weapon":
				g.equip_weapon(it.item)
		else:
			g.runlog.broken = true
	g.runlog.take("shop_end")


func _shop_weight(g, it: Dictionary) -> float:
	match str(it.kind):
		"domino":
			var d = it.item
			if mode == "greedy":
				return maxf(0.2, 5.0 + 40.0 * value_of(d))
			return 5.0
		"relic":
			return 4.0
		"weapon":
			return 2.5
		"upgrade":
			return 1.5 if str(it.get("mode", "")) == "weapon" else 3.5
	return 1.0


func _upgrade_target(g, it: Dictionary):
	var mode_name := str(it.get("mode", ""))
	if mode_name == "weapon":
		var ws: Array = g.upgradable_weapons()
		return ws[rng.randi() % ws.size()] if not ws.is_empty() else null
	if mode_name != "pick":
		return null
	var pool: Array = g.upgradable_dominoes()
	if pool.is_empty():
		return null
	return pool[_best(pool)] if mode == "greedy" and rng.randf() >= epsilon else pool[rng.randi() % pool.size()]


## A weapon you bought is only worth using when it is not a weaker one than the one in your hand.
func _maybe_equip(g, w) -> bool:
	var now := int(RARITY_RANK.get(str(g.weapon.rarity), 1)) if g.weapon != null else 0
	if int(RARITY_RANK.get(str(w.rarity), 1)) >= now:
		g.equip_weapon(w)
		return true
	return false
