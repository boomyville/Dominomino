extends ScrollContainer
## The Library's Stats tab (for developing): how the dominoes of a class are spread out, and what looks wrong.
## With a class: the dominoes it can be offered as a reward. Without: every common, uncommon, rare and legendary domino.

const BarChart = preload("res://scripts/bar_chart.gd")
const Characters = preload("res://scripts/characters.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const EffectTags = preload("res://scripts/effect_tags.gd")

const THIN := 3             # fewer dominoes than this of one rarity and type is reported

var data := {}              # what the charts show: {title: {label: count}} (tests read it)
var problems: Array = []
var _box: VBoxContainer


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)


static func _pool(game, class_id: String) -> Array:
	var out := []
	for d in game.data:
		if d == null or d.retired or not ["c", "u", "r", "l"].has(d.rarity):
			continue
		if class_id == "" or (d.rarity != "l" and Dominoes.can_offer(d.categories, Characters.categories(class_id), "reward")):
			out.append(d)
	return out


func show_stats(game, class_id: String) -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var pool := _pool(game, class_id)
	var pips := {}
	for i in 7:
		pips[str(i)] = 0
	pips["varies"] = 0
	var cost := {}
	for i in 13:
		cost[str(i)] = 0
	var complexity := {"1": 0, "2": 0, "3": 0, "4": 0}
	var rarity := {}
	for r in ["C", "U", "R"]:
		for t in ["atk", "skl"]:
			rarity["%s %s" % [r, t]] = 0
	var effects := {}
	for d in pool:
		var uid_was: int = game.uid
		var domino = game.make_domino(d.id)
		game.uid = uid_was
		var fixed := true
		var total := 0
		for spec in domino.specs:
			if spec.lo == spec.hi and spec.lo >= 0:
				pips[str(spec.lo)] += 1
				total += spec.lo
			else:
				pips["varies"] += 1
				fixed = false
		if fixed:
			cost[str(total)] += 1
		complexity[str(d.complexity)] += 1
		var key := "%s %s" % [d.rarity.to_upper(), "atk" if d.has_attack() else "skl"]
		if rarity.has(key):
			rarity[key] += 1
		for tag in EffectTags.of(d):
			effects[tag] = effects.get(tag, 0) + 1
	var common := effects.keys()
	common.sort_custom(func(a, b): return effects[a] > effects[b])
	var top := {}
	for tag in common.slice(0, 10):
		top[EffectTags.label(tag)] = effects[tag]
	data = {"Pips (each half of a domino)": pips, "Energy cost (fixed pips only)": cost, "Rarity and type": rarity,
			"Complexity": complexity, "Most common effects": top}
	var head := Label.new()
	head.text = "%d dominoes %s" % [pool.size(), "in all" if class_id == "" else "%s can be offered" % Characters.hero(class_id).title]
	_box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 14)
	_box.add_child(grid)
	for title in data:
		if title == "Most common effects":
			continue
		var chart := BarChart.new()
		chart.setup(title, data[title].keys(), data[title].values())
		grid.add_child(chart)
	var wide := BarChart.new()           # its names are long: the whole width
	wide.setup("Most common effects", top.keys(), top.values())
	wide.custom_minimum_size.x = 0
	_box.add_child(wide)
	problems = find_problems(game)
	var p := Label.new()
	p.text = "PROBLEMS\n" + ("\n".join(PackedStringArray(problems)) if not problems.is_empty() else "none")
	p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(p)


## Dominoes nobody can get, and rarities a class has few of.
static func find_problems(game) -> Array:
	var out := []
	var nobody := []
	for d in _pool(game, ""):
		if d.categories.has("starter") or d.categories.has("event") or d.rarity == "l":
			continue
		if not Characters.LIST.keys().any(func(id): return Dominoes.can_offer(d.categories, Characters.categories(id), "reward")):
			nobody.append(d.title)
	if not nobody.is_empty():
		out.append("No class can be offered: " + ", ".join(PackedStringArray(nobody)))
	var names := {"c": "common", "u": "uncommon", "r": "rare"}
	for id in Characters.LIST:
		var pool := _pool(game, id)
		for r in names:
			for attack in [true, false]:
				var n := pool.filter(func(d): return d.rarity == r and d.has_attack() == attack).size()
				if n < THIN:
					out.append("%s: only %d %s %s" % [Characters.hero(id).title, n, names[r], "attack(s)" if attack else "skill(s)"])
	return out
