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
## To add an event: a row in LIST, its rolls and chances, its options in _option (a "match" on the option id), and its splash picture
## images/event_art/<splash>.png (960 x 540, an NPC bust is images/event_art/<npc>_bust.png). An event with follow-up choices adds a branch
## to _after. Numbers that must not change while you choose (percent of HP, gems) are rolled once, when the event is made.

const Dominoes = preload("res://scripts/dominoes.gd")
const Rewards = preload("res://scripts/rewards.gd")

## id -> the event.
##   pool     the option ids, in the order they are shown (or shuffled: "shuffle")
##   offer    how many options you may choose from (the first ones that can be used)
##   rolls    {name: [lo, hi]} numbers rolled when the event starts (then stored in the event: event.rolls)
##   chance   {option id: chance} an option that only appears with this chance (0.5 = half of the time)
##   acts     the acts it can appear in ([] = all)
const LIST := {
	"woods_shrine": {
		"title": "The Shrine in the Woods",
		"splash": "woods_shrine",
		"text": "You leave the path and walk into the woods. Between the trees you find an old shrine, covered in moss. A pale light glows inside it, and it feels as if it has been waiting for you.",
		"npc": "",
		"talk": [],
		"pool": ["heal", "upgrade_one", "upgrade_two", "free_domino", "artifact_for_hp"],
		"offer": 2,
		"shuffle": true,
		"rolls": {"heal_pct": [20, 30], "hurt_pct": [10, 20]},
		"chance": {},
		"acts": [],
	},
	"spiny_treasure": {
		"title": "Search for Spiny Treasure",
		"splash": "spiny_treasure",
		"text": "A chest lies in a bed of thorns. Something glitters inside it, and every way in is lined with spines as long as your fingers. Getting what is in there is going to cost you blood.",
		"npc": "",
		"talk": [],
		"pool": ["spiny_pain", "spiny_coins", "spiny_artifact", "spiny_probe"],
		"offer": 4,
		"shuffle": false,
		"rolls": {"pain_pct": [20, 30], "big_gems": [7, 10], "small_gems": [2, 4], "maxhp_pct": [10, 15]},
		"chance": {},
		"acts": [],
	},
	"corrupted_waters": {
		"title": "Corrupted Waters",
		"splash": "corrupted_waters",
		"text": "A pool of glowing, sickly water fills the clearing. It hums. When you lean over it your reflection does not move with you. It looks as if the water wants to trade.",
		"npc": "",
		"talk": [],
		"pool": ["water_drink", "water_rare", "water_heal", "water_purge"],
		"offer": 4,
		"shuffle": false,
		"rolls": {"rare_pct": [10, 20]},
		"chance": {"water_heal": 0.5, "water_purge": 0.5},
		"acts": [],
	},
	"madness": {
		"title": "Madness",
		"splash": "madness",
		"text": "The room tilts. The walls breathe in and out. A voice that sounds exactly like yours offers to rearrange you, if you only ask nicely.",
		"npc": "",
		"talk": [],
		"pool": ["mad_one", "mad_three", "mad_pay", "mad_gems"],
		"offer": 4,
		"shuffle": false,
		"rolls": {"pay": [4, 6], "gain": [6, 8]},
		"chance": {"mad_pay": 0.5, "mad_gems": 0.5},
		"acts": [],
	},
	"sacrificial_altar": {
		"title": "Sacrificial Altar",
		"splash": "blessing",                  # (needs its own picture: images/event_art/sacrificial_altar.png)
		"text": "A black stone altar stands in a ring of burnt-out candles. Old stains run down its sides. Something here still takes offerings, and still pays for them.",
		"npc": "",
		"talk": [],
		"pool": ["altar_offer", "altar_trade", "altar_hone", "altar_vigour"],
		"offer": 4,
		"shuffle": false,
		"rolls": {"scar": [0, 1], "offer_pct": [20, 25], "scar_pct": [8, 12], "trade_pct": [10, 15], "grow": [5, 8], "grow_pct": [20, 25]},
		"chance": {},
		"acts": [],
	},
	"domino_cache": {
		"title": "The Forgotten Cache",
		"splash": "spiny_treasure",           # (needs its own picture: images/event_art/domino_cache.png)
		"text": "Behind a loose stone you find a cache of dominoes, stacked in neat rows and untouched for years. A faded sign leans against it: take what you need, or pay the keeper and take your pick of the rest.",
		"npc": "",
		"talk": [],
		"pool": ["cache_take", "cache_pay"],
		"offer": 2,
		"shuffle": false,
		"rolls": {"pay": [3, 6]},
		"chance": {},
		"acts": [],
	},
	"blessing": {
		"title": "Blessing",
		"splash": "blessing",
		"text": "Pale light falls through a broken roof onto a stone altar. Soft voices offer to put your dominoes in a better order, if you let them.",
		"npc": "",
		"talk": [],
		"pool": ["bless_top", "bless_bottom", "bless_undo"],
		"offer": 3,
		"shuffle": false,
		"rolls": {},
		"chance": {},
		"acts": [],
	},
}

const UPGRADES := ["upgrade_one", "upgrade_two"]   # two options that upgrade dominoes are never offered together
const DRINK_COSTS := 7           # dominoes the corrupted waters take
const DRINK_NEEDS := 14          # ... and you need at least this many (so 7 are left)
const PURGE_NEEDS := 6           # dominoes you need for the waters to take 3 of them
const BLESS_NEEDS := 3           # upgraded dominoes you need for the Blessing to take 3 back
const BLESS_GEMS := 35
const CACHE_FREE_OF := 3         # dominoes the cache shows for free (you take 1 to 3 of them)
const CACHE_PAID_OF := 4         # ... and when you pay (you take 0 to 4 of them)


## Which event a node of the map is: one of the events of this act, chosen from the run's seed.
static func pick(g, node_id: int) -> String:
	var ids := ids_for_act(g.map.act)
	if ids.is_empty():                 # (no event for this act: any of them)
		ids = LIST.keys()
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
	if event_id == "spiny_treasure":                      # the artifact the chest holds is chosen now: the probe tells you which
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
## heal_pct and hurt_pct are the shrine's numbers; the other events read theirs from ev.rolls.
static func _option(g, id: String, heal_pct: int, hurt_pct: int, ev: Dictionary = {}) -> Dictionary:
	var slots := []
	var name := ""
	var text := ""
	var then := ""                # an option with a follow-up: after it, _after() gives the next options
	var need := 0                 # dominoes you must have for it
	var rolls: Dictionary = ev.get("rolls", {})
	var state: Dictionary = ev.get("state", {})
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
		# ---- Search for Spiny Treasure
		"spiny_pain":
			var h := Rewards.prepare(g, {"k": "hurt", "v": int(rolls.pain_pct), "pct": true, "lethal": true})
			slots = [h, {"k": "gems", "v": int(rolls.big_gems)}]
			name = "Reach in barehanded"
			text = "Lose %d%% of your max HP (%d HP) and gain %d gems." % [int(rolls.pain_pct), int(h.hp), int(rolls.big_gems)]
		"spiny_coins":
			slots = [{"k": "gems", "v": int(rolls.small_gems)}]
			name = "Grab the loose coins"
			text = "Gain %d gems." % int(rolls.small_gems)
		"spiny_artifact", "spiny_known":
			if not state.has("artifact"):
				return {"id": id, "name": "", "text": "", "slots": [], "lethal": false}
			var m := Rewards.prepare(g, {"k": "maxhp_loss", "v": int(rolls.maxhp_pct), "pct": true})
			slots = [m, {"k": "give_relic", "what": state.artifact, "skip": false, "title": "The chest's treasure", "sub": "Take it."}]
			if id == "spiny_known":
				var r = _relic(state.artifact)
				name = "Take the %s" % r.title
				text = "Lose %d%% of your max HP for good (%d HP) and gain the %s: %s" % [int(rolls.maxhp_pct), int(m.hp), r.title, _plain(r.text)]
			else:
				name = "Pull out the heavy thing"
				text = "Lose %d%% of your max HP for good (%d HP) and gain a random artifact." % [int(rolls.maxhp_pct), int(m.hp)]
		"spiny_probe":
			if not state.has("artifact"):
				return {"id": id, "name": "", "text": "", "slots": [], "lethal": false}
			slots = [Rewards.prepare(g, {"k": "hurt", "v": 3, "lethal": true})]
			name = "Poke around carefully"
			text = "Lose 3 HP. You find out what the artifact is, and can take it or leave it."
			then = "probe"
		# ---- Corrupted Waters
		"water_drink":
			slots = [{"k": "remove_random", "n": DRINK_COSTS}, {"k": "give_relic", "what": "mark_of_valour", "skip": false, "title": "The waters answer", "sub": "Take it."}]
			var r = _relic("mark_of_valour")
			name = "Drink the waters"
			text = "%d random dominoes leave your stack for good (you will see which). Gain %s: %s" % [DRINK_COSTS, r.title if r != null else "Mark of Valour", _plain(r.text) if r != null else ""]
			need = DRINK_NEEDS
		"water_rare":
			var h := Rewards.prepare(g, {"k": "hurt", "v": int(rolls.rare_pct), "pct": true, "lethal": true})
			slots = [h, {"k": "domino", "n": 1, "of": 2, "rarity": "r", "skip": false, "title": "A gift from the water", "sub": "Choose a rare domino to add to your stack."}]
			name = "Wade in"
			text = "Lose %d%% of your max HP (%d HP). Choose 1 of 2 rare dominoes." % [int(rolls.rare_pct), int(h.hp)]
		"water_heal":
			slots = [Rewards.prepare(g, {"k": "maxhp_loss", "v": 3}), Rewards.prepare(g, {"k": "heal", "v": 20})]
			name = "Sip a little"
			text = "Lose 3 max HP for good, then heal 20 HP."
		"water_purge":
			slots = [{"k": "remove_pick", "n": 3, "skip": false, "title": "The waters take", "sub": "Choose a domino to lose for good."}, _gift(g, "Overpower", "The waters give")]
			name = "Give three away"
			text = "Choose 3 dominoes to lose for good. Gain %s." % ("an Overpower" if _can_use(g, "Overpower") else "a rare domino")
			need = PURGE_NEEDS
		# ---- Madness
		"mad_one":
			slots = [{"k": "reroll_pick", "n": 1, "skip": false}]
			name = "Be rearranged"
			text = "Choose 1 domino: its pips are rerolled for good."
		"mad_three":
			slots = [{"k": "reroll_random", "n": 3}]
			name = "Let it choose"
			text = "3 random dominoes have their pips rerolled for good."
		"mad_pay":
			slots = [{"k": "gems_loss", "v": int(rolls.pay)}, {"k": "reroll_pick", "n": 2, "skip": false}]
			name = "Pay for a better roll"
			text = "Pay %d gems. Choose 2 dominoes: their pips are rerolled for good." % int(rolls.pay)
		"mad_gems":
			slots = [{"k": "gems", "v": int(rolls.gain)}, {"k": "uptick_pick", "n": 1, "by": 2, "skip": false}]
			name = "Take the payment"
			text = "Gain %d gems. Choose 1 domino: every pip goes up by 2 for good (never past 6)." % int(rolls.gain)
		# ---- Blessing
		"bless_top":
			slots = [{"k": "pin_pick", "pin": "top", "n": 1, "skip": false}]
			name = "The top of the stack"
			text = "Choose 1 domino: it always starts your battle on top of the stack, drawn before any other (dominoes blessed this way come first)."
		"bless_bottom":
			slots = [{"k": "pin_pick", "pin": "bottom", "n": 3, "upto": true, "skip": false}]
			name = "The bottom of the stack"
			text = "Choose up to 3 dominoes: they always start your battle at the bottom of the stack, drawn last."
		"bless_undo":
			slots = [{"k": "downgrade_pick", "n": 3, "min_level": 2, "skip": false, "title": "Give back a blessing", "sub": "Choose an upgraded domino to go down a level."}, {"k": "gems", "v": BLESS_GEMS}]
			name = "Give the blessings back"
			text = "Choose 3 dominoes you have upgraded: each goes down a level. Gain %d gems." % BLESS_GEMS
		# ---- Sacrificial Altar
		"altar_offer":
			# the altar asks for one of two prices: HP now, or max HP for good (rolled with the event)
			var gift := {"k": "give_domino", "what": "Sacrifice", "skip": false, "title": "The altar answers", "sub": "Take it."}
			if int(rolls.scar) == 1:
				var m := Rewards.prepare(g, {"k": "maxhp_loss", "v": int(rolls.scar_pct), "pct": true})
				slots = [m, gift]
				text = "Lose %d%% of your max HP for good (%d HP) and gain a Sacrifice domino." % [int(rolls.scar_pct), int(m.hp)]
			else:
				var h := Rewards.prepare(g, {"k": "hurt", "v": int(rolls.offer_pct), "pct": true, "lethal": true})
				slots = [h, gift]
				text = "Lose %d%% of your max HP (%d HP) and gain a Sacrifice domino." % [int(rolls.offer_pct), int(h.hp)]
			name = "Make the offering"
		"altar_trade":
			var h := Rewards.prepare(g, {"k": "hurt", "v": int(rolls.trade_pct), "pct": true, "lethal": true})
			slots = [h, {"k": "gems", "v": int(h.hp) * 2}]
			name = "Sell your blood"
			text = "Lose %d%% of your max HP (%d HP) and gain %d gems." % [int(rolls.trade_pct), int(h.hp), int(h.hp) * 2]
		"altar_hone":
			slots = [{"k": "upgrade_pick", "n": 1, "skip": false, "title": "The altar glows", "sub": "Choose a domino to go up a level."}]
			name = "Lay a domino on the stone"
			text = "Choose 1 domino of your stack and upgrade it."
		"altar_vigour":
			var h := Rewards.prepare(g, {"k": "hurt", "v": int(rolls.grow_pct), "pct": true, "lethal": true})
			slots = [h, Rewards.prepare(g, {"k": "maxhp", "v": int(rolls.grow)})]
			name = "Bleed to grow"
			text = "Lose %d%% of your max HP (%d HP) and gain %d max HP for good." % [int(rolls.grow_pct), int(h.hp), int(rolls.grow)]
		# ---- The Forgotten Cache
		"cache_take":
			slots = [{"k": "domino_many", "of": CACHE_FREE_OF, "min": 1, "max": CACHE_FREE_OF, "title": "The cache", "sub": "Choose 1 to %d dominoes to add to your stack, then press Choose." % CACHE_FREE_OF}]
			name = "Take what you need"
			text = "%d random dominoes are shown. Choose 1 to %d of them to add to your stack. It is free." % [CACHE_FREE_OF, CACHE_FREE_OF]
		"cache_pay":
			slots = [{"k": "gems_loss", "v": int(rolls.pay)}, {"k": "domino_many", "of": CACHE_PAID_OF, "min": 0, "max": CACHE_PAID_OF, "title": "The keeper's pick", "sub": "Choose 0 to %d dominoes to add to your stack, then press Choose, or skip." % CACHE_PAID_OF}]
			name = "Pay the keeper"
			text = "Pay %d gems. %d random dominoes are shown: choose 0 to %d of them to add to your stack." % [int(rolls.pay), CACHE_PAID_OF, CACHE_PAID_OF]
	var lethal := false           # taking it would kill you: the screen shows it in red, and the run ends if you do
	for s in slots:
		if s.k == "hurt" and int(s.hp) >= g.pl.hp:
			lethal = true
	if lethal:
		text += " This will kill you."
	return {"id": id, "name": name, "text": text, "slots": slots, "lethal": lethal, "then": then, "need": need}


static func _available(g, option: Dictionary) -> bool:
	if option.slots.is_empty():
		return false
	if g.collection.size() < int(option.get("need", 0)):
		return false
	if option.id == "bless_undo" and Rewards._eligible(g, false, 2).size() < BLESS_NEEDS:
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
	match str(option.then):
		"probe":                      # the Spiny Treasure: now you know the artifact, and the others stay (the probe is gone)
			var r = _relic(ev.state.get("artifact", ""))
			var options := []
			for id in ["spiny_pain", "spiny_coins", "spiny_known"]:
				var o := _option(g, id, 0, 0, ev)
				if _available(g, o):
					options.append(o)
			return {"text": "Under the thorns you see it: the %s. %s" % [r.title if r != null else "something", _plain(r.text) if r != null else ""], "options": options}
	return {"text": "", "options": []}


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
