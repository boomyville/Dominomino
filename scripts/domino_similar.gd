extends RefCounted
## Which dominoes of the game are much like the one in the "Create a domino" window (to catch near copies). Compared on the
## base domino: mostly which effects it has, then their numbers at its own pips, then the condition and the pips.

const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const PipMetric = preload("res://scripts/pip_metric.gd")

const SHOW := 3
const AT_LEAST := 0.65
const NEAR_COPY := 0.95

var _list := []      # signatures of the catalogue, made on first use


func reset() -> void:
	_list = []


## [{"name", "score" 0..1}], the closest first. skip: the name of the domino being edited.
func find(row: Dictionary, skip: String = "") -> Array:
	if _list.is_empty():
		for r in Dominoes.CATALOGUE:
			var x: Dictionary = DominoSchema.expand(r)
			if not x.get("retired", false):
				_list.append(signature(x))
	var mine := signature(row)
	var out := []
	for other in _list:
		if other.name == skip or other.name == mine.name:
			continue
		var s := score(mine, other)
		if s >= AT_LEAST:
			out.append({"name": other.name, "score": s})
	out.sort_custom(func(a, b): return a.score > b.score if a.score != b.score else a.name < b.name)
	return out.slice(0, SHOW)


static func signature(r: Dictionary) -> Dictionary:
	var pips := []
	var middle := []
	for p in r.get("pips", [0, 0]):
		var v = p
		if p is Dictionary:
			var span: Array = p.values()[0]
			v = (span[0] + span[1]) / 2.0
		elif p is String:
			v = 3
		pips.append(str(p))
		middle.append(int(round(v)))
	pips.sort()
	var effects := []
	for e in r.get("effects", []):
		var s: float = PipMetric.of(DominoSchema.PIPS_USED.get(e.get("pips_used", "sum"), "sum"), middle[0], middle[1])
		effects.append({"type": e.get("type", ""), "value": _value(e, s)})
	return {"name": str(r.get("name", "")), "effects": effects, "pips": pips, "condition": str(r.get("condition", "always"))}


static func _value(e: Dictionary, s: float) -> float:
	match str(e.get("scaling", "")):
		"linear", "rounded":
			return float(e.get("per_pip", 1)) * s + float(e.get("plus", 0))
		"divided_up":
			return ceilf(s / float(e.get("pips_per_point", 1))) + float(e.get("plus", 0))
		"divided_down":
			return floorf(s / float(e.get("pips_per_point", 1))) + float(e.get("plus", 0))
	return float(e.get("amount", 0))


## 0..1. Without a single effect of the same type the answer is 0.
static func score(a: Dictionary, b: Dictionary) -> float:
	var left: Array = b.effects.duplicate()
	var shared := 0
	var close := 0.0
	for e in a.effects:
		for i in left.size():
			if left[i].type == e.type:
				var big: float = maxf(1.0, maxf(absf(e.value), absf(left[i].value)))
				close += clampf(1.0 - absf(e.value - left[i].value) / big, 0.0, 1.0)
				shared += 1
				left.remove_at(i)
				break
	if shared == 0:
		return 0.0
	var types: float = float(shared) / (a.effects.size() + b.effects.size() - shared)
	return 0.55 * types + 0.25 * close / shared + 0.1 * float(a.condition == b.condition) + 0.1 * float(a.pips == b.pips)
