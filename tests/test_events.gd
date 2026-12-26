extends "res://tests/harness.gd"
## Tests for the events of the map (scripts/events.gd): what an event offers, the numbers rolled from the seed, what each
## option does, and how Game runs an event node. Run:
##   godot --headless -s tests/test_events.gd

const Game = preload("res://scripts/game.gd")
const Events = preload("res://scripts/events.gd")
const RunMap = preload("res://scripts/run_map.gd")


func _initialize() -> void:
	test_offer()
	test_seed()
	test_gift()
	test_available()
	await test_options()
	await test_node()
	finish()


func _game() -> Game:
	var g := Game.new()
	g.relic_chance = 0.0
	return g


## An option of this kind (made for the game, whatever the event offered).
func _opt(g, id: String) -> Dictionary:
	return Events._option(g, id, 25, 15)


## A named gift a class cannot use becomes a random domino of the same rarity.
func test_gift() -> void:
	var g := _game()
	expect(Events._gift(g, "Overpower", "x").k == "give_domino", "a swordmaster gets the Overpower")
	g.character = "ranger"
	var slot: Dictionary = Events._gift(g, "Overpower", "x")
	expect(slot.k == "domino" and slot.rarity == "r", "a ranger gets a rare domino instead")


func test_offer() -> void:
	var ok_two := true
	var ok_upgrades := true
	var ok_pct := true
	var ok_words := true
	var seen := {}
	for seed_value in 300:
		var g := _game()
		g.new_game(seed_value)
		g.pl.hp = 20
		var ev: Dictionary = Events.make(g, "woods_shrine", seed_value % 7)
		if ev.options.size() != 2:
			ok_two = false
		var ups := 0
		for o in ev.options:
			seen[o.id] = true
			if Events.UPGRADES.has(o.id):
				ups += 1
			ok_words = ok_words and o.name != "" and o.text != "" and not o.slots.is_empty()
			for s in o.slots:
				if s.k == "heal":
					ok_pct = ok_pct and s.v >= 20 and s.v <= 30 and s.pct
				if s.k == "hurt":
					ok_pct = ok_pct and s.v >= 10 and s.v <= 20 and s.pct
		if ups > 1:
			ok_upgrades = false
	expect(ok_two, "an event offers 2 options")
	expect(ok_upgrades, "never both of the upgrades")
	expect(ok_pct, "the heal is 20 to 30% of your max HP and the artifact costs 10 to 20%")
	expect(ok_words, "every option has a name, a text and something to give")
	expect(seen.size() == 5, "over many runs every option shows up (%d of 5)" % seen.size())
	var g := _game()
	var ev: Dictionary = Events.make(g, "woods_shrine", 3)
	expect(ev.title != "" and ev.text != "" and ev.talk.is_empty() and ev.npc == "", "the event has a title and a description, and no conversation yet")
	expect(ResourceLoader.exists("res://images/event_art/%s.png" % ev.splash), "its splash picture is in images/events")


func test_seed() -> void:
	var g := _game()
	g.new_game(555)
	var a: Dictionary = Events.make(g, "woods_shrine", 4)
	var b: Dictionary = Events.make(g, "woods_shrine", 4)
	expect(a == b, "the same run, act and node make the same event, with the same numbers")
	var h := _game()
	h.new_game(555)
	expect(Events.make(h, "woods_shrine", 4) == a, "also in another game with that seed")
	var differs := false
	for node in 12:
		if Events.make(g, "woods_shrine", node) != a:
			differs = true
	expect(differs, "another node can make another event")
	expect(Events.LIST.has(Events.pick(g, 4)) and Events.pick(g, 4) == Events.pick(g, 4), "the node picks one of the events, the same one every time")


func test_available() -> void:
	var g := _game()
	g.pl.hp = g.pl.max_hp
	var all_full := true
	for node in 60:
		for o in Events.make(g, "woods_shrine", node).options:
			if o.id == "heal":
				all_full = false
	expect(all_full, "at full HP the heal is not offered")
	g.pl.hp = 1
	var seen_fatal := false
	var fatal_flag_ok := true
	for node in 60:
		for o in Events.make(g, "woods_shrine", node).options:
			if o.id == "artifact_for_hp":
				seen_fatal = true
				fatal_flag_ok = fatal_flag_ok and o.lethal and o.text.ends_with("This will kill you.")
	expect(seen_fatal and fatal_flag_ok, "at 1 HP the artifact is still offered, marked as lethal (the screen shows it in red)")
	g.pl.hp = g.pl.max_hp
	var safe_ok := true
	for node in 60:
		for o in Events.make(g, "woods_shrine", node).options:
			safe_ok = safe_ok and not o.lethal and not o.text.contains("kill you")
	expect(safe_ok, "with plenty of HP no option is lethal")
	g.pl.hp = 10
	g.collection = g.collection.filter(func(d): return not d.can_upgrade())
	var none_up := true
	for node in 60:
		for o in Events.make(g, "woods_shrine", node).options:
			if Events.UPGRADES.has(o.id):
				none_up = false
	expect(none_up or g.collection.is_empty(), "without a domino that can go up, no upgrade is offered")


func test_options() -> void:
	var g := _game()
	g.pl.hp = 10
	g.pl.max_hp = 50
	var heal := _opt(g, "heal")
	expect(heal.text.contains("25%") and heal.text.contains("13 HP"), "the heal says what it is worth for you: %s" % heal.text)
	await Events.claim(g, heal)
	expect(g.pl.hp == 23, "heal 25%% of 50 = 13 HP (HP is %d)" % g.pl.hp)
	# upgrade 1 (you choose) and 2 (random)
	g = _game()
	var names_before: Array = g.collection.map(func(d): return d.display_name())
	await Events.claim(g, _opt(g, "upgrade_one"))
	var changed := 0
	var after1: Array = g.collection.map(func(d): return d.display_name())
	for i in after1.size():
		if after1[i] != names_before[i]:
			changed += 1
	expect(changed == 1 and g.ui.log.any(func(l): return l.begins_with("pick:")), "Hone a domino: you pick 1 and it goes up")
	g = _game()
	var before2: Array = g.collection.map(func(d): return d.display_name())
	await Events.claim(g, _opt(g, "upgrade_two"))
	var after2: Array = g.collection.map(func(d): return d.display_name())
	changed = 0
	for i in after2.size():
		if after2[i] != before2[i]:
			changed += 1
	expect(changed == 2 and not g.ui.log.any(func(l): return l.begins_with("pick:")), "Bless your stack: 2 random dominoes go up, with nothing to choose")
	# a free domino
	g = _game()
	var n: int = g.collection.size()
	await Events.claim(g, _opt(g, "free_domino"))
	expect(g.collection.size() == n + 1, "Take a gift: 1 new domino in your stack")
	# an artifact for HP
	g = _game()
	g.pl.hp = 40
	g.pl.max_hp = 50
	var owned: int = g.relics.size() + g.stored_relics.size()
	var o := _opt(g, "artifact_for_hp")
	expect(o.text.contains("15%") and o.text.contains("8 HP"), "it says what it costs: %s" % o.text)
	await Events.claim(g, o)
	expect(g.pl.hp == 32 and g.relics.size() + g.stored_relics.size() == owned + 1, "Take the artifact: 1 artifact, and 15%% of 50 = 8 HP less (HP %d)" % g.pl.hp)
	# a cost that kills ends the run
	g = _game()
	g.pl.hp = 8
	g.pl.max_hp = 50
	var deadly := _opt(g, "artifact_for_hp")
	expect(deadly.lethal and deadly.text.ends_with("This will kill you."), "8 HP and a cost of 8: the option says it will kill you")
	var relics_before: int = g.relics.size() + g.stored_relics.size()
	await Events.claim(g, deadly)
	expect(g.pl.hp == 0 and g.ended and g.reason == "You were defeated", "the run is over: game over (%s)" % g.reason)
	expect(g.relics.size() + g.stored_relics.size() == relics_before, "and no artifact is given to a dead player")
	g = _game()
	g.pl.hp = 9
	g.pl.max_hp = 50
	var close := _opt(g, "artifact_for_hp")
	await Events.claim(g, close)
	expect(not close.lethal and g.pl.hp == 1 and not g.ended, "1 HP left is alive: not lethal, no game over")


func test_node() -> void:
	var g := _game()
	g.pl.hp = 20
	var id: int = g.map.available()[0]
	g.map.nodes[id].type = RunMap.EVENT
	g.ui.event_picks = [1]
	g.next_event = "woods_shrine"
	var fighting: bool = await g._visit(id, false)
	expect(not fighting and g.ui.log.has("event") and g.ui.log.has("event_end") and g.event.is_empty(), "an event node opens the event, carries out your option and closes (it is not a battle)")
	expect(g.map.current == id, "you are on that node of the map")
	# the run ends in an event: no map after it
	g = _game()
	g.pl.hp = 3
	g.pl.max_hp = 50
	var d: int = g.map.available()[0]
	g.map.nodes[d].type = RunMap.EVENT
	var pick := -1
	for node in 200:
		g.seed_value = node
		var ev: Dictionary = Events.make(g, "woods_shrine", d)
		for i in ev.options.size():
			if ev.options[i].id == "artifact_for_hp":
				pick = i
		if pick >= 0:
			break
	g.ui.event_picks = [pick]
	g.next_event = "woods_shrine"
	var maps_before: int = g.ui.log.count("map")
	await g.travel()
	expect(g.ended and g.ui.log.count("map") == maps_before + 1 and g.ui.log.has("event_end"), "an event that kills you ends the run: the map is not shown again")
	# an event never fights, and the map goes on
	g = _game()
	g.ui.event_picks = [-1]
	g.next_event = "woods_shrine"
	var e: int = g.map.available()[0]
	g.map.nodes[e].type = RunMap.EVENT
	var hp_before: int = g.pl.hp
	await g._visit(e, false)
	expect(g.pl.hp == hp_before and g.battle_no == 1, "leaving without taking anything changes nothing")
	# the whole route: victory -> map -> event -> map -> battle
	g = _game()
	var ev_node: int = g.map.nodes[g.map.current].next[0]
	g.map.nodes[ev_node].type = RunMap.EVENT
	var battle_node: int = g.map.nodes[ev_node].next[0]
	g.map.nodes[battle_node].type = RunMap.BATTLE
	g.ui.node_picks = [ev_node, battle_node]
	g.ui.event_picks = [0]
	g.next_event = "woods_shrine"
	g.foe.hp = 1
	await g.debug_end_battle()
	expect(g.ui.log.has("event") and g.in_battle and g.battle_no == 2 and g.map.current == battle_node, "victory, the map, an event, the map again, then the next battle (battle %d)" % g.battle_no)
