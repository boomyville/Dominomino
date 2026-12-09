extends PanelContainer
## The library: every domino, artifact and weapon in the game on three tabs, with what it does and how it has gone for you
## (scripts/library.gd): how often it was offered in rewards and in shops, how often you skipped it, and for dominoes how often you
## played it and how long it waited in your hand first.
## Above the list: a Sort (dominoes: name, type, energy cost, highest pip, lowest pip; the others: name, rarity) with an
## ascending / descending button, filters for type and rarity, and a search box. The search looks at the name, the type
## (attack / skill), the rarity and "ephemeral", every word must match: "attack" shows the attack dominoes, "root" every
## domino with root in its name, "rare attack" the rare attacks.

signal closed

const FlatScene = preload("res://scenes/flat_domino.tscn")
const InfoScene = preload("res://scenes/domino_info.tscn")
const DominoArt = preload("res://scripts/domino_art.gd")
const Icons = preload("res://scripts/icons.gd")
const Library = preload("res://scripts/library.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const DominoCreator = preload("res://scripts/domino_creator.gd")

const DOMINO_SORTS := ["Name", "Type", "Energy cost", "Highest pip", "Lowest pip"]
const OTHER_SORTS := ["Name", "Rarity"]
const RARITIES := ["All rarities", "Common", "Uncommon", "Rare", "Legendary"]

var tab_buttons := {}
var list: VBoxContainer
var close_b: Button
var sort_b: OptionButton
var dir_b: Button
var type_b: OptionButton
var rarity_b: OptionButton
var search_e: LineEdit
var count_l: Label
var panel = null              # the info panel (domino_info.gd) of the highlighted entry
var stats_l: Label
var edit_b: Button            # dominoes: opens the domino editor on the highlighted one
var _selected := ""           # the name of the highlighted domino
var kind := "domino"
var descending := false
var _game = null
var _rows: Array = []        # [{node, name, type, rarity, text, cost, high, low}]


func _ready() -> void:
	visible = false
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "LIBRARY"
	title.theme_type_variation = &"HeadingText"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	count_l = Label.new()
	count_l.theme_type_variation = &"CounterText"
	head.add_child(count_l)
	close_b = Button.new()
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(90, 30)
	close_b.pressed.connect(close)
	head.add_child(close_b)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	var group := ButtonGroup.new()
	for k in [["domino", "Dominoes"], ["artifact", "Artifacts"], ["weapon", "Weapons"]]:
		var b := Button.new()
		b.text = k[1]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(130, 30)
		b.pressed.connect(show_tab.bind(k[0]))
		tabs.add_child(b)
		tab_buttons[k[0]] = b
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	box.add_child(tools)
	tools.add_child(_label("Sort"))
	sort_b = OptionButton.new()
	sort_b.item_selected.connect(func(_i): _apply())
	tools.add_child(sort_b)
	dir_b = Button.new()
	dir_b.text = "Ascending"
	dir_b.custom_minimum_size = Vector2(96, 0)
	dir_b.pressed.connect(func():
		descending = not descending
		dir_b.text = "Descending" if descending else "Ascending"
		_apply())
	tools.add_child(dir_b)
	tools.add_child(_label("Type"))
	type_b = OptionButton.new()
	for t in ["All types", "Attack", "Skill"]:
		type_b.add_item(t)
	type_b.item_selected.connect(func(_i): _apply())
	tools.add_child(type_b)
	rarity_b = OptionButton.new()
	for r in RARITIES:
		rarity_b.add_item(r)
	rarity_b.item_selected.connect(func(_i): _apply())
	tools.add_child(rarity_b)
	search_e = LineEdit.new()
	search_e.placeholder_text = "Search: name, attack, skill, rare ..."
	search_e.clear_button_enabled = true
	search_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_e.text_changed.connect(func(_t): _apply())
	tools.add_child(search_e)
	# the entries by name on the left, the info panel of the highlighted one (and how it has gone for you) on the right
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	box.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(420, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var side := ScrollContainer.new()
	side.custom_minimum_size = Vector2(230, 0)
	side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(side)
	var side_box := VBoxContainer.new()
	side_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_box.add_theme_constant_override("separation", 8)
	side.add_child(side_box)
	panel = InfoScene.instantiate()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_box.add_child(panel)
	stats_l = Label.new()
	stats_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_box.add_child(stats_l)
	edit_b = Button.new()
	edit_b.text = "Edit this domino (dev)"
	edit_b.custom_minimum_size = Vector2(0, 32)
	edit_b.visible = false
	edit_b.pressed.connect(_edit_pressed)
	side_box.add_child(edit_b)


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func open(game) -> void:
	_game = game
	show_tab("domino")
	visible = true


func close() -> void:
	visible = false
	closed.emit()


## Show one tab. The sort, filters and search start again.
func show_tab(which: String) -> void:
	kind = which
	tab_buttons[which].set_pressed_no_signal(true)
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	_rows.clear()
	sort_b.clear()
	for s in (DOMINO_SORTS if which == "domino" else OTHER_SORTS):
		sort_b.add_item(s)
	type_b.visible = which == "domino"
	type_b.select(0)
	rarity_b.select(0)
	search_e.text = ""
	descending = false
	dir_b.text = "Ascending"
	match which:
		"domino":
			for base in _game.data:
				if ["c", "u", "r", "l"].has(base.rarity):
					var d = _game.make_domino(base.id)
					var span: Vector2i = d.total_span()
					_add_row(d, "domino", base.title, {
						"name": base.title, "type": d.type(), "rarity": base.rarity_name(),
						"text": "ephemeral" if base.ephemeral else "",
						"cost": (span.x + span.y) / 2.0,
						"high": maxi(d.specs[0].hi, d.specs[1].hi), "low": mini(d.specs[0].lo, d.specs[1].lo)})
		"artifact":
			for r in Relics.build():
				_add_row(r, "artifact", r.id, {"name": r.title, "type": "artifact", "rarity": r.rarity_name(), "text": r.plain_text()})
		"weapon":
			for r in Relics.build_weapons():
				_add_row(r, "weapon", r.id, {"name": r.title, "type": "weapon", "rarity": r.rarity_name(), "text": r.plain_text()})
	_apply()


func entries() -> int:
	return _rows.size()


## How many entries the current filters and search leave.
func shown() -> int:
	var n := 0
	for r in _rows:
		if r.node.visible:
			n += 1
	return n


## The names of the entries shown, in the order shown.
func shown_names() -> Array:
	var order := []
	for c in list.get_children():
		for r in _rows:
			if r.node == c and c.visible:
				order.append(r.name)
	return order


func _add_row(item, which: String, id: String, info: Dictionary) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if which == "domino":
		var flat = FlatScene.instantiate()
		row.add_child(flat)
		flat.set_domino(item.a, item.b, 0.0, false, DominoArt.sides(item))
		l.text = item.display_name()
	else:
		var icon := TextureRect.new()
		icon.texture = Icons.relic_texture(item)
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		l.text = item.display_name()
	row.add_child(l)
	list.add_child(b)
	b.pressed.connect(_highlight.bind(info))
	if not DisplayServer.is_touchscreen_available():
		b.mouse_entered.connect(_highlight.bind(info))
	b.focus_entered.connect(_highlight.bind(info))
	info["node"] = b
	info["item"] = item
	info["which"] = which
	info["id"] = id
	_rows.append(info)


## Show the info panel and the numbers of an entry (a row of _rows).
func _highlight(r: Dictionary) -> void:
	for x in _rows:
		x.node.self_modulate = Color(1.25, 1.25, 1.4) if x == r else Color.WHITE
	panel.visible = true
	panel.show_item(_game, r.item)
	stats_l.text = stats_text(r.which, r.id)
	_selected = r.name if r.which == "domino" else ""
	edit_b.visible = _selected != ""


## The Edit button: the domino editor opens on the highlighted domino (the library stays open under it).
func _edit_pressed() -> void:
	if _selected != "":
		DominoCreator.of(get_tree()).open(_game, _selected)


## Filter, search and sort the rows (they are built once per tab; this shows and orders them).
func _apply() -> void:
	var words := search_e.text.to_lower().strip_edges().split(" ", false)
	var type_f: String = ["", "attack", "skill"][type_b.selected] if kind == "domino" else ""
	var rarity_f: String = "" if rarity_b.selected == 0 else RARITIES[rarity_b.selected].to_lower()
	var keep := []
	for r in _rows:
		var ok := true
		if type_f != "" and r.type != type_f:
			ok = false
		if rarity_f != "" and not r.rarity.to_lower().begins_with(rarity_f):
			ok = false
		var hay: String = ("%s %s %s %s" % [r.name, r.type, r.rarity, r.text]).to_lower()
		for w in words:
			if not hay.contains(w):
				ok = false
		r.node.visible = ok
		if ok:
			keep.append(r)
	var by: String = sort_b.get_item_text(sort_b.selected) if sort_b.item_count > 0 else "Name"
	keep.sort_custom(func(x, y): return _before(x, y, by))
	if descending:
		keep.reverse()
	for i in keep.size():
		list.move_child(keep[i].node, i)
	count_l.text = "%d shown" % keep.size()
	if keep.is_empty():
		panel.visible = false
		stats_l.text = ""
		_selected = ""
		edit_b.visible = false
	else:
		_highlight(keep[0])


## The order of two rows for one sort (ties go by name).
func _before(x: Dictionary, y: Dictionary, by: String) -> bool:
	var a = x.name
	var b = y.name
	match by:
		"Type":
			a = x.type
			b = y.type
		"Rarity":
			a = _rank(x.rarity)
			b = _rank(y.rarity)
		"Energy cost":
			a = x.cost
			b = y.cost
		"Highest pip":
			a = x.high
			b = y.high
		"Lowest pip":
			a = x.low
			b = y.low
	if a == b:
		return x.name < y.name
	return a < b


func _rank(rarity_name: String) -> int:
	return ["Common", "Uncommon", "Rare", "Legendary"].find(rarity_name.split(" ")[0])


## The numbers shown beside an item.
static func stats_text(which: String, id: String) -> String:
	var s := Library.get_stats(which, id)
	var lines := []
	lines.append("Offered in rewards: %d    skipped: %s" % [s.offered_reward, _rate(s.skipped_reward, s.offered_reward)])
	lines.append("Offered in shops: %d    skipped when you could afford it: %s" % [s.offered_shop, _rate(s.skipped_shop, s.offered_shop)])
	if which == "domino":
		lines.append("Played: %d times" % s.used)
		if s.used > 0:
			lines.append("Waited %.1f turns in your hand before it was played" % Library.average_wait(which, id))
		else:
			lines.append("Not played yet")
	return "\n".join(lines)


static func _rate(part: int, whole: int) -> String:
	return "%d (%d%%)" % [part, roundi(100.0 * part / whole)] if whole > 0 else "0"
