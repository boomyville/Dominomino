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
##       (default 1). The artifacts Panacea and Pendulum move it up a level for heal / maxhp (and Pendulum
##       for hurt / maxhp_loss too, which are then worse). The card shows the HP you really get (25% of 50 = 13).
##       "min_level": 2 on a downgrade: only dominoes that have been upgraded at least once
##   {"k": "gems", "v": 8} / {"k": "gems_loss", "v": 5}   gain gems / pay gems (a slot you cannot pay for is left out)
##   {"k": "reroll_pick", "n": 2} / {"k": "reroll_random", "n": 3}   the pips of n dominoes are rerolled FOR GOOD (a stable half gets
##       any pip 0 to 6, a half with a range keeps it): you choose them / random ones
##   {"k": "uptick_pick", "n": 1, "by": 2}   you choose n dominoes: each pip goes up by 2 for good, never past 6 (3|6 becomes 5|6)
##   {"k": "pin_pick", "pin": "top" / "bottom", "n": 3, "upto": true}   you choose n dominoes (or up to n) that start every battle on
##       top of the stack (drawn first) / at the bottom (drawn last), for good
##   {"k": "domino", "n": 1, "of": 3, "rarity": "u", "type": "attack"}   n screens, each: pick 1 of "of" new dominoes
##   {"k": "domino_many", "of": 3, "min": 1, "max": 3, "rarity": "u", "type": "attack"}   ONE screen: "of" new dominoes are shown and you
##       tick between min and max of them (all are added). With "min": 0 there is a Skip button (take none).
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
const Options = preload("res://scripts/options.gd")

const NEGATIVE := ["downgrade_random", "downgrade_pick", "hurt", "maxhp_loss", "remove_random", "gems_loss"]
## Slots that open screens of their own. A window holding only one of them is not shown: its screens are the window.
const SCREENS := ["upgrade_random", "upgrade_pick", "downgrade_pick", "remove_pick", "reroll_pick", "reroll_random", "uptick_pick", "pin_pick",
		"domino", "domino_many", "equip", "relic",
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
		c = await Options.single(g.ui, title, sub, cards(live), "Skip" if skip else "", "", "reward")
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


## How many levels your artifacts move a slot's tiers: the boons up, and (Pendulum) the bad events too (worse).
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
			return not _eligible(g, false, int(slot.get("min_level", 0))).is_empty()
		"reroll_random", "reroll_pick":
			return not _pip_pool(g, "reroll").is_empty()
		"uptick_pick":
			return not _pip_pool(g, "uptick").is_empty()
		"pin_pick":
			return not _pip_pool(g, str(slot.get("pin", "top"))).is_empty()
		"gems":
			return true
		"gems_loss":
			return g.gems >= int(slot.get("v", slot.get("lo", 0)))
		"remove_random", "remove_pick":
			return g.collection.size() > 1
		"heal":
			return g.pl.hp < g.pl.max_hp
		"hurt":
			return g.pl.hp > 1 or (bool(slot.get("lethal", false)) and g.pl.hp > 0)
		"maxhp_loss":
			return g.base_max_hp() > 1
		"domino", "domino_many":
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
		"gems", "gems_loss":
			_gems(g, slot)
		"reroll_pick", "uptick_pick", "pin_pick":
			await _pip_pick(g, slot)
		"reroll_random":
			await _pip_random(g, slot)
		"downgrade_pick":
			await _change_pick(g, slot, false)
		"heal", "maxhp", "hurt", "maxhp_loss":
			_vital(g, slot)
		"domino":
			await _gain_dominoes(g, slot)
		"domino_many":
			await _gain_dominoes_many(g, slot)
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


## "slot" is for programs (the simulator reads it); the window only shows the text.
static func card(slot: Dictionary) -> Dictionary:
	return {"text": "[b]%s[/b]\n%s" % [str(slot.get("name", _name(slot))), str(slot.get("text", _text(slot)))], "slot": slot}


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
		"domino_many": return "%s %sdominoes" % [_range_text(slot), _words(slot)]
		"gems": return "Gain %d gems" % v
		"gems_loss": return "Pay %d gems" % v
		"reroll_pick": return "Reroll %d domino%s" % [n, _s(n)]
		"reroll_random": return "Reroll %d random domino%s" % [n, _s(n)]
		"uptick_pick": return "Uptick %d domino%s" % [n, _s(n)]
		"pin_pick": return "%s of the stack" % ("Top" if str(slot.get("pin", "top")) == "top" else "Bottom")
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
		"domino_many": return "%d new %sdominoes are shown: choose %s to add to your stack." % [of, _words(slot), _range_text(slot)]
		"gems": return "Your gems go up by %d." % v
		"gems_loss": return "You pay %d gems." % v
		"reroll_pick": return "Choose dominoes: their pips are rerolled for good."
		"reroll_random": return "Random dominoes: their pips are rerolled for good."
		"uptick_pick": return "Choose dominoes: every pip goes up by %d for good (never past 6)." % int(slot.get("by", 2))
		"pin_pick": return "Choose dominoes that start every battle %s." % ("on top of the stack (drawn first)" if str(slot.get("pin", "top")) == "top" else "at the bottom of the stack (drawn last)")
		"remove_random": return "Random dominoes leave your collection for good."
		"remove_pick": return "Choose dominoes to take out of your collection for good."
		"equip": return "%s %sweapon%s. The one you take is equipped%s." % [pick, _words(slot), _s(of), times]
		"relic": return "%s %sartifact%s%s." % [pick, _words(slot), _s(of), times]
		"give_domino": return "Add it to your stack."
		"give_equip": return "A weapon. It is equipped."
		"give_relic": return "An artifact. It is equipped if a slot is free."
	return ""


## "1 to 3", "0 to 4", or "2" when min and max are the same.
static func _range_text(slot: Dictionary) -> String:
	var lo := int(slot.get("min", 1))
	var hi := int(slot.get("max", slot.get("of", 3)))
	return str(lo) if lo == hi else "%d to %d" % [lo, hi]


static func _title(slot: Dictionary, i: int, n: int, fallback: String) -> String:
	var t := str(slot.get("title", fallback))
	return t if n <= 1 else "%s (%d of %d)" % [t, i + 1, n]


static func _sub(slot: Dictionary, fallback: String, skip: bool) -> String:
	return str(slot.get("sub", fallback + (", or skip." if skip else ".")))


## Ask for one of the cards in list. -1 only when the player skipped (and may skip). Without a Skip button a cancel asks again.
## kind: the kind of the slot that asks (it goes into the spec, see options.gd).
static func _ask(g, title: String, sub: String, list: Array, skip: bool, change: String = "", kind: String = "") -> int:
	var c := -1
	while c < 0 or c >= list.size():
		c = await Options.single(g.ui, title, sub, list, "Skip" if skip else "", change, "pick", kind)
		if c < 0 and skip:
			return -1
	return c


static func _note(g, text: String) -> void:
	g.reward_note = text


# ---- upgrade and downgrade ---------------------------------------------------------------------------------------

## The dominoes a level change can touch: yours (from the start of the run, not made by a weapon or an artifact).
static func _eligible(g, up: bool, min_level: int = 0) -> Array:
	return g.collection.filter(func(d): return d.is_innate() and (d.can_upgrade() if up else (d.can_downgrade() and d.level() >= min_level)))


static func _change(d, up: bool) -> Dictionary:
	var before: String = d.display_name()
	var was = d.copy()                     # the old card, for the window that shows both
	if up:
		d.upgrade()
	else:
		d.downgrade()
	return {"d": d, "before": before, "was": was}


static func _change_random(g, slot: Dictionary, up: bool) -> void:
	var pool := _eligible(g, up, int(slot.get("min_level", 0)))
	g.rshuffle(pool)
	var shown := []
	for d in pool.slice(0, int(slot.get("n", 1))):
		shown.append(_change(d, up))
	await _show_changes(g, shown, up)


static func _change_pick(g, slot: Dictionary, up: bool) -> void:
	var n := int(slot.get("n", 1))
	var skip := skippable(slot)
	var pool := _eligible(g, up, int(slot.get("min_level", 0)))
	var shown := []
	if pool.size() <= n:                       # as many as can change: all of them, nothing to choose
		for d in pool:
			shown.append(_change(d, up))
		await _show_changes(g, shown, up)
		return
	for i in n:
		var word := "Upgrade" if up else "Downgrade"
		var c: int = await _ask(g, _title(slot, i, n, word + " a domino"), _sub(slot, "Choose a domino to go %s a level" % ("up" if up else "down"), skip), pool.duplicate(), skip, "upgrade" if up else "downgrade", str(slot.k))
		if c >= 0:
			shown.append(_change(pool.pop_at(c), up))
	await _show_changes(g, shown, up)


static func _show_changes(g, shown: Array, up: bool) -> void:
	if shown.is_empty():
		_note(g, "Nothing changed.")
		return
	_note(g, "%d domino%s %s." % [shown.size(), _s(shown.size()), "upgraded" if up else "downgraded"])
	await g.ui.show_upgrades(shown, "UPGRADED" if up else "DOWNGRADED")


# ---- pips and the place in the stack, for good ---------------------------------------------------------------------

## Your dominoes this change can touch (what: "reroll", "uptick", "top" or "bottom").
static func _pip_pool(g, what: String) -> Array:
	return g.collection.filter(func(d):
		if not d.is_innate():
			return false
		match what:
			"reroll": return d.can_reroll_core()
			"uptick": return d.can_uptick_core()
			"top": return d.pin != "top"
			"bottom": return d.pin != "bottom"
		return false)


static func _pip_kind(slot: Dictionary) -> String:
	match slot.k:
		"reroll_pick", "reroll_random": return "reroll"
		"uptick_pick": return "uptick"
	return str(slot.get("pin", "top"))


## Change one domino for good; returns the entry the change window shows ({d, before, was}).
static func _pip_apply(g, d, what: String, slot: Dictionary) -> Dictionary:
	var before: String = d.display_name()
	var was = d.copy()
	match what:
		"reroll": d.reroll_core(g.rng)
		"uptick": d.uptick_core(int(slot.get("by", 2)))
		_: d.pin = what
	return {"d": d, "before": before, "was": was}


static func _pip_pick(g, slot: Dictionary) -> void:
	var what := _pip_kind(slot)
	var n := int(slot.get("n", 1))
	var upto := bool(slot.get("upto", false))
	var skip := skippable(slot)
	var pool := _pip_pool(g, what)
	var shown := []
	if pool.size() <= n and not upto:                   # as many as can change: all of them, nothing to choose
		for d in pool:
			shown.append(_pip_apply(g, d, what, slot))
		await _show_pips(g, shown, what)
		return
	var words: Array = {
		"reroll": ["Reroll a domino", "Choose a domino: its pips are rerolled for good"],
		"uptick": ["Uptick a domino", "Choose a domino: every pip goes up by %d for good (never past 6)" % int(slot.get("by", 2))],
		"top": ["Top of the stack", "Choose a domino that starts every battle on top of the stack (drawn first), for good"],
		"bottom": ["Bottom of the stack", "Choose a domino that starts every battle at the bottom of the stack (drawn last), for good"],
	}[what]
	for i in n:
		if pool.is_empty():
			break
		var can_stop := skip or (upto and i > 0)             # "up to n": you may stop once you have chosen one
		var c: int = await _ask(g, _title(slot, i, n, words[0]), _sub(slot, words[1], can_stop), pool.duplicate(), can_stop, "", str(slot.k))
		if c < 0:
			break
		shown.append(_pip_apply(g, pool.pop_at(c), what, slot))
	await _show_pips(g, shown, what)


static func _pip_random(g, slot: Dictionary) -> void:
	var pool := _pip_pool(g, "reroll")
	g.rshuffle(pool)
	var shown := []
	for d in pool.slice(0, int(slot.get("n", 1))):
		shown.append(_pip_apply(g, d, "reroll", slot))
	await _show_pips(g, shown, "reroll")


static func _show_pips(g, shown: Array, what: String) -> void:
	if shown.is_empty():
		_note(g, "Nothing changed.")
		return
	var names := PackedStringArray()
	for e in shown:
		names.append("%s %s" % [e.d.display_name(), e.d.pips_text()])
	var verb: String = {"reroll": "Rerolled", "uptick": "Raised", "top": "On top of the stack", "bottom": "At the bottom of the stack"}[what]
	_note(g, "%s: %s." % [verb, ", ".join(names)])
	var heading: String = {"reroll": "REROLLED", "uptick": "RAISED", "top": "ON TOP OF THE STACK", "bottom": "AT THE BOTTOM"}[what]
	await g.ui.show_upgrades(shown, heading)


# ---- gems ----------------------------------------------------------------------------------------------------------

static func _gems(g, slot: Dictionary) -> void:
	var v := int(slot.get("v", slot.get("lo", 0)))
	if slot.k == "gems":
		g.gems += v
		_note(g, "You gained %d gems." % v)
	else:
		v = mini(v, g.gems)
		g.gems -= v
		_note(g, "You paid %d gems." % v)
	g.ui.refresh()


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

static func _domino_pool(g, rarity: String, ty: String, taken: Array, source: String = "reward") -> Array:
	var pool := []
	for i in g.data.size():
		var d = g.data[i]
		if d != null and d.rarity == rarity and not taken.has(i) and (ty == "" or d.type() == ty) \
				and Dominoes.can_offer(d.categories, g.player_categories(), source):
			pool.append(i)
	return pool


## n different new dominoes (a rarity "" is rolled 60% common, 30% uncommon, 10% rare for each one).
static func _roll_dominoes(g, rarity: String, ty: String, n: int, taken: Array, source: String = "reward") -> Array:
	var out := []
	for k in n:
		var r := rarity
		if r == "":
			var x: float = g.rng.randf()
			r = "c" if x < 0.6 else ("u" if x < 0.9 else "r")
		var pool := _domino_pool(g, r, ty, taken, source)
		if pool.is_empty():                         # all taken: allow a repeat rather than fail
			pool = _domino_pool(g, r, ty, [], source)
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
			opts = _roll_dominoes(g, str(slot.get("rarity", "")), str(slot.get("type", "")), int(slot.get("of", 3)), taken, str(slot.get("source", "reward")))
			for d in opts:
				Library.offer("domino", d.data.title, "reward")
		if opts.is_empty():
			break
		var c: int = await _ask(g, _title(slot, i, n, "Choose a domino"), _sub(slot, "Choose a domino to add to your stack", skip), opts, skip, "", str(slot.k))
		g.take_domino(c, opts)


## One screen with "of" new dominoes as cards: tick between "min" and "max" of them (cards and Choose button, see choice_window.gd).
## With "min": 0 you may take none (Skip). All the ones ticked are added to your stack.
static func _gain_dominoes_many(g, slot: Dictionary) -> void:
	var taken: Array = slot.get("taken", [])
	var opts: Array = []
	if slot.has("opts"):
		opts = slot.opts                            # rolled (and counted by the library) before
	else:
		opts = _roll_dominoes(g, str(slot.get("rarity", "")), str(slot.get("type", "")), int(slot.get("of", 3)), taken, str(slot.get("source", "reward")))
		for d in opts:
			Library.offer("domino", d.data.title, "reward")
	if opts.is_empty():
		return
	var most := mini(int(slot.get("max", opts.size())), opts.size())
	var least := mini(int(slot.get("min", 1)), most)
	var sub := "Choose %s. Click a card to pick it or put it back, then press Choose" % _range_text({"min": least, "max": most})
	var picks: Array = await Options.many(g.ui, str(slot.get("title", "Choose dominoes")), str(slot.get("sub", sub + ("." if least > 0 else ", or skip."))), opts, least, most, "", "", "", "domino_many")
	var ok := []
	for i in picks:
		if int(i) >= 0 and int(i) < opts.size() and not ok.has(int(i)) and ok.size() < most:
			ok.append(int(i))
	for i in opts.size():                           # too few ticked (the real window does not allow it): the first ones fill up
		if ok.size() >= least:
			break
		if not ok.has(i):
			ok.append(i)
	g.take_dominoes(ok, opts)


static func _give_domino(g, slot: Dictionary) -> void:
	var skip := skippable(slot)
	var d = g.make_named(str(slot.what))
	Library.offer("domino", d.data.title, "reward")
	var c: int = await _ask(g, str(slot.get("title", "A new domino")), _sub(slot, "This domino is added to your stack", skip), [d], skip, "", str(slot.k))
	g.take_domino(c, [d])


static func _remove_random(g, slot: Dictionary) -> void:
	var gone := []
	for i in int(slot.get("n", 1)):
		if g.collection.size() <= 1:
			break
		gone.append(g.collection.pop_at(g.rng.randi() % g.collection.size()))
	var text := "Nothing was lost."
	if not gone.is_empty():
		text = "Lost: %s." % ", ".join(gone.map(func(d): return d.display_name()))
	_note(g, text)
	if gone.is_empty():
		g.ui.toast(text)
	else:
		await show_lost(g, gone)


## The window for dominoes that leave your collection (every event or reward that takes dominoes uses it).
static func show_lost(g, lost: Array) -> void:
	if lost.is_empty():
		return
	var shown := []
	for d in lost:
		shown.append({"d": d, "before": d.display_name(), "label": "%s %s" % [d.display_name(), d.pips_text()]})
	await g.ui.show_upgrades(shown, "LOST")


static func _remove_pick(g, slot: Dictionary) -> void:
	var n := int(slot.get("n", 1))
	var skip := skippable(slot)
	var gone := []
	for i in n:
		if g.collection.size() <= 1:
			break
		var c: int = await _ask(g, _title(slot, i, n, "Remove a domino"), _sub(slot, "Choose a domino to take out of your collection for good", skip), g.collection.duplicate(), skip, "", str(slot.k))
		if c >= 0:
			gone.append(g.collection.pop_at(c))
	var text := "You removed nothing."
	if not gone.is_empty():
		text = "Removed: %s." % ", ".join(gone.map(func(d): return d.display_name()))
	_note(g, text)
	await show_lost(g, gone)


# ---- weapons and artifacts ---------------------------------------------------------------------------------------

## The weapons or artifacts you do not own, of this rarity ("" for any) and, for weapons, this type ("" for any).
static func _relic_pool(g, weapons: bool, rarity: String, wtype: String) -> Array:
	var owned: Array = g.relic_ids()
	var pool := []
	for r in (Relics.build_weapons() if weapons else Relics.build()):
		if not r.usable_by(g.character):
			continue
		if owned.has(r.id) or r.starter or r.event_only:
			continue
		if rarity != "" and r.rarity != rarity:
			continue
		if weapons and r.wtype != g.hero().wtype:       # only weapons your class can use
			continue
		if weapons and wtype != "" and r.wtype != wtype:
			continue
		pool.append(r)
	return pool


static func _roll_relics(g, weapons: bool, rarity: String, wtype: String, n: int) -> Array:
	if rarity == "" and wtype == "":                # any: the usual 60 / 30 / 10 chance
		var owned: Array = g.relic_ids()
		return Relics.roll_weapons(owned, n, g.rng, g.hero().wtype) if weapons else Relics.roll(owned, n, g.rng, g.character)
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
		var c: int = await _ask(g, _title(slot, i, n, "Choose a " + kind), _sub(slot, "Choose a " + kind + (" (it is equipped, the old one goes to your inventory)" if weapons else ""), skip), opts, skip, "", str(slot.k))
		_settle_relics(g, opts, c, weapons)


static func _give_relic(g, slot: Dictionary, weapons: bool) -> void:
	var skip := skippable(slot)
	var r = Relics.by_id(str(slot.what))
	if r == null:
		return
	var kind := "weapon" if weapons else "artifact"
	Library.offer(kind, r.id, "reward")
	var c: int = await _ask(g, str(slot.get("title", "A new " + kind)), _sub(slot, "You gain this " + kind, skip), [r], skip, "", str(slot.k))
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
