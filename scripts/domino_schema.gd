extends RefCounted
## Turns the READABLE domino rows in dominoes.json (CATALOGUE) into the short-key rows the engine uses (Dominoes.TY).
## Nothing else reads the readable format: the game, upgrades.gd and the tests all keep using the short keys,
## so this file is the only place that knows both. validate() is also what the "Create a domino" window uses.
##
## Readable key        -> engine key        Values
##   name              -> n                 text
##   rarity            -> r                 RARITY below
##   weapon_tier       -> tier              RARITY (common/uncommon/rare), weapons only
##   pips              -> p                 [left, right], each a number 0-6, "?" (wild), "X" (dead), {"unstable": [lo, hi]} or {"volatile": [lo, hi]}
##   condition         -> c                 CONDITION below
##   ephemeral         -> e                 true / false
##   contact           -> ct                false for a ranged attack (left out = contact). Old way: see categories
##   categories        -> cat               list of CATEGORIES (contact, melee). With it, only a domino that lists "contact" triggers
##                                          Thorns. Without it an attack is contact unless "contact": false, as before
##   retired           -> ret               true: out of the game (never rolled, never in the starting deck) but kept in the list, because
##                                          saved games remember dominoes by position
##   starts_on_top     -> top               true / false
##   starts_on_bottom  -> bot               true / false (the bottom of the stack: drawn last)
##   short_text        -> s                 text template, see desc_text.gd
##   long_text         -> d                 text template, see desc_text.gd
##   effects           -> fx                list of effects (EFFECT_KEYS below)
##   animation         -> anim              list of steps, see scripts/anim/actions.gd, or a template (anim/templates.gd)
##   animation_fast    -> quick             list of steps
##   levels            -> levels            {"2": {...readable keys to replace...}}
##
## PER LEVEL (how dominoes.json writes upgrades): any value may be a list with one entry per level, entry 0 = level 0.
## expand() turns that into the base row plus "levels" (above), compact() does the reverse.

const RARITY := {
	"common": "c", "uncommon": "u", "rare": "r", "weapon": "w", "junk": "g", "token": "x", "legendary": "l",
}

## The conditions without a number. Everything else has one in its name: PATTERNS and STATUS_PATTERNS below.
const CONDITION := {"always": "", 
		"enemy_hp_below_yours": "n:hpGap:lt:0", "enemy_hp_below_your_max_hp": "n:maxGap:lt:0"}

## Conditions with a number in their name (cond_count.gd): X is any whole number, Y a pip (0 to 6). The readable name
## on the left, the engine id on the right. X = 0 or 1 gives the yes / no ones: played_0_or_fewer_this_turn is the
## first play, 0_or_fewer_attacks_in_hand is no attack in hand, enemy_shield_X_or_more with 1 is "the enemy has shield".
## The "Create a domino" window lists each pattern once, with a box for X (and Y).
const PATTERNS := {
	"played_X_or_fewer_this_turn": "n:tPlay:le:X",
	"played_X_or_more_this_turn": "n:tPlay:ge:X",
	"played_X_or_fewer_this_battle": "n:bPlay:le:X",
	"played_X_or_more_this_battle": "n:bPlay:ge:X",
	"attacks_played_X_or_fewer_this_turn": "n:atkPlay:le:X",
	"attacks_played_X_or_more_this_turn": "n:atkPlay:ge:X",
	"skills_played_X_or_fewer_this_turn": "n:sklPlay:le:X",
	"skills_played_X_or_more_this_turn": "n:sklPlay:ge:X",
	"last_X_played_were_attacks": "n:lastAtk:ge:X",
	"last_X_played_were_skills": "n:lastSkl:ge:X",
	"turn_X_or_later": "n:turn:ge:X",
	"turn_X_or_earlier": "n:turn:le:X",
	"hand_has_X_or_fewer": "n:hand:le:X",
	"hand_has_X_or_more": "n:hand:ge:X",
	"X_or_fewer_attacks_in_hand": "n:atkHand:le:X",
	"X_or_more_attacks_in_hand": "n:atkHand:ge:X",
	"X_or_fewer_skills_in_hand": "n:sklHand:le:X",
	"X_or_more_skills_in_hand": "n:sklHand:ge:X",
	"X_or_more_arrows_in_hand": "n:arrows:ge:X",
	"no_Y_pips_in_hand": "n:pips:le:0:Y",
	"X_or_more_Y_pips_in_hand": "n:pips:ge:X:Y",
	"X_different_pips_from_Y_in_hand": "n:kinds:ge:X:Y",
	"stack_has_X_or_fewer": "n:stack:le:X",
	"discard_has_X_or_more": "n:disc:ge:X",
	"shield_below_X": "n:sh:lt:X",
	"shield_X_or_more": "n:sh:ge:X",
	"shield_over_max_by_more_than_X": "n:shOver:gt:X",
	"hp_below_X": "n:hp:lt:X",
	"hp_above_X": "n:hp:gt:X",
	"hp_X_percent_or_less": "n:hpPct:le:X",
	"hp_X_percent_or_more": "n:hpPct:ge:X",
	"more_than_X_lives": "n:lives:gt:X",
	"hp_lost_X_or_more_times_this_battle": "n:hpLost:ge:X",
	"hp_lost_X_or_fewer_times_this_battle": "n:hpLost:le:X",
	"energy_X_or_more": "n:energy:ge:X",
	"enemy_hp_below_X": "n:enHp:lt:X",
	"enemy_hp_X_percent_or_less": "n:enHpPct:le:X",
	"enemy_hp_X_percent_or_more": "n:enHpPct:ge:X",
	"enemy_shield_X_or_more": "n:enSh:ge:X",
	"enemy_shield_below_X": "n:enSh:lt:X",
	"enemy_intends_X_or_more_damage": "n:enAtk:ge:X",
	"enemy_intends_X_or_less_damage": "n:enAtk:le:X",
}

## Conditions about a status (cond_status.gd): S is the status id from combatant.gd (fury, power, boost, berserk,
## stalwart, regenerative, impair = Fury below 0, and any status added later). A status that is simply on or off
## ignores X. Not in the "Create a domino" drop-down: write them in dominoes.json or the text box.
const STATUS_PATTERNS := {
	"have_at_least_X_condition_S": "s:p:ge:X:S",
	"have_less_than_X_condition_S": "s:p:lt:X:S",
	"enemy_has_at_least_X_condition_S": "s:e:ge:X:S",
	"enemy_has_less_than_X_condition_S": "s:e:lt:X:S",
}


## A pattern ("hand_has_X_or_more") as a RegEx with one group per letter (X and Y numbers, S a status id), and the
## letters in order.
static func _pattern_re(pattern: String) -> Array:
	var letters := []
	var src := "^"
	for i in pattern.length():
		var ch := pattern[i]
		if ch == "X" or ch == "Y":
			letters.append(ch)
			src += "(\\d+)"
		elif _is_status_letter(pattern, i):
			letters.append(ch)
			src += "([a-z]+(?:_[a-z]+)*)"
		else:
			src += ch
	var re := RegEx.new()
	re.compile(src + "$")
	return [re, letters]


## The numbers in a readable condition name that fits pattern: {"X": 3, "Y": 4}, or {} when it does not fit.
static func pattern_values(pattern: String, name: String) -> Dictionary:
	var got: Array = _pattern_re(pattern)
	var m: RegExMatch = got[0].search(name)
	if m == null:
		return {}
	var out := {}
	for k in got[1].size():
		var t := m.get_string(k + 1)
		out[got[1][k]] = t if got[1][k] == "S" else int(t)
	return out


## A pattern with its letters filled in.
static func fill_pattern(pattern: String, values: Dictionary) -> String:
	var out := ""
	for i in pattern.length():
		var ch := pattern[i]
		out += str(values.get(ch, 0)) if ch == "X" or ch == "Y" or _is_status_letter(pattern, i) else ch
	return out


## The status letter S is only the last letter of a status pattern (…_condition_S, s:p:ge:X:S), never the S of enSh.
static func _is_status_letter(pattern: String, i: int) -> bool:
	return pattern[i] == "S" and i == pattern.length() - 1 and i > 0 and (pattern[i - 1] == "_" or pattern[i - 1] == ":")


## The pattern a readable condition name fits ("" for a fixed name or one that fits none).
static func pattern_of(name: String) -> String:
	if CONDITION.has(name):
		return ""
	for p in PATTERNS.keys() + STATUS_PATTERNS.keys():
		if not pattern_values(p, name).is_empty():
			return p
	return ""


## The engine template of a pattern (PATTERNS or STATUS_PATTERNS).
static func _engine_pattern(p: String) -> String:
	return PATTERNS[p] if PATTERNS.has(p) else STATUS_PATTERNS[p]


## Readable condition name -> engine id; null when the name is not a condition (a pip Y must be 0 to 6).
static func condition_id(name: String):
	if CONDITION.has(name):
		return CONDITION[name]
	var p := pattern_of(name)
	if p == "":
		return null
	var v := pattern_values(p, name)
	if v.get("Y", 0) > 6:
		return null
	if v.has("S") and not load("res://scripts/conditions/cond_status.gd").statuses().has(v.S):
		return null
	return fill_pattern(_engine_pattern(p), v)


## Engine condition id -> readable name ("always" for "", the id itself when it is unknown).
static func condition_name(id: String) -> String:
	for k in CONDITION:
		if CONDITION[k] == id:
			return k
	for p in PATTERNS.keys() + STATUS_PATTERNS.keys():
		var v := pattern_values(_engine_pattern(p), id)
		if not v.is_empty():
			return fill_pattern(p, v)
	return id

const EFFECT := {
	"damage": "dmg", "shoot_arrows": "shoot", "arrow_bonus": "arrow", "gain_quiver": "quiver", "multi_hit": "hit", "shield": "shield", "max_shield": "maxs", "draw": "draw",
	"find_in_stack": "tutor", "power": "power",
	"boost_next_attack": "boost", "heal": "heal", "reroll": "reroll", "discard": "discard", "upgrade": "upgrade", "uptick": "uptick", "mark": "mark",
	"fury": "fury", "impair_self": "impS", "impair_enemy": "impE", "self_damage": "selfdmg",
	"generate_dominoes": "gen", "gain_lives": "life", "pay_life": "paylife",
	"damage_from_played_pips": "playedpips", "lose_energy": "energy",
	"end_turn": "endturn", "gain_energy": "gain", "discard_enemy": "foediscard", "break_shield": "breakshield",
	"damage_double_vs_no_shield": "dmgdbl", "add_to_hand": "addhand", "replay_from_hand": "replay",
	"draw_attacks": "drawattack",
	"berserk": "berserk",
	"gain_regen": "regen", "gain_thorns": "thorns", "gain_invincibility": "invincibility", "gain_haste": "haste", "gain_echo": "echo",
	"apply_enfeeble_enemy": "enfeebleE", "apply_vulnerable_enemy": "vulnerableE", "apply_stun_enemy": "stunE",
	"gain_enhance": "enhance", "gain_vigour": "vigour", "gain_overdrive": "overdrive", "apply_burn_enemy": "burnE", "apply_poison_enemy": "poisonE",
	"apply_paralysis_enemy": "paralysisE", "apply_frozen_enemy": "frozenE",
	"lose_fury": "loseFury",
	"shield_if_first_play": "shieldFirst", "damage_less_per_hand": "handDmg", "gain_shield_percent": "shieldPct",
	"lose_all_shield": "loseShield", "damage_unless_fatal_lose_lives": "unlessFatal",
	"copy_self": "copySelf", "return_on": "returnOn",
	"damage_grows_while_held": "waitDmg", "gain_doubled": "doubled", "gain_fortitude": "fortitude",
	"apply_vulnerable_self": "vulnerableS",
	"damage_percent_of_enemy_hp": "pctDmg", "discard_draw_pile": "stackOut", "play_from_pile": "playPile",
	"return_from_discard": "backToStack", "risky_draw": "risky", "draw_attacks_downtick": "drawDown",
	"damage_less_per_played": "playedDmg",
	"draw_until": "drawUntil", "look_pick": "lookPick", "shuffle_hand_into_draw_pile": "shuffleHand",
	"shuffle_into_draw_pile": "stackIn", "draw_matching_pip": "drawPip", "draw_gamble": "drawGamble",
	"kill_enemy": "execute",
	"draw_discard_attack": "ddAtk", "draw_discard_skill": "ddSkl", "draw_discard_non_attack": "ddNonAtk",
	"draw_discard_non_skill": "ddNonSkl",
	"make_free": "makeFree", "downtick": "downtick", "recall_attacks": "recall",
	"gain_strikepower": "strikepower", "apply_fury_enemy": "furyE",
}

## Effect types that have no number of their own (everything else needs a "scaling" or an "amount", or it does nothing).
const NO_NUMBER := ["find_in_stack", "reroll", "discard", "upgrade", "replay_from_hand", "break_shield",
		"discard_enemy", "end_turn", "return_on", "lose_all_shield", "lose_fury", "discard_draw_pile", "play_from_pile", "return_from_discard", "risky_draw",
		"shuffle_hand_into_draw_pile", "shuffle_into_draw_pile", "draw_matching_pip", "make_free", "recall_attacks"]

## The categories a domino can have (the row key "categories"). One list on the domino; the GROUP a category is in decides
## what it does to where the domino turns up (Dominoes.can_offer). A character's own list is in scripts/classes/.
##   SOURCE_CATEGORIES  "starter": the starting stack, never a reward. "event": only an event gives it
##   CLASS_CATEGORIES   made for one character: the character must have it
##   GEAR_CATEGORIES    how it is fought (a weapon or its reach): the character must have EVERY one the domino has
##   THEME_CATEGORIES   the character must have AT LEAST ONE of the domino's themes (a domino with no theme passes)
##   TRAIT_CATEGORIES   only say what the domino is, they never stop it being offered. Every attack is contact or
##                      non-contact, and only a contact attack triggers Thorns
## SUB_CATEGORIES: a sword, spear or axe domino is also a melee one, and a character with "sword" can be offered "melee"
## dominoes. Give a domino (and a character) only the sub-category, never both.
## What a domino DOES (Fury, Thorns, draw, discard...) is not a category: see effect_tags.gd.
## Tokens (made by other dominoes) and weapon dominoes (made by equipment) are rarities, so they are never rolled.
const SOURCE_CATEGORIES := ["starter", "event"]
const CLASS_CATEGORIES := ["swordmaster", "ranger"]
const GEAR_CATEGORIES := ["melee", "sword", "spear", "axe", "bow"]
const THEME_CATEGORIES := ["magic", "fire", "ice", "lightning", "terrain", "light", "dark"]
const TRAIT_CATEGORIES := ["contact", "non-contact", "arrow", "shoot", "buff", "debuff"]
const SUB_CATEGORIES := {"melee": ["sword", "spear", "axe"], "magic": ["fire", "ice", "lightning", "terrain", "light", "dark"]}
## Every category, in the order the editor and the Library list them (and the order a row written by the editor has them).
const CATEGORIES := ["contact", "non-contact", "swordmaster", "ranger", "melee", "sword", "spear", "axe", "bow", "arrow", "shoot", "magic", "fire", "ice", "lightning", "terrain", "light", "dark", "buff", "debuff", "starter", "event"]

## Conditions that ask for several things at once: they make a domino complexity 4 (any other condition makes it 3).
const MULTI_CONDITIONS := ["different_pips"]
## Effect keys that make an effect's result depend on the pips or on a count: complexity 2.
const DEPENDENT_KEYS := ["per", "from", "has_pip", "hits_from", "double_if_doubles", "double_if_no_shield"]
## Effect types that do the same by themselves.
const DEPENDENT_TYPES := ["damage_double_vs_no_shield", "damage_from_played_pips"]


## How hard a readable row is to understand, over all of its levels (the highest counts):
##   1  plain effects (the pips added up count as plain)
##   2  depends on highest / lowest / difference / product of the pips, or on a count (hand, shield, discarded...)
##   3  has a play condition
##   4  has a play condition with several parts
## Unstable or volatile pips add 1 (4 is the most).
## A row can say "complexity": 1-4 itself, which wins (DominoData.complexity).
static func complexity(r: Dictionary) -> int:
	var rows := [r]
	rows.append_array(r.get("levels", {}).values())
	var out := 1
	for row in rows:
		var conditions = row.get("condition", "always")
		for c in (conditions if conditions is Array else [conditions]):
			if c == null or c == "always" or c == "cannot_be_played":
				continue
			var multi: bool = MULTI_CONDITIONS.any(func(m): return str(c).contains(m))
			out = maxi(out, 4 if multi else 3)
		var effects: Array = row.get("effects", []).duplicate()
		while not effects.is_empty():
			var e = effects.pop_back()
			if e is Array:                       # a whole list for each level
				effects.append_array(e)
			elif e is Dictionary and _is_dependent(e):
				out = maxi(out, 2)
	if rows.any(func(row): return _moving_pips(row.get("pips"))):
		out = mini(out + 1, 4)
	return out


## Is any pip of these (one pair, or a pair per level) unstable or volatile?
static func _moving_pips(pips) -> bool:
	if pips is Dictionary:
		return pips.has("unstable") or pips.has("volatile")
	return pips is Array and pips.any(func(p): return _moving_pips(p))


static func _is_dependent(e: Dictionary) -> bool:
	for key in e:
		for v in (e[key] if e[key] is Array else [e[key]]):
			if v == null:
				continue
			if key == "pips_used" and str(v) != "sum":
				return true
			if key == "type" and DEPENDENT_TYPES.has(v):
				return true
			if DEPENDENT_KEYS.has(key) and not (v is bool and not v):
				return true
	return false


## How an effect's number follows the pips (s = the pips added up, 0 to 12).
const SCALING := {
	"linear": "S",          # per_pip * s + plus
	"rounded": "L",         # like linear, rounded, at least 1
	"divided_up": "C",      # ceil(s / pips_per_point) + plus
	"divided_down": "F",    # floor(s / pips_per_point) + plus
	"fixed": "K",           # amount, whatever the pips
}

## Which number the effect starts from instead of the pips added up (see pip_metric.gd).
const AnimTemplates = preload("res://scripts/anim/templates.gd")

const PIPS_USED := {"sum": "sum", "highest": "max", "lowest": "min", "difference": "diff", "product": "prod"}

## Readable effect key -> engine effect key. "scaling", "per_pip", "pips_per_point", "plus" and "amount" are special (see effect_row).
const EFFECT_KEYS := {
	"hits": "t", "domino": "d", "domino_type": "ty", "pick": "pick", "count": "n", "times": "times",
	"pip_number": "p", "where": "w", "from": "fr", "per": "per", "mark_kind": "mk",
	"hits_from": "hf", "double_if_no_shield": "dbl", "double_if_doubles": "dd",
	"has_pip": "hp", "level": "lv", "temporary_ephemeral": "txe", "else_damage": "ed", "else_vulnerable": "ev", "equal_damage": "eq",
	"upgrade_first": "upf", "kept_damage": "kd",
}

## Readable row key -> engine row key, for keys that are copied across as they are.
const ROW_KEYS := {
	"name": "n", "complexity": "cx", "contact": "ct", "categories": "cat", "retired": "ret", "ephemeral": "e", "starts_on_top": "top", "starts_on_bottom": "bot", "short_text": "s", "long_text": "d",
	"animation": "anim", "animation_fast": "quick",
}


## All readable rows -> engine rows. A bad row is reported with push_error and still converted as well as it can be.
static func convert_all(catalogue: Array) -> Array:
	for name in duplicate_names(catalogue):
		push_error("dominoes.json: two dominoes are called \"%s\" (weapons, the Library and saves find a domino by its name)" % name)
	var out := []
	for i in catalogue.size():
		for problem in validate(catalogue[i]):
			push_error("dominoes.json, domino #%d (%s): %s" % [i, str(catalogue[i].get("name", "?")), problem])
		out.append(to_row(catalogue[i]))
	return out


## The names that more than one row of the catalogue has.
static func duplicate_names(catalogue: Array) -> Array:
	var seen := {}
	var dup := []
	for r in catalogue:
		var name := str(r.get("name", ""))
		if seen.has(name) and not dup.has(name):
			dup.append(name)
		seen[name] = true
	return dup


# ---------- one definition, one value per level ----------

## The keys of a domino that can differ between levels (name, rarity, categories and animation cannot).
const LEVEL_KEYS := ["pips", "condition", "ephemeral", "contact", "starts_on_top", "starts_on_bottom", "short_text", "long_text", "effects"]
## What a key that is left out (or null) means.
const LEVEL_DEFAULTS := {"condition": "always", "ephemeral": false, "contact": true, "starts_on_top": false,
		"starts_on_bottom": false, "short_text": "", "long_text": "", "effects": []}


## The levels a domino of this rarity has: 0 to its highest ([1] when it cannot be upgraded or downgraded).
static func level_ids(r: Dictionary) -> Array:
	var rarity := str(r.get("rarity", ""))
	var key := str(r.get("weapon_tier", rarity)) if rarity == "weapon" or rarity == "token" else rarity
	var top: int = load("res://scripts/domino_data.gd").MAX_LEVEL.get(RARITY.get(key, ""), 1)
	if top <= 1 and RARITY.get(key, "") != "l":
		return [1]
	return range(maxi(top, 1) + 1)


static func _is_per_level(key: String, v) -> bool:
	if not (v is Array):
		return false
	if key == "pips":
		return not v.is_empty() and v[0] is Array
	if key == "effects":
		for e in v:
			if e is Array:
				return true
			if e is Dictionary:
				for x in e.values():
					if x is Array:
						return true
		return false
	return true


## Does this row give different values for different levels?
static func is_leveled(r: Dictionary) -> bool:
	for key in LEVEL_KEYS:
		if r.has(key) and _is_per_level(key, r[key]):
			return true
	return false


## "effects" as a list of lists: a whole list for each level (for when the ORDER of the effects changes).
static func _is_list_per_level(v) -> bool:
	return v is Array and not v.is_empty() and v[0] is Array


static func _at(v, i: int):
	if v is Array:
		return v[i] if i < v.size() else null
	return v


## The effects of level i, from either way of writing them.
static func _effects_at(v: Array, i: int) -> Array:
	if _is_list_per_level(v):
		var list = _at(v, i)
		return list.duplicate(true) if list is Array else []
	var out := []
	for e in v:
		if not (e is Dictionary):
			out.append(e)
			continue
		if _at(e.get("type"), i) == null:
			continue          # "type" is null: the domino does not have this effect on this level
		var one := {}
		for k in e:
			var x = _at(e[k], i)
			if x != null:     # null: the key is left out on this level
				one[k] = x
		out.append(one)
	return out


## The row of one level: no lists per level left in it.
static func _row_at(r: Dictionary, i: int) -> Dictionary:
	var out := {}
	for key in r:
		var v = r[key]
		if not LEVEL_KEYS.has(key) or not _is_per_level(key, v):
			out[key] = v
		elif key == "effects":
			out[key] = _effects_at(v, i)
		else:
			var x = _at(v, i)
			if x != null and (not LEVEL_DEFAULTS.has(key) or x != LEVEL_DEFAULTS[key] or key == "condition"):
				out[key] = x
	return out


## The keys of a level's row that differ from the base row. A key the level does not have is switched off with its default.
static func level_diff(level: Dictionary, base: Dictionary) -> Dictionary:
	var out := {}
	for key in LEVEL_KEYS:
		if level.has(key):
			if not base.has(key) or base[key] != level[key]:
				out[key] = level[key]
		elif base.has(key) and LEVEL_DEFAULTS.has(key):
			out[key] = LEVEL_DEFAULTS[key]
	return out


## A row with lists per level -> the level 1 row plus "levels" with what each other level changes. Other rows are returned
## as they are.
static func expand(r: Dictionary) -> Dictionary:
	if not is_leveled(r):
		return r
	var ids := level_ids(r)
	var base := _row_at(r, 1 if ids.size() > 1 else 0)
	base.erase("levels")
	var levels := {}
	for i in ids:
		if i != 1:
			levels[str(i)] = level_diff(_row_at(r, i), base)
	base["levels"] = levels
	return base


## Lists of the wrong length, and levels with nothing in them.
static func _level_errors(r: Dictionary) -> Array:
	var errs := []
	var count := level_ids(r).size()
	if r.has("levels"):
		errs.append("give either \"levels\" or lists per level, not both")
	for key in LEVEL_KEYS:
		if not r.has(key) or not _is_per_level(key, r[key]):
			continue
		if count == 1:
			errs.append("\"%s\" has a list per level, but this domino has only one level" % key)
		elif key != "effects" or _is_list_per_level(r[key]):
			if r[key].size() != count:
				errs.append("\"%s\" needs %d entries (levels 0 to %d), it has %d" % [key, count, count - 1, r[key].size()])
			if key == "effects":
				for i in r[key].size():
					if not (r[key][i] is Array):
						errs.append("\"effects\": level %d is missing its list" % i)
		else:
			for n in r[key].size():
				var e = r[key][n]
				if not (e is Dictionary):
					continue
				for k in e:
					if e[k] is Array and e[k].size() != count:
						errs.append("effect %d: \"%s\" needs %d entries (levels 0 to %d), it has %d" % [n + 1, k, count, count - 1, e[k].size()])
	if errs.is_empty():
		errs.append_array(_number_errors(r))
	return errs


## A level that has an effect must have the number its scaling works with (a null there would quietly count as 0).
static func _number_errors(r: Dictionary) -> Array:
	var errs := []
	var needs := {"fixed": "amount", "linear": "per_pip", "rounded": "per_pip", "divided_up": "pips_per_point", "divided_down": "pips_per_point"}
	if not (r.get("effects") is Array) or _is_list_per_level(r["effects"]):
		return errs
	for i in level_ids(r).size():
		for e in r["effects"]:
			if not (e is Dictionary) or _at(e.get("type"), i) == null:
				continue
			var key: String = needs.get(str(_at(e.get("scaling"), i)), "")
			if key != "" and e.has(key) and _at(e[key], i) == null:
				errs.append("level %d: \"%s\" is null, but the effect is there and needs it" % [i, key])
	return errs


static func _same(a, b) -> bool:
	return typeof(a) == typeof(b) and a == b


## One value for all levels if they are the same, otherwise the list.
static func _one_or_list(values: Array):
	for v in values:
		if not _same(v, values[0]):
			return values
	return values[0]


## Which entries of two lists of effect types pair up (longest common subsequence): [[index in a, index in b], ...].
static func _pairs(a: Array, b: Array) -> Array:
	var best := []
	for i in a.size() + 1:
		var line := []
		line.resize(b.size() + 1)
		line.fill(0)
		best.append(line)
	for i in range(a.size() - 1, -1, -1):
		for j in range(b.size() - 1, -1, -1):
			best[i][j] = best[i + 1][j + 1] + 1 if a[i] == b[j] else maxi(best[i + 1][j], best[i][j + 1])
	var out := []
	var i := 0
	var j := 0
	while i < a.size() and j < b.size():
		if a[i] == b[j]:
			out.append([i, j])
			i += 1
			j += 1
		elif best[i + 1][j] >= best[i][j + 1]:
			i += 1
		else:
			j += 1
	return out


## Do two effect types come in one order on one level and the other way round on another?
static func _order_changes(lists: Array) -> bool:
	var before := {}
	for list in lists:
		for i in list.size():
			for j in range(i + 1, list.size()):
				var a := str(list[i].type)
				var b := str(list[j].type)
				if a != b:
					if before.has([b, a]):
						return true
					before[[a, b]] = true
	return false


## The effect lists of the levels as one list: an effect a level does not have gets "type": null there.
static func _merge_effects(lists: Array) -> Array:
	var slots := []          # each: {level: effect}
	var types := []
	for level in lists.size():
		var mine: Array = lists[level].map(func(e): return str(e.type))
		var paired := {}
		for p in _pairs(types, mine):
			paired[p[1]] = p[0]
		var at := 0
		var added := 0
		for j in mine.size():
			if paired.has(j):
				at = paired[j] + added
				slots[at][level] = lists[level][j]
				at += 1
			else:
				slots.insert(at, {level: lists[level][j]})
				types.insert(at, mine[j])
				at += 1
				added += 1
	var out := []
	for slot in slots:
		var keys := []
		for level in slot:
			for k in slot[level]:
				if not keys.has(k):
					keys.append(k)
		var one := {}
		for k in keys:
			var values := []
			var here := []
			for level in lists.size():
				var x = slot[level].get(k) if slot.has(level) else null
				values.append(x)
				if slot.has(level):
					here.append(x)
			var same = _one_or_list(here)
			# a value that never changes is written once; "type" keeps its nulls, they say which levels have the effect
			one[k] = _one_or_list(values) if k == "type" or here.any(func(x): return not _same(x, here[0])) else same
		out.append(one)
	return out


## A readable row with "levels" (or with none) -> one definition with lists per level. EVERY level is written: one that is
## not in "levels" is filled in with what the game would work out (upgrades.gd). A row with a problem is returned as it is.
static func compact(r: Dictionary) -> Dictionary:
	if is_leveled(r) and not r.has("levels"):
		return r
	var ids := level_ids(r)
	if ids.size() == 1 or not validate(r).is_empty():
		return r
	var base := r.duplicate(true)
	base.erase("levels")
	var rows := []
	for i in ids:
		var patches: Dictionary = r.get("levels", {})
		if i == 1:
			rows.append(base)
		elif patches.has(str(i)):
			var row := base.duplicate(true)
			row.merge(patches[str(i)], true)
			rows.append(row)
		else:
			var engine := to_row(base)
			rows.append(from_row(load("res://scripts/upgrades.gd").level_row(engine, i)))
	var changed := {}
	for key in LEVEL_KEYS:
		var values := rows.map(func(row): return row.get(key, LEVEL_DEFAULTS.get(key)))
		if values.all(func(v): return v == values[1]):
			continue
		if key != "effects":
			changed[key] = values
		elif _order_changes(values):
			changed[key] = values
		else:
			changed[key] = _merge_effects(values)
			if not _is_per_level(key, changed[key]):
				changed[key] = values
	var out := {}
	for key in base:
		if key == "effects":
			for k in changed:          # keys only some levels have go in above the effects
				if not base.has(k):
					out[k] = changed[k]
		out[key] = changed.get(key, base[key])
	for k in changed:
		if not out.has(k):
			out[k] = changed[k]
	return out


## One readable row -> the engine row. partial = true for a level patch (nothing is filled in).
static func to_row(r: Dictionary, partial: bool = false) -> Dictionary:
	if not partial:
		r = expand(r)
	var out := {}
	for key in r:
		var v = r[key]
		if ROW_KEYS.has(key):
			out[ROW_KEYS[key]] = v
		elif key == "rarity":
			out["r"] = RARITY.get(v, "c")
		elif key == "weapon_tier":
			out["tier"] = RARITY.get(v, "c")
		elif key == "condition":
			var cid = condition_id(str(v))
			out["c"] = cid if cid != null else ""
		elif key == "pips":
			var p := []
			for x in v:
				p.append(_pip(x))
			out["p"] = p
		elif key == "effects":
			var fx := []
			for e in v:
				fx.append(effect_row(e))
			out["fx"] = fx
		elif key == "levels":
			var lv := {}
			for k in v:
				lv[k] = to_row(v[k], true)
			out["levels"] = lv
	if not partial:
		if not out.has("c"):
			out["c"] = ""
		if not out.has("fx"):
			out["fx"] = []
	return out


static func _pip(x):
	if x is String:
		return -1 if x == "?" else -2
	if x is Dictionary:
		if x.has("unstable"):
			return [x["unstable"][0], x["unstable"][1], "u"]
		return [x["volatile"][0], x["volatile"][1], "v"]
	return x


## One readable effect -> the engine effect ({"k": ..., "m": ..., "a": ..., "b": ...}).
static func effect_row(e: Dictionary) -> Dictionary:
	var out := {"k": EFFECT.get(e.get("type", ""), "dmg")}
	for key in e:
		var v = e[key]
		if key == "scaling":
			out["m"] = SCALING.get(v, "K")
		elif key == "per_pip" or key == "pips_per_point":
			out["a"] = v
		elif key == "plus":
			out["b"] = v
		elif key == "amount":
			out["b"] = v
			out["a"] = 0
		elif key == "pips_used":
			out["src"] = PIPS_USED.get(v, "sum")
		elif key == "hits_from":
			out["hf"] = PIPS_USED.get(v, "sum")
		elif EFFECT_KEYS.has(key):
			out[EFFECT_KEYS[key]] = v
	return out


## Problems in one readable row, as readable sentences (an empty list = fine).
static func validate(r: Dictionary, partial: bool = false) -> Array:
	if not partial and is_leveled(r):
		var shape := _level_errors(r)
		if not shape.is_empty():
			return shape
		r = expand(r)
	var errs := []
	var allowed := ["name", "rarity", "weapon_tier", "pips", "condition", "ephemeral", "contact", "categories", "retired", "starts_on_top", "starts_on_bottom", "short_text",
			"long_text", "effects", "animation", "animation_fast", "levels", "complexity"]
	for key in r:
		if not allowed.has(key):
			errs.append("unknown key \"%s\"" % key)
	if r.has("complexity") and not (r["complexity"] is int and r["complexity"] >= 1 and r["complexity"] <= 4):
		errs.append("\"complexity\" must be 1, 2, 3 or 4")
	if r.has("name") and not (r["name"] is String):
		errs.append("\"name\" must be text")
	if r.has("categories"):
		if not (r["categories"] is Array):
			errs.append("\"categories\" must be a list such as [\"contact\", \"melee\"]")
		else:
			for c in r["categories"]:
				if not CATEGORIES.has(c):
					errs.append("category \"%s\" is not one of %s" % [c, ", ".join(CATEGORIES)])
			if r["categories"].has("contact") and r["categories"].has("non-contact"):
				errs.append("a domino cannot be both \"contact\" and \"non-contact\"")
			for parent in SUB_CATEGORIES:
				for c in SUB_CATEGORIES[parent]:
					if r["categories"].has(parent) and r["categories"].has(c):
						errs.append("\"%s\" is already \"%s\": list only \"%s\"" % [c, parent, c])
	for key in ["ephemeral", "contact", "retired", "starts_on_top", "starts_on_bottom"]:
		if r.has(key) and typeof(r[key]) != TYPE_BOOL:
			errs.append("\"%s\" must be true or false" % key)
	for key in ["short_text", "long_text"]:
		if r.has(key) and not (r[key] is String):
			errs.append("\"%s\" must be text" % key)
	if r.has("animation") and AnimTemplates.is_ref(r["animation"]):
		errs.append_array(AnimTemplates.errors(r["animation"]))
	elif r.has("animation") and not (r["animation"] is Array):
		errs.append("\"animation\" must be a list of steps or {\"template\": name}")
	if r.has("animation_fast") and not (r["animation_fast"] is Array):
		errs.append("\"animation_fast\" must be a list of steps")
	if not partial:
		if str(r.get("name", "")).strip_edges() == "":
			errs.append("\"name\" is missing")
		if not r.has("rarity"):
			errs.append("\"rarity\" is missing")
		if not r.has("pips"):
			errs.append("\"pips\" is missing")
	if r.has("rarity") and not RARITY.has(r["rarity"]):
		errs.append("rarity \"%s\" is not one of %s" % [r["rarity"], ", ".join(RARITY.keys())])
	if r.has("weapon_tier") and not RARITY.has(r["weapon_tier"]):
		errs.append("weapon_tier \"%s\" is not a rarity" % r["weapon_tier"])
	if r.has("condition") and condition_id(str(r["condition"])) == null:
		errs.append("condition \"%s\" is not one of %s, or of %s (X a number, Y a pip 0-6)" % [r["condition"],
				", ".join(CONDITION.keys()), ", ".join(PATTERNS.keys())])
	if r.has("pips"):
		if not (r["pips"] is Array) or r["pips"].size() != 2:
			errs.append("\"pips\" needs exactly two entries: [left, right]")
		else:
			for x in r["pips"]:
				errs.append_array(_check_pip(x))
	if r.has("effects"):
		if not (r["effects"] is Array):
			errs.append("\"effects\" must be a list")
		else:
			for i in r["effects"].size():
				for problem in validate_effect(r["effects"][i]):
					errs.append("effect %d: %s" % [i + 1, problem])
	if r.has("levels"):
		for k in r["levels"]:
			if not str(k).is_valid_int():
				errs.append("level \"%s\" must be a number" % k)
			else:
				for problem in validate(r["levels"][k], true):
					errs.append("level %s: %s" % [k, problem])
	return errs


static func _check_pip(x) -> Array:
	if x is Dictionary:
		var key := "unstable" if x.has("unstable") else "volatile"
		if not x.has(key) or not (x[key] is Array) or x[key].size() != 2 or not (x[key][0] is int) or not (x[key][1] is int):
			return ["a pip range must look like {\"unstable\": [lo, hi]} or {\"volatile\": [lo, hi]}, with whole numbers"]
		if x[key][0] < 0 or x[key][1] > 6 or x[key][0] > x[key][1]:
			return ["a pip range needs 0 <= lo <= hi <= 6"]
		return []
	if x is String and x in ["?", "X"]:
		return []
	if not (x is int):
		return ["a pip must be a whole number from 0 to 6, \"?\" or \"X\""]
	if x < 0 or x > 6:
		return ["a pip must be from 0 to 6"]
	return []


static func validate_effect(e) -> Array:
	var errs := []
	if not (e is Dictionary):
		return ["an effect must be a {...} with at least a \"type\""]
	if not EFFECT.has(e.get("type", "")):
		errs.append("effect type \"%s\" is not one of the known types" % e.get("type", ""))
	var allowed := ["type", "scaling", "per_pip", "pips_per_point", "plus", "amount", "pips_used"]
	allowed.append_array(EFFECT_KEYS.keys())
	for key in e:
		if not allowed.has(key):
			errs.append("unknown effect key \"%s\"" % key)
	if e.has("scaling") and not SCALING.has(e["scaling"]):
		errs.append("scaling \"%s\" is not one of %s" % [e["scaling"], ", ".join(SCALING.keys())])
	if e.has("pips_used") and not PIPS_USED.has(e["pips_used"]):
		errs.append("pips_used \"%s\" is not one of %s" % [e["pips_used"], ", ".join(PIPS_USED.keys())])
	for key in ["per_pip", "pips_per_point", "plus", "amount"]:
		if e.has(key) and not (e[key] is int or e[key] is float):
			errs.append("\"%s\" must be a number" % key)
	var type := str(e.get("type", ""))
	if EFFECT.has(type) and not NO_NUMBER.has(type) and not e.has("scaling") and not e.has("amount"):
		errs.append("%s needs a \"scaling\" (with per_pip or pips_per_point, and plus) or an \"amount\", or it does nothing" % type)
	var sc := str(e.get("scaling", ""))
	var per = e.get("pips_per_point", 0)
	if (sc == "divided_up" or sc == "divided_down") and not ((per is int or per is float) and per > 0):
		errs.append("%s needs \"pips_per_point\" above 0" % sc)
	return errs


# ---------- the other way: engine row -> readable row ("Create a domino" shows generated levels with it) ----------

static func _invert(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[d[k]] = k
	return out


## A whole float back to an int (1.0 -> 1), anything else as it is.
static func _n(v):
	if v is float and is_equal_approx(v, roundf(v)):
		return int(roundf(v))
	return v


## One engine row (Dominoes.TY, or a level that upgrades.gd worked out) -> the readable row. No "levels" key.
static func from_row(row: Dictionary) -> Dictionary:
	var rar := _invert(RARITY)
	var out := {"name": str(row.get("n", ""))}
	out["rarity"] = rar.get(row.get("r", "c"), "common")
	if (row.get("r", "") == "w" or row.get("r", "") == "x") and row.has("tier"):
		out["weapon_tier"] = rar.get(row["tier"], "common")
	var pips := []
	for x in row.get("p", [0, 0]):
		if x is Array:
			var range_ := {}
			range_["volatile" if str(x[2]) == "v" else "unstable"] = [int(x[0]), int(x[1])]
			pips.append(range_)
		elif int(x) < 0:
			pips.append("?" if int(x) == -1 else "X")
		else:
			pips.append(int(x))
	out["pips"] = pips
	out["condition"] = condition_name(str(row.get("c", "")))
	if row.get("e", false):
		out["ephemeral"] = true
	if row.get("ct", true) == false:
		out["contact"] = false
	if row.has("cx"):
		out["complexity"] = row["cx"]
	if row.has("cat"):
		out["categories"] = row["cat"].duplicate()
	if row.get("ret", false):
		out["retired"] = true
	if row.get("top", false):
		out["starts_on_top"] = true
	if row.get("bot", false):
		out["starts_on_bottom"] = true
	if str(row.get("s", "")) != "":
		out["short_text"] = row["s"]
	if str(row.get("d", "")) != "":
		out["long_text"] = row["d"]
	var fx := []
	for e in row.get("fx", []):
		fx.append(readable_effect(e))
	out["effects"] = fx
	if row.has("anim"):
		out["animation"] = row["anim"]
	if row.has("quick"):
		out["animation_fast"] = row["quick"]
	return out


## One engine effect -> the readable effect (the reverse of effect_row).
static func readable_effect(e: Dictionary) -> Dictionary:
	var out := {"type": _invert(EFFECT).get(e.get("k", ""), str(e.get("k", "")))}
	var m := str(e.get("m", ""))
	if SCALING.values().has(m):
		var sc: String = _invert(SCALING)[m]
		out["scaling"] = sc
		match sc:
			"linear", "rounded":
				out["per_pip"] = _n(e.get("a", 0))
				out["plus"] = _n(e.get("b", 0))
			"divided_up", "divided_down":
				out["pips_per_point"] = _n(e.get("a", 1))
				out["plus"] = _n(e.get("b", 0))
			"fixed":
				out["amount"] = _n(e.get("b", 0))
	for key in EFFECT_KEYS:
		if e.has(EFFECT_KEYS[key]):
			out[key] = _n(e[EFFECT_KEYS[key]])
	if e.has("src") and str(e["src"]) != "sum":
		out["pips_used"] = _invert(PIPS_USED).get(e["src"], "sum")
	if e.has("hf"):
		out["hits_from"] = _invert(PIPS_USED).get(e["hf"], "sum")
	return out


# ---------- reading an entry typed as text ("Create a domino", Edit as text) ----------

## Text written like an entry of CATALOGUE ({"name": ..., "levels": {...}}, trailing commas and # comments allowed) ->
## {"row": the readable row} or {"error": what is wrong}. GDScript itself reads it, so anything dominoes.json accepts works.
static func parse_text(text: String) -> Dictionary:
	var t := text.strip_edges()
	while t.ends_with(","):
		t = t.substr(0, t.length() - 1).strip_edges()
	if not t.begins_with("{") or not t.ends_with("}"):
		return {"error": "The text must be one domino entry, from its opening { to its closing }."}
	# JSON, not a GDScript compile: a script error stops the game in the Godot debugger, over one missing comma
	t = RegEx.create_from_string("(\"(?:\\\\.|[^\"\\\\])*\")|#[^\n]*").sub(t, "$1", true)     # comments
	t = RegEx.create_from_string("([{,]\\s*)(\\d+)\\s*:").sub(t, "$1\"$2\":", true)           # {2: ...}
	t = RegEx.create_from_string(",(?=\\s*[}\\]])").sub(t, "", true)                           # trailing commas
	var json := JSON.new()
	if json.parse(t) != OK:
		return {"error": "Line %d: %s (a missing comma, quote or bracket?)." % [json.get_error_line() + 1, json.get_error_message()]}
	var v = _whole(json.data)
	if not (v is Dictionary):
		return {"error": "The text must be one domino entry: { \"name\": ..., \"rarity\": ..., \"pips\": [...] }"}
	var row: Dictionary = v.duplicate(true)
	if row.has("levels") and row["levels"] is Dictionary:
		var lv := {}
		for k in row["levels"]:
			lv[str(k)] = row["levels"][k]     # 2 or "2", either works
		row["levels"] = lv
	return {"row": row}


# ---------- the file data/dominoes.json: reading it, and writing rows back ("Create a domino") ----------

const CATALOGUE_FILE := "res://data/dominoes.json"


## The readable rows of the file, in order ([] with an error in the output when it cannot be read). The order matters:
## saved games remember dominoes by their position.
static func load_rows(path: String = CATALOGUE_FILE) -> Array:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Array:
		push_error("%s cannot be read (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return []
	return _whole(json.data)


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


## A value as GDScript / JSON text: {"a": 1, "b": [1, 2]}
static func literal(v) -> String:
	if v == null:
		return "null"
	if v is String:
		return JSON.stringify(v)
	if v is float:
		return "%.1f" % v if is_equal_approx(v, roundf(v)) else str(v)      # 1.0, not 1: Godot 4.1 prints a whole float without the .0
	if v is Array:
		var parts := PackedStringArray()
		for x in v:
			parts.append(literal(x))
		return "[" + ", ".join(parts) + "]"
	if v is Dictionary:
		var parts := PackedStringArray()
		for k in v:
			parts.append("%s: %s" % [literal(k), literal(v[k])])
		return "{" + ", ".join(parts) + "}"
	return str(v)


## One row as the lines of the file (one key per line, one effect per line), without a comma after its closing }.
static func entry_text(r: Dictionary) -> String:
	var keys := PackedStringArray()
	for key in r:
		if key == "effects" and not r[key].is_empty():
			var items := PackedStringArray()
			if _is_list_per_level(r[key]):
				for level in r[key]:
					var inner := PackedStringArray()
					for e in level:
						inner.append("\t\t\t\t" + literal(e))
					items.append("\t\t\t[\n" + ",\n".join(inner) + "\n\t\t\t]" if not inner.is_empty() else "\t\t\t[]")
			else:
				for e in r[key]:
					items.append("\t\t\t" + literal(e))
			keys.append("\t\t\"effects\": [\n" + ",\n".join(items) + "\n\t\t]")
		else:
			keys.append("\t\t%s: %s" % [literal(key), literal(r[key])])
	return "\t{\n" + ",\n".join(keys) + "\n\t}"


## A row the way the window writes it: one definition with lists per level (compact()), then entry_text().
static func row_text(r: Dictionary) -> String:
	return entry_text(compact(r))


static func file_text(rows: Array) -> String:
	return "[\n" + ",\n".join(PackedStringArray(rows.map(entry_text))) + "\n]\n"


## Write all rows. "" when it worked, otherwise what went wrong.
static func write_rows(rows: Array, path: String = CATALOGUE_FILE) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Could not write " + path
	f.store_string(file_text(rows))
	f.close()
	return ""


static func find_row(rows: Array, name: String) -> int:
	for i in rows.size():
		if str(rows[i].get("name", "")) == name:
			return i
	return -1


## Add the row at the end of the file, or (replace_name is the name of an entry) replace that entry. Returns "" when it
## worked, otherwise what went wrong. Only works from the editor (a running game cannot write into res://).
## (path is only for the tests.) Nothing is written when the file cannot be read.
static func save_to_file(r: Dictionary, replace_name: String = "", path: String = CATALOGUE_FILE) -> String:
	if not OS.has_feature("editor"):
		return "Saving into dominoes.json only works when the game runs from the Godot editor. Use Copy and paste the entry into dominoes.json."
	var errs := validate(r)
	if not errs.is_empty():
		return "; ".join(PackedStringArray(errs))
	var rows := load_rows(path)
	if rows.is_empty():
		return "Could not read %s (see the Godot output), so nothing was written." % path
	if replace_name != "":
		var at := find_row(rows, replace_name)
		if at < 0:
			return "There is no domino called \"%s\" in the file." % replace_name
		rows[at] = compact(r)
	else:
		if find_row(rows, str(r.name)) >= 0:
			return "A domino called \"%s\" already exists." % r.name
		rows.append(compact(r))
	return write_rows(rows, path)
