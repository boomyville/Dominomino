extends RefCounted
## How strong a domino is, in "damage points", so dominoes can be compared and balanced. The weights say how many
## damage points one unit of each effect is worth. The score of a domino divided by what it costs in energy (its
## pip total) should be about the same for dominoes of the same rarity: that is what tests/test_balance.gd
## checks, and tools/balance_report.gd prints a table of every domino. When you add a domino, run the report.

const Link = preload("res://scripts/effects/link.gd")

## Damage points per unit.
const WEIGHT := {
	"dmg": 1.0, "hit": 1.0, "shield": 0.9, "maxs": 1.5, "heal": 0.8, "draw": 2.0, "tutor": 3.0,
	"power": 4.0, "boost": 1.0, "fury": 1.8, "impE": 1.5, "impS": -1.5, "selfdmg": -1.2,
	"energy": -1.5, "gen": 1.0, "life": 10.0, "paylife": -10.0,
	"regen": 1.5, "thorns": 1.5, "invincibility": 3.0, "haste": 4.0, "echo": 4.0, "enfeebleE": 1.0, "vulnerableE": 2.0, "stunE": 4.0,
	"enhance": 2.0, "vigour": 3.0, "overdrive": 8.0, "burnE": 1.0, "poisonE": 1.5, "paralysisE": 2.0, "frozenE": 1.0,
	"addhand": 2.0, "drawattack": 2.0, "berserk": -2.5, "gain": 1.5,
}
## Flat points for effects with no number.
const FLAT := {"endturn": -3.0, "playedpips": 12.0}

## Target damage points per energy, by tier (the rarity; a weapon domino uses the tier of its weapon, and should be a
## little better than a regular domino of that rarity). A condition, or ephemeral, is allowed a stronger domino.
const TARGET := {"c": 1.4, "u": 2.0, "r": 3.0}
const WEAPON_BONUS := 1.2
const CONDITION_BONUS := 1.2
const EPHEMERAL_BONUS := 1.3
const BAND := 0.35         # a domino may be this far (as a share) above or below its target


## The score of a domino at the pips it has. While a pip is still a range (unstable, volatile) it is the average
## over every value the pips can take.
static func score(d) -> float:
	if not d.unsettled():
		return _score_at(d, d.a, d.b)
	var sum := 0.0
	var n := 0
	for x in range(d.specs[0].lo, d.specs[0].hi + 1):
		for y in range(d.specs[1].lo, d.specs[1].hi + 1):
			sum += _score_at(d, x, y)
			n += 1
	return sum / n


static func _score_at(d, a: int, b: int) -> float:
	var total := 1.0 if d.data.top else 0.0          # starting on top of the stack is worth a little
	for e in d.data.effects:
		total += effect_score(e, d, a, b)
	return total


## An effect chained to something (link.gd) is worth its number as if it were alone, times how many there usually are of what it
## counts: about 8 shield, 7 Fury (a bit less when you turn it into shield), 2.5 skills in a hand, 1.6 attacks played in a turn,
## 2 times you were hit, the pips (2 plus the ones of this domino), about 2 attacks of a hand discarded (and lost), 1.5 dominoes you
## choose to discard (at most about 5 are worth discarding for shield) ...
static func _linked_score(e, d, a: int, b: int, s: int) -> float:
	var times := 1.0
	if e.per == "pips":
		var own: int = (1 if a == e.link_pip else 0) + (1 if b == e.link_pip else 0)
		times = own + 2.0
	elif e.per != "":
		times = Link.expect(e.per) if e.per != "fury" else 5.6
	else:
		var src = d.data.effects[e.link]
		match src.kind:
			"discard":
				if src.pick == "type":
					times = 2.0
				else:
					times = minf(5.0 if src.pick == "any" else float(src.count), 5.0) * 0.6 if e.kind == "shield" else 1.5
			"loseFury":
				times = 5.6
			_:
				times = 1.5
	if e.kind == "maxs" and (e.per == "fury" or (e.link >= 0 and d.data.effects[e.link].kind == "loseFury")):
		return 0.0                                                         # (the max shield was never counted)
	var keep: int = e.link_n
	e.link_n = 1
	var one := effect_score_alone(e, d, a, b, s)
	e.link_n = keep
	return one * times


## The score of an effect without its chain: what effect_score() does for any plain effect.
static func effect_score_alone(e, _d, _a: int, _b: int, s: int) -> float:
	var n: float = e.value(s) if e.mode != "N" else 1.0
	return n * WEIGHT.get(e.kind, 0.0)


## What marking your own dominoes costs: 2 for each domino marked, whatever the mark (a guess to be balanced by playing).
static func _mark_cost(e) -> float:
	var dominoes: float = 2.0 if e.pick == "all" or e.pick == "any" or e.pick == "type" else float(e.count)
	return 2.0 * dominoes


static func effect_score(e, d, a: int, b: int) -> float:
	var s: int = load("res://scripts/pip_metric.gd").of(e.src, a, b)
	if e.link >= 0 or e.per != "":
		return _linked_score(e, d, a, b, s)
	match e.kind:
		"foediscard":
			return 8.0 * e.count if e.pick == "planned" else 4.0 * e.count      # a planned domino is a turn of its action lost
		"upgrade":
			if e.pick == "all":
				return 16.0 if e.scope == "hand+stack" else 8.0           # about 4 hand dominoes (and the stack) each a bit better
			return 22.0 if e.pick == "any" else (4.0 if e.pick == "random" else 4.5) * e.count     # each upgrade is worth about 4 to 5
		"discard":
			match e.pick:
				"random":
					return -2.0 * e.count
				"choose":
					return -1.0 * e.count
				"all":
					return -2.0
				"type":
					return -6.0                                           # about 2 attacks in hand, and they are lost
			return 0.0                                                    # you may discard (up_to, any): what it gives is the effects chained to it
		"reroll":
			return {"all": 1.0, "choose": 0.8}.get(e.pick, 0.5)
		"uptick":
			return 2.0 * e.value(s) * (2.5 if e.pick == "all" else float(e.count))
		"mark":
			return -_mark_cost(e)
		"dmgdbl":
			return e.value(s) * 1.5                                       # doubled about half of the time
		"breakshield":
			return 3.0                                                    # about 3 shield of the enemy's
		"loseFury":
			return 0.0                                                    # what it gives is the effects chained to it
		"replay":
			return 5.5 * e.count * e.times * (0.7 if e.pick == "equipment" else 0.9)
		"loseShield":
			return -4.0
		"ddAtk", "ddSkl", "ddNonAtk", "ddNonSkl":
			# about half of what is drawn is kept: each is worth a draw, plus the damage it deals
			return e.value(s) * 0.5 * (WEIGHT["draw"] + e.kept_damage)
		"makeFree":
			return 5.0            # a few energy saved
		"downtick":
			return 0.0            # neither help nor harm by itself
		"recall":
			return e.count * WEIGHT["draw"]
		"shieldFirst":
			return e.value(s) * WEIGHT["shield"] * 0.6                    # the first domino of the turn about 60% of the time it is played
		"handDmg":
			return maxf(0.0, e.value(s) - 3.0)                            # about 3 other dominoes in your hand
		"shieldPct":
			return e.value(s) / 100.0 * 7.0 * WEIGHT["shield"]            # about 7 shield to start with
		"doubled":
			return 7.0 * e.value(s)                                       # the next attack hits twice as hard (about 7 more damage)
		"fortitude":
			return 3.0 * e.value(s)                                       # every shield you gain from now on
		"vulnerableS":
			return -1.0 * minf(e.value(s), 4.0)
		"waitDmg":
			return e.value(s) + e.per_turn * 1.5                          # it waits about 1.5 turns
		"copySelf":
			return 1.5 * e.copies
		"execute":
			return 40.0 if e.value(s) >= 99 else 12.0 * e.value(s)           # the enemy has less HP than you: a sure finish
		"unlessFatal":
			return -20.0 if e.value(s) >= 99 else -2.5 * e.value(s)
		_:
			if FLAT.has(e.kind):
				return FLAT[e.kind]
			var n: float = e.value(s) if e.mode != "N" else 1.0
			if e.kind == "hit":
				n *= e.hits
			if e.kind == "tutor" and e.mode == "N":
				n = 1.0
			return n * WEIGHT.get(e.kind, 0.0)


## Points per energy. A domino with no cost has its score as is.
static func ratio(d) -> float:
	var span: Vector2i = d.total_span()
	var cost := maxf(1.0, (span.x + span.y) / 2.0)
	return score(d) / cost


## The ratio a domino of this kind should have (rarity, condition and ephemeral change it).
static func target(data) -> float:
	var t: float = TARGET.get(data.tier, 1.4)
	if data.rarity == "w":
		t *= WEAPON_BONUS
	if data.condition != null and data.condition.id != "":
		t *= CONDITION_BONUS
	if data.ephemeral:
		t *= EPHEMERAL_BONUS
	return t
