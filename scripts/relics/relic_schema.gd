extends RefCounted
## data/relics.json: the artifacts and weapons as readable rows, turned here into the short rows relics.gd works with.
## {"artifacts": [...], "weapons": [...]}, in the order they are rolled from (keep it: the same seed finds the same things).
## Every key a row can have is in KEYS (weapons: adds, ADD_KEYS); what they mean is in relic.gd.
## errors() says what is wrong with a row, warnings() what is allowed but will not do what it seems to; to_text() writes
## the file (one line per row, keys in KEYS order).

const Dominoes = preload("res://scripts/dominoes.gd")
const ConditionFactory = preload("res://scripts/conditions/condition_factory.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")

const PATH := "res://data/relics.json"
const RARITIES := {"common": "c", "uncommon": "u", "rare": "r"}
## readable key -> the key of the short row
const KEYS := {"name": "n", "rarity": "r", "when": "on", "condition": "if", "action": "do", "amount": "v", "pip": "pip",
		"once_per_turn": "once", "breaks": "breaks", "priority": "prio", "also": "also", "counter": "count",
		"scales_with_counter": "vc", "categories": "categories", "starter": "starter", "event_only": "event_only",
		"weapon_type": "wtype", "adds": "adds", "text": "text"}
const ALSO_KEYS := {"action": "do", "amount": "v"}
const ADD_KEYS := {"domino": "t", "copies": "n", "when": "when", "where": "pos", "unless_played": "unless_played"}

const HOOKS := ["battle", "turn", "turn_end", "play", "victory", "death", "passive"]
## Conditions of relic.gd (any condition id of condition_factory.gd works too).
const CONDITIONS := ["fullShield", "excessShield", "energy4", "noAtkLast", "emptyLast", "spentAll", "pip", "double",
		"lowLives", "every3", "oneLife"]
## Actions of relic.gd (any status kind of effect_status.gd works too).
const ACTIONS := ["energy", "shield", "max_shield", "draw", "heal", "damage", "restack", "max_hp", "life", "revive"]
## What a passive can add to.
const PASSIVES := ["free_wild", "ignore_hand", "max_energy", "max_hp", "rewards", "gems", "shop_discount", "boon_up",
		"bargain", "rewind"]


## The file as written: {"artifacts": [readable rows], "weapons": [...]}. Empty lists when it cannot be read.
static func load_file(path: String = PATH) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("%s cannot be read (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return {"artifacts": [], "weapons": []}
	return _whole(json.data)


## The short rows of one list of the file, with what is wrong reported.
static func rows(file: Dictionary, list: String) -> Array:
	var weapon := list == "weapons"
	var out := []
	for r in file.get(list, []):
		for problem in errors(r, weapon):
			push_error("relics.json, %s (%s): %s" % [list, r.get("name", "?"), problem])
		out.append(to_row(r, weapon))
	return out


static func to_row(r: Dictionary, weapon: bool) -> Dictionary:
	var out := _rename(r, KEYS)
	out["r"] = RARITIES.get(str(r.get("rarity", "")), "c")
	if weapon:
		out["weapon"] = true
	if out.has("also"):
		out["also"] = _rename(out["also"], ALSO_KEYS)
	if out.has("adds"):
		out["adds"] = out["adds"].map(func(a): return _rename(a, ADD_KEYS))
	return out


static func errors(r: Dictionary, weapon: bool) -> Array:
	var out := []
	for key in r:
		if not KEYS.has(key):
			out.append("unknown key \"%s\"" % key)
	for key in ["name", "text"]:
		if str(r.get(key, "")) == "":
			out.append("no %s" % key)
	if not RARITIES.has(str(r.get("rarity", ""))):
		out.append("rarity is common, uncommon or rare")
	if weapon:
		if r.get("adds", []).is_empty():
			out.append("a weapon adds at least one domino")
		for a in r.get("adds", []):
			for key in a:
				if not ADD_KEYS.has(key):
					out.append("unknown key \"%s\" in adds" % key)
			if not Dominoes.has_name(str(a.get("domino", ""))):
				out.append("there is no domino \"%s\"" % a.get("domino", ""))
			if int(a.get("copies", 0)) < 1:
				out.append("copies is 1 or more")
			if not str(a.get("when", "")) in ["battle", "turn"]:
				out.append("when (in adds) is battle or turn")
			if not str(a.get("where", "")) in ["stack", "top", "bottom", "hand"]:
				out.append("where is stack, top, bottom or hand")
		return out
	var hook := str(r.get("when", ""))
	if not HOOKS.has(hook):
		out.append("unknown \"when\": %s" % hook)
	var condition := str(r.get("condition", ""))
	if condition != "" and not CONDITIONS.has(condition) and not ConditionFactory.has(condition):
		out.append("unknown condition: %s" % condition)
	var actions := [str(r.get("action", ""))]
	if r.has("also"):
		actions.append(str(r.also.get("action", "")))
	for act in actions:
		var known: bool = PASSIVES.has(act) if hook == "passive" else ACTIONS.has(act) or StatusEffect.knows(act)
		if not known:
			out.append("unknown action: %s" % act)
	return out


## Allowed, but probably not what was meant.
static func warnings(r: Dictionary, weapon: bool) -> Array:
	var out := []
	if weapon:
		return out
	var hook := str(r.get("when", ""))
	var condition := str(r.get("condition", ""))
	if condition in ["pip", "double", "spentAll"] and hook != "play":
		out.append("that condition asks about the domino just played: it needs \"when\": play")
	if condition == "pip" and not r.has("pip"):
		out.append("pick which pip")
	var mode := str(r.get("counter", {}).get("mode", ""))
	if mode == "up" and hook != "play":
		out.append("a counter that counts up counts dominoes played: it needs \"when\": play")
	if hook == "passive" and (mode != "" or condition != "" or r.has("also") or r.get("breaks", false)):
		out.append("a passive is always on: condition, counter, second action and breaking do nothing")
	if r.get("scales_with_counter", false) and mode != "down":
		out.append("only a counter that counts down can scale the amount")
	return out


## The whole file as it is written to disk.
static func to_text(file: Dictionary) -> String:
	var parts := []
	for list in ["artifacts", "weapons"]:
		var lines: Array = file.get(list, []).map(func(r): return "\t\t" + _line(r))
		parts.append("\t\"%s\": [\n%s\n\t]" % [list, ",\n".join(lines)])
	return "{\n%s\n}\n" % ",\n".join(parts)


static func _line(r: Dictionary) -> String:
	var order := ["name", "rarity", "weapon_type", "categories", "starter", "event_only", "when", "condition", "pip",
			"once_per_turn", "priority", "action", "amount", "also", "counter", "scales_with_counter", "breaks", "adds", "text"]
	for key in r:
		if not order.has(key):
			order.append(key)
	var out := []
	for key in order:
		if r.has(key):
			out.append("%s: %s" % [JSON.stringify(key), _value(r[key])])
	return "{%s}" % ", ".join(out)


static func _value(v) -> String:
	if v is Dictionary:
		var out := []
		for k in v:
			out.append("%s: %s" % [JSON.stringify(k), _value(v[k])])
		return "{%s}" % ", ".join(out)
	if v is Array:
		var items: Array = v.map(_value)
		return "[%s]" % ("," if not v.is_empty() and v[0] is Dictionary else ", ").join(items)
	return JSON.stringify(v)


static func _rename(d: Dictionary, names: Dictionary) -> Dictionary:
	var out := {}
	for key in d:
		out[names.get(key, key)] = d[key]
	return out


## JSON has only decimals: whole numbers become ints again.
static func _whole(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		return v.map(_whole)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _whole(v[k])
		return out
	return v
