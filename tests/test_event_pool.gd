extends "res://tests/harness.gd"
## Tests for the events (Spiny Treasure, Corrupted Waters, Madness, Blessing) and what they need: pips changed for good, dominoes
## pinned to the top or bottom of the stack, gems, and the act pools. Run:
##   godot --headless -s tests/test_event_pool.gd

const Game = preload("res://scripts/game.gd")
const Events = preload("res://scripts/events.gd")
const Rewards = preload("res://scripts/rewards.gd")
const RunMap = preload("res://scripts/run_map.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const SaveGame = preload("res://scripts/save_game.gd")

const TEST_SAVE := "user://test_event_pool_save.dat"


func _initialize() -> void:
	test_data()
	test_pool()
	test_domino_changes()
	await test_pins()
	await test_spiny()
	await test_waters()
	await test_madness()
	await test_blessing()
	await test_cache()
	await test_flow()
	finish()


func _game() -> Game:
	var g := Game.new()
	g.relic_chance = 0.0
	return g


func _opts(g, event_id: String, node: int) -> Array:
	return Events.make(g, event_id, node).options.map(func(o): return o.id)


## The option of this id from an event made for the game (the first node that offers it).
func _option(g, event_id: String, id: String) -> Dictionary:
	for node in 300:
		g.seed_value = node
		var ev: Dictionary = Events.make(g, event_id, 5)
		g.event = ev
		for o in ev.options:
			if o.id == id:
				return o
	return {}


func test_pool() -> void:
	var g := _game()
	expect(Events.LIST.size() >= 7, "at least the 7 first events (the Event editor can add more)")
	var all_known := true
	for id in Events.LIST:
		all_known = all_known and ResourceLoader.exists("res://images/event_art/%s.png" % Events.LIST[id].splash)
	expect(all_known, "every event has its splash picture")
	var picked := {}
	for node in 200:
		g.seed_value = node
		picked[Events.pick(g, node)] = true
	var mine := Events.LIST.keys().filter(func(id): return Events.for_class(Events.LIST[id], g.player_categories()) and Events.in_act(Events.LIST[id], g.map.act))
	expect(picked.size() == mine.size(), "a node picks any of them at random (%d different over many runs)" % picked.size())
	expect(Events.in_act({"acts": [2]}, 1) == false and Events.in_act({"acts": [2]}, 2) and Events.in_act({"acts": []}, 7), "an event with acts [2] only happens in act 2, one with none in any act")
	expect(Events.ids_for_act(1).has("madness") and Events.ids_for_act(3).has("madness"), "an event without acts can happen in every act")
	var same := Events.make(g, "madness", 4) == Events.make(g, "madness", 4)
	expect(same, "an event is the same every time it is made for a node")
	# every event has numbers in range and appears with its 50% options about half of the time
	var water_heal := 0
	var water_purge := 0
	var mad_pay := 0
	var mad_gems := 0
	var ranges_ok := true
	for seed_value in 400:
		var h := _game()
		h.new_game(seed_value)
		h.gems = 20
		h.pl.hp = 25
		for o in Events.make(h, "corrupted_waters", 3).options:
			water_heal += 1 if o.id == "water_heal" else 0
			water_purge += 1 if o.id == "water_purge" else 0
		for o in Events.make(h, "madness", 3).options:
			mad_pay += 1 if o.id == "mad_pay" else 0
			mad_gems += 1 if o.id == "mad_gems" else 0
		var ev: Dictionary = Events.make(h, "spiny_treasure", 3)
		var r: Dictionary = ev.rolls
		ranges_ok = ranges_ok and r.pain_pct >= 20 and r.pain_pct <= 30 and r.big_gems >= 7 and r.big_gems <= 10 and r.small_gems >= 2 and r.small_gems <= 4 and r.maxhp_pct >= 10 and r.maxhp_pct <= 15
		var m: Dictionary = Events.make(h, "madness", 3).rolls
		ranges_ok = ranges_ok and m.pay >= 4 and m.pay <= 6 and m.gain >= 6 and m.gain <= 8
	expect(ranges_ok, "the rolled numbers are in their ranges (20-30%, 7-10 gems, 2-4 gems, 10-15% max HP; pay 4-6, gain 6-8)")
	expect(water_heal > 140 and water_heal < 260 and water_purge > 140 and water_purge < 260, "the 50%% water options appear about half of the time (%d and %d of 400)" % [water_heal, water_purge])
	expect(mad_pay > 140 and mad_pay < 260 and mad_gems > 140 and mad_gems < 260, "and the 50%% madness options (%d and %d of 400)" % [mad_pay, mad_gems])
	var g2 := _game()
	g2.new_game(1)
	g2.pl.hp = 25
	expect(_opts(g2, "spiny_treasure", 3) == ["spiny_pain", "spiny_coins", "spiny_artifact", "spiny_probe"], "Spiny Treasure offers its 4 options")
	expect(_opts(g2, "blessing", 3).slice(0, 2) == ["bless_top", "bless_bottom"], "the Blessing offers the top and bottom of the stack")


func test_domino_changes() -> void:
	var g := _game()
	var d = g.make_named("Guard")
	d.pin = "top"
	var c = d.copy()
	expect(c.pin == "top", "a copy keeps its pin")
	var st: Dictionary = d.get_state()
	var e = g.make_named("Guard")
	e.set_state(st)
	expect(e.pin == "top", "the pin is saved and restored")
	st.pin = "sideways"
	e.set_state(st)
	expect(e.pin == "", "a pin that is not top or bottom is ignored")
	d.pin = "bottom"
	expect(d.pin == "bottom", "and the bottom")
	# uptick for good: each pip +2, never past 6
	var a = g.make_domino(Dominoes_index("Guard"), 3, 6)
	a.uptick_core(2)
	expect(a.a == 5 and a.b == 6 and a.specs[0].lo == 5 and a.specs[1].lo == 6, "a 3|6 domino with +2 is 5|6 (the core pips changed, not only the current ones)")
	var b = g.make_domino(Dominoes_index("Guard"), 1, 2)
	b.uptick_core(2)
	expect(b.a == 3 and b.b == 4, "a 1|2 domino becomes 3|4")
	var six = g.make_domino(Dominoes_index("Guard"), 6, 6)
	expect(not six.can_uptick_core() and a.can_uptick_core(), "a 6|6 cannot go up")
	# the change belongs to this domino
	var x = g.make_domino(Dominoes_index("Guard"), 2, 2)
	var y = g.make_domino(Dominoes_index("Guard"), 2, 2)
	x.uptick_core(2)
	expect(x.a == 4 and y.a == 2, "of two Slashes only the one that was upticked has changed")
	# reroll for good
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var moved := false
	for i in 20:
		var z = g.make_domino(Dominoes_index("Guard"), 3, 3)
		z.reroll_core(rng)
		moved = moved or z.a != 3 or z.b != 3
		expect(z.a == z.specs[0].lo and z.b == z.specs[1].lo and z.a >= 0 and z.a <= 6, "a rerolled domino shows its new core pips (%d|%d)" % [z.a, z.b]) if i == 0 else null
	expect(moved, "a reroll changes the pips")
	# a domino with a range keeps its range
	var rd = null
	for i in g.data.size():
		if g.data[i] != null and g.data[i].pips.size() == 2 and (g.data[i].pips[0].ranged() or g.data[i].pips[1].ranged()):
			rd = g.make_domino(i)
			break
	if rd != null:
		var before_specs := [rd.specs[0].text(), rd.specs[1].text()]
		rd.reroll_core(rng)
		var kept := true
		for i in 2:
			if before_specs[i].contains("-"):
				kept = kept and rd.specs[i].text() == before_specs[i]
		expect(kept, "a half with a range keeps its range when the pips are rerolled for good")


func Dominoes_index(title: String) -> int:
	return load("res://scripts/dominoes.gd").index_of(title)


func test_pins() -> void:
	var g := _game()
	# pin 2 dominoes to the top and 3 to the bottom: they start the battle there, the rest is shuffled
	var tops := []
	var bottoms := []
	for i in 5:
		var d = g.collection[i * 2]
		if i < 2:
			d.pin = "top"
			tops.append(d)
		else:
			d.pin = "bottom"
			bottoms.append(d)
	g.start_battle()
	var hand_has_tops := 0
	for h in g.hand:
		for t in tops:
			if h.data.id == t.data.id and h.pin == "top":
				hand_has_tops += 1
	expect(g.hand.size() == Game.START_HAND and hand_has_tops >= 2, "the 2 top dominoes are in the starting hand (%d of %d found)" % [hand_has_tops, g.hand.size()])
	var bottom_n := 0
	for i in 3:
		if g.stack[i].pin == "bottom":
			bottom_n += 1
	expect(bottom_n == 3, "the 3 bottom dominoes are at the bottom of the stack, drawn last")
	var in_hand_bottom := 0
	for h in g.hand:
		if h.pin == "bottom":
			in_hand_bottom += 1
	expect(in_hand_bottom == 0, "and not in the starting hand")
	# with more top dominoes than the hand holds the rest are drawn next
	var g2 := _game()
	for i in 8:
		g2.collection[i].pin = "top"
	g2.start_battle()
	var all_top := true
	for h in g2.hand:
		all_top = all_top and h.pin == "top"
	var next_top: bool = g2.stack.back().pin == "top" and g2.stack[g2.stack.size() - 2].pin == "top"
	expect(all_top and next_top, "8 top dominoes: the hand is all top dominoes and the next draws are too")
	# the order of the top ones is random but repeatable from the seed
	var g3 := _game()
	g3.new_game(77)
	for i in 6:
		g3.collection[i].pin = "top"
	g3.start_battle()
	var first: Array = g3.hand.map(func(d): return d.display_name() + d.pips_text())
	g3.start_battle()
	var second: Array = g3.hand.map(func(d): return d.display_name() + d.pips_text())
	expect(first == second, "the same seed gives the same hand")
	# pins are saved with the run
	SaveGame.path = TEST_SAVE
	SaveGame.delete()
	var g4 := _game()
	g4.collection[0].pin = "top"
	g4.collection[1].pin = "bottom"
	g4.start_battle()
	expect(SaveGame.write(g4), "saved")
	var h4 := Game.new()
	expect(SaveGame.read_into(h4), "loaded")
	var pins := h4.collection.map(func(d): return d.pin)
	expect(pins[0] == "top" and pins[1] == "bottom" and pins.count("") == pins.size() - 2, "the pins of the collection come back")
	SaveGame.delete()
	# the info panel tells it
	var Glossary = load("res://scripts/glossary.gd")
	expect(Glossary.for_domino(g.collection[0]).has("pin_top") and Glossary.entry("pin_top").text.contains("top of the draw pile"), "the info cards under the domino say it starts on top of the draw pile")


func test_spiny() -> void:
	var g := _game()
	g.pl.hp = 40
	g.pl.max_hp = 50
	g.gems = 0
	var pain := _option(g, "spiny_treasure", "spiny_pain")
	expect(not pain.is_empty() and pain.text.contains("gems") and not pain.lethal, "Reach in barehanded: lose HP, gain gems")
	var hp_before: int = g.pl.hp
	await Events.claim(g, pain)
	var lost: int = hp_before - g.pl.hp
	expect(lost >= 10 and lost <= 15 and g.gems >= 7 and g.gems <= 10, "it cost %d HP (20-30%% of 50) and gave %d gems" % [lost, g.gems])
	g.gems = 0
	var coins := _option(g, "spiny_treasure", "spiny_coins")
	await Events.claim(g, coins)
	expect(g.gems >= 2 and g.gems <= 4, "Grab the loose coins: 2 to 4 gems (%d)" % g.gems)
	# the artifact: unknown, then the probe shows which one and it is the same one
	g = _game()
	g.pl.hp = 50
	g.pl.max_hp = 50
	var ev: Dictionary = Events.make(g, "spiny_treasure", 2)
	g.event = ev
	var secret: String = ev.state.artifact
	var art: Dictionary = {}
	var probe: Dictionary = {}
	for o in ev.options:
		if o.id == "spiny_artifact":
			art = o
		if o.id == "spiny_probe":
			probe = o
	expect(not art.text.contains(Relics.by_id(secret).title), "the unknown artifact option does not say what it is")
	var res: Dictionary = await Events.claim(g, probe)
	expect(g.pl.hp == 47, "the probe costs 3 HP")
	var next_ids: Array = res.next.map(func(o): return o.id)
	expect(next_ids == ["spiny_pain", "spiny_coins", "spiny_known"], "after the probe: the 2 other options and the artifact you now know (%s)" % [next_ids])
	expect(str(res.text).contains(Relics.by_id(secret).title), "the text says which artifact it is")
	expect(res.next[2].name.contains(Relics.by_id(secret).title) and res.next[2].text.contains("max HP"), "and the option names it and its cost")
	var maxhp_before: int = g.pl.max_hp
	var owned: int = g.relic_ids().size()
	await Events.claim(g, res.next[2])
	expect(g.relic_ids().has(secret) and g.relic_ids().size() == owned + 1, "taking it gives exactly the artifact the probe showed")
	var lost_max: int = maxhp_before - g.pl.max_hp
	expect(lost_max >= 5 and lost_max <= 8 and g.pl.max_hp < maxhp_before, "and costs 10-15%% of the max HP for good (%d)" % lost_max)
	# the unknown option gives the same artifact
	g = _game()
	g.pl.hp = 50
	ev = Events.make(g, "spiny_treasure", 2)
	g.event = ev
	for o in ev.options:
		if o.id == "spiny_artifact":
			await Events.claim(g, o)
	expect(g.relic_ids().has(ev.state.artifact), "the unknown option gives the chest's artifact too")
	# lethal reds
	g = _game()
	g.pl.hp = 3
	g.pl.max_hp = 50
	var lethal_probe := _option(g, "spiny_treasure", "spiny_probe")
	expect(lethal_probe.lethal and lethal_probe.text.ends_with("This will kill you."), "a probe at 3 HP is lethal")


func test_waters() -> void:
	var g := _game()
	g.pl.hp = 30
	g.pl.max_hp = 50
	var n: int = g.collection.size()
	var drink := _option(g, "corrupted_waters", "water_drink")
	expect(n >= 14 and not drink.is_empty(), "with %d dominoes you can drink" % n)
	await Events.claim(g, drink)
	expect(g.collection.size() == n - 7, "7 dominoes leave your stack for good (%d left)" % g.collection.size())
	expect(g.relic_ids().has("mark_of_valour"), "you get Mark of Valour")
	g.start_battle()
	expect(g.pl.value("power") == 3, "Mark of Valour: 3 Power at the start of a battle (%d)" % g.pl.value("power"))
	# you cannot drink twice, and with few dominoes not at all
	var again := _option(g, "corrupted_waters", "water_drink")
	expect(again.is_empty(), "with Mark of Valour already, or %d dominoes left, no drink" % g.collection.size())
	# it is shown which were lost
	var h := _game()
	h.pl.hp = 30
	h.pl.max_hp = 50
	h.event = Events.make(h, "corrupted_waters", 5)
	var d2 := _option(h, "corrupted_waters", "water_drink")
	var res: Dictionary = await Events.claim(h, d2)
	expect(str(res.text).contains("Lost:") and str(res.text).count(",") >= 6, "the result lists the 7 dominoes that were lost: %s" % res.text)
	# the artifact is only for events
	var pool: Array = Rewards._relic_pool(_game(), false, "", "")
	var in_pool := false
	for r in pool:
		in_pool = in_pool or r.id == "mark_of_valour"
	var rolled := false
	for i in 40:
		for r in Relics.roll([], 6, RandomNumberGenerator.new()):
			rolled = rolled or r.id == "mark_of_valour"
	expect(not in_pool and not rolled, "Mark of Valour is never offered as a reward or sold")
	expect(Relics.by_id("mark_of_valour") != null and Relics.by_id("mark_of_valour").event_only, "it is flagged event-only")
	# rare domino for HP
	var k := _game()
	k.pl.hp = 40
	k.pl.max_hp = 50
	var rare := _option(k, "corrupted_waters", "water_rare")
	var n2: int = k.collection.size()
	var hp0: int = k.pl.hp
	await Events.claim(k, rare)
	var gained = k.collection[k.collection.size() - 1]
	expect(k.collection.size() == n2 + 1 and gained.data.rarity == "r" and k.pl.hp < hp0, "Wade in: lose HP, gain a rare domino (%s)" % gained.data.rarity)
	expect(rare.text.contains("1 of 2"), "you choose between 2")
	var dying := _game()
	dying.pl.hp = 4
	dying.pl.max_hp = 50
	var rare2 := _option(dying, "corrupted_waters", "water_rare")
	expect(rare2.lethal and rare2.text.ends_with("This will kill you."), "the rare domino for HP is red when it would kill you")
	await Events.claim(dying, rare2)
	expect(dying.ended, "and it ends the run")
	# lose max HP, heal 20
	var m := _game()
	m.pl.hp = 20
	m.pl.max_hp = 50
	var heal := _option(m, "corrupted_waters", "water_heal")
	await Events.claim(m, heal)
	expect(m.pl.max_hp == 47 and m.pl.hp == 40, "Sip a little: -3 max HP, then +20 HP (%d / %d)" % [m.pl.hp, m.pl.max_hp])
	var full := _game()
	full.pl.hp = full.pl.max_hp
	var none := true
	for node in 100:
		full.seed_value = node
		for o in Events.make(full, "corrupted_waters", 5).options:
			none = none and o.id != "water_heal"
	expect(none, "at full HP the heal is not offered")
	# remove 3, gain Overpower
	var p := _game()
	var n3: int = p.collection.size()
	var purge := _option(p, "corrupted_waters", "water_purge")
	await Events.claim(p, purge)
	var overs := p.collection.filter(func(d): return d.data.title == "Overpower")
	expect(p.collection.size() == n3 - 3 + 1 and overs.size() == 1, "Give three away: 3 dominoes gone for good, an Overpower gained (%d dominoes)" % p.collection.size())
	var small := _game()
	small.collection = small.collection.slice(0, 5)
	var none2 := true
	for node in 100:
		small.seed_value = node
		for o in Events.make(small, "corrupted_waters", 5).options:
			none2 = none2 and o.id != "water_purge" and o.id != "water_drink"
	expect(none2, "with too few dominoes neither of the removing options is offered")


func test_madness() -> void:
	var g := _game()
	g.gems = 10
	var one := _option(g, "madness", "mad_one")
	expect(not one.is_empty() and one.text.contains("rerolled for good"), "Be rearranged: choose 1 domino")
	g.ui.picks = [3]
	var target = g.collection[3]
	var a0: int = target.specs[0].lo
	var b0: int = target.specs[1].lo
	var changed := false
	for i in 30:
		var t2 = g.make_domino(Dominoes_index("Guard"), 3, 3)
		g.collection[3] = t2
		g.ui.picks = [3]
		await Events.claim(g, one)
		changed = changed or g.collection[3].specs[0].lo != 3 or g.collection[3].specs[1].lo != 3
		expect(g.collection[3].a == g.collection[3].specs[0].lo, "the new pips are the core pips") if i == 0 else null
	expect(changed, "the pips of the chosen domino are rerolled for good")
	# three random dominoes: only 3 are touched
	var h := _game()
	var before: Array = h.collection.map(func(d): return [d.specs[0].lo, d.specs[1].lo])
	var three := _option(h, "madness", "mad_three")
	await Events.claim(h, three)
	var diff := 0
	for i in h.collection.size():
		if [h.collection[i].specs[0].lo, h.collection[i].specs[1].lo] != before[i]:
			diff += 1
	expect(diff <= 3, "3 random dominoes are rerolled, no more (%d changed)" % diff)
	# pay 4-6 and choose 2
	var k := _game()
	k.gems = 20
	var pay := _option(k, "madness", "mad_pay")
	if pay.is_empty():
		pay = Events._option(k, "mad_pay", 0, 0, {"rolls": {"pay": 5, "gain": 7}, "state": {}})
	k.ui.picks = [0, 0]
	await Events.claim(k, pay)
	expect(k.gems >= 14 and k.gems <= 16, "Pay for a better roll costs 4-6 gems (%d left of 20)" % k.gems)
	var poor := _game()
	poor.gems = 2
	var none := true
	for node in 100:
		poor.seed_value = node
		for o in Events.make(poor, "madness", 5).options:
			none = none and o.id != "mad_pay"
	expect(none, "with too few gems the paid option is not offered")
	# gain 6-8 gems and uptick 1 by 2
	var u := _game()
	u.gems = 0
	var d1 = u.make_domino(Dominoes_index("Guard"), 3, 6)
	u.collection = [d1, u.make_domino(Dominoes_index("Guard"), 6, 6)]
	var gain := Events._option(u, "mad_gems", 0, 0, {"rolls": {"pay": 5, "gain": 7}, "state": {}})
	u.ui.picks = [0]
	await Events.claim(u, gain)
	expect(u.gems == 7 and u.collection[0].a == 5 and u.collection[0].b == 6, "Take the payment: 7 gems, and the 3|6 domino is now 5|6 (%d|%d)" % [u.collection[0].a, u.collection[0].b])
	var low := _game()
	low.collection = [low.make_domino(Dominoes_index("Guard"), 1, 2)]
	low.ui.picks = [0]
	await Events.claim(low, gain)
	expect(low.collection[0].a == 3 and low.collection[0].b == 4, "a 1|2 domino becomes 3|4")
	# nothing to change
	var maxed := _game()
	maxed.collection = [maxed.make_domino(Dominoes_index("Guard"), 6, 6)]
	expect(not Rewards.available(maxed, {"k": "uptick_pick", "n": 1}), "dominoes that cannot go up are not a choice")


func test_blessing() -> void:
	var g := _game()
	var top := _option(g, "blessing", "bless_top")
	expect(not top.is_empty() and top.text.contains("top of the stack"), "the top of the stack option exists")
	g.ui.picks = [4]
	var chosen = g.collection[4]
	await Events.claim(g, top)
	expect(g.collection[4].pin == "top" and g.collection.filter(func(d): return d.pin == "top").size() == 1, "1 domino is on top for good")
	# bottom: up to 3
	var b := _game()
	var bottom := _option(b, "blessing", "bless_bottom")
	b.ui.picks = [0, 0, 0]
	await Events.claim(b, bottom)
	expect(b.collection.filter(func(d): return d.pin == "bottom").size() == 3, "3 dominoes are at the bottom for good")
	# stop early: skip after the first
	var c := _game()
	c.ui.picks = [0, -1]
	await Events.claim(c, bottom)
	expect(c.collection.filter(func(d): return d.pin == "bottom").size() == 1, "'up to 3': you can stop after 1")
	# not the same domino twice
	var e := _game()
	e.ui.picks = [0, 0, 0]
	await Events.claim(e, bottom)
	var names := e.collection.filter(func(d): return d.pin == "bottom")
	expect(names.size() == 3 and names[0] != names[1] and names[1] != names[2], "three different dominoes")
	# downgrade 3 upgraded dominoes for 35 gems
	var u := _game()
	var none := true
	for node in 60:
		u.seed_value = node
		for o in Events.make(u, "blessing", 5).options:
			none = none and o.id != "bless_undo"
	expect(none, "with no upgraded dominoes the downgrade is not offered")
	var ups := 0
	for d in u.collection:
		if ups < 2 and d.can_upgrade():
			d.upgrade()
			ups += 1
	var two := true
	for node in 60:
		u.seed_value = node
		for o in Events.make(u, "blessing", 5).options:
			two = two and o.id != "bless_undo"
	expect(two, "with 2 upgraded dominoes not either")
	for d in u.collection:
		if ups < 3 and d.can_upgrade() and d.level() == 1:
			d.upgrade()
			ups += 1
	var undo := _option(u, "blessing", "bless_undo")
	expect(not undo.is_empty() and undo.text.contains("35 gems"), "with 3 upgraded dominoes it is offered")
	var levels_before: int = u.collection.map(func(d): return d.level()).reduce(func(a, b): return a + b, 0)
	var gems0: int = u.gems
	u.ui.picks = [0, 0, 0]
	await Events.claim(u, undo)
	var levels_after: int = u.collection.map(func(d): return d.level()).reduce(func(a, b): return a + b, 0)
	expect(levels_before - levels_after == 3 and u.gems == gems0 + 35, "3 dominoes went down a level and you gained 35 gems")
	# dominoes upgraded once are the only ones that can be picked: a level 1 domino is never downgraded by it
	var v := _game()
	var only := v.collection.filter(func(d): return d.can_downgrade())
	expect(Rewards._eligible(v, false, 2).is_empty() and not only.is_empty(), "a level 1 domino can be downgraded normally but not by the Blessing")


## The Forgotten Cache: 1 to 3 of 3 dominoes for free, or pay 3-6 gems and take 0 to 4 of 4 (one screen, the dominoes ticked).
func test_cache() -> void:
	var g := _game()
	var take := _option(g, "domino_cache", "cache_take")
	expect(not take.is_empty() and take.slots[0].k == "domino_many" and take.slots[0].min == 1 and take.slots[0].max == 3 and take.slots[0].of == 3, "the free option shows 3 dominoes: take 1 to 3")
	var n: int = g.collection.size()
	g.ui.picks = [[0, 2]]
	await Events.claim(g, take)
	expect(g.collection.size() == n + 2, "the 2 dominoes ticked are added to the stack")
	var all := _game()
	var m: int = all.collection.size()
	await Events.claim(all, _option(all, "domino_cache", "cache_take"))
	expect(all.collection.size() == m + 3, "all 3 can be taken")
	var must := _game()
	var k: int = must.collection.size()
	must.ui.picks = [[]]
	await Events.claim(must, _option(must, "domino_cache", "cache_take"))
	expect(must.collection.size() == k + 1, "the free option never leaves you with none (at least 1)")
	var p := _game()
	p.gems = 20
	var pay := _option(p, "domino_cache", "cache_pay")
	expect(not pay.is_empty() and pay.slots[0].k == "gems_loss" and pay.slots[0].v >= 3 and pay.slots[0].v <= 6 and pay.slots[1].min == 0 and pay.slots[1].max == 4 and pay.slots[1].of == 4, "the paid option costs 3-6 gems and shows 4 dominoes: take 0 to 4")
	var c: int = p.collection.size()
	p.ui.picks = [[]]
	await Events.claim(p, pay)
	expect(p.collection.size() == c and p.gems >= 14 and p.gems <= 17, "paying and taking none costs the gems and adds nothing (%d gems left of 20)" % p.gems)
	var q := _game()
	q.gems = 20
	var c2: int = q.collection.size()
	q.ui.picks = [[0, 1, 2, 3]]
	await Events.claim(q, _option(q, "domino_cache", "cache_pay"))
	expect(q.collection.size() == c2 + 4, "all 4 can be taken")
	var poor := _game()
	poor.gems = 2
	var none := true
	for node in 100:
		poor.seed_value = node
		for o in Events.make(poor, "domino_cache", 5).options:
			none = none and o.id != "cache_pay"
	expect(none, "with too few gems the paid option is not offered")


func test_flow() -> void:
	# a whole event through Game: the Spiny Treasure probe leads to a second choice, and what happened is told
	var g := _game()
	g.pl.hp = 50
	g.pl.max_hp = 50
	var id: int = g.map.available()[0]
	g.map.nodes[id].type = RunMap.EVENT
	g.next_event = "spiny_treasure"
	g.ui.event_picks = [3, 1]           # the probe, then the loose coins
	var gems0: int = g.gems
	var fighting: bool = await g._visit(id, false)
	expect(not fighting and g.ui.log.count("event") == 2 and g.ui.log.has("event_end"), "the probe asks for a second choice, then the event ends")
	expect(g.gems >= gems0 + 2 and g.gems <= gems0 + 4, "the second choice was taken (the loose coins)")
	expect(g.ui.event_said.size() == 1 and g.ui.event_said[0] != "", "what happened is told at the end: %s" % [g.ui.event_said])
	expect(g.event.is_empty(), "the event is cleared")
	# a corrupted-waters drink is told too
	var h := _game()
	h.pl.hp = 30
	var id2: int = h.map.available()[0]
	h.map.nodes[id2].type = RunMap.EVENT
	h.next_event = "corrupted_waters"
	h.ui.event_picks = [0]
	await h._visit(id2, false)
	expect(h.ui.event_said.size() == 1 and h.ui.event_said[0].contains("Lost:"), "the dominoes lost are told in the dialogue box")
	# an event that offers nothing useful ends at once
	var j := _game()
	j.next_event = "blessing"
	var id3: int = j.map.available()[0]
	j.map.nodes[id3].type = RunMap.EVENT
	j.ui.event_picks = [-1]
	await j._visit(id3, false)
	expect(j.event.is_empty() and j.ui.log.has("event_end"), "leaving an event without a choice is fine")


## data/events.json: every event in it loads, and a mistake is named.
func test_data() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Events.PATH))
	expect(Events.LIST.size() == raw.size(), "no event of data/events.json is left out")
	var bad: Dictionary = Events.LIST["madness"].duplicate(true)
	bad.pool.append("nothing")
	expect(Events.errors(bad) == ["no option 'nothing'"], "a missing option is named")
