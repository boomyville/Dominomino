extends RefCounted
## Where a number in a domino's text comes from. An effect that works its number out from the pips (2 x the higher pip,
## the product of the two pips ...) is written with little dice instead of the finished number, and the finished number
## follows in brackets:   Deal 2 x [die 6] (12) damage.     Gain [die 3] x [die 4] (12) shield.
## (Statuses such as Fury or Power are in the number in brackets, not in the dice.)
##
## The dice show the pips of the domino as it is now. Before the battle rolls the pips of an unstable or volatile half
## (the library, the rewards), one die shows a single value for the whole range, so the text stays short:
##   the higher pip   the highest the pips can be    the lower pip   the lowest the pips can be
##   total, difference or product   the average of each half, rounded up
## The picture of the domino itself still shows the ranges.
##
## The dice are images/domino_pips/die_0.png .. die_6.png (13 x 13, Icons.DIE_SIZE). The die of "the higher pip" has a green arrow up
## in its corner (die_N_hi.png), the die of "the lower pip" a red arrow down (die_N_lo.png). Without the pictures the pip is
## written as a number.

const Icons = preload("res://scripts/icons.gd")
const PipMetric = preload("res://scripts/pip_metric.gd")

## false: an effect that simply adds up the pips (the most common one) keeps its plain number, as before.
const DICE_FOR_TOTAL := true
## How an effect's number follows s (the pips used): see effect.gd.
const SCALED := ["S", "L", "C", "F"]

static var _num_re: RegEx = null
static var _die_re: RegEx = null


## Does the number of this effect come from the pips (and so get dice)?
static func applies(e) -> bool:
	if not e.has_number() or not SCALED.has(e.mode):
		return false
	if (e.mode == "S" or e.mode == "L") and is_zero_approx(e.a):
		return false                      # a fixed amount
	if e.mode != "S" and e.mode != "L" and is_zero_approx(e.a):
		return false
	return DICE_FOR_TOTAL or e.src != "sum"


## The two pips the dice show for a domino and a kind of number (see the top of the file).
static func pips_of(src: String, d) -> Vector2i:
	if not d.unsettled():
		return Vector2i(d.a, d.b)
	var x = d.specs[0]
	var y = d.specs[1]
	match src:
		"max":
			return Vector2i(x.hi, y.hi)
		"min":
			return Vector2i(x.lo, y.lo)
	return Vector2i(ceili((x.lo + x.hi) / 2.0), ceili((y.lo + y.hi) / 2.0))


## The number s (the pips used) that goes with those dice.
static func size_of(src: String, d) -> int:
	var p := pips_of(src, d)
	return PipMetric.of(src, p.x, p.y)


## One die as a text token. mark is "hi" (the higher pip, arrow up), "lo" (the lower pip, arrow down) or "".
static func _die(n: int, mark: String = "") -> String:
	n = clampi(n, 0, 6)
	var plain := "die_%d" % n
	if mark != "" and Icons.exists("%s_%s" % [plain, mark]):
		return ":%s_%s:" % [plain, mark]
	return ":%s:" % plain if Icons.exists(plain) else str(n)


static func _n(f: float) -> String:
	return str(int(roundf(f))) if is_equal_approx(f, roundf(f)) else str(snappedf(f, 0.01))


## The sum written out: "2 x [6]", "[3] x [4]", "([5] - [2]) / 2 (rounded up) + 1" ...  (dice are ":die_N:" tokens).
static func formula(e, d) -> String:
	var p := pips_of(e.src, d)
	var hi := maxi(p.x, p.y)
	var lo := mini(p.x, p.y)
	var expr := ""
	var needs_brackets := false
	match e.src:
		"max":
			expr = _die(hi, "hi")
		"min":
			expr = _die(lo, "lo")
		"diff":
			expr = "%s - %s" % [_die(hi), _die(lo)]
			needs_brackets = true
		"prod":
			expr = "%s x %s" % [_die(p.x), _die(p.y)]
		_:
			expr = "%s + %s" % [_die(p.x), _die(p.y)]
			needs_brackets = true
	var inner := "(%s)" % expr if needs_brackets else expr
	var t := expr
	match e.mode:
		"C":
			t = "%s / %s (rounded up)" % [inner, _n(e.a)]
		"F":
			t = "%s / %s (rounded down)" % [inner, _n(e.a)]
		_:
			if not is_equal_approx(e.a, 1.0):
				t = "%s x %s" % [_n(e.a), inner]
	if not is_zero_approx(e.b):
		t += (" + %s" % _n(e.b)) if e.b > 0.0 else (" - %s" % _n(-e.b))
	return t


## The numbers an effect's text may show for its base number: the number itself, or what an attack of that size really
## deals (Fury, Power ... included).
static func _shown_numbers(game, e, base: int) -> Array:
	var out := [base]
	if e.is_attack():
		out.append(e.attack_value(game, base))
	return out


## An s that gives another number than s does (so the numbers that follow the pips can be told from the others), or -1.
static func _other_size(e, s: int) -> int:
	var v: int = e.value(s)
	for k in range(1, 41):
		if e.value(s + k) != v:
			return s + k
	return -1


## The line of an effect with its dice (the same as shown_text() for an effect that has none).
static func rich_text(game, e, d) -> String:
	if not applies(e):
		return e.shown_text(game, d)
	var s := size_of(e.src, d)
	var other := _other_size(e, s)
	if other < 0:
		return e.shown_text(game, d)
	var now: String = e.text_for(game, d, s)
	var then: String = e.text_for(game, d, other)
	if _num_re == null:
		_num_re = RegEx.new()
		_num_re.compile("\\d+")
	var mine := _num_re.search_all(now)
	var theirs := _num_re.search_all(then)
	if mine.size() != theirs.size():
		return e.shown_text(game, d)
	var shown := _shown_numbers(game, e, e.value(s))
	for i in mine.size():
		var x: String = mine[i].get_string()
		if x != theirs[i].get_string() and shown.has(int(x)):
			return now.substr(0, mine[i].get_start()) + "%s (%s)" % [formula(e, d), x] + now.substr(mine[i].get_end()) + e.link_suffix(game, d)
	return e.shown_text(game, d)


## [{k: icon, text}] for every effect of a domino, like game.fx_entries(), with dice.
static func entries(game, d) -> Array:
	var out := []
	for e in d.data.effects:
		out.append({"k": e.icon(), "text": rich_text(game, e, d)})
	return out


## The number of effect i for a template ({0} the number worked out, {v0} the base number) with its dice, or "" when
## that number does not come from the pips (the plain number is used then).
static func rich_value(game, d, i: int, base: bool) -> String:
	if i >= d.data.effects.size():
		return ""
	var e = d.data.effects[i]
	if not applies(e):
		return ""
	var s := size_of(e.src, d)
	var v: int = e.value(s)
	if base:
		return "%s (%d)" % [formula(e, d), v]
	var c: String = e.caption_for(game, d, s)
	if not c.is_valid_int() or not _shown_numbers(game, e, v).has(int(c)):
		return ""
	return "%s (%s)" % [formula(e, d), c]


## Write text with ":die_N:" (":die_N_hi:", ":die_N_lo:") tokens into a RichTextLabel (the dice as 10 x 10 pictures).
static func append(rt: RichTextLabel, text: String) -> void:
	if _die_re == null:
		_die_re = RegEx.new()
		_die_re.compile(":(die_\\d(?:_hi|_lo)?):")
	var pos := 0
	for m in _die_re.search_all(text):
		rt.append_text(text.substr(pos, m.get_start() - pos))
		var name: String = m.get_string(1)
		rt.add_image(Icons.texture(name), Icons.size_of(name), Icons.size_of(name))
		pos = m.get_end()
	rt.append_text(text.substr(pos))
