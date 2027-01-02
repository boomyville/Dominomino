extends "res://tests/harness.gd"
const DominoSchema = preload("res://scripts/domino_schema.gd")
## Tests for the Domino chatbot (scripts/ai/domino_ai.gd and the window). No model needed. Run:
##   godot --headless -s tests/test_domino_chat.gd

const DominoAI = preload("res://scripts/ai/domino_ai.gd")
const Schema = preload("res://scripts/domino_schema.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DominoChat = preload("res://scripts/domino_chat.gd")


func _initialize() -> void:
	_run()


func row(name_: String) -> Dictionary:
	return Dominoes.CATALOGUE.filter(func(r): return r.name == name_)[0]


func _run() -> void:
	await process_frame
	for ex in DominoAI.EXAMPLES:
		var cur: Dictionary = {} if ex[1] == "" else DominoAI.apply(DominoAI.EXAMPLES[0][2], {}).row
		expect(DominoAI.apply(ex[2], cur).has("row"), "example '%s' gives a valid row" % ex[0])
	var made: Dictionary = DominoAI.apply(DominoAI.EXAMPLES[0][2], {}).row
	expect(made.effects[0].amount == [3, 4, 5, 6, 8], "a common domino gets five levels")
	expect(made.categories == ["contact"], "an attack is contact")
	var slash := row("Slash")
	var hit: Dictionary = DominoAI.apply({"action": "modify", "effects": [{"type": "damage", "amount": 9}]}, slash).row
	expect(hit.effects[0].amount[1] == 9 and hit.animation == slash.animation, "a change keeps the rest")
	var same: Dictionary = DominoAI.apply({"action": "modify", "name": "Slice", "effects": DominoAI.short_view(slash).effects}, slash).row
	expect(same.effects == slash.effects, "unchanged effects keep their hand-made levels")
	expect(DominoAI.apply({"action": "modify", "rarity": "rare"}, row("Guard")).has("row"), "a rarity change refits the levels")
	var all_ok := true
	for r in Dominoes.CATALOGUE:
		var got := DominoAI.apply({"action": "modify", "pips": [3, 3]}, r)
		if not got.has("row"):
			all_ok = false
			print("      ", r.name, ": ", got)
	expect(all_ok, "every domino of the game can be modified")
	expect(DominoAI.apply({"action": "create", "name": "X"}, {}).has("error"), "no effects is an error")
	expect(DominoAI.apply({"action": "modify"}, {}).has("error"), "modify needs a domino")
	expect(DominoAI.apply({"action": "unsupported", "note": "no"}, {}).has("unsupported"), "unsupported is passed on")
	expect(DominoAI.apply(null, {}).has("error"), "bad JSON is an error")
	expect(DominoAI.mentioned("make twin strike stronger", Dominoes.CATALOGUE).name == "Twin Strike", "finds the named domino")
	expect(DominoAI.mentioned("a slashing idea", Dominoes.CATALOGUE).is_empty(), "whole words only")
	var Counting = preload("res://scripts/ai/domino_phrases.gd")
	for pair in [["deals damage equal to 1 / 2/ 3 x number of dominoes in hand", "hand"], ["gain 2 shield for each skill in hand", "hand_skill"],
			["5 damage per fury", "fury"], ["deals damage equal to your shield", "shield"], ["deals damage equal to shield", "shield"],
			["deals 3/4/5 damage for every attack played this turn", "played_attack"]]:
		var effects: Array = Counting.read(pair[0]).get("effects", [])
		expect(("" if effects.is_empty() else str(effects[0].get("per"))) == pair[1], "counted by: %s" % pair[0])
	var Words = preload("res://scripts/ai/domino_phrases.gd")
	for pair in [["gain 1/2/3/4/5 fury. gain 1/2/3/4/5 fortitude. 4|5", ["fury", "gain_fortitude"]],
			["apply 5/7/9 fury to user and target. 1/6 pips.", ["fury", "apply_fury_enemy"]],
			["pick 1/2/2/3 attack dominoes from your discard pile and palce them into your stack/stack/hand/hand.", ["recall_attacks"]],
			["apply 3/5/8 strike power.", ["gain_strikepower"]],
			["downtick a random / 1 / 2/ any dominoes inyour hand by 1.", ["downtick"]]]:
		expect(Words.read(pair[0]).get("effects", []).map(func(e): return e.type) == pair[1], "read: %s" % pair[0].left(40))
	var Reader = preload("res://scripts/ai/domino_phrases.gd")
	expect(Reader.pips("4/6", true) == [4, 6], "4/6 answers the pips question")
	expect(Reader.read("deals 5 damage. ? | 1").get("effects", []).size() == 1, "pips repeated at the end do not lose the reader")
	var Phrases = preload("res://scripts/ai/domino_phrases.gd")
	var Rules = preload("res://scripts/domino_schema.gd")
	var asks := {
		"make a domino called infernal blade. it is uncommon. user discard 3/2/1/1 dominoes from hand. deals 23/27/31/36 damage. ephemeral.": ["discard", "damage"],
		"make a domino called disaster cycle. rare. pips are 1-3|4-6. volatile. applies lowest pip impair on target. applies highest pip vulnerable on target.": ["impair_enemy", "apply_vulnerable_enemy"],
		"make a new domino called echo slash. pips ?|1. uncommon. deals 1/2/3/4 x lowest pip dmg. add an aphemeral temporary version in hand, then applies uptick +1 to it.": ["damage", "copy_self"],
	}
	for text in asks:
		var got: Dictionary = Phrases.read(text)
		expect(got.get("effects", []).map(func(e): return e.type) == asks[text], "read: %s" % text.left(45))
		var row := {"name": "Test", "rarity": "uncommon", "pips": [1, 2], "effects": got.get("effects", [])}
		var wrong: Array = Rules.validate(row)
		expect(wrong.is_empty(), "the game accepts it %s" % [wrong])
	expect(Phrases.read(asks.keys()[0]).ephemeral and not Phrases.read(asks.keys()[2]).ephemeral, "ephemeral domino, not ephemeral copy")
	expect(Phrases.pips("? | 1") == ["?", 1] and Phrases.pips("wild then 1", true) == ["?", 1], "wild pips")
	expect(Phrases.pips(asks.keys()[1]) == [{"volatile": [1, 3]}, {"volatile": [4, 6]}], "volatile pips")
	expect(Phrases.read("deal 5 damage and make the enemy dance").is_empty(), "half understood is left to the model")
	var shell := DominoAI.stated("It grants 1 invincibility and user loses 9/6/3 HP")
	var fixed: Dictionary = DominoAI.corrected({"action": "create", "name": "Mortal Shell", "effects": [
			{"type": "shield", "amount": 1}, {"type": "self_damage", "amount": 9}]}, shell, {})
	expect(fixed.effects.map(func(e): return e.type) == ["gain_invincibility", "self_damage"], "invincibility is not shield")
	expect(fixed.effects[1].amount == [9, 6, 3], "HP lost per level as written")
	expect(DominoSchema.parse_text('{"name": "X"\n"rarity": "rare"}').has("error"), "a missing comma is an error, not a crash")
	expect(DominoAI.answer_text({"effects": [{"type": "damage", "amount": 4}]}) == '{"effects":[{"type":"damage","amount":4}]}', "type is written first")
	expect(DominoAI.mentioned("a skill called turtle, 12 block", Dominoes.CATALOGUE).is_empty(), "a new name wins over a stat word")
	expect(DominoAI.mentioned("rising tide uptick up to 2", Dominoes.CATALOGUE).is_empty(), "uptick as an effect")
	expect(DominoAI.mentioned("make block better", Dominoes.CATALOGUE).name == "Block", "Block by name still works")
	expect(DominoAI.stated("strike from turn 3 only").condition == "turn_3_or_later", "from turn N")
	expect(DominoAI.stated("remove the condition on strike").condition == "always", "remove the condition")
	# two messages, and a bad answer like a small model gives
	var said := DominoAI.stated("can we make a skill called last resort?\nDeal 30/40/50 damage. It will be a rare domino. "
			+ "It can only be played if draw pile is zero. pips will be 2 / 4")
	var bad := {"action": "create", "name": "Jab", "effects": [{"type": "damage", "amount": 30}, {"type": "damage", "amount": 40}]}
	var last: Dictionary = DominoAI.apply(DominoAI.corrected(bad, said, {}), {}).get("row", {})
	expect(last.get("name") == "Last Resort" and last.rarity == "rare" and last.pips == [2, 4], "stated name, rarity and pips win")
	expect(last.get("condition") == "stack_has_0_or_fewer", "stated condition wins")
	expect(last.effects.size() == 1 and last.effects[0].amount == [30, 40, 50], "numbers per level are kept")
	expect(DominoAI.stated("it will do 30/40/50 damage and have 2 | 4 pips").get("pips") == [2, 4], "pips before the word")
	var many: Array = []
	for i in 25:
		many.append({"type": "damage", "amount": 1})
	expect(DominoAI.apply({"action": "create", "name": "Y", "effects": many}, {}).row.effects.size() == 1, "repeats are dropped")
	# the conversation, with no model at all
	var talk = DominoChat.open_over(self)
	talk.clear()
	var lines := func(t: String):
		talk.input_e.text = t
		talk.submit()
		return talk.log_l.get_parsed_text().strip_edges().split("\n")
	expect("What should it do?" in lines.call("can we make a attack called test blow")[-1], "asks for the effect")
	expect("rarity" in lines.call("the effect would be deal 30 damage")[-1], "then the rarity")
	expect("pips" in lines.call("rare")[-1], "then the pips")
	lines.call("2 | 4")
	expect(talk._draft.get("name") == "Test Blow" and talk._draft.pips == [2, 4] and talk._draft.rarity == "rare", "the domino is built")
	expect(DominoAI.level_one(talk._draft).effects[0].amount == 30 and talk._replaces == "", "a new one with the damage asked for")
	expect("already exists" in lines.call("make a new attack called Slash that deals 5 damage")[-1], "a taken name is asked again")
	expect("Cancelled" in lines.call("cancel")[-1], "cancel")
	expect("What should" in lines.call("make a new skill")[-1], "a bare request asks")
	lines.call("gain 6 shield and draw 2")
	lines.call("call it Test Wall")
	lines.call("any")
	lines.call("any")
	expect(talk._draft.name == "Test Wall" and talk._draft.effects.size() == 2 and talk._draft.pips == [1, 2], "defaults for any")
	talk.clear()
	lines.call("i want to make a new domino")
	expect("What should it do?" in lines.call("it will be called Testpower")[-1], "a name is not an effect")
	expect("needs new code" in lines.call("It will grant 3 shields per 10% of enemy hp")[-1], "an effect the game lacks is said at once")
	expect("rarity" in lines.call("gain 3 shield")[-1], "another effect goes on")
	lines.call("it will be a common")
	lines.call("pips can be 3/4")
	expect(talk._draft.get("name") == "Testpower" and talk._draft.pips == [3, 4] and talk._draft.rarity == "common", "built as said")
	talk.clear()
	lines.call("make a new skill called Test Late")
	lines.call("rare")
	lines.call("draw 2")
	lines.call("any")
	expect(talk._draft.get("name") == "Test Late", "answers in any order")
	talk.clear()
	lines.call("make a new skill called Test Grit")
	lines.call("gain 1 shield for every 3% of hp missing")
	lines.call("uncommon")
	lines.call("any")
	expect(talk._draft.effects[0].get("per") == "missing_3_percent_hp", "missing HP is read")
	# the effect itself, in a battle
	var g = load("res://scripts/game.gd").new()
	g.foe = load("res://scripts/foe.gd").new(1)
	g.in_battle = true
	g.pl.max_hp = 100
	g.pl.hp = 82
	var Link = load("res://scripts/effects/link.gd")
	var counts := func(id: String) -> int: return Link.count(id, g, null, null, null)
	expect(counts.call("missing_3_percent_hp") == 6 and counts.call("missing_10_percent_hp") == 1, "percent rounds down")
	expect(counts.call("missing_5_hp") == 3, "HP rounds down")
	g.pl.hp = 100
	expect(counts.call("missing_1_percent_hp") == 0, "nothing missing, nothing counted")
	expect(Link.knows("missing_5_hp") and not Link.knows("missing_0_hp") and not Link.knows("missing_hp"), "the ids")
	var will := row("Willpower")
	expect(Schema.validate(will).is_empty() and Schema.level_ids(will).size() == 4, "Willpower is valid, four levels")
	talk.clear()
	# counting questions are answered by code
	var Count = load("res://scripts/ai/domino_count.gd")
	var count := func(q: String) -> String: return Count.answer(q, Dominoes.CATALOGUE)
	var six := Dominoes.CATALOGUE.filter(func(r): return DominoAI.level_one(r).pips.any(func(p): return not (p is String or p is Dictionary) and int(p) == 6)).size()
	expect(count.call("how many 6 pip dominoes").begins_with("%d dominoes with a 6" % six), "dominoes with a 6")
	var attacks := 0
	for i in Dominoes.CATALOGUE.size():
		attacks += int(Dominoes.make_data(i, Dominoes.TY[i]).type() == "attack")
	expect(count.call("how many attack dominoe r there").begins_with("%d attack dominoes" % attacks), "attack dominoes, typos and all")
	expect("Willpower" in count.call("which dominoes give shield?"), "lists by effect")
	expect(count.call("how many dominoes need no shield to be played") == "", "a question it does not understand goes to the model")
	expect(count.call("make a new attack domino") == "", "a request is not a question")
	var listed: Array = []
	Count.answer("how many attack dominoes are there", Dominoes.CATALOGUE, listed)
	Count.answer("how many of those are rare", Dominoes.CATALOGUE, listed)
	var rare_attacks: String = count.call("how many rare attack dominoes")
	expect(rare_attacks.begins_with("%d " % listed.size()), "a follow-up narrows the last answer")
	expect(Count.answer("how many of the rare ones have 6 pip in it", Dominoes.CATALOGUE, listed).begins_with("1 "), "and again")
	# conversation mode, with the model's answers put in by hand
	var Talk = load("res://scripts/ai/domino_talk.gd")
	var facts: String = Talk.facts(Dominoes.CATALOGUE)
	expect("shield (" in facts and "Willpower" in facts, "facts are counted by code")
	talk.talk_c.set_pressed_no_signal(true)
	var answer := func(user: String, reply: Dictionary):
		talk.input_e.text = user
		talk.submit()
		talk.client.cancel()
		talk._answer = JSON.stringify(reply)
		talk._read_talk()
		talk.client.cancel()
		return talk.log_l.get_parsed_text()
	expect("What should it do?" in answer.call("i want a new domino", {"say": "What should it do?"}), "a question is shown")
	expect(talk._draft.is_empty(), "and no domino is made")
	answer.call("rare, called Test Talk, draw 2", {"say": "Here it is.", "domino": {"action": "create", "name": "X", "effects": [{"type": "draw", "amount": 2}]}})
	expect(talk._draft.name == "Test Talk" and talk._draft.rarity == "rare", "a domino in the answer is built")
	expect(talk._history.size() == 4 and talk._history[0].content == "i want a new domino", "the chat is remembered")
	answer.call("make it draw 3", {"say": "Done.", "domino": {"action": "modify", "effects": [{"type": "draw", "amount": 3}]}})
	expect(DominoAI.level_one(talk._draft).effects[0].amount == 3 and talk._draft.name == "Test Talk", "the draft is changed")
	talk.clear()
	answer.call("its called supernova. 1|6. it is a light category domino. rare attack", {"say": "What should it do?"})
	answer.call("ok the effect will be deal 3/6/9 damage for every 6 pip on the board", {"say": "The game cannot track pips."})
	var nova: Dictionary = talk._draft
	expect(nova.get("name") == "Supernova" and nova.pips == [1, 6] and nova.rarity == "rare" and "light" in nova.categories, "Supernova from two messages")
	var per_pip: Dictionary = nova.get("effects", [{}])[0]
	expect(per_pip.get("amount") == [3, 6, 9] and per_pip.get("per") == "pips" and per_pip.get("pip_number") == 6 and per_pip.get("where") == "board", "per 6 pip on the board")
	talk.clear()
	talk.talk_c.set_pressed_no_signal(false)
	var chat = DominoChat.open_over(self)
	expect(chat.visible, "the window opens")
	chat.close()
	chat._draft = made
	chat.open_in_creator()
	await process_frame
	var creator = root.get_node("DominoCreator")
	expect(str(creator.read_row().name) == "Jab", "the creator shows the draft")
	chat._draft = hit
	chat._replaces = "Slash"
	chat.open_in_creator()
	await process_frame
	expect(creator._editing == "Slash", "a change edits the domino it came from")
	finish()
