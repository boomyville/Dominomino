extends RefCounted
## A random domino for the "Create a domino" window (the Random button). You choose the rarity, attack or skill and the
## two pips; this picks the effects, their numbers, sometimes a play condition or a drawback, and (optionally) writes
## out every upgrade level and the downgrade with random changes. The result is a readable row (see domino_schema.gd)
## the window loads into its form, so you can name it, change anything and Save it into dominoes.json.
##
## Balance: a domino is worth about POWER[rarity] * (1.1 * pips + 3) damage. Each effect has a WORTH (the damage one
## point of it is worth), so the budget turns into numbers. A condition makes the domino stronger, a drawback pays
## for more. It is a starting point, not a balanced design: check the numbers on the card before you save it.

const DominoSchema = preload("res://scripts/domino_schema.gd")
const DominoData = preload("res://scripts/domino_data.gd")

const RARITIES := ["common", "uncommon", "rare", "legendary"]
const TYPES := ["attack", "skill"]

const POWER := {"common": 1.0, "uncommon": 1.5, "rare": 2.1, "legendary": 2.5}
## Chance of a second effect, and of a third.
const SECOND := {"common": 0.35, "uncommon": 0.5, "rare": 0.6, "legendary": 0.6}
const THIRD := {"common": 0.0, "uncommon": 0.1, "rare": 0.25, "legendary": 0.3}
const CONDITION_CHANCE := 0.2
const DRAWBACK_CHANCE := 0.2
const FLAT_CHANCE := 0.2

## Effects with a number. worth: the damage one point is worth. style: how the number is usually written:
##   big   (rounded: per_pip * pips + plus, numbers like damage)      mid   (rounded, smaller numbers: fury, impair)
##   small (a few points: fixed, or pips divided down)                per   (fixed amount per thing counted)
##   hits  (multi_hit: the number is per hit)
const EFFECTS := {
	"damage": {"kind": "attack", "worth": 1.0, "style": "big"},
	"multi_hit": {"kind": "attack", "worth": 1.0, "style": "hits"},
	"damage_double_vs_no_shield": {"kind": "attack", "worth": 1.5, "style": "big"},
	"damage_per_pip": {"kind": "attack", "worth": 2.5, "style": "per"},
	"damage_per_type_in_hand": {"kind": "attack", "worth": 3.0, "style": "per"},
	"damage_per_type_played": {"kind": "attack", "worth": 2.5, "style": "per"},
	"shield": {"kind": "skill", "worth": 0.85, "style": "big"},
	"heal": {"kind": "skill", "worth": 1.0, "style": "big"},
	"boost_next_attack": {"kind": "skill", "worth": 0.9, "style": "big"},
	"fury": {"kind": "skill", "worth": 2.0, "style": "mid"},
	"impair_enemy": {"kind": "skill", "worth": 2.2, "style": "mid"},
	"max_shield": {"kind": "skill", "worth": 3.0, "style": "small"},
	"power": {"kind": "skill", "worth": 7.0, "style": "small"},
	"draw": {"kind": "skill", "worth": 3.0, "style": "small"},
	"draw_attacks": {"kind": "skill", "worth": 3.5, "style": "small"},
	"gain_energy": {"kind": "skill", "worth": 3.5, "style": "small"},
}
## Effects with no number of their own: what they cost from the budget.
const FLAT := {
	"reroll_all": 3.0, "reroll_choice": 2.0, "find_in_stack": 5.0, "uptick_pips": 4.0, "break_shield": 4.0,
}
## The rows of the flat effects whose name is not a type of its own.
const FLAT_ROWS := {
	"reroll_all": {"type": "reroll", "pick": "all"},
	"reroll_choice": {"type": "reroll", "pick": "choose", "count": 1},
	"uptick_pips": {"type": "uptick", "pick": "choose", "count": 1, "scaling": "fixed", "amount": 1},
}
## Drawbacks: the effect, and the damage it pays for.
const DRAWBACKS := [
	{"effect": {"type": "self_damage", "scaling": "fixed", "amount": 2}, "pays": 3.0},
	{"effect": {"type": "self_damage", "scaling": "fixed", "amount": 3}, "pays": 4.5},
	{"effect": {"type": "discard", "pick": "random", "count": 1}, "pays": 3.0},
	{"effect": {"type": "discard", "pick": "choose", "count": 1}, "pays": 2.0},
	{"effect": {"type": "impair_self", "scaling": "fixed", "amount": 2}, "pays": 3.0},
	{"effect": {"type": "lose_energy", "scaling": "fixed", "amount": 1}, "pays": 3.5},
	{"effect": {"type": "end_turn"}, "pays": 3.0},
]
## Effects that are bad for you: upgrades leave their numbers alone.
const HARMFUL := ["self_damage", "discard", "impair_self", "lose_energy", "end_turn", "pay_life"]
## Play conditions and how much stronger they make the domino. "skill_only": cannot be on an attack.
const CONDITIONS := {
	"played_0_or_fewer_this_turn": 1.2, "hand_has_4_or_more": 1.15, "shield_below_1": 1.2, "hp_50_percent_or_less": 1.5,
	"turn_1_or_earlier": 1.6, "turn_2_or_later": 1.1, "enemy_shield_1_or_more": 1.3, "0_or_fewer_attacks_in_hand": 1.25,
	"skills_played_0_or_fewer_this_turn": 1.3, "hp_lost_0_or_fewer_times_this_battle": 1.35,
	"attacks_played_0_or_fewer_this_turn": 1.2, "attacks_played_1_or_more_this_turn": 1.2, "skills_played_1_or_more_this_turn": 1.2,
	"last_1_played_were_attacks": 1.3, "last_1_played_were_skills": 1.3, "0_or_fewer_skills_in_hand": 1.3,
	"enemy_shield_below_1": 1.15, "enemy_intends_1_or_more_damage": 1.2, "enemy_hp_50_percent_or_less": 1.4,
	"played_2_or_more_this_turn": 1.35, "played_1_or_fewer_this_turn": 1.15, "hand_has_2_or_fewer": 1.35,
	"turn_3_or_later": 1.2, "stack_has_3_or_fewer": 1.5, "shield_5_or_more": 1.25, "hp_lost_2_or_more_times_this_battle": 1.4,
}
const SKILL_ONLY_CONDITIONS := ["0_or_fewer_attacks_in_hand"]
## Small extras an upgrade can add.
const BONUSES := [
	{"type": "draw", "scaling": "fixed", "amount": 1},
	{"type": "shield", "scaling": "fixed", "amount": 3},
	{"type": "heal", "scaling": "fixed", "amount": 2},
	{"type": "fury", "scaling": "fixed", "amount": 1},
	{"type": "max_shield", "scaling": "fixed", "amount": 1},
]
## Restrictions a downgrade can add, when the domino has no condition yet.
const RESTRICTIONS := ["hand_has_4_or_more", "turn_2_or_later", "shield_below_1", "hp_lost_0_or_fewer_times_this_battle", "played_0_or_fewer_this_turn"]

const ADJECTIVES := ["Iron", "Ember", "Hollow", "Swift", "Grim", "Lucky", "Silent", "Storm", "Thorn", "Gilded", "Feral",
		"Frost", "Ashen", "Wild", "Crooked", "Bright", "Rusty", "Mirror", "Shadow", "Bone"]
const ATTACK_NOUNS := ["Strike", "Slash", "Blow", "Fang", "Cleave", "Jab", "Smash", "Lunge", "Rend", "Volley", "Sting"]
const SKILL_NOUNS := ["Ward", "Focus", "Guard", "Insight", "Rally", "Mantra", "Tonic", "Gambit", "Rite", "Trick", "Charm"]


## opts: "levels" (true: write out the upgrades and the downgrade, false: let the game work them out),
## "condition" (true: may add a play condition). Returns a readable row with an empty name.
static func generate(rarity: String, type: String, left: int, right: int, opts: Dictionary = {},
		rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if not POWER.has(rarity):
		rarity = "common"
	left = clampi(left, 0, 6)
	right = clampi(right, 0, 6)
	var s := left + right
	var budget: float = POWER[rarity] * (1.1 * s + 3.0) * rng.randf_range(0.9, 1.1)
	var row := {"name": "", "rarity": rarity, "pips": [left, right], "condition": "always"}

	if opts.get("condition", true) and rng.randf() < CONDITION_CHANCE:
		var pool := []
		for c in CONDITIONS:
			if type == "attack" and SKILL_ONLY_CONDITIONS.has(c):
				continue
			pool.append(c)
		var cond: String = pool[rng.randi() % pool.size()]
		row["condition"] = cond
		budget *= CONDITIONS[cond]

	var tail := []          # drawbacks and no-number effects go after the main ones
	if rng.randf() < DRAWBACK_CHANCE:
		var db: Dictionary = DRAWBACKS[rng.randi() % DRAWBACKS.size()]
		tail.append(db.effect.duplicate(true))
		budget += db.pays
	var flat := ""
	if rng.randf() < FLAT_CHANCE:
		var names := FLAT.keys()
		flat = names[rng.randi() % names.size()]
		if budget - FLAT[flat] >= 3.0:
			budget -= FLAT[flat]
		else:
			flat = ""

	# the main effects: the first is of the chosen type, the others are skills (an attack can also take a second attack)
	var count := 1
	if rng.randf() < SECOND[rarity]:
		count = 2
		if rng.randf() < THIRD[rarity]:
			count = 3
	var shares := [1.0]
	if count == 2:
		var a := rng.randf_range(0.55, 0.75)
		shares = [a, 1.0 - a]
	elif count == 3:
		var a := rng.randf_range(0.45, 0.6)
		var b := rng.randf_range(0.2, 0.3)
		shares = [a, b, 1.0 - a - b]
	var used := []
	var effects := []
	for i in count:
		var pool := []
		for t in EFFECTS:
			if used.has(t):
				continue
			var kind: String = EFFECTS[t].kind
			if i == 0 and kind != type:
				continue
			if type == "skill" and kind == "attack":
				continue
			if i > 0 and kind == "attack" and rng.randf() < 0.7:
				continue          # most second effects of an attack are skills (damage + shield, damage + draw ...)
			pool.append(t)
		if pool.is_empty():
			break
		var picked: String = pool[rng.randi() % pool.size()]
		used.append(picked)
		effects.append(_effect(picked, budget * shares[i], s, rarity, rng))
	if flat != "":
		effects.append(FLAT_ROWS[flat].duplicate() if FLAT_ROWS.has(flat) else {"type": flat})
	effects.append_array(tail)
	row["effects"] = effects
	if opts.get("levels", true):
		var lv := random_levels(row, rng)
		if not lv.is_empty():
			row["levels"] = lv
	return row


## One effect worth `part` damage on a domino whose pips add up to s.
static func _effect(t: String, part: float, s: int, rarity: String, rng: RandomNumberGenerator) -> Dictionary:
	var info: Dictionary = EFFECTS[t]
	var v: float = maxf(1.0, part / info.worth)        # the number the effect should give at these pips
	var e := {"type": t}
	match info.style:
		"big":
			_rounded(e, v, s, rng, 0.25)
		"mid":
			if v < 2.5 or s == 0:
				e["scaling"] = "fixed"
				e["amount"] = maxi(1, roundi(v))
			else:
				_rounded(e, v, s, rng, 0.25)
		"small":
			if s >= 3 and v >= 1.5 and rng.randf() < 0.4:
				var k := rng.randi_range(3, 5)
				e["scaling"] = "divided_down"
				e["pips_per_point"] = k
				e["plus"] = maxi(0, roundi(v - float(s) / k))
			else:
				e["scaling"] = "fixed"
				e["amount"] = maxi(1, roundi(v))
		"hits":
			var hits := 2 if rng.randf() < 0.55 else 3
			if rarity == "rare" or rarity == "legendary":
				hits += rng.randi_range(0, 1)
			var per_hit: float = maxf(1.0, v / hits)
			if per_hit < 2.5 or s == 0:
				e["scaling"] = "fixed"
				e["amount"] = maxi(1, roundi(per_hit))
			else:
				_rounded(e, per_hit, s, rng, 0.25)
			e["hits"] = hits
		"per":
			e["scaling"] = "fixed"
			e["amount"] = maxi(1, roundi(v))
			match t:
				"damage_per_pip":                    # (these are plain damage, chained to something to count: see effects/link.gd)
					e["type"] = "damage"
					e["per"] = "pips"
					e["pip_number"] = rng.randi_range(1, 6)
					e["where"] = "board" if rng.randf() < 0.6 else "hand"
				"damage_per_type_in_hand", "damage_per_type_played":
					e["type"] = "damage"
					e["per"] = ("hand_" if t == "damage_per_type_in_hand" else "played_") + ("attack" if rng.randf() < 0.5 else "skill")
	return e


## "rounded": part of the number from the pips (per_pip, in quarters), the rest as plus.
static func _rounded(e: Dictionary, v: float, s: int, rng: RandomNumberGenerator, step: float) -> void:
	e["scaling"] = "rounded"
	if s == 0:
		e["per_pip"] = 0
		e["plus"] = maxi(1, roundi(v))
		return
	var share := rng.randf_range(0.35, 0.7)
	var per := maxf(step, snappedf(v * share / s, step))
	e["per_pip"] = _tidy(per)
	e["plus"] = maxi(0, roundi(v - per * s))


static func _tidy(x: float):
	return int(x) if is_equal_approx(x, roundf(x)) else x


## The number an effect gives when the pips add up to s (0 for an effect with no number).
static func value(e: Dictionary, s: int) -> float:
	match str(e.get("scaling", "")):
		"linear", "rounded":
			return float(e.get("per_pip", 0)) * s + float(e.get("plus", 0))
		"divided_up":
			return ceilf(s / maxf(1.0, float(e.get("pips_per_point", 1)))) + float(e.get("plus", 0))
		"divided_down":
			return floorf(s / maxf(1.0, float(e.get("pips_per_point", 1)))) + float(e.get("plus", 0))
		"fixed":
			return float(e.get("amount", 0))
	return 0.0


## Change an effect's number by d (its amount, or its plus).
static func _shift(e: Dictionary, d: int) -> void:
	if e.get("scaling", "") == "fixed":
		e["amount"] = int(e.get("amount", 0)) + d
	else:
		e["plus"] = _tidy(float(e.get("plus", 0)) + d)


static func _has_number(e: Dictionary) -> bool:
	return e.has("scaling") and not HARMFUL.has(e.get("type", ""))


## Every level the rarity has, written out with random changes: {"0": {...}, "2": {...}, ...} (readable patches).
## Upgrades raise the helpful numbers by a quarter to almost a half each level and may add a small extra effect (or
## drop the play condition at the top level). The downgrade lowers the numbers, or adds a drawback or a restriction.
static func random_levels(row: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var rarity := str(row.get("rarity", "common"))
	var key: String = DominoSchema.RARITY.get(rarity, "c")
	var top: int = DominoData.MAX_LEVEL.get(key, 1)
	var lowest := 0 if top > 1 or key == "l" else 1
	var s := 0
	for p in row.get("pips", [0, 0]):
		s += int(p) if not (p is Dictionary) else 0
	var base_fx: Array = row.get("effects", [])
	var levels := {}
	var fx: Array = base_fx.duplicate(true)
	var cond := str(row.get("condition", "always"))
	for lv in range(2, top + 1):
		for i in fx.size():
			var e: Dictionary = fx[i]
			if not _has_number(e):
				continue
			var ref: Dictionary = base_fx[i] if i < base_fx.size() else e
			_shift(e, maxi(1, roundi(value(ref, s) * rng.randf_range(0.25, 0.45))))
		var changed_cond := false
		if lv == top and cond != "always" and rng.randf() < 0.5:
			cond = "always"
			changed_cond = true
		elif lv >= 3 and rng.randf() < 0.5:
			var bonus: Dictionary = BONUSES[rng.randi() % BONUSES.size()].duplicate(true)
			var merged := false
			for e in fx:
				if e.get("type", "") == bonus.type and e.get("scaling", "") == "fixed":
					e["amount"] = int(e.get("amount", 0)) + int(bonus.amount)
					merged = true
					break
			if not merged:
				fx.append(bonus)
		var patch := {"effects": fx.duplicate(true)}
		if changed_cond or cond != str(row.get("condition", "always")):
			patch["condition"] = cond
		levels[str(lv)] = patch
	if lowest == 0:
		levels["0"] = _random_downgrade(row, s, rng)
	var ordered := {}
	var ids := levels.keys()
	ids.sort_custom(func(x, y): return int(x) < int(y))
	for id in ids:
		ordered[id] = levels[id]
	return ordered


static func _random_downgrade(row: Dictionary, s: int, rng: RandomNumberGenerator) -> Dictionary:
	var fx: Array = row.get("effects", []).duplicate(true)
	var roll := rng.randf()
	if roll < 0.55:
		var lowered := false
		for e in fx:
			if not _has_number(e):
				continue
			var v0 := value(e, s)
			var d := maxi(1, roundi(v0 * rng.randf_range(0.25, 0.4)))
			if v0 - d >= 1:
				_shift(e, -d)
				lowered = true
		if lowered:
			return {"effects": fx}
	if roll >= 0.8:
		if str(row.get("condition", "always")) == "always":
			return {"condition": RESTRICTIONS[rng.randi() % RESTRICTIONS.size()]}
		if not row.get("ephemeral", false):
			return {"ephemeral": true}
	var db: Dictionary = DRAWBACKS[rng.randi() % DRAWBACKS.size()]
	fx.append(db.effect.duplicate(true))
	return {"effects": fx}


## A name to start from (one that is not taken, if `taken` says which are).
static func random_name(type: String, rng: RandomNumberGenerator, taken: Callable = Callable()) -> String:
	var nouns := ATTACK_NOUNS if type == "attack" else SKILL_NOUNS
	var n := ""
	for attempt in 20:
		n = "%s %s" % [ADJECTIVES[rng.randi() % ADJECTIVES.size()], nouns[rng.randi() % nouns.size()]]
		if not taken.is_valid() or not taken.call(n):
			return n
	return n
