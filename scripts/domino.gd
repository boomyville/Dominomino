extends "res://scripts/model.gd"
## One domino you own or hold: its kind (data) and its own pips.
## Where it is on the board is a separate placement ({x, y, rot, a, b}), see game.gd.
##
## A domino has two sets of pip values:
##   specs   the CORE pips: one PipSpec for each half (stable, unstable or volatile, see pip_spec.gd). They come
##           from the kind. Only an event that changes pips for good (or an explicit pip amount when the domino
##           is made) changes them.
##   a, b    the CURRENT pips, the ones the domino shows and costs energy for. A reroll, an Uptick or a volatile
##           re-roll changes only these, so every change in a battle ends with the battle (the battle uses a
##           copy of the domino you own).
## A domino with an unstable or volatile half has no value for it until the battle starts (rolled is false and
## a / b hold the bottom of the range). Dominoes in the shop, rewards and your collection show the range.

const PipSpec = preload("res://scripts/pip_spec.gd")

var data = null      # DominoData
var specs: Array = []  # [PipSpec, PipSpec] the core pips
var a := 0           # current pips on the first half
var b := 0           # current pips on the second half
var rolled := false  # have the unstable / volatile halves been given a value this battle?
## Where it came from: "collection" (yours), "equipment" (made by a weapon or an artifact) or "created" (made by
## another domino). Only the first stays after the battle: the others belong to what made them.
var origin := "collection"
var hand_turn := 1       # the battle turn it last went into your hand (the library counts how long it waited)
var ang := 0         # how far it is turned in the hand (degrees, adds up so it never spins backwards)
## Where THIS domino starts every battle, for good (an event puts it there): "top" (the top of the stack: drawn first, with the
## other top dominoes in a random order) or "bottom" (drawn last). "" is the normal shuffle. It belongs to this one domino: of
## three Slashes only the one that was blessed has it. (A kind that always starts on top is DominoData.top.)
var pin := ""
## A mark on this domino for the battle (see marks.gd): "" or burned / electrified / frostbite / petrified, and its number.
var mark := ""
var mark_n := 0
var uptick_total := 0      # how much this domino's pips have been raised for good by events (shown in its info; the pips themselves hold the change)
var extra_ephemeral := false   # a copy made ephemeral by an effect (Rampage): discarded if it is in your hand when the turn ends
## Which pips are not the natural ones: tmp[i] = this half was changed for this battle only (Uptick, reroll), perm[i] = its core
## pip was changed for good by an event. The art colours them orange (this battle) and green (for good).
var tmp := [false, false]
var perm := [false, false]
var base_level := -1       # the level when the battle began (-1 outside a battle): a different level now is an upgrade for this battle
var played_first := false   # it was the first domino played this turn (set when it is played; Opening Guard style effects read it)


## pips_a / pips_b: leave them out to use the kind's pips. A number from 0 to 6 (or PipSpec.WILD / DEAD) makes that half a stable
## pip of that value instead (tests and special dominoes).
func _init(domino_data = null, pips_a: int = PipSpec.NONE, pips_b: int = PipSpec.NONE) -> void:
	data = domino_data
	for i in 2:
		if data != null and data.pips.size() == 2:
			specs.append(data.pips[i].copy())
		else:
			specs.append(PipSpec.stable(0))
	if pips_a != PipSpec.NONE:
		specs[0] = PipSpec.stable(pips_a)
	if pips_b != PipSpec.NONE:
		specs[1] = PipSpec.stable(pips_b)
	a = specs[0].lo
	b = specs[1].lo


## Upgrade levels. The kind says what each level does (see upgrades.gd); the domino remembers its level by
## pointing at that level's DominoData. Level 1 is normal, 0 is downgraded. The highest level depends on the
## rarity: common 4, uncommon 3, rare 2. Garbage has one level. Weapon dominoes take their weapon's level.
func level() -> int:
	return data.level if data != null else 1


func max_level() -> int:
	return data.max_level() if data != null else 1


func can_upgrade() -> bool:
	return data != null and data.level < data.max_level()


func can_downgrade() -> bool:
	return data != null and data.level > data.lowest_level()


## "attack" or "skill" (see DominoData.type).
func type() -> String:
	return data.type() if data != null else "skill"


## One of YOUR dominoes: in your collection from the start, not made by a weapon, an artifact or another domino.
## Only these can be upgraded, downgraded or removed by a reward.
func is_innate() -> bool:
	return origin == "collection" and data != null and data.rarity != "w"


## Made by a weapon or an artifact (it is removed at the end of the battle with the rest of its equipment).
func is_equipment() -> bool:
	return origin == "equipment"


## Jump to a level (0 up to the highest this kind has).
func set_level(n: int) -> void:
	if data != null:
		_change_data(data.at_level(clampi(n, 0, data.max_level())))


func upgrade() -> bool:
	if not can_upgrade():
		return false
	_change_data(data.at_level(data.level + 1))
	return true


func downgrade() -> bool:
	if not can_downgrade():
		return false
	_change_data(data.at_level(data.level - 1))
	return true


## The small mark for the level: "" at level 1, "-" downgraded, "+" at level 2, "++" at level 3, "+++" at level 4.
func level_tag() -> String:
	var lv := level()
	if lv == 0:
		return "-"
	return "+".repeat(lv - 1)


## The name with its level: "Slash", "Slash-" (downgraded), "Slash+", "Slash++" ...
## Move to another level's definition. A level can have pips of its own (Product Smash): a half that still has the old
## level's pips takes the new ones. A half an event changed keeps the change (a range keeps what it was raised by).
func _change_data(next) -> void:
	var old = data
	data = next
	if old.pips.size() != 2 or next.pips.size() != 2:
		return
	for i in 2:
		var was = old.pips[i]
		var now = next.pips[i]
		if was.lo == now.lo and was.hi == now.hi and was.stability == now.stability:
			continue
		var natural: bool = specs[i].lo == was.lo and specs[i].hi == was.hi and specs[i].stability == was.stability
		if not natural and not (perm[i] and specs[i].ranged()):
			continue
		specs[i] = now.copy()
		if not natural:
			specs[i].shift(uptick_total)
		if rolled and specs[i].ranged():         # in a battle: keep the rolled value, moved into the new range
			set_current(i, clampi(current(i), specs[i].lo, specs[i].hi))
		else:
			set_current(i, specs[i].lo)


func display_name() -> String:
	return data.title + level_tag()


## Both halves added together: what the domino costs to play (and the number most effects start from).
func total() -> int:
	return PipSpec.value(a) + PipSpec.value(b)


## Is one of the halves this special pip (PipSpec.WILD or DEAD)?
func has_pip(pip: int) -> bool:
	return a == pip or b == pip


## Both halves are ? or X, so there is no pip to reroll or move.
func all_special() -> bool:
	return specs[0].special() and specs[1].special()


func has_ranged() -> bool:
	return specs[0].ranged() or specs[1].ranged()


func has_volatile() -> bool:
	return specs[0].is_volatile() or specs[1].is_volatile()


## True while a half still has no value: it has a range and the battle has not rolled it yet.
func unsettled() -> bool:
	return has_ranged() and not rolled


## "stable", "unstable" or "volatile" for each half.
func pip_stability() -> Array:
	return [specs[0].stability, specs[1].stability]


## The core pip of one half (0 or 1): its value if stable, the bottom of its range otherwise.
func core(side: int) -> int:
	return specs[side].lo


func current(side: int) -> int:
	return a if side == 0 else b


func set_current(side: int, value: int) -> void:
	# a ? or X half is always itself, and only such a half can show one
	value = specs[side].lo if specs[side].special() else clampi(value, 0, PipSpec.MAX_PIP)
	if side == 0:
		a = value
	else:
		b = value


## What the pips look like in text: "3|5", or "1-6|6" while a range has no value yet.
func pips_text() -> String:
	var l: String = specs[0].text() if unsettled() and specs[0].ranged() else PipSpec.symbol(a)
	var r: String = specs[1].text() if unsettled() and specs[1].ranged() else PipSpec.symbol(b)
	return "%s|%s" % [l, r]


## The lowest and highest total the pips can have (the same number twice for stable dominoes).
func total_span() -> Vector2i:
	if not unsettled():
		return Vector2i(total(), total())
	return Vector2i(PipSpec.value(specs[0].lo) + PipSpec.value(specs[1].lo),
			PipSpec.value(specs[0].hi) + PipSpec.value(specs[1].hi))


## Start of a battle: every unstable and volatile half gets a value, every stable half is its core pip.
func roll_all(rng: RandomNumberGenerator) -> void:
	tmp = [false, false]
	for i in 2:
		set_current(i, specs[i].roll(rng) if specs[i].ranged() else specs[i].lo)
	rolled = true


## Start of a turn: only the volatile halves are rolled again.
func roll_volatile(rng: RandomNumberGenerator) -> void:
	for i in 2:
		if specs[i].is_volatile():
			tmp[i] = false
			set_current(i, specs[i].roll(rng))


## The pips this domino can still change for good: a reroll needs a stable half (a range keeps its range).
func can_reroll_core() -> bool:
	for sp in specs:
		if not sp.ranged() and not sp.special():
			return true
	return false


## The core pips can go up for good (an event): not when every half is a stable 6 already, or a range already at the top.
func can_uptick_core() -> bool:
	for i in 2:
		if not specs[i].special() and specs[i].hi < PipSpec.MAX_PIP:
			return true
	return false


## An event rerolls the pips of this domino for good: every stable half gets a new pip, 0 to 6 (the same as a reroll effect, but
## it is the core pip that changes). A half with a range keeps it.
func reroll_core(rng: RandomNumberGenerator) -> void:
	for i in 2:
		if not specs[i].ranged() and not specs[i].special():
			var old: int = specs[i].lo
			specs[i] = PipSpec.stable(rng.randi() % (PipSpec.MAX_PIP + 1))
			if specs[i].lo != old:
				perm[i] = true
	reset_to_core()


## An event raises the pips for good: each half goes up by n, never past 6 (a 3|6 domino with +2 is 5|6, a 1|2 is 3|4).
func uptick_core(n: int) -> void:
	for i in 2:
		var old: int = specs[i].lo
		specs[i].shift(n)
		if specs[i].lo != old:
			perm[i] = true
	uptick_total += n
	reset_to_core()


## The small mark for the pin: "T" (top of the stack) or "B" (bottom), "" for none.
func pin_tag() -> String:
	return "T" if pin == "top" else ("B" if pin == "bottom" else "")


## A reroll effect: a stable half becomes any pip (0 to 6), a half with a range stays in its range.
## Temporary: it only changes the current pips.
func reroll(rng: RandomNumberGenerator) -> void:
	for i in 2:
		var old := current(i)
		if specs[i].ranged():
			set_current(i, specs[i].roll(rng))
		else:
			set_current(i, rng.randi() % (PipSpec.MAX_PIP + 1))
		if current(i) != old:
			tmp[i] = true


## An Uptick: both current pips go up by 1, never past 6. Temporary.
func uptick() -> void:
	for i in 2:
		var old := current(i)
		set_current(i, old + 1)
		if current(i) != old:
			tmp[i] = true


## A Downtick: both current pips go down by 1, never below 0. Temporary.
func downtick() -> void:
	for i in 2:
		var old := current(i)
		set_current(i, old - 1)
		if current(i) != old:
			tmp[i] = true


## Change a core pip for good (for events): moves a stable pip or a whole range by delta, 0 to 6.
func shift_core(side: int, delta: int) -> void:
	var old: int = specs[side].lo
	specs[side].shift(delta)
	if specs[side].lo != old:
		perm[side] = true
	if not has_ranged() or not rolled:
		a = specs[0].lo
		b = specs[1].lo
	else:
		set_current(side, current(side) + delta)


## Back to the core pips (a stable domino shows its core pips again, a range waits for the next roll).
func reset_to_core() -> void:
	a = specs[0].lo
	b = specs[1].lo
	tmp = [false, false]
	rolled = false


## How one half's pip differs from the natural one: "t" changed for this battle only, "p" changed for good, "" natural.
func pip_kind(side: int) -> String:
	if tmp[side]:
		return "t"
	return "p" if perm[side] else ""


## A domino that only exists for this battle (made by a weapon, an artifact or another domino, or a copy made by an effect).
func is_temporary() -> bool:
	return origin != "collection" or extra_ephemeral


## How the level differs from the natural one: "t" upgraded for this battle only, "p" upgraded for good, "" none (and for a downgrade).
func level_kind() -> String:
	var lv := level()
	if base_level >= 0 and lv > base_level:
		return "t"
	return "p" if lv > 1 and origin == "collection" else ""


func get_state() -> Dictionary:
	var saved_specs := []
	for sp in self.specs:
		saved_specs.append({"lo": sp.lo, "hi": sp.hi, "stability": sp.stability})
	return {
		"id": data.id if data != null else -1,
		"lv": level(), "a": a, "b": b, "rolled": rolled,
		"origin": origin, "ht": hand_turn, "ang": ang,
		"specs": saved_specs, "pin": pin, "mk": mark, "mn": mark_n, "uptick": uptick_total, "xe": extra_ephemeral,
		"tmp": [tmp[0], tmp[1]], "perm": [perm[0], perm[1]], "bl": base_level,
	}


## Restore all mutable battle state. The definition is reconstructed from the catalogue by the owning Game.
func set_state(s: Dictionary) -> void:
	if data != null and s.has("lv"):
		data = data.at_level(clampi(int(s.lv), 0, data.max_level()))
	if s.has("specs"):
		specs.clear()
		for sp in s.specs:
			specs.append(PipSpec.new(int(sp.lo), int(sp.hi), str(sp.stability)))
	if data != null and data.is_garbage() and data.pips.size() == 2:
		specs = [data.pips[0].copy(), data.pips[1].copy()]      # old saves have Garbage as 0|0
	set_current(0, int(s.get("a", a)))
	set_current(1, int(s.get("b", b)))
	rolled = bool(s.get("rolled", false))
	origin = str(s.get("origin", origin))
	hand_turn = int(s.get("ht", hand_turn))
	ang = int(s.get("ang", ang))
	pin = str(s.get("pin", "")) if str(s.get("pin", "")) in ["top", "bottom"] else ""
	mark = str(s.get("mk", ""))
	mark_n = int(s.get("mn", 0))
	if mark_n <= 0 or not ["burned", "electrified", "frostbite", "petrified"].has(mark):
		mark = ""
		mark_n = 0
	uptick_total = maxi(0, int(s.get("uptick", 0)))
	extra_ephemeral = bool(s.get("xe", false))
	var t: Array = s.get("tmp", [false, false])
	var pm: Array = s.get("perm", [uptick_total > 0, uptick_total > 0])
	tmp = [bool(t[0]), bool(t[1])]
	perm = [bool(pm[0]), bool(pm[1])]
	base_level = int(s.get("bl", -1))


func copy():
	var c = get_script().new(data)
	for i in 2:
		c.specs[i] = specs[i].copy()
	c.a = a
	c.b = b
	c.rolled = rolled
	c.origin = origin
	c.hand_turn = hand_turn
	c.ang = ang
	c.pin = pin
	c.uptick_total = uptick_total
	c.extra_ephemeral = extra_ephemeral
	c.tmp = [tmp[0], tmp[1]]
	c.perm = [perm[0], perm[1]]
	c.base_level = base_level
	return c
