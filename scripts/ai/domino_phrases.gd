extends RefCounted
## Reads a request for a new domino straight into a full row, for the things the model has no way to say: ephemeral,
## wild and volatile pips, amounts that follow the pips, copies. No model, no UI, so tests cover it.

const STATUS := {"invincibility": "gain_invincibility", "impair": "impair_enemy", "vulnerable": "apply_vulnerable_enemy",
		"poison": "apply_poison_enemy", "burn": "apply_burn_enemy", "stun": "apply_stun_enemy", "fury": "fury", "power": "power",
		"thorns": "gain_thorns", "fortitude": "gain_fortitude", "strikepower": "gain_strikepower", "overdrive": "gain_overdrive", "vigour": "gain_vigour", "regen": "gain_regen", "haste": "gain_haste", "echo": "gain_echo", "energy": "gain_energy"}
const N := "(\\d+(?:/\\d+)*)"
const PIP := "(\\d\\s*-\\s*\\d|[0-6]|\\?|wild|x)"


## The two pips in the text ("3|4", "? | 1", "wild then 1", "1-3|4-6" for volatile ones), or [] if there are none.
## "bare": the text is the answer to "which pips?", so any separator will do.
static func pips(text: String, bare: bool = false) -> Array:
	var sep := "\\s*(?:\\||then|and|,|/|&|-|\\s)\\s*" if bare else "\\s*\\|\\s*"
	var m := _find("(?<![\\w/])" + PIP + sep + PIP + "(?![\\w/])", text.to_lower())
	if m == null:
		return []
	var out := []
	for i in [1, 2]:
		var x := m.get_string(i).replace(" ", "")
		if x.contains("-"):
			out.append({"volatile": [int(x.get_slice("-", 0)), int(x.get_slice("-", 1))]})
		elif x == "?" or x == "wild":
			out.append("?")
		else:
			out.append("X" if x == "x" else int(x))
	return out


static func is_ephemeral(text: String) -> bool:
	# "an ephemeral copy" is about the copy, not the domino itself
	return _find("\\b[ae]phemeral\\b(?!(?: temporary)? (?:copy|copies|version))", text.to_lower()) != null


## The parts of the request that were not understood ("" if all were). Filled by read().
static var unknown := ""


## Sentences that only explain what a word means, and things said over several words that the splitting would cut.
static func _whole(low: String, effects: Array) -> String:
	low = _re("(\\d)\\s*/\\s*(?=\\d)").sub(low, "$1/", true)       # "1 / 2/ 3" is one list
	low = low.replace("strike power", "strikepower").replace("palce", "place")
	for explain in ["free is a new status[^.]*\\.?", "once this domino is played[^.()]*(?:\\([^)]*\\))?\\.?",
			"it grants a new status called [a-z]+\\.?", "increases? (?:the )?damage done by [^.]*strike[^.]*\\.?", "\\([^)]*make themselves[^)]*\\)"]:
		low = _re(explain).sub(low, "", true)
	var m := _find("makes? (all attacks?(?: ?\\| ?all)*)(?: dominoe?s?)?(?: in (?:your )?hand)? free", low)
	if m != null:
		var picks: Array = Array(m.get_string(1).split("|")).map(func(x): return "type" if x.contains("attack") else "all")
		effects.append({"type": "make_free", "pick": picks[0] if picks.size() == 1 else picks, "domino_type": "attack"})
		low = low.replace(m.get_string(), "")
	m = _find("pick " + N + " attack dominoe?s? from (?:your )?discard pile and (?:place|put)s? (?:them|it) (?:in|into) (?:your )?((?:stack|hand)(?:/(?:stack|hand))*)", low)
	if m != null:
		var where: Array = Array(m.get_string(2).split("/"))
		effects.append({"type": "recall_attacks", "count": _numbers(m.get_string(1)), "pick": where[0] if where.size() == 1 else where})
		low = low.replace(m.get_string(), "")
	m = _find("downtick ([a-z0-9 /]+?) dominoe?s? ?in ?your hand by (\\d)", low)
	if m != null:
		var picks := []
		var counts := []
		for word in m.get_string(1).split("/"):
			var w := word.strip_edges()
			picks.append("random" if w.contains("random") else ("any" if w == "any" else "choose"))
			counts.append(int(w) if w.is_valid_int() else 1)
		effects.append({"type": "downtick", "scaling": "fixed", "amount": int(m.get_string(2)),
				"pick": picks[0] if picks.size() == 1 else picks, "count": counts[0] if counts.size() == 1 else counts})
		low = low.replace(m.get_string(), "")
	m = _find("appl(?:y|ies) " + N + " fury to (?:the )?(?:user|self) and (?:the )?(?:target|enemy)", low)
	if m != null:
		effects.append(_fixed("fury", _numbers(m.get_string(1))))
		effects.append(_fixed("apply_fury_enemy", _numbers(m.get_string(1))))
		low = low.replace(m.get_string(), "")
	m = _find("the upgraded version is not ephemeral,? (?:and )?all other versions are ephemeral", low)
	if m != null:
		low = low.replace(m.get_string(), "ephemeral until upgraded")
	return low


## A list with one number per level, made to fit the levels of the rarity: extra numbers are dropped, missing ones repeat.
static func fit(effects: Array, levels: int) -> bool:
	var changed := false
	for e in effects:
		for k in e:
			if e[k] is Array and e[k].size() != levels:
				changed = true
				var out: Array = e[k].slice(0, levels)
				while out.size() < levels:
					out.append(out.back())
				e[k] = out
	return changed


## {"effects": [...], "ephemeral": bool} when EVERY part of the text is understood, else {}.
static func read(text: String) -> Dictionary:
	var low := text.to_lower().replace("dmg", "damage")
	var effects := []
	var ephemeral = false        # true, false or one per level
	unknown = ""
	low = _whole(low, effects)
	for part in _re("\\s*(?:[.,;:]|\\band\\b|\\bthen\\b)\\s*").sub(low, "\n", true).split("\n", false):
		var c := _re("^(?:(?:it|which|that|user|also|will|should|the effect is)\\s+)+").sub(part.strip_edges(), "")
		if c == "" or _find("^" + PIP + "\\s*\\|\\s*" + PIP + "$", c) != null or _find("^(?:can you )?(?:please )?(?:make|create|add|design|want|build|new)\\b[^0-9]*\\b(?:domino|attack|skill|card)(?: (?:called|named) .+)?$", c) != null \
				or _find("^(?:called|named) ", c) != null or _find("^pips?\\b", c) != null \
				or _find("^(?:(?:it )?is |its |it's )?(?:an? )?(?:common|uncommon|rare|legendary)(?: domino| attack| skill)?$", c) != null:
			continue
		c = _re("^(?:so|new attack|new skill) ").sub(c, "")
		if c in ["skill", "attack"] or _find("^(?:\\d|\\?) ?[/|] ?(?:\\d|\\?)(?: pips?)?$", c) != null \
				or _find("^(?:create|make) (?:a )?new domino called ", c) != null or _find("^new (?:domino|attack|skill) called ", c) != null:
			continue
		if c == "ephemeral until upgraded":      # every level but the last
			ephemeral = [true]
			continue
		if _find("^(?:is )?[ae]phemeral$", c) != null:
			ephemeral = true
			continue
		if _find("^(?:is )?volatile$", c) != null:       # said by the pip ranges
			continue
		var per := _per(c)
		if not per.is_empty():
			effects.append(per)
			continue
		var m := _find("^(?:deals? )?" + N + "(?: ?x)? (lowest|highest) pip damage$", c)
		if m != null:
			effects.append(_by_pip("damage", m.get_string(2), _numbers(m.get_string(1))))
			continue
		m = _find("^(?:(?:deals?|appl(?:y|ies)|inflicts?|gains?) )?(lowest|highest) pip (?:of )?(\\w+)(?: (?:on|to) (?:the )?(?:target|enemy))?$", c)
		if m != null and (STATUS.has(m.get_string(2)) or m.get_string(2) in ["damage", "shield"]):
			effects.append(_by_pip(STATUS.get(m.get_string(2), m.get_string(2)), m.get_string(1), 1))
			continue
		m = _find("^(?:deals? )?" + N + " damage$", c)
		if m != null:
			effects.append(_fixed("damage", _numbers(m.get_string(1))))
			continue
		m = _find("^(?:(?:gains?|grants?) )?" + N + " (?:shields?|block)$", c)
		if m != null:
			effects.append(_fixed("shield", _numbers(m.get_string(1))))
			continue
		m = _find("^(?:(?:gains?|grants?|appl(?:y|ies)|inflicts?) )?" + N + " (\\w+)(?: (?:on|to) (?:the )?(?:target|enemy))?$", c)
		if m != null and STATUS.has(m.get_string(2)):
			effects.append(_fixed(STATUS[m.get_string(2)], _numbers(m.get_string(1))))
			continue
		m = _find("^draws? " + N + "(?: dominoe?s?)?$", c)
		if m != null:
			effects.append(_fixed("draw", _numbers(m.get_string(1))))
			continue
		m = _find("^loses? " + N + " (?:hp|health)$", c)
		if m != null:
			effects.append(_fixed("self_damage", _numbers(m.get_string(1))))
			continue
		m = _find("^discards? " + N + "( random)?(?: dominoe?s?)?(?: from (?:your |the )?hand)?$", c)
		if m != null:
			var e := _fixed("discard", 0)
			e["pick"] = "random" if m.get_string(2) != "" else "choose"
			e["count"] = _numbers(m.get_string(1))
			effects.append(e)
			continue
		m = _find("^(?:add|create|gain|put)s? (?:an? )?([ae]phemeral )?(?:temporary )?(?:copy|version)(?: of (?:itself|this))?(?: (?:in|into|to) (?:your |the )?hand)?$", c)
		if m != null:
			var e := _fixed("copy_self", 0)
			e["pick"] = "hand_ephemeral" if m.get_string(1) != "" else "hand"
			e["count"] = 1
			effects.append(e)
			continue
		m = _find("^(?:appl(?:y|ies) )?uptick \\+?(\\d)(?: to (?:it|the copy))?$", c)
		if m != null and not effects.is_empty() and effects.back().type == "copy_self":
			effects.back()["amount"] = int(m.get_string(1))
			continue
		unknown = c
		return {}
	return {} if effects.is_empty() else {"effects": effects, "ephemeral": ephemeral}


## What an amount can be counted by. The first pattern that fits wins, so the narrower ones come first.
const PER := [["attacks? (?:cards? |dominoe?s? )?(?:in (?:your |my |the )?hand)", "hand_attack"],
		["skills? (?:cards? |dominoe?s? )?(?:in (?:your |my |the )?hand)", "hand_skill"],
		["(?:dominoe?s?|cards?) (?:in (?:your |my |the )?hand)", "hand"],
		["attacks?(?: dominoe?s?)? (?:you(?:'ve| have)? |i(?:'ve| have)? )?played(?: this turn)?", "played_attack"],
		["skills?(?: dominoe?s?)? (?:you(?:'ve| have)? |i(?:'ve| have)? )?played(?: this turn)?", "played_skill"],
		["(?:points? of )?fury", "fury"], ["(?:points? of )?(?:shield|block)", "shield"],
		["times? (?:you(?:'ve| have)? |i(?:'ve| have)? )?(?:lost|lose) (?:hp|health)", "hp_lost"]]


## "deals damage equal to 1/2/3 x number of dominoes in hand", "gain 2 shield for each skill in hand", "5 damage per fury"
static func _per(c: String) -> Dictionary:
	for entry in PER:
		var thing: String = "(?:(?:the )?(?:number|amount) of )?(?:your |my )?(?:" + entry[0] + ")"
		var type := ""
		var amount := ""
		var m := _find("^(?:deals? |gains? )?(damage|shield|block) equal to (?:" + N + " ?(?:x|\\*|times) ?)?" + thing + "$", c)
		if m != null:
			type = m.get_string(1)
			amount = m.get_string(2) if m.get_string(2) != "" else "1"
		else:
			m = _find("^(?:deals? |gains? )?" + N + " (damage|shields?|block) (?:per|for each|for every|x|times) " + thing + "$", c)
			if m == null:
				continue
			amount = m.get_string(1)
			type = m.get_string(2)
		var e := _fixed("damage" if type == "damage" else "shield", _numbers(amount))
		e["per"] = entry[1]
		return e
	return {}


static func _fixed(type: String, amount) -> Dictionary:
	return {"type": type, "scaling": "fixed", "amount": amount}


static func _by_pip(type: String, which: String, per_pip) -> Dictionary:
	return {"type": type, "scaling": "linear", "per_pip": per_pip, "plus": 0, "pips_used": which}


## "9/6/3" -> [9, 6, 3] (one per level); "9" -> 9
static func _numbers(s: String):
	var out: Array = Array(s.split("/")).map(func(x): return int(x))
	return out[0] if out.size() == 1 else out


static func _re(pattern: String) -> RegEx:
	return RegEx.create_from_string(pattern)


static func _find(pattern: String, text: String) -> RegExMatch:
	return _re(pattern).search(text)
