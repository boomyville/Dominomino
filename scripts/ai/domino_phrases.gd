extends RefCounted
## Reads a request for a new domino straight into a full row, for the things the model has no way to say: ephemeral,
## wild and volatile pips, amounts that follow the pips, copies. No model, no UI, so tests cover it.

const STATUS := {"invincibility": "gain_invincibility", "impair": "impair_enemy", "vulnerable": "apply_vulnerable_enemy",
		"poison": "apply_poison_enemy", "burn": "apply_burn_enemy", "stun": "apply_stun_enemy", "fury": "fury", "power": "power",
		"thorns": "gain_thorns", "regen": "gain_regen", "haste": "gain_haste", "echo": "gain_echo", "energy": "gain_energy"}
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


## {"effects": [...], "ephemeral": bool} when EVERY part of the text is understood, else {}.
static func read(text: String) -> Dictionary:
	var low := text.to_lower().replace("dmg", "damage")
	var effects := []
	var ephemeral := false
	for part in _re("\\s*(?:[.,;:]|\\band\\b|\\bthen\\b)\\s*").sub(low, "\n", true).split("\n", false):
		var c := _re("^(?:(?:it|which|that|user|also|will|should|the effect is)\\s+)+").sub(part.strip_edges(), "")
		if c == "" or _find("^" + PIP + "\\s*\\|\\s*" + PIP + "$", c) != null or _find("^(?:can you )?(?:please )?(?:make|create|add|design|want|build|new)\\b[^0-9]*\\b(?:domino|attack|skill|card)(?: (?:called|named) .+)?$", c) != null \
				or _find("^(?:called|named) ", c) != null or _find("^pips?\\b", c) != null \
				or _find("^(?:(?:it )?is |its |it's )?(?:an? )?(?:common|uncommon|rare|legendary)(?: domino| attack| skill)?$", c) != null:
			continue
		if _find("^(?:is )?[ae]phemeral$", c) != null:
			ephemeral = true
			continue
		if _find("^(?:is )?volatile$", c) != null:       # said by the pip ranges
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
		return {}
	return {} if effects.is_empty() else {"effects": effects, "ephemeral": ephemeral}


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
