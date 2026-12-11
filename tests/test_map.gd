extends "res://tests/harness.gd"
## Tests for the map between battles (scripts/run_map.gd): how it is made, how you walk it, how it is saved, and how Game uses it
## (a battle or a shop at every node). Run:
##   godot --headless -s tests/test_map.gd

const Game = preload("res://scripts/game.gd")
const RunMap = preload("res://scripts/run_map.gd")
const SaveGame = preload("res://scripts/save_game.gd")

const TEST_SAVE := "user://test_map_save.dat"


func _initialize() -> void:
	test_shape()
	test_walk()
	test_state()
	await test_game_flow()
	test_save()
	finish()


## Do two lines of a column cross? (They may share a start or an end.)
func _cross(a: Array, b: Array) -> bool:
	return (a[0] < b[0] and a[1] > b[1]) or (a[0] > b[0] and a[1] < b[1])


func test_shape() -> void:
	var m = RunMap.generate(1234, 1)
	var m2 = RunMap.generate(1234, 1)
	expect(m.get_state() == m2.get_state(), "the same seed and act make the same map")
	expect(m.get_state() != RunMap.generate(1235, 1).get_state() or m.get_state() != RunMap.generate(99999, 1).get_state(), "another seed makes another map")
	expect(m.get_state() != RunMap.generate(1234, 2).get_state(), "the next act has a new map")
	var ok_cols := true
	var ok_links := true
	var ok_cross := true
	var ok_reach := true
	var ok_types := true
	var ok_shop2 := true
	var ok_no_pair := true
	var shops := 0
	var events := 0
	var ok_event_cols := true
	var total := 0
	for seed_value in 200:
		var mm = RunMap.generate(seed_value, 1)
		var reach := {}
		for id in mm.in_col(0):
			reach[id] = true
		for c in RunMap.COLS:
			var ids: Array = mm.in_col(c)
			if ids.is_empty() or ids.size() > RunMap.LANES:
				ok_cols = false
			var rows := []
			for id in ids:
				rows.append(mm.nodes[id].row)
			var seen := {}
			for r in rows:
				if seen.has(r):
					ok_cols = false        # two nodes on the same spot
				seen[r] = true
		var lines := {}       # col -> [[from_row, to_row]]
		var is_target := {}
		for n in mm.nodes:
			total += 1
			if n.col < RunMap.COLS - 1 and n.next.is_empty():
				ok_links = false
			if n.col == RunMap.COLS - 1 and not n.next.is_empty():
				ok_links = false
			for to_id in n.next:
				var t: Dictionary = mm.nodes[to_id]
				if t.col != n.col + 1 or absi(t.row - n.row) > 1:
					ok_links = false
				if not lines.has(n.col):
					lines[n.col] = []
				lines[n.col].append([n.row, t.row])
				is_target[to_id] = true
				if n.type == RunMap.SHOP and t.type == RunMap.SHOP:
					ok_no_pair = false
			if n.type == RunMap.EVENT:
				events += 1
				if n.col < 1 or n.col == RunMap.COLS - 1:
					ok_event_cols = false
			if n.type == RunMap.SHOP:
				shops += 1
				if n.col == 0 or n.col == RunMap.COLS - 1:
					ok_types = false
		for c in lines:
			for a in lines[c]:
				for b in lines[c]:
					if _cross(a, b):
						ok_cross = false
		for n in mm.nodes:
			if n.col > 0 and not is_target.has(n.id):
				ok_reach = false      # a node nothing leads to
		var has_shop := false
		for id in mm.in_col(1):
			if mm.type_of(id) == RunMap.SHOP:
				has_shop = true
		ok_shop2 = ok_shop2 and has_shop
	expect(ok_cols, "every column has 1 to %d nodes, none on the same spot" % RunMap.LANES)
	expect(ok_links, "every node but the last column leads on, one column right and at most one lane up or down")
	expect(ok_cross, "no two lines cross")
	expect(ok_reach, "every node can be reached from the first column")
	expect(ok_types, "the first and last columns are battles")
	expect(ok_no_pair, "a shop never leads straight to a shop")
	expect(ok_shop2, "the second column always has a shop (the first battle is always followed by a chance to spend gems)")
	expect(shops > total * 0.1 and shops < total * 0.4, "about a quarter of the nodes are shops (%d of %d)" % [shops, total])
	expect(ok_event_cols, "an event is never in the first column or the last")
	expect(events > total * 0.11 and events < total * 0.22, "events are about 1 node in 6 (%d of %d)" % [events, total])
	var starts: Array = m.in_col(0)
	expect(starts.size() >= 2, "there is a choice at the start (%d nodes)" % starts.size())
	var kinds_ok := true
	for n in m.nodes:
		kinds_ok = kinds_ok and RunMap.TYPES.has(n.type) and ResourceLoader.exists("res://images/map/%s.png" % RunMap.TYPES[n.type].icon)
	expect(kinds_ok, "every kind of node has an icon in images/map")


func test_walk() -> void:
	var m = RunMap.generate(42, 1)
	expect(m.current == -1 and m.floor_no() == 0 and m.available() == m.in_col(0), "at the start you can go to any node of the first column")
	var other := -1
	for n in m.nodes:
		if n.col == 2:
			other = n.id
	expect(not m.go(other) and m.current == -1 and m.visited.is_empty(), "you cannot jump ahead")
	var first: int = m.in_col(0)[0]
	expect(m.go(first) and m.current == first and m.visited == [first] and m.floor_no() == 1, "going to a node moves you there")
	expect(m.available() == m.nodes[first].next and not m.available().is_empty(), "from there you can only go on along its lines")
	expect(not m.go(first), "and not back")
	var steps := 1
	while not m.finished() and steps <= RunMap.COLS:
		m.go(m.available()[0])
		steps += 1
	expect(m.finished() and m.visited.size() == RunMap.COLS and m.floor_no() == RunMap.COLS and m.nodes[m.current].col == RunMap.COLS - 1, "the map is finished at the last column after %d nodes" % m.visited.size())


func test_state() -> void:
	var m = RunMap.generate(7, 2)
	m.go(m.in_col(0)[0])
	m.go(m.available()[0])
	var st: Dictionary = m.get_state()
	expect(RunMap.state_ok(st), "a saved map is accepted")
	var back = RunMap.from_state(st)
	expect(back.get_state() == st and back.act == 2 and back.current == m.current and back.visited == m.visited, "and comes back as it was")
	var via_text = str_to_var(var_to_str(st))
	expect(RunMap.state_ok(via_text) and RunMap.from_state(via_text).get_state() == st, "also after being written as text")
	var bad := []
	var s1: Dictionary = st.duplicate(true)
	s1.erase("nodes")
	bad.append(s1)
	var s2: Dictionary = st.duplicate(true)
	s2.current = 9999
	bad.append(s2)
	var s3: Dictionary = st.duplicate(true)
	s3.nodes[0][2] = "volcano"
	bad.append(s3)
	var s4: Dictionary = st.duplicate(true)
	s4.nodes[0][3] = [9999]
	bad.append(s4)
	var s5: Dictionary = st.duplicate(true)
	s5.nodes = []
	bad.append(s5)
	var all_bad := not RunMap.state_ok(null) and not RunMap.state_ok(5)
	for b in bad:
		all_bad = all_bad and not RunMap.state_ok(b)
	expect(all_bad, "a broken saved map is refused")


func test_game_flow() -> void:
	var g := Game.new()
	g.relic_chance = 0.0
	expect(g.map != null and g.map.current >= 0 and g.map.nodes[g.map.current].col == 0 and g.in_battle and g.battle_no == 1, "a new game starts on a node of the first column, in battle 1")
	var run_seed: int = g.seed_value
	expect(g.map.get_state() == _fresh_map_at(run_seed, g.map.current), "the map is made from the run's seed")
	# win battle 1; choose a shop on the way if there is one, then a battle
	var shop_id := -1
	for id in g.map.available():
		if g.map.type_of(id) == RunMap.SHOP:
			shop_id = id
	var plan := []
	if shop_id >= 0:
		plan.append(shop_id)
		var after: Array = g.map.nodes[shop_id].next
		plan.append(after[0])
	else:
		plan.append(g.map.available()[0])
	g.map.nodes[plan[plan.size() - 1]].type = RunMap.BATTLE      # (the end of the plan is the battle, whatever the map made it)
	g.ui.node_picks = plan.duplicate()
	g.foe.hp = 1
	g.pl.hp = 40
	g.ui.picks = [-1]
	await g.debug_end_battle()
	var visits: Array = g.map.visited.slice(1)
	expect(g.ui.log.has("map"), "a victory ends at the map")
	if shop_id >= 0:
		expect(g.ui.log.has("shop") and visits.size() == 2 and g.map.type_of(visits[0]) == RunMap.SHOP, "a shop node opens the shop and brings you back to the map")
		expect(g.shop.is_empty(), "the stock is gone when you have left")
	expect(g.map.type_of(g.map.current) == RunMap.BATTLE and g.in_battle and g.battle_no == 2, "a battle node starts the next battle (battle 2: shops do not count as battles)")
	expect(g.map.current == plan[plan.size() - 1], "you are on the node you chose")
	# a wrong choice is shown again
	g = Game.new()
	g.relic_chance = 0.0
	var far := -1
	for n in g.map.nodes:
		if n.col == 5:
			far = n.id
	g.ui.node_picks = [far, g.map.available()[0]]
	g.foe.hp = 1
	g.ui.picks = [-1]
	await g.debug_end_battle()
	var maps_shown := 0
	for line in g.ui.log:
		if line == "map":
			maps_shown += 1
	expect(maps_shown >= 2 and g.battle_no == 2, "a node you cannot go to is refused and the map is asked again (%d times)" % maps_shown)
	# the end of an act: the next act has a new map
	g = Game.new()
	g.relic_chance = 0.0
	var last: int = g.map.in_col(RunMap.COLS - 1)[0]
	g.map.current = last
	g.map.visited = [last]
	var act1_state: Dictionary = g.map.get_state()
	g.foe.hp = 1
	g.ui.picks = [-1]
	await g.debug_end_battle()
	expect(g.map.act == 2 and g.map.nodes[g.map.current].col == 0 and g.map.visited.size() == 1, "after the last column the next act begins on a new map")
	expect(g.map.get_state() != act1_state, "and it is a different map")


## The map a game with this seed makes, as it stands once you stand on `current`.
func _fresh_map_at(seed_value: int, current: int) -> Dictionary:
	var m = RunMap.generate(seed_value, 1)
	m.go(current)
	return m.get_state()


func test_save() -> void:
	SaveGame.path = TEST_SAVE
	SaveGame.delete()
	var g := Game.new()
	g.relic_chance = 0.0
	g.map.go(g.map.available()[0])
	g.battle_no = 2
	g.start_battle()
	expect(SaveGame.write(g), "the run is saved in a battle")
	var h := Game.new()
	expect(SaveGame.read_into(h), "and loaded")
	expect(h.map.get_state() == g.map.get_state() and h.map.visited.size() == 2, "the map comes back with the run: where you are and where you have been")
	# a save from before the map existed
	var data = str_to_var(FileAccess.get_file_as_string(SaveGame.path))
	data.erase("map")
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(var_to_str(data))
	f.close()
	var old := Game.new()
	expect(SaveGame.read_into(old) and old.map != null and old.map.current >= 0 and old.map.nodes[old.map.current].col == 0, "an old save without a map still loads, on a first battle node")
	# a broken map does not stop the save from loading
	data["map"] = {"act": "one"}
	f = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(var_to_str(data))
	f.close()
	var odd := Game.new()
	expect(SaveGame.read_into(odd) and odd.map != null and odd.map.current >= 0, "a broken map is replaced, the run still loads")
	SaveGame.delete()
