extends RefCounted
## The short way the "Create a domino" window writes the number of an effect, in one box:
##   7        always 7                       p        the pips added up
##   p+2      pips plus 2                    2p-1     twice the pips, minus 1
##   p/3+1    a third, rounded up, plus 1    p//3     a third, rounded down
##   ~1.5p    1.5 per pip, rounded           (empty)  no number
## parse() gives the readable effect keys (domino_schema.gd), format() is the reverse.

const KEYS := ["scaling", "per_pip", "pips_per_point", "plus", "amount"]
const NONE := "-"        # in a list per level: the domino does not have the effect on that level
const YES := "yes"       # in a list per level: an effect without a number is there

static var _fixed_re: RegEx = null
static var _pips_re: RegEx = null


static func _setup() -> void:
	if _fixed_re != null:
		return
	_fixed_re = RegEx.new()
	_fixed_re.compile("^-?\\d+(\\.\\d+)?$")
	_pips_re = RegEx.new()
	# 1: ~   2: per pip   3: "/" or "//"   4: pips per point   5: plus
	_pips_re.compile("^(~)?(-?\\d*\\.?\\d+)?p(?:(//|/)(\\d*\\.?\\d+))?([+-]\\d+(?:\\.\\d+)?)?$")


static func _n(s: String):
	var f := s.to_float()
	return int(f) if is_equal_approx(f, roundf(f)) else f


## The keys for what was typed ({} for an empty box or "yes"), or null when it is not understood.
static func parse(text: String):
	_setup()
	var t := text.replace(" ", "").to_lower()
	if t == "" or t == YES:
		return {}
	if _fixed_re.search(t) != null:
		return {"scaling": "fixed", "amount": _n(t)}
	var m := _pips_re.search(t)
	if m == null:
		return null
	var rounded := m.get_string(1) == "~"
	var per := m.get_string(2)
	var div := m.get_string(3)
	var plus = _n(m.get_string(5)) if m.get_string(5) != "" else 0
	if div != "":
		# "2p/3" would be two different scalings at once
		if per != "" or rounded or m.get_string(4).to_float() <= 0.0:
			return null
		return {"scaling": "divided_up" if div == "/" else "divided_down", "pips_per_point": _n(m.get_string(4)), "plus": plus}
	return {"scaling": "rounded" if rounded else "linear", "per_pip": _n(per) if per != "" else 1, "plus": plus}


static func _s(v) -> String:
	var f := snappedf(float(v), 0.01)
	return str(int(f)) if is_equal_approx(f, roundf(f)) else str(f)


static func _plus(v) -> String:
	if is_zero_approx(float(v)):
		return ""
	return ("+" if float(v) > 0 else "") + _s(v)


## The text for a readable effect ("" when it has no number).
static func format(e: Dictionary) -> String:
	match str(e.get("scaling", "")):
		"fixed":
			return _s(e.get("amount", 0))
		"linear", "rounded":
			var per := float(e.get("per_pip", 1))
			var head := "" if is_equal_approx(per, 1.0) else _s(per)
			return ("~" if e.scaling == "rounded" else "") + head + "p" + _plus(e.get("plus", 0))
		"divided_up":
			return "p/" + _s(e.get("pips_per_point", 1)) + _plus(e.get("plus", 0))
		"divided_down":
			return "p//" + _s(e.get("pips_per_point", 1)) + _plus(e.get("plus", 0))
	return _s(e["amount"]) if e.has("amount") else ""


## The effect with the number replaced by the parsed keys.
static func put(e: Dictionary, parsed: Dictionary) -> Dictionary:
	var out := {"type": e.get("type", "damage")}
	out.merge(parsed)
	for k in e:
		if k != "type" and not KEYS.has(k):
			out[k] = e[k]
	return out


## One step up or down: the fixed number, or the "plus" of a pip formula. Text that is not understood stays.
static func step(text: String, by: int) -> String:
	var p = parse(text)
	if p == null or p.is_empty():
		return text
	var key := "amount" if p.scaling == "fixed" else "plus"
	p[key] = p[key] + by
	return format(p)


## The comma list of a list per level -> {"values": [...]} or {"error": why not}. count: how many levels the domino has.
static func parse_list(text: String, count: int, numbered: bool) -> Dictionary:
	var parts := text.split(",")
	if parts.size() != count:
		return {"error": "needs %d values (%d commas), it has %d" % [count, count - 1, parts.size()]}
	var out := []
	for i in parts.size():
		var t := parts[i].strip_edges().to_lower()
		var ok: bool = t == NONE or (t != "" and parse(t) != null and ((t != YES) if numbered else t == YES))
		if not ok:
			return {"error": "value %d (\"%s\") is not %s" % [i + 1, t, "a number such as 5, p+2, p/3 or -" if numbered else "yes or -"]}
		out.append(t)
	return {"values": out}
