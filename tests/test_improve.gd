extends SceneTree
## Tests for Self Improvement, the window that shows which dominoes were upgraded, and the library's sort, filter and search.
## Run:
##   godot --headless -s tests/test_improve.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Boons = preload("res://scripts/boons.gd")
const Library = preload("res://scripts/library.gd")

var fails := 0
var checks := 0


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 1000
	g.foe.max_hp = 1000
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	return g


func make(g: Game, name: String):
	return g.make_domino(Dominoes.index_of(name))


func _initialize() -> void:
	Library.path = "user://test_library.dat"
	Library.reset_memory()
	test_self_improvement()
	await test_reports()
	await test_library_tools()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_library.dat"))
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)


func test_self_improvement() -> void:
	var g := fresh()
	var si = make(g, "Self Improvement")
	expect(si.type() == "skill" and si.data.rarity == "u" and si.max_level() == 3 and si.total() == 4, "Self Improvement: an uncommon skill, 2|2, levels 0 to 3")
	expect(not si.data.top and g.fx_lines(si)[0] == "Upgrade every other domino in your hand", "level 1 upgrades every other domino in your hand: %s" % g.fx_lines(si)[0])
	var slash = make(g, "Slash")
	var parry = make(g, "Parry")
	var maxed = make(g, "Risky Manoeuvre")
	maxed.upgrade()
	var sword = make(g, "Sword Slash")
	sword.origin = "equipment"
	var in_stack = make(g, "Jab")
	g.hand = [slash, parry, maxed, sword, si]
	g.stack = [in_stack]
	await g.run_fx(si)
	expect(slash.level() == 2 and parry.level() == 2 and sword.level() == 2, "every other domino in hand goes up a level (weapon dominoes too)")
	expect(maxed.level() == 2 and si.level() == 1, "one at its top level stays, and Self Improvement itself is not upgraded")
	expect(in_stack.level() == 1, "the stack is not touched at level 1")
	expect(g.history.count("dominoes_upgraded") == 1 and g.ui.log.any(func(l): return l.begins_with("toast: Upgraded 3")), "it says what it upgraded")
	# level 2: top of the stack
	var l2 = make(g, "Self Improvement")
	l2.set_level(2)
	expect(l2.data.top and g.fx_lines(l2)[0] == "Upgrade every other domino in your hand", "level 2 adds top stack and still upgrades the hand")
	var seen_first := true
	for round in 8:
		var b := Game.new()
		b.battle_no = round + 1
		b.collection = [l2.copy()]
		for i in 14:
			b.collection.append(make(b, "Slash"))
		b.weapon = null
		b.start_battle()
		var in_hand := false
		for d in b.hand:
			in_hand = in_hand or d.data.title == "Self Improvement"
		seen_first = seen_first and in_hand
	expect(seen_first, "with top stack it is in your first hand in every battle")
	var plain_in_hand := 0
	for round in 12:
		var b := Game.new()
		b.battle_no = round + 1
		b.collection = [make(b, "Self Improvement")]
		for i in 14:
			b.collection.append(make(b, "Slash"))
		b.weapon = null
		b.start_battle()
		for d in b.hand:
			if d.data.title == "Self Improvement":
				plain_in_hand += 1
	expect(plain_in_hand < 12, "without it (level 1) it is only in the first hand some of the time (%d of 12)" % plain_in_hand)
	# level 3: hand and stack
	var l3 = make(g, "Self Improvement")
	l3.set_level(3)
	expect(l3.data.top and g.fx_lines(l3)[0] == "Upgrade every other domino in your hand and in your stack", "level 3: the hand and the draw pile")
	var h := fresh()
	var a1 = make(h, "Slash")
	var a2 = make(h, "Slash")
	var a3 = make(h, "Parry")
	h.hand = [a1, l3]
	h.stack = [a2, a3]
	h.discard = [make(h, "Slash")]
	await h.run_fx(l3)
	expect(a1.level() == 2 and a2.level() == 2 and a3.level() == 2 and h.discard[0].level() == 1, "level 3 upgrades the hand and the stack, not the discard pile")
	# level 0 is worse
	var l0 = make(g, "Self Improvement")
	l0.set_level(0)
	var worse: bool = l0.data.ephemeral or (l0.data.condition != null and l0.data.condition.id != "") or l0.data.effects.size() > 1
	expect(worse, "the downgrade is worse in some way")
	# rewind undoes upgrades made during the turn
	var r := fresh()
	var x = make(r, "Slash")
	r.hand = [x]
	var states: Array = r._states(r.hand)
	x.upgrade()
	x.upgrade()
	r._restore_pile(states)
	expect(x.level() == 1, "restarting the turn puts a domino's level back")


func test_reports() -> void:
	var g := Game.new()
	g.new_game(-1, false)
	var ui = g.ui
	await Boons.apply(g, {"id": "upgrade3"})
	var shown: Array = ui.shown_upgrades[0]
	var ok := shown.size() == 3
	for it in shown:
		ok = ok and it.d.level() == 2 and it.before == it.d.data.title and it.d.display_name() == it.d.data.title + "+"
	expect(ui.shown_upgrades.size() == 1 and ok, "the Upgrade 3 dominoes boon shows which three went up")
	var h := fresh()
	h.collection = [make(h, "Slash"), make(h, "Parry"), make(h, "Jab")]
	h.shop = [{"kind": "upgrade", "mode": "random2", "item": {"text": ""}, "price": 6, "sold": false}]
	h.gems = 10
	h.buy(0)
	var items: Array = h.ui.shown_upgrades[0]
	expect(h.ui.shown_upgrades.size() == 1 and items.size() == 2 and items[0].d != items[1].d, "a random upgrade from the shop shows the 2 dominoes")
	h.shop = [{"kind": "upgrade", "mode": "pick", "item": {"text": ""}, "price": 5, "sold": false}]
	h.gems = 10
	h.buy(0, h.collection[0])
	expect(h.ui.shown_upgrades.size() == 2 and h.ui.shown_upgrades[1].size() == 1, "so does a domino you chose")
	h.weapon = Relics.by_id("short_sword")
	h.shop = [{"kind": "upgrade", "mode": "weapon", "item": {"text": ""}, "price": 6, "sold": false}]
	h.gems = 10
	h.buy(0, h.weapon)
	expect(h.ui.shown_upgrades.size() == 3 and h.ui.shown_upgrades[2][0].before == "Short Sword" and h.ui.shown_upgrades[2][0].d.display_name() == "Short Sword+", "and a weapon")
	# the window
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	var hud = main.hud
	var gg = main.game
	var a = gg.make_domino(Dominoes.index_of("Slash"))
	a.upgrade()
	var b = gg.make_domino(Dominoes.index_of("Parry"))
	b.upgrade()
	var was_a = a.copy()
	was_a.downgrade()
	hud.show_upgrades([{"d": a, "before": "Slash", "was": was_a}, {"d": b, "before": "Parry"}])
	var uw = hud.upgrade_window
	expect(uw.visible and uw.list.get_child_count() == 2 and hud.modal_layer.visible, "the window lists each upgraded domino")
	expect(uw.list.get_child(0).get_child(0).get_child(1).text == "Slash to Slash+", "with its old and new name")
	expect(uw.before_box.visible and uw.before_panel.title.text == "Slash" and uw.after_panel.title.text == "Slash+", "the old card and the new card are side by side")
	uw._show(1)
	expect(not uw.before_box.visible and uw.after_panel.title.text == "Parry+", "an entry without an old card shows only the new one")
	uw.ok_b.pressed.emit()
	await process_frame
	expect(not uw.visible and not hud.modal_layer.visible, "OK closes it")
	main.queue_free()
	await process_frame


func attack_names(g: Game) -> Array:
	var out := []
	for base in g.data:
		if ["c", "u", "r", "l"].has(base.rarity) and g.make_domino(base.id).type() == "attack":
			out.append(base.title)
	return out


func test_library_tools() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	var g = main.game
	var hud = main.hud
	hud.open_library()
	var lib = hud.library_window
	var total: int = lib.entries()
	expect(lib.shown() == total and lib.sort_b.item_count == 5 and lib.type_b.visible, "the dominoes tab starts with everything, 5 sorts and a type filter")
	var names: Array = lib.shown_names()
	var sorted := names.duplicate()
	sorted.sort()
	expect(names == sorted, "sorted by name at first")
	# search
	var attacks := attack_names(g)
	lib.search_e.text = "attack"
	lib.search_e.text_changed.emit("attack")
	var found: Array = lib.shown_names()
	var all_attacks := true
	for n in found:
		all_attacks = all_attacks and attacks.has(n)
	expect(found.size() == attacks.size() and all_attacks, "searching 'attack' shows exactly the attack dominoes (%d)" % found.size())
	lib.search_e.text = "iron"
	lib.search_e.text_changed.emit("iron")
	found = lib.shown_names()
	expect(found == ["Iron Guard", "Iron Resolve"], "searching a word in a name finds those dominoes %s" % str(found))
	lib.search_e.text = "ROOT"
	lib.search_e.text_changed.emit("ROOT")
	expect(lib.shown() == 0 and lib.count_l.text == "0 shown", "a word nothing has shows nothing")
	lib.search_e.text = "skill"
	lib.search_e.text_changed.emit("skill")
	expect(lib.shown() == total - attacks.size(), "'skill' shows the skills")
	lib.search_e.text = "rare attack"
	lib.search_e.text_changed.emit("rare attack")
	found = lib.shown_names()
	var rare_ok := found.size() > 0
	for n in found:
		for base in g.data:
			if base.title == n:
				rare_ok = rare_ok and base.rarity == "r" and attacks.has(n)
	expect(rare_ok, "every word must match: 'rare attack' shows the rare attacks (%d)" % found.size())
	lib.search_e.text = ""
	lib.search_e.text_changed.emit("")
	expect(lib.shown() == total, "clearing the search shows everything again")
	# filters
	lib.type_b.select(2)
	lib.type_b.item_selected.emit(2)
	expect(lib.shown() == total - attacks.size() and lib.shown_names().all(func(n): return not attacks.has(n)), "the type filter: only skills")
	lib.type_b.select(1)
	lib.type_b.item_selected.emit(1)
	expect(lib.shown() == attacks.size(), "only attacks")
	lib.rarity_b.select(3)
	lib.rarity_b.item_selected.emit(3)
	var rares := 0
	for base in g.data:
		if base.rarity == "r" and attacks.has(base.title):
			rares += 1
	expect(lib.shown() == rares, "type and rarity filters together: rare attacks (%d)" % rares)
	lib.type_b.select(0)
	lib.rarity_b.select(0)
	lib.type_b.item_selected.emit(0)
	# sorts
	var cost_of := func(n: String) -> float:
		for base in g.data:
			if base.title == n:
				var d = g.make_domino(base.id)
				var span: Vector2i = d.total_span()
				return (span.x + span.y) / 2.0
		return -1.0
	var high_of := func(n: String) -> int:
		for base in g.data:
			if base.title == n:
				var d = g.make_domino(base.id)
				return maxi(d.specs[0].hi, d.specs[1].hi)
		return -1
	var low_of := func(n: String) -> int:
		for base in g.data:
			if base.title == n:
				var d = g.make_domino(base.id)
				return mini(d.specs[0].lo, d.specs[1].lo)
		return -1
	lib.sort_b.select(2)
	lib.sort_b.item_selected.emit(2)
	names = lib.shown_names()
	var asc := true
	for i in range(1, names.size()):
		asc = asc and cost_of.call(names[i - 1]) <= cost_of.call(names[i])
	expect(asc and names.size() == total, "sorted by energy cost, cheapest first")
	lib.dir_b.pressed.emit()
	names = lib.shown_names()
	var desc: bool = lib.dir_b.text == "Descending"
	for i in range(1, names.size()):
		desc = desc and cost_of.call(names[i - 1]) >= cost_of.call(names[i])
	expect(desc, "and the button flips it: most expensive first")
	lib.dir_b.pressed.emit()
	lib.sort_b.select(3)
	lib.sort_b.item_selected.emit(3)
	names = lib.shown_names()
	asc = true
	for i in range(1, names.size()):
		asc = asc and high_of.call(names[i - 1]) <= high_of.call(names[i])
	expect(asc, "sorted by highest pip")
	lib.sort_b.select(4)
	lib.sort_b.item_selected.emit(4)
	names = lib.shown_names()
	asc = true
	for i in range(1, names.size()):
		asc = asc and low_of.call(names[i - 1]) <= low_of.call(names[i])
	expect(asc, "sorted by lowest pip")
	lib.sort_b.select(1)
	lib.sort_b.item_selected.emit(1)
	names = lib.shown_names()
	var first_skill := -1
	var last_attack := -1
	for i in names.size():
		if attacks.has(names[i]):
			last_attack = i
		elif first_skill < 0:
			first_skill = i
	expect(last_attack < first_skill, "sorted by type: attacks, then skills")
	# artifacts and weapons: search, rarity, sort
	lib.tab_buttons["artifact"].pressed.emit()
	expect(lib.kind == "artifact" and not lib.type_b.visible and lib.sort_b.item_count == 2 and lib.shown() == Relics.build().size() and lib.search_e.text == "", "the artifacts tab: its own sorts, no type filter, search cleared")
	lib.rarity_b.select(3)
	lib.rarity_b.item_selected.emit(3)
	var rare_relics := Relics.build().filter(func(r): return r.rarity == "r").size()
	expect(lib.shown() == rare_relics, "rare artifacts only (%d)" % rare_relics)
	lib.rarity_b.select(0)
	lib.search_e.text = "lizard"
	lib.search_e.text_changed.emit("lizard")
	expect(lib.shown_names() == ["Lizard Tail"], "searching an artifact by name")
	lib.search_e.text = ""
	lib.search_e.text_changed.emit("")
	lib.sort_b.select(1)
	lib.sort_b.item_selected.emit(1)
	var order: Array = lib.shown_names()
	var rank := func(n: String) -> int:
		for r in Relics.build():
			if r.title == n:
				return ["c", "u", "r"].find(r.rarity)
		return -1
	var by_rarity := true
	for i in range(1, order.size()):
		by_rarity = by_rarity and rank.call(order[i - 1]) <= rank.call(order[i])
	expect(by_rarity, "artifacts sorted by rarity")
	lib.tab_buttons["weapon"].pressed.emit()
	expect(lib.shown() == Relics.build_weapons().size() and lib.entries() == 8, "the weapons tab")
	main.queue_free()
	await process_frame
