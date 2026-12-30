extends RefCounted
## "Conversation" mode of the Domino chatbot, for a model big enough to lead the talk (about 8B): it gets the whole chat,
## asks what is missing, answers questions about the dominoes and only then sends a domino. No UI, so tests cover it.

const DominoAI = preload("res://scripts/ai/domino_ai.gd")

const DEFAULT_MODEL := "qwen3:8b"
const KEEP := 16       # messages of the chat that are sent along

const SYSTEM := """You are the domino designer's assistant inside a deckbuilding game's developer tools. Reply with ONE JSON object:
{"say": text for the developer, "domino": only when you make or change a domino}.
Talk naturally and briefly. If something needed for a new domino is missing (what it does, its name, its rarity), ask for it
in "say" and send no domino; choose sensible pips yourself unless told. When asked for ideas, suggest them in "say".
If the game cannot do what is asked, say so plainly in "say", name the nearest thing it can do, and send no domino.
For counts and lists use only the FACTS below. If they do not say, answer that you do not know; never guess a number.
Never claim a domino was saved: the developer saves it with the "Open in creator" button.

"""


## Counts worked out by code, so that the model does not have to count.
static func facts(catalogue: Array) -> String:
	var by_type := {}
	var by_rarity := {}
	var names := PackedStringArray()
	for r in catalogue:
		var one: Dictionary = DominoAI.level_one(r)
		names.append(str(r.get("name")))
		by_rarity[r.get("rarity")] = int(by_rarity.get(r.get("rarity"), 0)) + 1
		var seen := {}
		for e in one.get("effects", []):
			if e is Dictionary and not seen.has(e.get("type")):
				seen[e.get("type")] = true
				by_type.get_or_add(e.get("type"), []).append(str(r.get("name")))
	var out := "FACTS about the %d dominoes in the game (quote these, do not count yourself).\nRarity: %s\n" % [catalogue.size(), JSON.stringify(by_rarity)]
	for type in by_type:
		out += "%s (%d): %s\n" % [type, by_type[type].size(), ", ".join(PackedStringArray(by_type[type]))]
	return out + "All names: " + ", ".join(names)


static func system_text(catalogue: Array, current: Dictionary) -> String:
	# the rules of a domino are the same as in the one-shot mode, without its first line (the reply shape differs)
	var rules := DominoAI.SYSTEM.substr(DominoAI.SYSTEM.find("action:"))
	var out := SYSTEM + "Fields of \"domino\":\n" + rules + "\n\n" + facts(catalogue)
	if not current.is_empty():
		out += "\n\nCURRENT domino: " + JSON.stringify(DominoAI.short_view(current))
	return out


static func messages(history: Array, catalogue: Array, current: Dictionary) -> Array:
	return [{"role": "system", "content": system_text(catalogue, current)}] + history.slice(-KEEP)


static func reply_schema() -> Dictionary:
	var domino := DominoAI.reply_schema()
	domino.properties.erase("note")
	domino.properties.action["enum"] = ["create", "modify"]
	return {"type": "object", "required": ["say"], "properties": {"say": {"type": "string"}, "domino": domino}}
