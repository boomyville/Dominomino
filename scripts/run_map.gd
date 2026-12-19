extends RefCounted
## The map of a run: a Slay the Spire style graph, drawn LANDSCAPE. You walk from the left to the right, one column (floor)
## at a time, and each node on the map is a place you can go to: for now a battle or a shop.
## No nodes in here (like Game), so it runs headless: scenes/map_window.tscn draws it and Game walks it.
##
## The graph is made of a few routes that start in the first column and step one column right at a time, up, level or
## down by one lane. Routes that share a node are merged, and no two lines cross. Every node has at least one way
## on (except the last column), and every node can be reached from the first column.
##
##   nodes     [{id, col, row, type, next: [ids in the next column]}]  (id is the index in this array)
##   current   the node you are on, or just finished (-1: you have not chosen a first node yet)
##   visited   the ids you have been to, in order
##
## To add a kind of node (event, mini boss, rest site): add a row to TYPES (and its icon in images/map_icons/<icon>.png), say how
## often it appears in _assign_types, and handle it in Game.enter_node. The map window and the save need nothing else.

const BATTLE := "battle"
const SHOP := "shop"
const EVENT := "event"

## Every kind of node: its name, its icon (images/map_icons/<icon>.png) and what the map window says about it.
const TYPES := {
	"battle": {"title": "Battle", "icon": "battle", "text": "Fight an enemy. Win to earn gems and a reward."},
	"shop": {"title": "Shop", "icon": "shop", "text": "Spend your gems on dominoes, artifacts, weapons and upgrades."},
	"event": {"title": "Event", "icon": "event", "text": "Something is going on here. You may gain something, or pay for it."},
}

const COLS := 10            # floors: how many columns a map is wide (a map is one act, the next act is a new map)
const LANES := 5            # how many nodes a column can hold, top to bottom
const ROUTES := 4           # routes drawn from the first column (they merge, so there are fewer nodes than 4 per column)
const SHOP_CHANCE := 0.25   # chance that a node (after the first column) is a shop
const EVENT_CHANCE := 0.2   # chance that a node is an event (from the second column on, not in the last): about 1 node in 6 on a map

var act := 1
var nodes: Array = []
var current := -1
var visited: Array = []


## The map of an act of the run with this seed. The same seed and act always make the same map, and the map has a random
## generator of its own, so making it never changes the stack order or the enemy plans of a battle.
static func generate(seed_value: int, act_no: int = 1):
	var m = new()
	m.act = act_no
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("map:%d:%d" % [seed_value, act_no])
	m._build(rng)
	return m


func _build(rng: RandomNumberGenerator) -> void:
	nodes.clear()
	current = -1
	visited.clear()
	_grow(rng, -1)
	_assign_types(rng, 1)


## Make the nodes after column `col` (the whole map when col is -1). The routes start from the nodes of that column (all of the
## map's routes start in the first column), step right one column at a time and are linked up. The nodes up to `col` stay as they
## are, except that the lines going out of the column `col` are made again.
func _grow(rng: RandomNumberGenerator, col: int) -> void:
	var made := {}                        # "col:row" -> id
	for n in nodes:
		made["%d:%d" % [n.col, n.row]] = n.id
	var edges: Array = []                 # edges[c]: the [from_row, to_row] lines between column c and c + 1
	for c in COLS - 1:
		edges.append([])
	var starts := []
	if col < 0:
		var lanes := range(LANES)
		_shuffle(lanes, rng)
		starts = lanes.slice(0, ROUTES)
	else:
		for id in in_col(col):
			starts.append(nodes[id].row)
			nodes[id].next.clear()
		var rows := starts.duplicate()
		while starts.size() < ROUTES:
			starts.append(rows[rng.randi() % rows.size()])
	var first := maxi(col, 0)
	for r in starts:
		var row: int = r
		_node_at(made, first, row)
		for c in range(first, COLS - 1):
			var to_row := _step(edges[c], row, rng)
			if not edges[c].has([row, to_row]):
				edges[c].append([row, to_row])
			_node_at(made, c + 1, to_row)
			row = to_row
	for c in range(first, COLS - 1):
		for e in edges[c]:
			var from_id: int = made["%d:%d" % [c, e[0]]]
			var to_id: int = made["%d:%d" % [c + 1, e[1]]]
			if not nodes[from_id].next.has(to_id):
				nodes[from_id].next.append(to_id)
	for n in nodes:
		n.next.sort_custom(func(a, b): return nodes[a].row < nodes[b].row)


## The row a route goes to from `row` into the next column: one up, level or one down, never crossing a line that is
## already there. (Going level never crosses one, so there is always a way.)
func _step(lines: Array, row: int, rng: RandomNumberGenerator) -> int:
	var options := []
	for d in [-1, 0, 1]:
		var to_row: int = row + d
		if to_row < 0 or to_row >= LANES:
			continue
		var crosses := false
		for e in lines:
			if (row < e[0] and to_row > e[1]) or (row > e[0] and to_row < e[1]):
				crosses = true
		if not crosses:
			options.append(to_row)
	return options[rng.randi() % options.size()]


func _node_at(made: Dictionary, col: int, row: int) -> int:
	var key := "%d:%d" % [col, row]
	if not made.has(key):
		made[key] = nodes.size()
		nodes.append({"id": nodes.size(), "col": col, "row": row, "type": BATTLE, "next": []})
	return made[key]


## The first column and the last are battles. Elsewhere a node is a shop with SHOP_CHANCE, but never straight after another
## shop, and an event with EVENT_CHANCE. The second column always has a shop (a run always had a shop after its first battle, to spend the starting gems).
func _assign_types(rng: RandomNumberGenerator, from_col: int = 1) -> void:
	var parents := {}
	for n in nodes:
		for to_id in n.next:
			if not parents.has(to_id):
				parents[to_id] = []
			parents[to_id].append(n.id)
	for c in range(maxi(1, from_col), COLS - 1):          # column by column, so a node knows what its parents turned out to be
		for id in in_col(c):
			_roll_type(nodes[id], parents, rng)
		if c == 1:
			_force_shop(in_col(1), rng)       # before the next column is rolled, so nothing after it can follow a shop


## The second column always has a shop: if none was rolled, a random node of it becomes one.
func _force_shop(ids: Array, rng: RandomNumberGenerator) -> void:
	for id in ids:
		if nodes[id].type == SHOP:
			return
	if not ids.is_empty():
		nodes[ids[rng.randi() % ids.size()]].type = SHOP


func _roll_type(n: Dictionary, parents: Dictionary, rng: RandomNumberGenerator) -> void:
	var after_shop := false
	for p in parents.get(n.id, []):
		if nodes[p].type == SHOP:
			after_shop = true
	var r := rng.randf()          # one roll: the first part of it is a shop, the next an event, the rest a battle
	if not after_shop and r < SHOP_CHANCE:
		n.type = SHOP
	elif r >= SHOP_CHANCE and r < SHOP_CHANCE + EVENT_CHANCE:
		n.type = EVENT


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


# ---- reading the map ------------------------------------------------------

## The ids of the nodes in a column, top to bottom.
func in_col(col: int) -> Array:
	var out := []
	for n in nodes:
		if n.col == col:
			out.append(n.id)
	out.sort_custom(func(a, b): return nodes[a].row < nodes[b].row)
	return out


## Where you can go now: the first column before you have chosen anything, else the nodes that lead on from where you are.
func available() -> Array:
	if current < 0:
		return in_col(0)
	return nodes[current].next.duplicate()


func can_go(id: int) -> bool:
	return available().has(id)


## Walk to a node you can go to. False (and nothing changes) if you cannot.
func go(id: int) -> bool:
	if not can_go(id):
		return false
	current = id
	visited.append(id)
	return true


## Is the node you are on in the last column? Then this map is done and the next act has a new one.
func finished() -> bool:
	return current >= 0 and nodes[current].col == COLS - 1


func type_of(id: int) -> String:
	return nodes[id].type


## The floor you are on (1 for the first column, 0 before you have chosen anything).
func floor_no() -> int:
	return 0 if current < 0 else nodes[current].col + 1


# ---- debugging --------------------------------------------------------------

## Debug: make the map after the node you are on again, at random (the lines out of your column too). The nodes you have been to,
## the one you are on and the ones before them are not touched. Before your first node the whole map is new.
func reroll_future(rng: RandomNumberGenerator) -> void:
	var cc: int = -1 if current < 0 else nodes[current].col
	if cc < 0:
		_build(rng)
		return
	var remap := {}
	var kept := []
	for n in nodes:
		if n.col <= cc:
			remap[n.id] = kept.size()
			kept.append(n)
	for n in kept:
		var next := []
		for to_id in n.next:
			if remap.has(to_id):
				next.append(remap[to_id])
		n.next = next
	for n in kept:
		n.id = remap[n.id]
	nodes = kept
	current = remap[current]
	var seen := []
	for id in visited:
		seen.append(remap[id])
	visited = seen
	_grow(rng, cc)
	_assign_types(rng, cc + 1)


## Debug: every node after the one you are on becomes this kind of node (RunMap.BATTLE, SHOP, EVENT ...).
func set_future_type(type: String) -> void:
	if not TYPES.has(type):
		return
	var cc: int = -1 if current < 0 else nodes[current].col
	for n in nodes:
		if n.col > cc:
			n.type = type


# ---- the save ---------------------------------------------------------------

func get_state() -> Dictionary:
	var rows := []
	for n in nodes:
		rows.append([n.col, n.row, n.type, n.next.duplicate()])
	return {"act": act, "current": current, "visited": visited.duplicate(), "nodes": rows}


## Is this saved map (get_state) whole and sensible? Nothing is changed.
static func state_ok(d) -> bool:
	if not (d is Dictionary) or not d.has_all(["act", "current", "visited", "nodes"]):
		return false
	if not (d.act is int and d.current is int and d.visited is Array and d.nodes is Array) or d.nodes.is_empty():
		return false
	var count: int = d.nodes.size()
	for row in d.nodes:
		if not (row is Array) or row.size() != 4 or not (row[0] is int and row[1] is int and row[2] is String and row[3] is Array):
			return false
		if row[0] < 0 or row[0] >= COLS or row[1] < 0 or row[1] >= LANES or not TYPES.has(row[2]):
			return false
		for to_id in row[3]:
			if not (to_id is int) or to_id < 0 or to_id >= count:
				return false
	for id in d.visited:
		if not (id is int) or id < 0 or id >= count:
			return false
	return d.current >= -1 and d.current < count


static func from_state(d: Dictionary):
	var m = new()
	m.act = d.act
	m.current = d.current
	m.visited = d.visited.duplicate()
	for i in d.nodes.size():
		var row: Array = d.nodes[i]
		m.nodes.append({"id": i, "col": row[0], "row": row[1], "type": row[2], "next": row[3].duplicate()})
	return m
