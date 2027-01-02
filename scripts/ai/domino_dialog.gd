extends RefCounted
## The questions of the Domino chatbot. A small model is bad at noticing what is missing, so the code does the asking:
## a request for a NEW domino is filled in slot by slot (effect, name, rarity, pips). Simple effects are read right here;
## anything else is left to the model. No UI, so tests cover it.

const DominoAI = preload("res://scripts/ai/domino_ai.gd")

const Phrases = preload("res://scripts/ai/domino_phrases.gd")
const DEFAULT_PIPS := {"common": [1, 2], "uncommon": [2, 3], "rare": [3, 4], "legendary": [5, 5]}
const ASK := {
	"effect": "What should it do? e.g. deal 30 damage, or: gain 6 shield and draw 2",
	"name": "What is it called?",
	"rarity": "What rarity: common, uncommon, rare or legendary? (or: any)",
	"pips": "Which pips, e.g. 2 | 4? (or: any)",
}
const EFFECT_WORDS := "damage|dmg|shield|block|draw|heal|fury|power|energy|poison|burn|vulnerable|stun|thorns|discard|reroll|upgrade|invincibility|regen|haste|echo|impair|uptick|copy|version|free|fortitude|overdrive|vigour|strike ?power|downtick|discard pile|loses? \\d"

var active := false
var said := {}              # what is known so far (the keys DominoAI.stated() gives)
var effect := ""            # the words that say what it does
var asking := ""


func cancel() -> void:
	active = false
	said = {}
	effect = ""
	asking = ""


## One message from the user. Returns {} (not for the dialog), {"say": text} or {"build": true} when nothing is missing.
func feed(text: String, catalogue: Array) -> Dictionary:
	var low := text.strip_edges().to_lower()
	if active and _is(low, "^(cancel|stop|never ?mind|forget it)\\W*$"):
		cancel()
		return {"say": "Cancelled."}
	if _starts_new(low, catalogue):
		cancel()
		active = true
	elif not active:
		if _is(low, "^(hi|hello|hey|help)\\b.{0,10}$"):
			return {"say": "I make and change dominoes. Try: make a new attack. Or: make Slash hit for 9."}
		return {}
	var found := DominoAI.stated(text)
	for k in found:
		if k == "levels":
			said.get_or_add("levels", {}).merge(found.levels, true)
		else:
			said[k] = found[k]
	var any := _is(low, "^(any|skip|whatever|you (choose|pick|decide)|default)\\b")
	match asking:
		"name":
			if found.has("name"):
				pass
			elif low != "" and not any:
				said["name"] = _title(RegEx.create_from_string("^(call it|name it|called|named|the name is)\\s+")
						.sub(low, "").rstrip(".!?"))
		"rarity":
			if any:
				said["rarity"] = "common"
		"pips":
			var read := Phrases.pips(low, true)
			if not read.is_empty():
				said["pips"] = read
			elif any:
				said["pips"] = DEFAULT_PIPS.get(said.get("rarity"), [1, 2])
		_:
			pass
	if not Phrases.pips(low).is_empty():
		said["pips"] = Phrases.pips(low)       # also "? | 1" and "1-3|4-6"
	# words about what it does count whenever they come, whatever was asked
	if _is(low, "\\b(%s)" % EFFECT_WORDS) or (asking == "effect" and found.is_empty() and low != ""):
		if _is(low, "(per|every|each) \\d+ ?%") and not _is(low, "missing"):
			effect = ""
			asking = "effect"
			return {"say": "The only percentage the game can count is missing HP: anything else: that needs new code. Give another effect, or cancel."}
		effect = _amend(effect, text)
	if said.has("name") and catalogue.any(func(r): return str(r.name).to_lower() == str(said.name).to_lower()):
		var taken: String = said.name
		said.erase("name")
		asking = "name"
		return {"say": "%s already exists. Give the new one another name. (To change the old one, say cancel, then: make %s ...)" % [taken, taken]}
	for slot in ["effect", "name", "rarity", "pips"]:
		var have: bool = effect != "" if slot == "effect" else said.has(slot)
		if not have:
			asking = slot
			return {"say": ASK[slot]}
	asking = ""
	return {"build": true}


## "so apply 5/7/9/12 fury" after the request corrects that list and keeps the rest of what was said.
static func _amend(before: String, now: String) -> String:
	var m := RegEx.create_from_string("^(?:[a-z]+\\W+)?so (?:apply |deal |gain )?(\\d+(?:/\\d+)+) (\\w+)").search(now.to_lower())
	if m != null:
		var old := RegEx.create_from_string("\\d+(?:/\\d+)+(?= %s)" % m.get_string(2))
		if old.search(before.to_lower()) != null:
			return old.sub(before.to_lower(), m.get_string(1))
	return now


## Is this asking for a new domino (and not a change to one that is there)?
static func _starts_new(low: String, catalogue: Array) -> bool:
	if not _is(low, "\\b(make|create|add|design|want|new|build)\\b[^.?!]*?\\b(a|an|new|another)\\b[^.?!]*?\\b(domino|attack|skill|card)\\b|^new\\b"):
		return false
	return DominoAI.mentioned(low, catalogue).is_empty() or _is(low, "\\b(called|named|new|another)\\b")


static func _is(text: String, pattern: String) -> bool:
	return RegEx.create_from_string(pattern).search(text) != null


static func _title(s: String) -> String:
	return " ".join(Array(s.split(" ", false)).map(func(w): return w.left(1).to_upper() + w.substr(1)))


## The model's kind of answer, made without the model, when every part of the effect text is a plain one. Else {}.
func simple_reply() -> Dictionary:
	var low := effect.to_lower()
	# drop what is already known from the sentence, so only the effects are left
	for pattern in ["(only )?(it )?(can )?(only )?(be )?(played )?(only )?(if|when) (the |my )?(draw ?pile|stack) is (empty|zero|0)",
			"(make|create|add|design|want|build)[^,:]*?\\b(domino|attack|skill|card)( called [a-z' ]+?(?= that| which|[,:.]|$))?",
			"\\b(called|named) [a-z' ]+?(?= that| which|[,:.]|$)", "\\b(pips? )?[0-6] ?\\| ?[0-6]( pips)?", "\\b(common|uncommon|rare|legendary)\\b"]:
		low = RegEx.create_from_string(pattern).sub(low, "", true)
	var effects := []
	var filler := RegEx.create_from_string("^(\\s*(the effect (would|will) be|it|that|which|will|would|should|does|do|is|to|have|has)\\b)+\\s*")
	for part in RegEx.create_from_string("\\s*(?:,|:|\\.|\\+|\\band\\b|\\bthen\\b)\\s*").sub(low, "\n", true).split("\n", false):
		var clause := filler.sub(part.strip_edges(), "").strip_edges()
		if clause == "":
			continue
		var type := ""
		var amount := ""
		var per := ""
		var tail := RegEx.create_from_string("\\s*\\b(?:for|per)(?: every| each)? (\\d+) ?(%)?(?: of)?(?: your)?(?: max)? "
				+ "(?:missing (?:hp|health)|(?:hp|health)(?: that is| you are| you're)? missing)$").search(clause)
		if tail != null:
			per = "missing_%s%s_hp" % [tail.get_string(1), "_percent" if tail.get_string(2) != "" else ""]
			clause = clause.left(tail.get_start())
		for pair in [["damage", "^(?:deals? |hits? for )?([\\d/]+) ?(?:damage|dmg)$"], ["shield", "^(?:(?:gains?|grants?) )?([\\d/]+) (?:shields?|block)$"],
				["draw", "^draws? ([\\d/]+)(?: dominoe?s?)?$"], ["heal", "^(?:heals?|restores?) ([\\d/]+)(?: hp| health)?$"]]:
			var m := RegEx.create_from_string(pair[1]).search(clause)
			if m != null:
				type = pair[0]
				amount = m.get_string(1)
		if type == "":
			return {}
		var numbers: Array = Array(amount.split("/", false)).map(func(x): return int(x))
		effects.append({"type": type, "amount": numbers[0] if numbers.size() == 1 else numbers})
		if per != "":
			effects.back()["per"] = per
	return {} if effects.is_empty() else {"action": "create", "effects": effects}


## What the model is asked when the effect is not a plain one.
func model_request() -> String:
	return "make a new %s domino called %s: %s" % [said.rarity, said.name, effect]
