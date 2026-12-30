extends RefCounted
## Counting questions ("how many 6 pip dominoes are there?") are answered by code, never by the model: models guess at
## counts. answer() gives "" for anything it does not fully understand, and that question then goes to the model.

const Dominoes = preload("res://scripts/dominoes.gd")
const DominoAI = preload("res://scripts/ai/domino_ai.gd")

## word in the question -> effect types of a domino
const EFFECTS := {
	"shield": ["shield"], "draw": ["draw", "draw_attacks"], "heal": ["heal"], "damage": ["damage", "multi_hit"], "fury": ["fury"],
	"power": ["power"], "energy": ["gain_energy"], "poison": ["apply_poison_enemy"], "burn": ["apply_burn_enemy"],
	"vulnerable": ["apply_vulnerable_enemy"], "stun": ["apply_stun_enemy"], "discard": ["discard"], "reroll": ["reroll"],
	"upgrade": ["upgrade"], "thorns": ["gain_thorns"],
}
## Words that do not change what is asked. Any other word left over means the question is not understood.
const FILLER := ["how", "many", "much", "which", "what", "list", "show", "me", "all", "the", "a", "an", "are", "is", "there", "r",
		"do", "does", "we", "i", "have", "has", "with", "that", "of", "in", "game", "give", "gives", "grant", "grants", "gain", "gains",
		"deal", "deals", "apply", "applies", "of", "those", "these", "them", "ones", "it", "domino", "dominos", "dominoe", "dominoes", "card", "cards", "total", "currently"]


## listed: the names of the last answer, so "how many of those are rare" narrows it down. It is filled with this answer's.
static func answer(question: String, catalogue: Array, listed: Array = []) -> String:
	var low := question.to_lower().strip_edges()
	if RegEx.create_from_string("^(how many|which|what|list|show)\\b").search(low) == null:
		return ""
	var follow := not listed.is_empty() and RegEx.create_from_string("\\b(those|these|them|ones)\\b").search(low) != null
	if not follow and RegEx.create_from_string("domino|cards?\\b|attacks?\\b|skills?\\b").search(low) == null:
		return ""
	var pip := -1
	var double := []
	var m := RegEx.create_from_string("\\b([0-6])\\s*[|/]\\s*([0-6])\\b").search(low)
	if m != null:
		double = [int(m.get_string(1)), int(m.get_string(2))]
	else:
		m = RegEx.create_from_string("\\b([0-6])[ -]?pips?\\b|\\bpips? (?:of )?([0-6])\\b|\\bwith (?:a )?([0-6])\\b").search(low)
		if m != null:
			pip = int(m.get_string(1) + m.get_string(2) + m.get_string(3))
	if m != null:
		low = low.replace(m.get_string(), " ")
	var type := ""
	var rarity := ""
	var effect := ""
	for word in RegEx.create_from_string("[a-z0-9_]+").search_all(low).map(func(x): return x.get_string()):
		var single: String = word.trim_suffix("s")
		if single == "attack" or single == "skill":
			type = single
		elif ["common", "uncommon", "rare", "legendary", "weapon", "token", "junk"].has(word):
			rarity = word
		elif EFFECTS.has(word) or EFFECTS.has(single):
			effect = word if EFFECTS.has(word) else single
		elif not FILLER.has(word) and word != "pip" and word != "pips":
			return ""
	var names := PackedStringArray()
	var sums := PackedStringArray()
	for i in catalogue.size():
		var r: Dictionary = catalogue[i]
		if follow and not listed.has(str(r.name)):
			continue
		var one := DominoAI.level_one(r)
		var pips: Array = one.get("pips", [])
		if type != "" and Dominoes.make_data(Dominoes.index_of(str(r.name)), Dominoes.TY[Dominoes.index_of(str(r.name))]).type() != type:
			continue
		if rarity != "" and str(r.get("rarity")) != rarity:
			continue
		if effect != "" and not one.get("effects", []).any(func(e): return e is Dictionary and EFFECTS[effect].has(e.get("type"))):
			continue
		var fixed: bool = pips.size() == 2 and pips.all(func(p): return p is int or p is float)
		if not double.is_empty() and not (fixed and [int(pips[0]), int(pips[1])] in [double, [double[1], double[0]]]):
			continue
		if pip >= 0:
			if fixed and int(pips[0]) + int(pips[1]) == pip:
				sums.append(str(r.name))
			if not pips.any(func(p): return (p is int or p is float) and int(p) == pip):
				continue
		names.append(str(r.name))
	var what := " ".join(PackedStringArray([rarity, type, "dominoes"].filter(func(w): return w != "")))
	if effect != "":
		what += " with " + effect
	if pip >= 0:
		what += " with a %d on either half" % pip
	if not double.is_empty():
		what += " with pips %d|%d" % double
	listed.assign(Array(names))
	var out := "%d %s%s" % [names.size(), what, ": " + ", ".join(names) if not names.is_empty() else "."]
	if pip >= 0:
		out += "\nIf you meant pips adding up to %d: %d%s" % [pip, sums.size(), ": " + ", ".join(sums) if not sums.is_empty() else "."]
	return out
