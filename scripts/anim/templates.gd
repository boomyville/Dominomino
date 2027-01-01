extends RefCounted
## Animation templates (data/animation_templates.json): sequences with holes. A domino names one and fills the holes, so
## its "animation" is {"template": "melee", "hit": "Slash1"} instead of a list of steps (see actions.gd for the steps).
## A template changes once and every domino that names it follows.
##
## In the steps a string "$key" stands for the value of the param key. A hole left empty ("") drops what needs it: an fx
## step without an effect and without a tint is skipped, and an empty tint is left out.

const FILE := "res://data/animation_templates.json"
const TYPES := ["pose", "fx", "color", "number", "who", "at"]

static var _all := {}


## id -> {name, params, steps, quick}
static func all() -> Dictionary:
	if _all.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary:
			_all = data
		else:
			push_error(FILE + " cannot be read")
	return _all


static func is_ref(value) -> bool:
	return value is Dictionary and value.has("template")


## The params of a reference with the defaults filled in.
static func values(ref: Dictionary) -> Dictionary:
	var out := {}
	for p in all().get(str(ref.get("template", "")), {}).get("params", []):
		out[p.key] = ref.get(p.key, p.default)
	return out


## The steps of an "animation": a list is returned as it is, a template reference is filled in.
static func steps_of(value, quick: bool = false) -> Array:
	if value is Array:
		return value
	if not is_ref(value):
		return []
	var t: Dictionary = all().get(str(value.template), {})
	var v := values(value)
	var out := []
	for step in t.get("quick" if quick else "steps", []):
		var filled = _fill(step, v)
		if filled is Array and str(filled[0]) == "fx" and str(filled[1]) == "" \
				and not (filled.size() > 2 and filled[2].has("tint")):
			continue
		if filled is Array and filled.size() > 2 and filled[2] is Dictionary and filled[2].get("offset") == [0, 0]:
			filled[2].erase("offset")
		out.append(filled)
	var sound := str(value.get("sound", ""))
	if sound != "":
		# a damage sound goes with the hit, any other as the animation starts
		var at := 0
		if sound == "damage":
			at = out.size()
			for i in out.size():
				if str(out[i][0] if out[i] is Array else out[i]) in ["damage_enemy", "damage_player", "hit"]:
					at = i
					break
		out.insert(at, ["sound", sound])
	return out


## What is wrong with a reference, as readable lines.
static func errors(ref: Dictionary) -> Array:
	var id := str(ref.get("template", ""))
	if not all().has(id):
		return ["there is no animation template \"%s\" (%s)" % [id, ", ".join(PackedStringArray(all().keys()))]]
	var params := {}
	for p in all()[id].params:
		params[p.key] = p
	var out := []
	for key in ref:
		if key == "template" or key == "sound":
			continue
		if not params.has(key):
			out.append("animation template \"%s\" has no \"%s\"" % [id, key])
		elif params[key].type == "number" and not (ref[key] is int or ref[key] is float):
			out.append("\"%s\" must be a number" % key)
		elif params[key].type != "number" and not ref[key] is String:
			out.append("\"%s\" must be text" % key)
	return out


static func _fill(node, v: Dictionary):
	if node is String:
		if node.begins_with("$"):
			return _whole(v.get(node.substr(1), ""))
		return node
	if node is Array:
		var out := []
		for item in node:
			out.append(_fill(item, v))
		return out
	if node is Dictionary:
		var out := {}
		for key in node:
			var x = _fill(node[key], v)
			if x is String and x == "":
				continue
			out[key] = x
		return out
	return _whole(node)


## JSON has only decimals: whole numbers are written as ints.
static func _whole(x):
	return int(x) if x is float and x == floorf(x) else x
