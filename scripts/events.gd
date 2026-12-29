extends RefCounted
## The events of the map (a node of kind "event"): a place with a story. The screen (scenes/event_window.tscn) shows a splash
## picture, your bust, maybe an NPC's, and a dialogue box. It runs in this order:
##   1. the DESCRIPTION: what you walk into ("you walk into the woods and discover a shrine")
##   2. the CONVERSATION with the NPC, if the event has one (a tree with decisions): not made yet, "talk" is empty for now
##   3. the CHOICE: a few options, you take one. What happened is told in the dialogue box. An option may lead to a NEW choice
##      (an option with "then": the Spiny Treasure's probe shows you the artifact, and the options come back with it named)
## Every option is a list of reward SLOTS (see rewards.gd), so everything a reward can do an option can do: heal, upgrade, gain
## a domino or an artifact, change pips for good, pin a domino to the top of the stack ... and the windows for them are the ones
## the rewards already use.
##
## When you walk into an event node one is picked at random from the events of the act (LIST "acts": [1] means only act 1, an empty
## list means any act). It is made from the run's seed, the act and the node: the same run always meets the same event with the
## same numbers there, including which of the 50% options appear.
##
## The events are DATA: data/events.json. To add one, add an entry there and its splash picture
## images/event_art/<splash>.png (960 x 540, an NPC bust is images/event_art/<npc>_bust.png). No code needed.
## Numbers that must not change while you choose (percent of HP, gems) are rolled once, when the event is made.

const Dominoes = preload("res://scripts/dominoes.gd")
const Rewards = preload("res://scripts/rewards.gd")
const Enemies = preload("res://scripts/enemies.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")

## id -> the event.
##   pool     the option ids, in the order they are shown (or shuffled: "shuffle")
##   offer    how many options you may choose from (the first ones that can be used)
##   rolls    {name: [lo, hi]} numbers rolled when the event starts (then stored in the event: event.rolls)
##   chance   {option id: chance} an option that only appears with this chance (0.5 = half of the time)
##   acts     the acts it can appear in ([] = all)
##   categories  from CATEGORIES: only a class with AT LEAST ONE of them meets the event ([] = everyone)
##   The Event editor (Developer menu) edits all of this.
##   holds_artifact  an artifact is chosen when the event starts ({artifact}, {artifact_title}, {artifact_text})
##   follow   {name: {text, options}} what comes after an option with "then": name
##   options  {option id (unique over all events): option}
## An option: {name, text, slots} (slots: see rewards.gd, plus {"k": "gift", "what": domino, "title"}), and may have
##   group "upgrade" (never two of these together), need (dominoes you must have), need_upgraded (upgraded dominoes),
##   needs_artifact, then, and {by: roll name, variants: [{text, slots}, ...]} instead of text and slots.
## In a name, a text or a slot: {roll name}, {hp} (what the first HP slot really costs or gives you), {hp*2},
## {gift:domino}, {relic_title:id}, {relic_text:id}.
const PATH := "res://data/events.json"
## What an event can be limited to.
const CATEGORIES: Array = DominoSchema.CLASS_CATEGORIES + DominoSchema.GEAR_CATEGORIES + DominoSchema.THEME_CATEGORIES

static var LIST: Dictionary = load_file(PATH)
static var UPGRADES: Array = _upgrade_ids()   # options that upgrade dominoes are never offered together


static func load_file(path: String) -> Dictionary:
	var out := {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("%s cannot be read (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return out
	for id in json.data:
		var def = Enemies._whole(json.data[id])
		var wrong := errors(def)
		if wrong.is_empty():
			out[id] = def
		else:
			push_error("event '%s' left out: %s" % [id, ", ".join(wrong)])
	return out


## Mistakes that would break an event: such an event is left out.
static func errors(def) -> Array:
	if not def is Dictionary:
		return ["not an object"]
	var out := []
	for key in ["title", "splash", "text", "npc"]:
		if not def.get(key) is String:
			out.append('"%s" must be text' % key)
	for key in ["pool", "talk", "acts"]:
		if not def.get(key) is Array:
			out.append('"%s" must be a list' % key)
	for key in ["rolls", "chance", "options"]:
		if not def.get(key) is Dictionary:
			out.append('"%s" must be an object' % key)
	if not def.get("offer") is int or not def.get("shuffle") is bool:
		out.append('"offer" must be a number and "shuffle" true or false')
	if not def.get("categories", []) is Array:
		out.append('"categories" must be a list')
	else:
		for c in def.get("categories", []):
			if not CATEGORIES.has(c):
				out.append("no category '%s'" % c)
	if not out.is_empty():
		return out
	if def.pool.is_empty():
		out.append("it has no options")
	for k in def.rolls:
		var r = def.rolls[k]
		if not (r is Array and r.size() == 2 and r[0] is int and r[1] is int and r[0] <= r[1]):
			out.append("roll '%s' must be [lo, hi]" % k)
	var named: Array = def.pool.duplicate()
	for name in def.get("follow", {}):
		var f: Dictionary = def.follow[name]
		if not f.get("text") is String or not f.get("options") is Array or f.options.is_empty():
			out.append("follow-up '%s' needs a text and options" % name)
		else:
			named.append_array(f.options)
	for id in named:
		if not def.options.has(id):
			out.append("no option '%s'" % id)
	for id in def.options:
		var o: Dictionary = def.options[id]
		if not o.get("name") is String:
			out.append("option '%s' has no name" % id)
		if o.has("then") and not def.get("follow", {}).has(o.then):
			out.append("option '%s': no follow '%s'" % [id, o.then])
		if o.has("by") and not def.rolls.has(o.by):
			out.append("option '%s': no roll '%s'" % [id, o.by])
		for v in o.get("variants", [o]):
			if not v.get("text") is String or not v.get("slots") is Array or v.slots.is_empty():
				out.append("option '%s' needs a text and slots" % id)
				continue
			for s in v.slots:
				if not (s is Dictionary and s.get("k") is String):
					out.append("option '%s': a slot without \"k\"" % id)
				elif s.k in ["gift", "give_domino"] and not Dominoes.has_name(str(s.get("what", ""))):
					out.append("option '%s': no domino '%s'" % [id, s.get("what", "")])
				elif s.k == "give_relic" and s.get("what") != "{artifact}" and _relic(str(s.get("what", ""))) == null:
					out.append("option '%s': no artifact '%s'" % [id, s.get("what", "")])
	return out


static func _upgrade_ids() -> Array:
	var out := []
	for def in LIST.values():
		for id in def.options:
			if def.options[id].get("group", "") == "upgrade":
				out.append(id)
	return out


static func _find_option(id: String) -> Dictionary:
	for def in LIST.values():
		if def.options.has(id):
			return def.options[id]
	return {}


## Which event a node of the map is: one of the events of this act, chosen from the run's seed.
static func pick(g, node_id: int) -> String:
	var allowed := func(id): return for_class(LIST[id], g.player_categories())
	var ids := ids_for_act(g.map.act).filter(allowed)
	if ids.is_empty():                 # (no event for this act: any your class can meet)
		ids = LIST.keys().filter(allowed)
	var rng := RandomNumberGenerator.new()      # (hash % size alone only ever reached half of the events once there were 6)
	rng.seed = hash("which_event:%d:%d:%d" % [g.seed_value, g.map.act, node_id])
	return ids[rng.randi() % ids.size()]


## The events that can happen in an act (an event with "acts": [] can happen in any).
static func ids_for_act(act: int) -> Array:
	var ids := []
	for id in LIST:
		if in_act(LIST[id], act):
			ids.append(id)
	return ids


static func for_class(def: Dictionary, owned: Array) -> bool:
	var wanted: Array = def.get("categories", [])
	return wanted.is_empty() or wanted.any(func(c): return Dominoes.in_category(owned, c))


## Write the events to the file. A running game cannot write into res://, so only from the Godot editor.
static func save(list: Dictionary, path := PATH) -> Error:
	return Enemies.save(list, path)


## Read the file again (the Event editor plays its unsaved copy through LIST).
static func reload() -> void:
	LIST = load_file(PATH)
	UPGRADES = _upgrade_ids()


static func in_act(def: Dictionary, act: int) -> bool:
	var acts: Array = def.get("acts", [])
	return acts.is_empty() or acts.has(act)


## The event for a node: {id, title, splash, text, npc, talk, say, rolls, state, options: [{id, name, text, slots, lethal}]}.
## Nothing in the game is changed.
static func make(g, event_id: String, node_id: int) -> Dictionary:
	var def: Dictionary = LIST[event_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("event:%d:%d:%d" % [g.seed_value, g.map.act, node_id])
	var rolls := {}
	for k in def.rolls:                                   # all numbers are rolled first, so what is
		rolls[k] = rng.randi_range(def.rolls[k][0], def.rolls[k][1])   # available never changes them
	var appears := {}
	for k in def.chance:
		appears[k] = rng.randf() < float(def.chance[k])
	var ev := {"id": event_id, "title": def.title, "splash": def.splash, "text": def.text, "npc": def.npc,
			"talk": def.talk.duplicate(true), "say": "", "rolls": rolls, "state": {}, "options": []}
	if def.get("holds_artifact", false):                   # chosen now: a probe can tell you which
		var pool: Array = Rewards._relic_pool(g, false, "", "")
		if not pool.is_empty():
			ev.state["artifact"] = pool[rng.randi() % pool.size()].id
	var ids: Array = def.pool.duplicate()
	if bool(def.shuffle):
		for i in range(ids.size() - 1, 0, -1):
			var j: int = rng.randi() % (i + 1)
			var t = ids[i]
			ids[i] = ids[j]
			ids[j] = t
	var options := []
	for id in ids:
		if options.size() >= int(def.offer):
			break
		if appears.has(id) and not appears[id]:
			continue
		if UPGRADES.has(id) and options.any(func(o): return UPGRADES.has(o.id)):
			continue
		var o := _option(g, id, int(rolls.get("heal_pct", 0)), int(rolls.get("hurt_pct", 0)), ev)
		if _available(g, o):
			options.append(o)
	ev.options = options
	return ev


## One option: its slots are ready (their numbers rolled), its name and text say what you get and what it costs.
## heal_pct and hurt_pct override the rolls of those names (the tests use this).
static func _option(g, id: String, heal_pct: int, hurt_pct: int, ev: Dictionary = {}) -> Dictionary:
	var def := _find_option(id)
	var state: Dictionary = ev.get("state", {})
	if def.is_empty() or (def.get("needs_artifact", false) and not state.has("artifact")):
		return {"id": id, "name": "", "text": "", "slots": [], "lethal": false}
	var values: Dictionary = ev.get("rolls", {}).duplicate()
	if heal_pct > 0:
		values["heal_pct"] = heal_pct
	if hurt_pct > 0:
		values["hurt_pct"] = hurt_pct
	if state.has("artifact"):
		values.merge(_artifact_words(state.artifact))
	var body: Dictionary = def
	if def.has("variants"):
		body = def.variants[clampi(int(values.get(def.by, 0)), 0, def.variants.size() - 1)]
	var slots := []
	for raw in body.slots:
		var s: Dictionary = raw.duplicate()
		for key in s:
			if s[key] is String:
				s[key] = _fill(g, s[key], values)
		if s.k == "gift":
			s = _gift(g, s.what, s.get("title", "A gift"))
		elif s.k in Rewards.VITALS:
			s = Rewards.prepare(g, s)
			if not values.has("hp"):
				values["hp"] = int(s.hp)
				values["hp*2"] = int(s.hp) * 2
		slots.append(s)
	var name := str(_fill(g, def.name, values))
	var text := str(_fill(g, body.text, values))
	var lethal := false           # taking it would kill you: the screen shows it in red, and the run ends if you do
	for s in slots:
		if s.k == "hurt" and int(s.hp) >= g.pl.hp:
			lethal = true
	if lethal:
		text += " This will kill you."
	return {"id": id, "name": name, "text": text, "slots": slots, "lethal": lethal, "then": def.get("then", ""), "need": def.get("need", 0)}


## Fill the {words} of a string. A string that is exactly one {number} becomes that number.
static func _fill(g, text: String, values: Dictionary):
	if text.begins_with("{") and text.ends_with("}") and values.get(text.substr(1, text.length() - 2)) is int:
		return values[text.substr(1, text.length() - 2)]
	var re := RegEx.new()
	re.compile("\\{([^{}]+)\\}")
	var out := ""
	var from := 0
	for m in re.search_all(text):
		var word := m.get_string(1)
		var with: String = m.get_string()
		if values.has(word):
			with = str(values[word])
		elif word.begins_with("gift:"):
			var title := word.trim_prefix("gift:")
			with = ("an %s" % title if title[0].to_lower() in "aeiou" else "a %s" % title) if _can_use(g, title) else "a rare domino"
		elif word.begins_with("relic_"):
			var r = _relic(word.get_slice(":", 1))
			if r != null:
				with = r.title if word.begins_with("relic_title:") else _plain(r.text)
		out += text.substr(from, m.get_start() - from) + with
		from = m.get_end()
	return out + text.substr(from)


## {artifact}, {artifact_title} and {artifact_text} of the artifact the event holds.
static func _artifact_words(id: String) -> Dictionary:
	var r = _relic(id)
	return {"artifact": id, "artifact_title": r.title if r != null else "something", "artifact_text": _plain(r.text) if r != null else ""}


static func _available(g, option: Dictionary) -> bool:
	if option.slots.is_empty():
		return false
	if g.collection.size() < int(option.get("need", 0)):
		return false
	var need_upgraded := int(_find_option(option.id).get("need_upgraded", 0))
	if need_upgraded > 0 and Rewards._eligible(g, false, 2).size() < need_upgraded:
		return false
	for s in option.slots:
		if not Rewards.available(g, s):
			return false
	return true


## Carry out an option (a slot after the other: the cost comes first). Returns {text: what happened (what the rewards noted),
## next: the options to choose from now, or [] when the event is over}. If it leaves you at 0 HP the artifacts get their one chance
## to save you (Jade Pendant), and if they do not the run is over (Game.finish: the game over screen).
static func claim(g, option: Dictionary) -> Dictionary:
	var lines := PackedStringArray()
	for s in option.slots:
		g.reward_note = ""
		s["source"] = "event"          # event-only dominoes can turn up here
		await Rewards.claim(g, s)
		if g.reward_note != "":
			lines.append(g.reward_note)
		if g.pl.hp <= 0:
			break
	if g.pl.hp <= 0:
		var why: String = g._death_reason()
		if why != "":
			g.finish(why)
			return {"text": "", "next": []}
	var res := {"text": " ".join(lines), "next": []}
	if str(option.get("then", "")) != "":
		var more := _after(g, option)
		res.text = (res.text + " " + str(more.text)).strip_edges()
		res.next = more.options
	return res


## What follows an option that has a "then": the words, and the options to choose from now.
static func _after(g, option: Dictionary) -> Dictionary:
	var ev: Dictionary = g.event
	var follow: Dictionary = LIST[ev.id].get("follow", {}).get(str(option.then), {})
	if follow.is_empty():
		return {"text": "", "options": []}
	var values: Dictionary = ev.rolls.duplicate()
	if ev.state.has("artifact"):
		values.merge(_artifact_words(ev.state.artifact))
	var options := []
	for id in follow.options:
		var o := _option(g, id, 0, 0, ev)
		if _available(g, o):
			options.append(o)
	return {"text": str(_fill(g, follow.text, values)), "options": options}


static func _relic(id: String):
	return load("res://scripts/relics/relics.gd").by_id(id)


## An artifact's text without its :icon: codes.
static func _plain(text: String) -> String:
	var re := RegEx.new()
	re.compile(":([a-z_]+):")
	return re.sub(text, "$1", true)


## Can this class use the domino an event names?
static func _can_use(g, title: String) -> bool:
	var d = g.data[Dominoes.index_of(title)]
	return Dominoes.can_offer(d.categories, g.player_categories(), "event")


## The reward slot of a named gift, or one random domino of its rarity for a class that cannot use it.
static func _gift(g, title: String, heading: String) -> Dictionary:
	if _can_use(g, title):
		return {"k": "give_domino", "what": title, "skip": false, "title": heading, "sub": "Take it."}
	return {"k": "domino", "n": 1, "of": 1, "rarity": g.data[Dominoes.index_of(title)].rarity, "skip": false, "title": heading, "sub": "Take it."}
