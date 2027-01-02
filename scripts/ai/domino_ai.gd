extends RefCounted
## The thinking half of the "Domino chatbot" dev page: what the model is told, the shape its answer must have, and how
## that short answer becomes a full dominoes.json row. The model only says WHAT the domino does; levels, categories and
## animation are filled in here. No UI and no network, so tests/test_domino_chat.gd covers all of it.

const Schema = preload("res://scripts/domino_schema.gd")
const Dominoes = preload("res://scripts/dominoes.gd")

## Level 0..4 as a share of the level 1 number the model gives.
const LEVEL_FACTORS := [0.75, 1.0, 1.3, 1.6, 2.0]
const ATTACKS := ["damage", "multi_hit", "damage_double_vs_no_shield", "damage_from_played_pips", "damage_percent_of_enemy_hp"]
const STATUS_WORDS := {"invincibility": "gain_invincibility", "regen": "gain_regen", "haste": "gain_haste", "echo": "gain_echo"}
const EFFECT_STRINGS := ["pick", "per", "domino", "domino_type", "mark_kind", "where"]
const EFFECT_NUMBERS := ["hits", "count", "times", "pip_number", "from"]

const SYSTEM := """You edit dominoes for a deckbuilding game. Reply with ONE JSON object only.
action: "create" (a new domino), "modify" (change CURRENT) or "unsupported" (the game cannot do it; say why in note).
For create give name, rarity, pips, effects. For modify give ONLY what changes. If effects change, give the whole effects list.
rarity: common uncommon rare legendary weapon token junk. pips: two numbers 0-6, stronger dominoes have higher pips.
condition (leave out if none), X is a number: played_0_or_fewer_this_turn (first play), played_X_or_more_this_turn,
hp_X_percent_or_less, shield_below_1 (no shield), shield_X_or_more, hand_has_X_or_fewer, turn_X_or_later,
enemy_shield_X_or_more, enemy_intends_1_or_more_damage, 0_or_fewer_attacks_in_hand,
stack_has_X_or_fewer (draw pile; empty draw pile is stack_has_0_or_fewer), discard_has_X_or_more.
A change to the condition only: give action and condition, NOT effects.
effects: list of {"type", "amount"}. multi_hit also has "hits". discard reroll upgrade uptick have "pick"
(all random choose up_to any) and "count". "per" repeats an effect for every: shield fury hand hand_skill hand_attack
played_attack played_skill hp_lost,
missing_X_hp, missing_X_percent_hp (every X HP, or X% of max HP, you are missing).
The game CAN count pips: "per":"pips" with "pip_number" 1-6 and "where":"board" or "hand".
Common types: damage multi_hit shield max_shield heal draw draw_attacks fury power boost_next_attack gain_energy
lose_energy self_damage end_turn discard reroll upgrade uptick impair_enemy apply_vulnerable_enemy apply_stun_enemy
apply_burn_enemy apply_poison_enemy break_shield gain_thorns."""

## Shown to the model as earlier turns: [request, CURRENT or "", answer].
const EXAMPLES := [
	["make a common attack called Jab that does 4 damage", "",
		{"action": "create", "name": "Jab", "rarity": "common", "pips": [1, 1], "effects": [{"type": "damage", "amount": 4}]}],
	["new rare skill Second Wind: heal 8 and draw 2, only under half hp", "",
		{"action": "create", "name": "Second Wind", "rarity": "rare", "pips": [3, 4], "condition": "hp_50_percent_or_less",
		"effects": [{"type": "heal", "amount": 8}, {"type": "draw", "amount": 2}]}],
	["make it hit 9 instead", "{\"name\":\"Jab\",\"rarity\":\"common\",\"pips\":[1,1],\"effects\":[{\"type\":\"damage\",\"amount\":4}]}",
		{"action": "modify", "effects": [{"type": "damage", "amount": 9}]}],
	["only playable when my draw pile is empty", "{\"name\":\"Jab\",\"rarity\":\"common\",\"pips\":[1,1],\"effects\":[{\"type\":\"damage\",\"amount\":4}]}",
		{"action": "modify", "condition": "stack_has_0_or_fewer"}],
]


static func user_text(request: String, current: Dictionary) -> String:
	if current.is_empty():
		return request
	return "CURRENT: %s\n%s" % [JSON.stringify(short_view(current)), request]


## An answer written in the order Ollama makes the model write it: "type" first in every effect. Trained any
## other way, the model closes the effect early and leaves the amount out.
static func answer_text(answer: Dictionary) -> String:
	var re := RegEx.create_from_string("\\{([^{}]*?),\"type\":(\"[a-z_]+\")")
	return re.sub(JSON.stringify(_ints(answer)), "{\"type\":$2,$1", true)


static func messages(request: String, current: Dictionary) -> Array:
	var out := [{"role": "system", "content": SYSTEM}]
	for ex in EXAMPLES:
		var text: String = ex[0] if ex[1] == "" else "CURRENT: %s\n%s" % [ex[1], ex[0]]
		out.append({"role": "user", "content": text})
		out.append({"role": "assistant", "content": answer_text(ex[2])})
	out.append({"role": "user", "content": user_text(request, current)})
	return out


## The JSON schema Ollama is told to hold the answer to.
static func reply_schema() -> Dictionary:
	var effect := {"type": {"type": "string", "enum": Schema.EFFECT.keys()}, "amount": {"type": "integer"}}
	for k in EFFECT_NUMBERS:
		effect[k] = {"type": "integer"}
	for k in EFFECT_STRINGS:
		effect[k] = {"type": "string"}
	return {"type": "object", "required": ["action"], "properties": {
		"action": {"type": "string", "enum": ["create", "modify", "unsupported"]},
		"name": {"type": "string"},
		"rarity": {"type": "string", "enum": Schema.RARITY.keys()},
		"pips": {"type": "array", "items": {"type": "integer", "minimum": 0, "maximum": 6}, "minItems": 2, "maxItems": 2},
		"condition": {"type": "string"},
		"effects": {"type": "array", "items": {"type": "object", "required": ["type"], "properties": effect}},
		"note": {"type": "string"}}}


## The row of level 1 (no lists per level).
static func level_one(row: Dictionary) -> Dictionary:
	if not Schema.is_leveled(row):
		return row.duplicate(true)
	return Schema._row_at(row, 1 if Schema.level_ids(row).size() > 1 else 0)


## A row the way the model writes one.
static func short_view(row: Dictionary) -> Dictionary:
	var one := level_one(row)
	var out := {}
	for k in ["name", "rarity", "pips", "condition"]:
		if one.has(k) and not (k == "condition" and one[k] == "always"):
			out[k] = one[k]
	var effects := []
	for e in one.get("effects", []):
		var s := {"type": e.get("type")}
		for k in ["amount", "per_pip"] + EFFECT_NUMBERS + EFFECT_STRINGS:
			if e.has(k):
				s[k] = e[k]
		effects.append(s)
	out["effects"] = effects
	return out


## The catalogue row of the domino the request names (the longest name wins), or {}.
static func mentioned(request: String, rows: Array) -> Dictionary:
	var best := {}
	var low := request.to_lower()
	var re := RegEx.new()
	var given := _last("(?:called|named)[ \t]+([a-z][a-z' \\-]*?)(?=[ \t]+(?:that|which|with|and|it)\\b|[?.,!:;\\n]|$)", low)
	if given != null and _last("rename|\\bbe (?:called|named)\\b", low) == null \
			and not rows.any(func(r): return str(r.get("name", "")).to_lower() == given.get_string(1)):
		return {}       # "a skill called Turtle, 12 block" is a new domino, not Block
	for r in rows:
		var n := str(r.get("name", "")).to_lower()
		if n == "" or n.length() <= str(best.get("name", "")).length():
			continue
		# "12 block" is an amount and "uptick up to 2" is an effect, not a domino's name
		var before := "(?<![0-9] )"
		var after := "(?! (?:up to|one|two|a domino|[0-9]+ (?:random|domino)))" if n in ["uptick", "reroll", "discard", "upgrade"] else ""
		re.compile(before + "\\b\\Q" + n + "\\E\\b" + after)
		if re.search(low) != null:
			best = r
	return best


## What the request says in so many words. A small model often gets these wrong, so they are read here and win over
## its answer. Later lines of the request win over earlier ones.
static func stated(request: String) -> Dictionary:
	var out := {}
	var low := request.to_lower()
	low = RegEx.create_from_string("status (?:called|named) [a-z]+").sub(low, "status", true)     # not the domino's name
	var m := _last("(?:called|named)[ \t]+([a-z][a-z' \\-]*?)(?=[ \t]+(?:that|which|with|and|it)\\b|[?.,!:;\\n]|$)", low)
	if m != null:
		out["name"] = " ".join(Array(m.get_string(1).split(" ", false)).map(func(w): return w.left(1).to_upper() + w.substr(1)))
	m = _last("\\b(common|uncommon|rare|legendary)\\b", low)
	if m != null:
		out["rarity"] = m.get_string(1)
	m = _last("pips?\\D{0,15}?([0-6])\\s*[/|]\\s*([0-6])(?![0-9])", low)
	if m != null:
		out["pips"] = [int(m.get_string(1)), int(m.get_string(2))]
	m = _last(r"(?<![0-9/])([0-6])\s*[/|]\s*([0-6])\s*pips?", low)      # "2 | 4 pips"
	if m != null:
		out["pips"] = [int(m.get_string(1)), int(m.get_string(2))]
	if _last("(?:draw ?pile|stack)\\s+(?:is\\s+)?(?:empty|zero|0\\b)|empty\\s+(?:draw ?pile|stack)", low) != null:
		out["condition"] = "stack_has_0_or_fewer"
	m = _last("\\bfrom turn ([0-9]+)\\b", low)
	if m != null:
		out["condition"] = "turn_%s_or_later" % m.get_string(1)
	if _last("\\b(?:remove|drop|delete|clear)\\s+(?:the |its )?condition\\b", low) != null:
		out["condition"] = "always"
	m = _last("(?<![0-9/|])([0-6])\\s*\\|\\s*([0-6])(?![0-9/|])", low)      # a bare "1|6"
	if m != null:
		out["pips"] = [int(m.get_string(1)), int(m.get_string(2))]
	m = _last("\\b(light|dark|fire|ice|lightning|terrain|magic|melee|sword|spear|axe|bow)\\s+(?:category|domino|type)", low)
	if m != null:
		out["categories"] = [m.get_string(1)]
	m = _last("(?:for|per)\\s+(?:every|each)?\\s*([1-6])[ -]?pips?\\b(?:\\s+(?:on|in)\\s+(?:the |my )?(board|hand))?", low)
	if m != null:
		out["pip_count"] = {"per": "pips", "pip_number": int(m.get_string(1)), "where": m.get_string(2) if m.get_string(2) != "" else "board"}
	# "30/40/50 damage": one number per level
	var re := RegEx.create_from_string("(\\d+(?:\\s*/\\s*\\d+)+)\\s+(damage|shield|heal|fury|power)")
	for found in re.search_all(low):
		if not out.has("levels"):
			out["levels"] = {}
		out.levels[found.get_string(2)] = Array(found.get_string(1).split("/")).map(func(x): return int(x.strip_edges()))
	# "loses 9/6/3 HP": one number per level
	var lose := _last("\\blos(?:e|es|ing) (\\d+(?:\\s*/\\s*\\d+)+)\\s*(?:hp|health)\\b", low)
	if lose != null:
		out.get_or_add("levels", {})["self_damage"] = Array(lose.get_string(1).split("/")).map(func(x): return int(x.strip_edges()))
	# statuses a small model mistakes for something it knows better
	for word in STATUS_WORDS:
		var status := _last("(\\d+)\\s+%s\\b" % word, low)
		if status != null:
			out.get_or_add("statuses", {})[STATUS_WORDS[word]] = int(status.get_string(1))
	return out


static func _last(pattern: String, text: String) -> RegExMatch:
	var all := RegEx.create_from_string(pattern).search_all(text)
	return null if all.is_empty() else all.back()


## The model's answer with what the request states put over it.
static func corrected(reply, said: Dictionary, current: Dictionary):
	if not (reply is Dictionary) or not reply.has("action") or reply.action == "unsupported":
		return reply
	var out: Dictionary = reply.duplicate(true)
	if current.is_empty():
		out["action"] = "create"
	for k in ["name", "rarity", "pips", "condition"]:
		if said.has(k) and (k != "name" or out.action == "create"):
			out[k] = said[k]
	if said.has("levels"):
		var effects: Array = out.get("effects", []) if out.has("effects") or current.is_empty() else short_view(current).effects
		for type in said.levels:
			effects = effects.filter(func(e): return e.get("type") != type)
			effects.append({"type": type, "amount": said.levels[type]})
		out["effects"] = effects
	if said.has("statuses"):
		var effects: Array = out.get("effects", []) if out.has("effects") or current.is_empty() else short_view(current).effects
		for type in said.statuses:
			var n: int = said.statuses[type]
			var at := -1
			for i in effects.size():
				if effects[i] is Dictionary and (effects[i].get("type") == type \
						or (at < 0 and effects[i].get("type") == "shield" and int(effects[i].get("amount", -1)) == n)):
					at = i
			if at < 0:
				effects.append({"type": type, "amount": n})
			else:
				effects[at] = {"type": type, "amount": n}
		out["effects"] = effects
	if said.has("pip_count") and out.get("effects") is Array and not out.effects.is_empty() and out.effects[0] is Dictionary:
		out.effects[0].merge(said.pip_count, true)
	if said.has("categories"):
		out["categories"] = said.categories
	return out


## {"row": full row} or {"error": text for the model and the chat} or {"unsupported": why}.
static func apply(reply, current: Dictionary) -> Dictionary:
	if not (reply is Dictionary) or not reply.has("action"):
		return {"error": "The reply must be one JSON object with an \"action\"."}
	if reply.action == "unsupported":
		return {"unsupported": str(reply.get("note", "The game cannot do that."))}
	var modify: bool = reply.action == "modify"
	if modify and current.is_empty():
		return {"error": "There is no CURRENT domino to modify: use action \"create\"."}
	var row: Dictionary = current.duplicate(true) if modify else {"rarity": "common", "pips": [1, 2], "condition": "always"}
	var rarity_changed: bool = modify and reply.has("rarity") and reply.rarity != row.get("rarity")
	if rarity_changed:
		row = level_one(row)       # the lists no longer have the right length
	for k in ["name", "rarity", "condition"]:
		if reply.has(k) and str(reply[k]) != "":
			row[k] = str(reply[k])
	if reply.has("pips") and reply.pips is Array:
		var pips: Array = reply.pips.map(func(p): return int(p) if p is float else p)
		if not modify or pips != level_one(current).get("pips"):
			row["pips"] = pips
	if str(row.get("name", "")).strip_edges() == "":
		return {"error": "A new domino needs a \"name\"."}
	if str(row.get("rarity")) == "weapon" and not row.has("weapon_tier"):
		row["weapon_tier"] = "common"
	var levels: int = Schema.level_ids(row).size()
	if reply.has("effects") and reply.effects is Array:
		var old: Array = level_one(current).get("effects", []) if modify else []
		var same: bool = modify and not rarity_changed and _same_effects(reply.effects, short_view(current).effects)
		if not same:
			row["effects"] = _first_of_each(reply.effects).map(
					func(e): return _effect(e, old, levels))
	elif rarity_changed:
		row["effects"] = row.get("effects", []).map(func(e): return _effect(e, [e], levels))
	if row.get("effects", []).is_empty() and not (modify and current.get("effects", []).is_empty()):
		return {"error": "The domino needs at least one effect."}
	if not modify:
		var attack: bool = row.effects.any(func(e): return ATTACKS.has(str(e.get("type"))))
		row["categories"] = ["contact"] if attack else []
		if reply.get("categories") is Array:
			row["categories"] = reply.categories + ([] if not attack else ["non-contact" if reply.categories.has("light") else "contact"])
		row["animation"] = {"template": "melee", "hit": "Slash1"} if attack else {"template": "spell"}
	var errs: Array = Schema.validate(row)
	if not errs.is_empty():
		return {"error": "; ".join(PackedStringArray(errs))}
	return {"row": row}


## A small model can repeat one effect over and over: only the first of each kind is kept.
static func _first_of_each(effects: Array) -> Array:
	var seen := {}
	var out := []
	for e in effects:
		if not (e is Dictionary):
			continue
		var kind: Dictionary = e.duplicate()
		kind.erase("amount")
		var key := JSON.stringify(_ints(kind), "", true)
		if not seen.has(key):
			seen[key] = true
			out.append(e)
	return out


## "damage 30/40/50" for every effect, so all levels are seen in the chat.
static func level_text(row: Dictionary) -> String:
	var out := PackedStringArray()
	for e in row.get("effects", []):
		if not e is Dictionary:
			continue
		var bits := PackedStringArray()
		for k in ["amount", "count", "per_pip"]:
			if e.get(k) is Array:
				bits.append("/".join(PackedStringArray(e[k].map(func(a): return str(a)))))
		if e.get("pips_used") is String:
			bits.append("x %s pip" % e.pips_used)
		if str(e.get("pick", "")) == "hand_ephemeral":
			bits.append("(ephemeral, in hand)")
		if not bits.is_empty():
			out.append("%s %s" % [e.type, " ".join(bits)])
	var lines := PackedStringArray()
	if row.get("ephemeral") is bool and row.ephemeral:
		lines.append("Ephemeral.")
	if not out.is_empty():
		lines.append("All levels: " + ", ".join(out))
	return " ".join(lines)


static func _same_effects(a: Array, b: Array) -> bool:
	return JSON.stringify(_ints(a), "", true) == JSON.stringify(_ints(b), "", true)


static func _ints(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		return v.map(func(x): return _ints(x))
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _ints(v[k])
		return out
	return v


## One short effect -> a full one. An effect of the same type the domino already had keeps its other keys.
static func _effect(e: Dictionary, old: Array, levels: int) -> Dictionary:
	var out := {}
	for o in old:
		if o.get("type") == e.get("type"):
			out = o.duplicate(true)
			break
	var new_e: Dictionary = _ints(e)
	out.merge(new_e, true)
	for k in EFFECT_STRINGS:
		if str(out.get(k, "x")) == "":
			out.erase(k)
	if Schema.NO_NUMBER.has(str(out.get("type"))):
		out.erase("amount")
		out.erase("scaling")
		return out
	if new_e.has("amount"):
		for k in ["per_pip", "pips_per_point", "plus", "pips_used"]:
			out.erase(k)
	if out.has("amount"):
		out["scaling"] = "fixed"
		var amount = out.amount
		if amount is Array:          # already one number per level: fit it to the number of levels
			var fitted: Array = amount.slice(0, levels)
			while fitted.size() < levels:
				fitted.append(fitted.back())
			out["amount"] = fitted
		else:
			out["amount"] = level_amounts(int(amount), levels)
	return out


static func level_amounts(base: int, levels: int):
	if levels <= 1 or base <= 0:
		return base
	var out := []
	for i in levels:
		out.append(maxi(1, roundi(base * LEVEL_FACTORS[mini(i, LEVEL_FACTORS.size() - 1)])))
	return out
