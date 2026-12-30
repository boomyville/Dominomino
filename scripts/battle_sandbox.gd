extends Control
## Battle sandbox (dev tool). Title screen > Developer > Battle sandbox. Pick an enemy, a class, a weapon, artifacts and
## dominoes, then fight just that battle. Nothing of your run is written: no save, no library numbers, no replay.
## The last setup is kept in user://sandbox.json.

signal start_requested(setup: Dictionary)

const Dominoes = preload("res://scripts/dominoes.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Characters = preload("res://scripts/characters.gd")
const Foe = preload("res://scripts/foe.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")

const NAME := "BattleSandbox"

static var path := "user://sandbox.json"      # tests change it

var setup: Dictionary
var enemy_o := OptionButton.new()
var level_s := SpinBox.new()
var level_row: Control
var foe_hp_s := SpinBox.new()
var class_o := OptionButton.new()
var weapon_o := OptionButton.new()
var weapon_level_s := SpinBox.new()
var hp_s := SpinBox.new()
var seed_s := SpinBox.new()
var relic_boxes := {}              # artifact id -> toggle Button ("[x] Name" when equipped)
var relic_count := Label.new()
var find_e := LineEdit.new()
var found := ItemList.new()
var deck_box := VBoxContainer.new()
var deck_count := Label.new()
var status := Label.new()


static func open_over(tree: SceneTree) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 121
	var window: Control = load("res://scripts/battle_sandbox.gd").new()
	window.name = NAME
	layer.add_child(window)
	tree.root.add_child(layer)
	return window


## The starting setup of a class: what a new run of it would fight with.
static func defaults(character: String = Characters.DEFAULT) -> Dictionary:
	return {"enemy": "", "hare_level": 1, "enemy_hp": 0, "class": character, "weapon": Characters.hero(character).weapon,
			"weapon_level": 1, "hp": 0, "artifacts": ["piece_of_time"], "deck": starter_deck(character), "seed": 1}


## The last setup with a domino being worked on in it: two copies on top of the stack, so they are in the first hand.
static func setup_for_domino(title: String, level: int, character: String) -> Dictionary:
	var s := load_setup()
	if s["class"] != character:
		var mine := defaults(character)
		for key in ["class", "weapon", "weapon_level", "deck"]:
			s[key] = mine[key]
	s["try"] = [title, level, 2]
	return s


## The last setup with an artifact or weapon being worked on equipped, as a class that can find it.
static func setup_for_relic(id: String, weapon: bool) -> Dictionary:
	var s := load_setup()
	var relic = Relics.by_id(id)
	if not relic.usable_by(s["class"]):
		for class_id in Characters.LIST:
			if relic.usable_by(class_id):
				var mine := defaults(class_id)
				for key in ["class", "weapon", "weapon_level", "deck"]:
					s[key] = mine[key]
				break
	if weapon:
		s.weapon = id
		s.weapon_level = 1
	else:
		s.artifacts.erase(id)
		s.artifacts = [id] + s.artifacts.slice(0, 7)
	return s


## [[name, level, copies]] of the class's starting dominoes.
static func starter_deck(character: String) -> Array:
	var game = load("res://scripts/game.gd").new()
	game.character = character
	var deck := []
	for d in game.starter_collection():
		var row: Array = []
		for r in deck:
			if r[0] == d.data.title:
				row = r
		if row.is_empty():
			deck.append([d.data.title, 1, 1])
		else:
			row[2] += 1
	return deck


## A saved setup made safe: things that no longer exist are dropped.
static func clean(saved) -> Dictionary:
	var out := defaults()
	if not saved is Dictionary:
		return out
	if Characters.LIST.has(str(saved.get("class", ""))):
		out = defaults(str(saved["class"]))
	for key in ["hare_level", "enemy_hp", "weapon_level", "hp", "seed"]:
		if saved.get(key) is float or saved.get(key) is int:
			out[key] = int(saved[key])
	var enemy := str(saved.get("enemy", ""))
	out.enemy = enemy if not Enemies.by_id(enemy).is_empty() else ""
	if saved.has("weapon"):
		var w := str(saved.weapon)
		out.weapon = w if w == "" or Relics.by_id(w) != null else out.weapon
	if saved.get("artifacts") is Array:
		out.artifacts = saved.artifacts.filter(func(id): return Relics.by_id(str(id)) != null)
	if saved.get("deck") is Array:
		out.deck = []
		for r in saved.deck:
			if r is Array and r.size() == 3 and Dominoes.index_of(str(r[0])) >= 0:
				out.deck.append([str(r[0]), int(r[1]), int(r[2])])
	return out


static func load_setup() -> Dictionary:
	if not FileAccess.file_exists(path):
		return defaults()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return defaults()
	return clean(json.data)


static func save_setup(s: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(s, "\t"))


## Set a fresh Game up as the setup says and open the battle, the same way a run opens one.
static func begin(game, s: Dictionary) -> void:
	await game._begin_battle(true, prepare(game, s))


## Your side of the battle goes into the game; the enemy is returned.
static func prepare(game, s: Dictionary):
	game.sandbox = true
	game.character = s["class"]
	game.new_game(maxi(0, int(s.seed)), false)
	game.map.go(game.map.available()[0])
	game.collection.clear()
	for row in s.deck:
		for i in int(row[2]):
			var d = game.make_domino(Dominoes.index_of(row[0]))
			d.set_level(int(row[1]))
			game.collection.append(d)
	if s.has("try"):
		for i in int(s["try"][2]):
			var d = game.make_domino(Dominoes.index_of(s["try"][0]))
			d.set_level(int(s["try"][1]))
			d.pin = "top"
			game.collection.append(d)
	game.weapon = null
	if s.weapon != "":
		game.weapon = Relics.by_id(s.weapon)
		game.weapon.level = clampi(int(s.weapon_level), 0, game.weapon.max_level())
	game.relics.clear()
	game.stored_relics.clear()
	for id in s.artifacts:
		game.add_relic(Relics.by_id(id))
	game.pl.hp = int(s.hp) if int(s.hp) > 0 else 1000000      # (the battle caps it at your max HP)
	var foe
	if s.enemy == "":
		foe = Foe.new(clampi(int(s.hare_level), 1, Foe.NAMES.size()))
	else:
		var r := RandomNumberGenerator.new()
		r.seed = hash("foe:%d:1" % game.seed_value)
		foe = Foe.new(1, s.enemy)
		foe.build_pool(r)
	if int(s.enemy_hp) > 0:
		foe.max_hp = int(s.enemy_hp)
		foe.hp = foe.max_hp
	return foe


func close() -> void:
	save_setup(current())
	get_parent().queue_free()
	get_parent().remove_child(self)      # (gone at once, so another can open)
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _ready() -> void:
	theme = UiThemes.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UiThemes.pal().clear
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	add_child(page)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	page.add_child(columns)
	_build_fighters(columns)
	_build_artifacts(columns)
	_build_dominoes(columns)

	var bottom := HBoxContainer.new()
	page.add_child(bottom)
	_button(bottom, "Start fight", start)
	_button(bottom, "Reset to class starters", reset)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.clip_text = true
	bottom.add_child(status)
	_button(bottom, "Close", close)
	show_setup(load_setup())


func _build_fighters(columns: Control) -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 270
	columns.add_child(box)
	_heading(box, "Enemy")
	enemy_o.add_item("Random Hare")
	enemy_o.set_item_metadata(0, "")
	for id in Enemies.LIST:
		enemy_o.add_item(str(Enemies.LIST[id].name))
		enemy_o.set_item_metadata(enemy_o.item_count - 1, id)
	enemy_o.item_selected.connect(func(_i): level_row.visible = _picked(enemy_o) == "")
	_row(box, "Enemy", enemy_o)
	level_row = _row(box, "Hare level", _spin(level_s, 1, Foe.NAMES.size()))
	_row(box, "HP (0 = its own)", _spin(foe_hp_s, 0, 9999))
	_heading(box, "You")
	for id in Characters.LIST:
		class_o.add_item(Characters.hero(id).title)
		class_o.set_item_metadata(class_o.item_count - 1, id)
	class_o.item_selected.connect(func(_i): change_class(_picked(class_o)))
	_row(box, "Class", class_o)
	weapon_o.add_item("No weapon")
	weapon_o.set_item_metadata(0, "")
	for w in Relics.build_weapons():
		weapon_o.add_item(w.title)
		weapon_o.set_item_metadata(weapon_o.item_count - 1, w.id)
	_row(box, "Weapon", weapon_o)
	_row(box, "Weapon level", _spin(weapon_level_s, 0, 4))
	_row(box, "HP (0 = full)", _spin(hp_s, 0, 999))
	_row(box, "Seed", _spin(seed_s, 0, 999999999))


func _build_artifacts(columns: Control) -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 230
	columns.add_child(box)
	_heading(box, "Artifacts")
	box.add_child(relic_count)
	var scroll := _scroll(box)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var all: Array = Relics.build()
	all.sort_custom(func(a, b): return a.title.naturalnocasecmp_to(b.title) < 0)
	for r in all:
		var check := Button.new()
		check.toggle_mode = true
		check.alignment = HORIZONTAL_ALIGNMENT_LEFT
		check.set_meta("title", r.title)
		check.tooltip_text = r.text
		check.clip_text = true
		check.toggled.connect(func(_on): _count_artifacts())
		list.add_child(check)
		relic_boxes[r.id] = check


func _build_dominoes(columns: Control) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(box)
	_heading(box, "Dominoes")
	find_e.placeholder_text = "Search, then click to add"
	find_e.text_changed.connect(search)
	find_e.text_submitted.connect(func(_t): add_domino(found.get_item_text(0)) if found.item_count > 0 else null)
	box.add_child(find_e)
	found.custom_minimum_size.y = 110
	found.item_clicked.connect(func(i, _pos, button): add_domino(found.get_item_text(i)) if button == MOUSE_BUTTON_LEFT else null)
	box.add_child(found)
	ScrollPager.attach(found)
	box.add_child(deck_count)
	var scroll := _scroll(box)
	deck_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(deck_box)


func show_setup(s: Dictionary) -> void:
	setup = s.duplicate(true)
	_pick(enemy_o, setup.enemy)
	level_row.visible = setup.enemy == ""
	level_s.value = setup.hare_level
	foe_hp_s.value = setup.enemy_hp
	_pick(class_o, setup["class"])
	_pick(weapon_o, setup.weapon)
	weapon_level_s.value = setup.weapon_level
	hp_s.value = setup.hp
	seed_s.value = setup.seed
	for id in relic_boxes:
		relic_boxes[id].set_pressed_no_signal(setup.artifacts.has(id))
	_count_artifacts()
	search(find_e.text)
	_build_deck()


## The setup as the window shows it now.
func current() -> Dictionary:
	var artifacts := []
	for id in relic_boxes:
		if relic_boxes[id].button_pressed:
			artifacts.append(id)
	return {"enemy": _picked(enemy_o), "hare_level": int(level_s.value), "enemy_hp": int(foe_hp_s.value),
			"class": _picked(class_o), "weapon": _picked(weapon_o), "weapon_level": int(weapon_level_s.value),
			"hp": int(hp_s.value), "artifacts": artifacts, "deck": setup.deck.duplicate(true), "seed": int(seed_s.value)}


## Another class: its weapon and starting dominoes (the enemy and artifacts stay).
func change_class(id: String) -> void:
	var s := current()
	s["class"] = id
	s.weapon = Characters.hero(id).weapon
	s.weapon_level = 1
	s.deck = starter_deck(id)
	show_setup(s)


func reset() -> void:
	change_class(_picked(class_o))


func search(text: String) -> void:
	found.clear()
	var names := []
	for row in Dominoes.TY:
		if text.strip_edges() == "" or str(row.n).containsn(text.strip_edges()):
			names.append(str(row.n))
	names.sort()
	for n in names:
		found.add_item(n)


func add_domino(title: String) -> void:
	if Dominoes.index_of(title) < 0:
		return
	for row in setup.deck:
		if row[0] == title and row[1] == 1:
			row[2] += 1
			_build_deck()
			return
	setup.deck.append([title, 1, 1])
	_build_deck()


func remove_domino(i: int) -> void:
	setup.deck.remove_at(i)
	_build_deck()


func _build_deck() -> void:
	for c in deck_box.get_children():
		deck_box.remove_child(c)
		c.queue_free()
	var game = load("res://scripts/game.gd").new()
	for i in setup.deck.size():
		var row: Array = setup.deck[i]
		var d = game.make_domino(Dominoes.index_of(row[0]))
		var line := HBoxContainer.new()
		var name_l := Label.new()
		name_l.text = row[0]
		name_l.clip_text = true
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_l)
		row[1] = clampi(row[1], d.data.lowest_level(), d.max_level())
		var level := _spin(SpinBox.new(), d.data.lowest_level(), d.max_level())
		level.prefix = "Lv"
		level.value = row[1]
		level.value_changed.connect(func(v):
			row[1] = int(v)
			_count_dominoes())
		line.add_child(level)
		var copies := _spin(SpinBox.new(), 1, 30)
		copies.prefix = "x"
		copies.value = row[2]
		copies.value_changed.connect(func(v):
			row[2] = int(v)
			_count_dominoes())
		line.add_child(copies)
		_button(line, "X", func(): remove_domino(i))
		deck_box.add_child(line)
	_count_dominoes()


func _count_dominoes() -> void:
	var n := 0
	for row in setup.deck:
		n += row[2]
	deck_count.text = "In your stack: %d (plus what the weapon adds)" % n


func _count_artifacts() -> void:
	var n := 0
	for id in relic_boxes:
		var on: bool = relic_boxes[id].button_pressed
		relic_boxes[id].text = "%s %s" % ["[x]" if on else "[  ]", relic_boxes[id].get_meta("title")]
		if on:
			n += 1
	relic_count.text = "Equipped: %d of 8" % n


func start() -> void:
	var s := current()
	if s.deck.is_empty() and s.weapon == "":
		status.text = "Add a domino or pick a weapon first."
		return
	if s.artifacts.size() > 8:
		status.text = "You can equip at most 8 artifacts."
		return
	save_setup(s)
	start_requested.emit(s)


func _heading(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"DisplayHeading"
	l.add_theme_font_size_override("font_size", 18)
	parent.add_child(l)


func _row(parent: Control, text: String, control: Control) -> Control:
	var line := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 110
	line.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(control)
	if control is OptionButton:
		control.clip_text = true
		control.fit_to_longest_item = false
	parent.add_child(line)
	return line


func _spin(spin: SpinBox, low: int, high: int) -> SpinBox:
	spin.min_value = low
	spin.max_value = high
	spin.rounded = true
	return spin


func _scroll(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	ScrollPager.attach(scroll)         # page up / down buttons and scroll bar, as Settings says
	return scroll


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _picked(o: OptionButton) -> String:
	return str(o.get_item_metadata(maxi(0, o.selected)))


func _pick(o: OptionButton, value: String) -> void:
	for i in o.item_count:
		if o.get_item_metadata(i) == value:
			o.select(i)
			return
	o.select(0)
