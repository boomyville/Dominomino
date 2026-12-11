extends RefCounted
## ONE system for every reward outside a battle: the boon at the start of a run, the starting rewards, the reward after
## a victory (and later events). A reward is a SLOT, a plain dictionary with a kind "k" and its numbers:
##
##   {"k": "upgrade_random", "n": 3}                  n random dominoes of your stack go up a level
##   {"k": "upgrade_pick", "n": 2}                    you choose n dominoes to go up (all of them if there are n or fewer)
##   {"k": "downgrade_random"/"downgrade_pick", "n"}  the same, down a level
##   {"k": "heal"/"maxhp"/"hurt"/"maxhp_loss", "lo": 5, "hi": 10}   an amount from lo to hi (rolled when the slot is shown)
##   ("lethal": true on a hurt slot: it may take your last HP. The caller then checks for death, see Events.claim)
##       "pct": true makes the amount a percent of your max HP, rounded up (heal 25% of 50 = 13)
##       "tiers": [10, 20, 30], "lv": 2   the amount of each level: [weaker, normal, stronger]. lv is the normal one
##       (default 1). The artifacts Fortune Idol and Devil's Bargain move it up a level for heal / maxhp (and Devil's Bargain
##       for hurt / maxhp_loss too, which are then worse). The card shows the HP you really get (25% of 50 = 13).
##   {"k": "domino", "n": 1, "of": 3, "rarity": "u", "type": "attack"}   n screens, each: pick 1 of "of" new dominoes
##   {"k": "remove_random", "n": 1} / {"k": "remove_pick", "n": 2}      dominoes leave your collection for good
##   {"k": "equip", "n": 1, "of": 2, "rarity": "c", "wtype": "sword"}   weapons (rarity and weapon type are optional)
##   {"k": "relic", "n": 1, "of": 2, "rarity": "c"}                     artifacts
##   {"k": "give_domino"/"give_equip"/"give_relic", "what": "Beginner's Luck"}   exactly this one (equip and relic: the id)
##
## Every slot may also have: "skip" (true/false: can the player decline? the default is true, but false for everything
## that hurts), "title" and "sub" (the words of its screens), "name" and "text" (the words of its card), "taken" (an array
## of domino ids shared between slots, so screens do not offer the same domino twice) and, for "domino", "opts" (the
## dominoes of the first screen, already rolled).
##
## offer() shows the REWARD window with up to 5 slots: the player takes ONE of them (or skips when every slot may be
## skipped). A slot that needs choices (a domino, a weapon, dominoes to remove ...) then opens its own screens one after
## the other. A slot with nothing to do right now (no domino can go up, HP is full ...) is left out of the window.

const Dominoes = preload("res://scripts/dominoes.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Library = preload("res://scripts/library.gd")

const NEGATIVE := ["downgrade_random", "downgrade_pick", "hurt", "maxhp_loss", "remove_random"]
## Slots that open screens of their own. A window holding only one of them is not shown: its screens are the window.
const SCREENS := ["upgrade_random", "upgrade_pick", "downgrade_pick", "remove_pick", "domino", "equip", "relic",
		"give_domino", "give_equip", "give_relic"]
const MAX_SLOTS := 5
const RARITY := {"c": "common", "u": "uncommon", "r": "rare"}


# ---- the window --------------------------------------------------------------------------------------------------

## Show the slots (the first MAX_SLOTS that can be used), let the player take one, and carry it out.
static func offer(g, title: String, sub: String, slots: Array) -> void:
	var live := []
	for s in slots:
		if live.size() < MAX_SLOTS and available(g, s):
			live.append(prepare(g, s))
	if live.is_empty():
		return
	if live.size() == 1 and live[0].k in SCREENS:
		await claim(g, live[0])
		return
	var skip := true
	for s in live:
		skip = skip and skippable(s)
	var c := -1
	while c < 0 or c >= live.size():
		c = await g.ui.reward(title, sub, cards(live), "Skip" if skip else "")
		if c < 0 and skip:
			g.reward_note = "You skipped the reward."
			return
	await claim(g, live[c])


static func skippable(slot: Dictionary) -> bool:
	return bool(slot.get("skip", not (slot.k in NEGATIVE)))


## A copy of the slot with its random amount rolled (so the card can say "Heal 7 HP").
static func prepare(g, slot: Dictionary) -> Dictionary:
	var s := slot.duplicate()
	if s.has("tiers") and not s.has("v"):
		var tiers: Array = s.tiers
		var lv := int(s.get("lv", 1)) + level_shift(g, s)
		s["v"] = int(tiers[clampi(lv - 1, 0, tiers.size() - 1)])
	if s.has("lo") and not s.has("v"):
		var lo := int(s.lo)
		var hi := int(s.get("hi", lo))
		s["v"] = lo if hi <= lo else g.rng.randi_range(lo, hi)
	if s.has("v") and s.k in VITALS and g.pl != null:
		s["hp"] = _hp_now(g, s)          # what it really is for you, so the card can say it
	return s


const VITALS := ["heal", "maxhp", "hurt", "maxhp_loss"]


## How many levels your artifacts move a slot's tiers: the boons up, and (Devil's Bargain) the bad events too (worse).
static func level_shift(g, slot: Dictionary) -> int:
	if slot.k in ["heal", "maxhp"]:
		return g.relic_sum("boon_up") + g.relic_sum("bargain")
	if slot.k in ["hurt", "maxhp_loss"]:
		return g.relic_sum("bargain")
	return 0


## The HP of a vital slot for this player: its amount, or that percent of your max HP rounded up (at least 1).
static func _hp_now(g, slot: Dictionary) -> int:
	var v := int(slot.get("v", 0))
	if bool(slot.get("pct", false)):
		v = ceili(g.pl.max_hp * v / 100.0)
	return maxi(v, 1)


## Can this slot do anything right now?
static func available(g, slot: Dictionary) -> bool:
	var rarity := str(slot.get("rarity", ""))
	match slot.k:
		"upgrade_random", "upgrade_pick":
			return not _eligible(g, true).is_empty()
		"downgrade_random", "downgrade_pick":
			return not _eligible(g, false).is_empty()
		"remove_random", "remove_pick":
			return g.collection.size() > 1
		"heal":
			return g.pl.hp < g.pl.max_hp
		"hurt":
			return g.pl.hp > 1 or (bool(slot.get("lethal", false)) and g.pl.hp > 0)
		"maxhp_loss":
			return g.base_max_hp() > 1
		"domino":
			return slot.has("opts") or rarity == "" or not _domino_pool(g, rarity, str(slot.get("type", "")), []).is_empty()
		"equip":
			return not _relic_pool(g, true, rarity, str(slot.get("wtype", ""))).is_empty()
		"relic":
			return not _relic_pool(g, false, rarity, "").is_empty()
		"give_domino":
			return Dominoes.index_of(str(slot.what)) >= 0
		"give_equip", "give_relic":
			var r = Relics.by_id(str(slot.what))
			return r != null and not g.relic_ids().has(r.id)
	return true


## Carry out one slot (this is what the player gets for taking it).
static func claim(g, slot: Dictionary) -> void:
	if (slot.has("lo") or slot.has("tiers")) and not slot.has("v"):
		slot = prepare(g, slot)
	match slot.k:
		"upgrade_random":
			await _change_random(g, slot, true)
		"downgrade_random":
			await _change_random(g, slot, false)
		"upgrade_pick":
			await _change_pick(g, slot, true)
		"downgrade_pick":
			await _change_pick(g, slot, false)
		"heal", "maxhp", "hurt", "maxhp_loss":
			_vital(g, slot)
		"domino":
			await _gain_dominoes(g, slot)
		"remove_random":
			_remove_random(g, slot)
		"remove_pick":
			await _remove_pick(g, slot)
		"equip":
			await _gain_relics(g, slot, true)
		"relic":
			await _gain_relics(g, slot, false)
		"give_domino":
			await _give_domino(g, slot)
		"give_equip":
			await _give_relic(g, slot, true)
		"give_relic":
			await _give_relic(g, slot, false)


# ---- the cards of the window -------------------------------------------------------------------------------------

static func cards(slots: Array) -> Array:
	return slots.map(func(s): return card(s))


static func card(slot: Dictionary) -> Dictionary:
	return {"text": "[b]%s[/b]\n%s" % [str(slot.get("name", _name(slot))), str(slot.get("text", _text(slot)))]}


static func _s(n: int) -> String:
	return "" if n == 1 else "s"


static func _words(slot: Dictionary) -> String:
	var out := ""
	if RARITY.has(str(slot.get("rarity", ""))):
		out += RARITY[slot.rarity] + " "
	if str(slot.get("type", "")) != "":
		out += str(slot.type) + " "
	return out


## "10 HP", or "25% of max HP" for a percent.
static func _hp_text(v: int, pct: bool) -> String:
	return "%d%% of max HP" % v if pct else "%d HP" % v


## The HP a vital slot is worth now (a prepared slot already knows).
static func _amount(g, slot: Dictionary) -> int:
	return int(slot.hp) if slot.has("hp") else _hp_now(g, slot)


static func _name(slot: Dictionary) -> String:
	var n := int(slot.get("n", 1))
	var v := int(slot.get("v", slot.get("lo", 0)))
	var pct := bool(slot.get("pct", false))
	match slot.k:
		"upgrade_random": return "Upgrade %d random domino%s" % [n, _s(n)]
		"upgrade_pick": return "Upgrade %d domino%s" % [n, _s(n)]
		"downgrade_random": return "Downgrade %d random domino%s" % [n, _s(n)]
		"downgrade_pick": return "Downgrade %d domino%s" % [n, _s(n)]
		"heal": return "Heal %s" % (_hp_text(v, pct) if not slot.has("hp") else "%d HP" % int(slot.hp))
		"maxhp": return "+%s max HP" % (("%d%%" % v if pct else str(v)) if not slot.has("hp") else str(int(slot.hp)))
		"hurt": return "Lose %s" % (_hp_text(v, pct) if not slot.has("hp") else "%d HP" % int(slot.hp))
		"maxhp_loss": return "-%s max HP" % (("%d%%" % v if pct else str(v)) if not slot.has("hp") else str(int(slot.hp)))
		"domino": return "A %sdomino" % _words(slot) if n == 1 else "%d %sdominoes" % [n, _words(slot)]
		"remove_random": return "Lose %d random domino%s" % [n, _s(n)]
		"remove_pick": return "Remove %d domino%s" % [n, _s(n)]
		"equip": return "A %sweapon" % _words(slot) if n == 1 else "%d %sweapons" % [n, _words(slot)]
		"relic": return "An %sartifact" % _words(slot) if n == 1 else "%d %sartifacts" % [n, _words(slot)]
		"give_domino": return str(slot.what)
		"give_equip", "give_relic":
			var r = Relics.by_id(str(slot.what))
			return r.title if r != null else str(slot.what)
	return str(slot.k)


## "13 HP" or, for a percent, "25% of your max HP = 13 HP (rounded up)".
static func _vital_words(slot: Dictionary, v: int, pct: bool) -> String:
	if not pct:
		return "%d HP" % int(slot.get("hp", v))
	if slot.has("hp"):
		return "%d%% of your max HP = %d HP (rounded up)" % [v, int(slot.hp)]
	return "%d%% of your max HP (rounded up)" % v


static func _text(slot: Dictionary) -> String:
	var t := _text_core(slot)
	if slot.has("tiers") and int(slot.get("lv", 1)) > 1:
		t += " (level %d)" % int(slot.lv)
	return t


static func _text_core(slot: Dictionary) -> String:
	var n := int(slot.get("n", 1))
	var of := int(slot.get("of", 3))
	var v := int(slot.get("v", slot.get("lo", 0)))
	var pick := "Choose 1 of %d" % of if of > 1 else "Gain"
	var times := "" if n == 1 else " (%d times)" % n
	var pct := bool(slot.get("pct", false))
	match slot.k:
		"upgrade_random": return "Random dominoes in your stack go up a level."
		"upgrade_pick": return "Choose which dominoes in your stack go up a level."
		"downgrade_random": return "Random dominoes in your stack go down a level."
		"downgrade_pick": return "Choose which dominoes in your stack go down a level."
		"heal": return "Restore %s (up to your maximum)." % _vital_words(slot, v, pct)
		"maxhp": return "Your maximum HP goes up by %s for the whole run." % _vital_words(slot, v, pct)
		"hurt": return "You lose %s%s." % [_vital_words(slot, v, pct), "" if bool(slot.get("lethal", false)) else " (never your last HP)"]
		"maxhp_loss": return "Your maximum HP goes down by %s for the whole run." % _vital_words(slot, v, pct)
		"domino": return "%s new %sdomino%s to add to your stack%s." % [pick, _words(slot), _s(of), times]
		"remove_random": return "Random dominoes leave your collection for good."
		"remove_pick": return "Choose dominoes to take out of your collection for good."
		"equip": return "%s %sweapon%s. The one you take is equipped%s." % [pick, _words(slot), _s(of), times]
		"relic": return "%s %sartifact%s%s." % [pick, _words(slot), _s(of), times]
		"give_domino": return "Add it to your stack."
		"give_equip": return "A weapon. It is equipped."
		"give_relic": return "An artifact. It is equipped if a slot is free."
	return ""


static func _title(slot: Dictionary, i: int, n: int, fallback: String) -> String:
	var t := str(slot.get("title", fallback))
	return t if n <= 1 else "%s (%d of %d)" % [t, i + 1, n]


static func _sub(slot: Dictionary, fallback: String, skip: bool) -> String:
	return str(slot.get("sub", fallback + (", or skip." if skip else ".")))


## Ask for one of the cards in list. -1 only when the player skipped (and may skip). Without a Skip button a cancel asks again.
static func _ask(g, title: String, sub: String, list: Array, skip: bool, change: String = "") -> int:
	var c := -1
	while c < 0 or c >= list.size():
		if change != "":
			c = await g.ui.pick_change(title, sub, list, "Skip" if skip else "", change)
		else:
			c = await g.ui.pick(title, sub, list, "Skip" if skip else "")
		if c < 0 and skip:
			return -1
	return c


static func _note(g, text: String) -> void:
	g.reward_note = text


# ---- upgrade and downgrade ---------------------------------------------------------------------------------------

## The dominoes a level change can touch: yours (from the start of the run, not made by a weapon or an artifact).
static func _eligible(g, up: bool) -> Array:
	return g.collection.filter(func(d): return d.is_innate() and (d.can_upgrade() if up else d.can_downgrade()))


static func _change(d, up: bool) -> Dictionary:
	var before: String = d.display_name()
	var was = d.copy()                     # the old card, for the window that shows both
	if up:
		d.upgrade()
	else:
		d.downgrade()
	return {"d": d, "before": before, "was": was}


static func _change_random(g, slot: Dictionary, up: bool) -> void:
	var pool := _eligible(g, up)
	g.rshuffle(pool)
	var shown := []
	for d in pool.slice(0, int(slot.get("n", 1))):
		shown.append(_change(d, up))
	await _show_changes(g, shown, up)


static func _change_pick(g, slot: Dictionary, up: bool) -> void:
	var n := int(slot.get("n", 1))
	var skip := skippable(slot)
	var pool := _eligible(g, up)
	var shown := []
	if pool.size() <= n:                       # as many as can change: all of them, nothing to choose
		for d in pool:
			shown.append(_change(d, up))
		await _show_changes(g, shown, up)
		return
	for i in n:
		var word := "Upgrade" if up else "Downgrade"
		var c: int = await _ask(g, _title(slot, i, n, word + " a domino"), _sub(slot, "Choose a domino to go %s a level" % ("up" if up else "down"), skip), pool.duplicate(), skip, "upgrade" if up else "downgrade")
		if c >= 0:
			shown.append(_change(pool.pop_at(c), up))
	await _show_changes(g, shown, up)


static func _show_changes(g, shown: Array, up: bool) -> void:
	if shown.is_empty():
		_note(g, "Nothing changed.")
		return
	_note(g, "%d domino%s %s." % [shown.size(), _s(shown.size()), "upgraded" if up else "downgraded"])
	await g.ui.show_upgrades(shown, "UPGRADED" if up else "DOWNGRADED")


# ---- HP ----------------------------------------------------------------------------------------------------------

static func _vital(g, slot: Dictionary) -> void:
	var v := _amount(g, slot)
	var text := ""
	match slot.k:
		"heal":
			var before: int = g.pl.hp
			g.pl.hp = mini(g.pl.max_hp, g.pl.hp + v)
			text = "Healed %d HP." % (g.pl.hp - before)
		"maxhp":
			g.max_hp_bonus += v
			g.pl = g.fresh_player()                  # keeps your HP
			g.pl.hp = mini(g.pl.max_hp, g.pl.hp + v)
			text = "Max HP +%d." % v
		"hurt":
			var lost: int = mini(v, g.pl.hp - 1) if not bool(slot.get("lethal", false)) else mini(v, g.pl.hp)
			g.pl.hp -= lost
			text = "Lost %d HP." % lost
		"maxhp_loss":
			v = mini(v, g.base_max_hp() - 1)
			g.max_hp_bonus -= v
			g.pl = g.fresh_player()
			g.pl.hp = maxi(1, g.pl.hp)
			text = "Max HP -%d." % v
	_note(g, text)
	g.ui.toast(text)


# ---- dominoes ----------------------------------------------------------------------------------------------------

static func _domino_pool(g, rarity: String, ty: String, taken: Array) -> Array:
	var pool := []
	for i in g.data.size():
		var d = g.data[i]
		if d != null and d.rarity == rarity and not taken.has(i) and (ty == "" or d.type() == ty):
			pool.append(i)
	return pool


## n different new dominoes (a rarity "" is rolled 60% common, 30% uncommon, 10% rare for each one).
static func _roll_dominoes(g, rarity: String, ty: String, n: int, taken: Array) -> Array:
	var out := []
	for k in n:
		var r := rarity
		if r == "":
			var x: float = g.rng.randf()
			r = "c" if x < 0.6 else ("u" if x < 0.9 else "r")
		var pool := _domino_pool(g, r, ty, taken)
		if pool.is_empty():                         # all taken: allow a repeat rather than fail
			pool = _domino_pool(g, r, ty, [])
		if pool.is_empty():
			continue
		var id: int = pool[g.rng.randi() % pool.size()]
		taken.append(id)
		out.append(g.make_domino(id))
	return out


static func _gain_dominoes(g, slot: Dictionary) -> void:
	var n := int(slot.get("n", 1))
	var skip := skippable(slot)
	var taken: Array = slot.get("taken", [])
	for i in n:
		var opts: Array = []
		if slot.has("opts") and i == 0:
			opts = slot.opts                        # rolled (and counted by the library) before
		else:
			opts = _roll_dominoes(g, str(slot.get("rarity", "")), str(slot.get("type", "")), int(slot.get("of", 3)), taken)
			for d in opts:
				Library.offer("domino", d.data.title, "reward")
		if opts.is_empty():
			break
		var c: int = await _ask(g, _title(slot, i, n, "Choose a domino"), _sub(slot, "Choose a domino to add to your stack", skip), opts, skip)
		g.take_domino(c, opts)


static func _give_domino(g, slot: Dictionary) -> void:
	var skip := skippable(slot)
	var d = g.make_named(str(slot.what))
	Library.offer("domino", d.data.title, "reward")
	var c: int = await _ask(g, str(slot.get("title", "A new domino")), _sub(slot, "This domino is added to your stack", skip), [d], skip)
	g.take_domino(c, [d])


static func _remove_random(g, slot: Dictionary) -> void:
	var gone := PackedStringArray()
	for i in int(slot.get("n", 1)):
		if g.collection.size() <= 1:
			break
		gone.append(g.collection.pop_at(g.rng.randi() % g.collection.size()).display_name())
	var text := "Nothing was lost."
	if not gone.is_empty():
		text = "Lost: %s." % ", ".join(gone)
	_note(g, text)
	g.ui.toast(text)


static func _remove_pick(g, slot: Dictionary) -> void:
	var n := int(slot.get("n", 1))
	var skip := skippable(slot)
	var gone := PackedStringArray()
	for i in n:
		if g.collection.size() <= 1:
			break
		var c: int = await _ask(g, _title(slot, i, n, "Remove a domino"), _sub(slot, "Choose a domino to take out of your collection for good", skip), g.collection.duplicate(), skip)
		if c >= 0:
			gone.append(g.collection.pop_at(c).display_name())
	var text := "You removed nothing."
	if not gone.is_empty():
		text = "Removed: %s." % ", ".join(gone)
	_note(g, text)


# ---- weapons and artifacts ---------------------------------------------------------------------------------------

## The weapons or artifacts you do not own, of this rarity ("" for any) and, for weapons, this type ("" for any).
static func _relic_pool(g, weapons: bool, rarity: String, wtype: String) -> Array:
	var owned: Array = g.relic_ids()
	var pool := []
	for r in (Relics.build_weapons() if weapons else Relics.build()):
		if owned.has(r.id) or r.starter:
			continue
		if rarity != "" and r.rarity != rarity:
			continue
		if weapons and wtype != "" and r.wtype != wtype:
			continue
		pool.append(r)
	return pool


static func _roll_relics(g, weapons: bool, rarity: String, wtype: String, n: int) -> Array:
	if rarity == "" and wtype == "":                # any: the usual 60 / 30 / 10 chance
		var owned: Array = g.relic_ids()
		return Relics.roll_weapons(owned, n, g.rng) if weapons else Relics.roll(owned, n, g.rng)
	var pool := _relic_pool(g, weapons, rarity, wtype)
	g.rshuffle(pool)
	return pool.slice(0, n)


static func _gain_relics(g, slot: Dictionary, weapons: bool) -> void:
	var n := int(slot.get("n", 1))
	var skip := skippable(slot)
	var kind := "weapon" if weapons else "artifact"
	for i in n:
		var opts := _roll_relics(g, weapons, str(slot.get("rarity", "")), str(slot.get("wtype", "")), int(slot.get("of", 2)))
		if opts.is_empty():
			_note(g, "No %ss left to find." % kind)
			break
		for r in opts:
			Library.offer(kind, r.id, "reward")
		var c: int = await _ask(g, _title(slot, i, n, "Choose a " + kind), _sub(slot, "Choose a " + kind + (" (it is equipped, the old one goes to your inventory)" if weapons else ""), skip), opts, skip)
		_settle_relics(g, opts, c, weapons)


static func _give_relic(g, slot: Dictionary, weapons: bool) -> void:
	var skip := skippable(slot)
	var r = Relics.by_id(str(slot.what))
	if r == null:
		return
	var kind := "weapon" if weapons else "artifact"
	Library.offer(kind, r.id, "reward")
	var c: int = await _ask(g, str(slot.get("title", "A new " + kind)), _sub(slot, "You gain this " + kind, skip), [r], skip)
	_settle_relics(g, [r], c, weapons)


## The one chosen (c, or -1 for none) is taken, the others are counted as skipped.
static func _settle_relics(g, opts: Array, c: int, weapons: bool) -> void:
	var kind := "weapon" if weapons else "artifact"
	for i in opts.size():
		if i != c:
			Library.skip(kind, opts[i].id, "reward")
	if c < 0:
		_note(g, "You skipped the reward.")
		return
	var r = opts[c]
	if weapons:
		g.stored_weapons.append(r)              # a weapon you win is equipped at once (the old one goes to your inventory)
		g.equip_weapon(r)
		_note(g, "New weapon: %s" % r.title)
	else:
		var equipped: bool = g.add_relic(r)
		_note(g, "New artifact: %s (%s)" % [r.title, "equipped" if equipped else "unequipped, no free slot"])
