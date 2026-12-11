extends RefCounted
## The events of the map (a node of kind "event"): a place with a story. The screen (scenes/event_window.tscn) shows a splash
## picture, your bust, maybe an NPC's, and a dialogue box. It runs in this order:
##   1. the DESCRIPTION: what you walk into ("you walk into the woods and discover a shrine")
##   2. the CONVERSATION with the NPC, if the event has one (a tree with decisions): not made yet, "talk" is empty for now
##   3. the CHOICE: a few options, you take one
## Every option is a list of reward SLOTS (see rewards.gd), so everything a reward can do an option can do: heal, upgrade,
## gain a domino or an artifact, lose HP ... and the windows for them are the ones the rewards already use.
##
## To add an event: a row in LIST (and its splash picture images/events/<splash>.png, 960 x 540, and optionally an NPC bust
## images/events/<npc>_bust.png). To add a kind of option: a row in OPTIONS (below) and its words in _option.
## An event is made when you walk in, from the run's seed, the act and the node: the same run always meets the same event
## with the same numbers there.

const Rewards = preload("res://scripts/rewards.gd")

## id -> the event. "pool" is which options it offers (see OPTIONS) and "offer" how many of them you may choose from.
const LIST := {
	"woods_shrine": {
		"title": "The Shrine in the Woods",
		"splash": "woods_shrine",
		"text": "You leave the path and walk into the woods. Between the trees you find an old shrine, covered in moss. A pale light glows inside it, and it feels as if it has been waiting for you.",
		"npc": "",
		"talk": [],
		"pool": ["heal", "upgrade_one", "upgrade_two", "free_domino", "artifact_for_hp"],
		"offer": 2,
	},
}

const HEAL_PCT := [20, 30]       # percent of your max HP the shrine heals (rolled when the event starts)
const HURT_PCT := [10, 20]       # percent of your max HP the artifact costs
const UPGRADES := ["upgrade_one", "upgrade_two"]   # two options that upgrade dominoes are never offered together


## Which event a node of the map is (there is one event for now: later this picks from LIST, from the same seed).
static func pick(g, node_id: int) -> String:
	var ids: Array = LIST.keys()
	return ids[absi(hash("which_event:%d:%d:%d" % [g.seed_value, g.map.act, node_id])) % ids.size()]


## The event for a node: {id, title, splash, text, npc, talk, options: [{id, name, text, slots}]}. Nothing in the game is changed.
static func make(g, event_id: String, node_id: int) -> Dictionary:
	var def: Dictionary = LIST[event_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("event:%d:%d:%d" % [g.seed_value, g.map.act, node_id])
	var heal_pct := rng.randi_range(HEAL_PCT[0], HEAL_PCT[1])      # all numbers are rolled first, so what is
	var hurt_pct := rng.randi_range(HURT_PCT[0], HURT_PCT[1])      # available never changes them
	var ids: Array = def.pool.duplicate()
	for i in range(ids.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var t = ids[i]
		ids[i] = ids[j]
		ids[j] = t
	var options := []
	for id in ids:
		if options.size() >= int(def.offer):
			break
		if UPGRADES.has(id) and options.any(func(o): return UPGRADES.has(o.id)):
			continue
		var o := _option(g, id, heal_pct, hurt_pct)
		if _available(g, o):
			options.append(o)
	return {"id": event_id, "title": def.title, "splash": def.splash, "text": def.text, "npc": def.npc,
			"talk": def.talk.duplicate(true), "options": options}


## One option: its slots are ready (their numbers rolled), its name and text say what you get and what it costs.
static func _option(g, id: String, heal_pct: int, hurt_pct: int) -> Dictionary:
	var slots := []
	var name := ""
	var text := ""
	var lethal := false           # taking it would kill you: the screen shows it in red, and the run ends if you do
	match id:
		"heal":
			var s := Rewards.prepare(g, {"k": "heal", "v": heal_pct, "pct": true})
			slots = [s]
			name = "Rest by the light"
			text = "Heal %d%% of your max HP (%d HP)." % [heal_pct, int(s.hp)]
		"upgrade_one":
			slots = [{"k": "upgrade_pick", "n": 1, "skip": false, "title": "The shrine hums", "sub": "Choose a domino to go up a level."}]
			name = "Hone a domino"
			text = "Choose 1 domino of your stack and upgrade it."
		"upgrade_two":
			slots = [{"k": "upgrade_random", "n": 2}]
			name = "Bless your stack"
			text = "2 random dominoes of your stack are upgraded."
		"free_domino":
			slots = [{"k": "domino", "n": 1, "of": 3, "skip": false, "title": "A gift", "sub": "Choose a domino to add to your stack."}]
			name = "Take a gift"
			text = "Choose 1 of 3 new dominoes. It is free."
		"artifact_for_hp":
			var h := Rewards.prepare(g, {"k": "hurt", "v": hurt_pct, "pct": true, "lethal": true})
			slots = [h, {"k": "relic", "n": 1, "of": 1, "skip": false, "title": "The shrine's gift", "sub": "Take this artifact."}]
			name = "Take the artifact"
			text = "Gain a random artifact, but lose %d%% of your max HP (%d HP)." % [hurt_pct, int(h.hp)]
			if int(h.hp) >= g.pl.hp:
				lethal = true
				text += " This will kill you."
	return {"id": id, "name": name, "text": text, "slots": slots, "lethal": lethal}


static func _available(g, option: Dictionary) -> bool:
	for s in option.slots:
		if not Rewards.available(g, s):
			return false
	return not option.slots.is_empty()


## Carry out an option (a slot after the other: the cost comes first). If it leaves you at 0 HP the artifacts get their one
## chance to save you (Lizard Tail), and if they do not the run is over (Game.finish: the game over screen).
static func claim(g, option: Dictionary) -> void:
	for s in option.slots:
		await Rewards.claim(g, s)
		if g.pl.hp <= 0:
			break
	if g.pl.hp <= 0:
		var why: String = g._death_reason()
		if why != "":
			g.finish(why)
