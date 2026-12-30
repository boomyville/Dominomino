extends PanelContainer
## The library: every domino, artifact and weapon in the game on three tabs, with what it does and how it has gone for you
## (scripts/library.gd): how often it was offered in rewards and in shops, how often you skipped it, and for dominoes how often you
## played it and how long it waited in your hand first.
## Above the list: a Sort (dominoes: name, type, energy cost, highest pip, lowest pip; the others: name, rarity) with an
## ascending / descending button, filters for type, rarity and category, and a search box. A word that is a category (such
## as "fire" or "contact") shows the dominoes with that category. Other words look at the name, the type
## (attack / skill), the rarity and "ephemeral", every word must match: "attack" shows the attack dominoes, "root" every
## domino with root in its name, "rare attack" the rare attacks.
## Effects: a second filter keeps the dominoes that do something ("Fury", "Enhance", "Draw", see effect_tags.gd), at the
## level they are shown at.
## Columns mode (the Columns button, dominoes only): the category and effect filters are swapped for a menu of columns. No
## domino is hidden by them; each picked category or effect is a column of tick boxes, so you can see which dominoes have it
## and which might be missing it. A click on a column heading puts the ticked ones first. A click on a tick box asks whether to
## change the domino: a category is written into dominoes.json (category_edit.gd); an effect opens the domino editor.
## Levels: a click on the picture of the domino card cycles that domino through its levels (1, 2, 3, 4, then 0, then 1 again;
## a kind with fewer levels skips the missing ones). The Reset level button above Edit puts it back, and the Level buttons at the
## top set every domino at once (a domino that stops at level 2 shows level 2 when 4 is picked). All of it starts again when the
## library is opened.

signal closed

const BigWindow = preload("res://scripts/big_window.gd")
const FlatScene = preload("res://scenes/flat_domino.tscn")
const ScrollPager = preload("res://scripts/scroll_pager.gd")
const InfoScene = preload("res://scenes/domino_info.tscn")
const DominoArt = preload("res://scripts/domino_art.gd")
const Icons = preload("res://scripts/icons.gd")
const Library = preload("res://scripts/library.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const DominoCreator = preload("res://scripts/domino_creator.gd")
const EffectTags = preload("res://scripts/effect_tags.gd")
const Cells = preload("res://scripts/library_cells.gd")
const Characters = preload("res://scripts/characters.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const LibraryStats = preload("res://scripts/library_stats.gd")
const CategoryEdit = preload("res://scripts/category_edit.gd")
const LibraryEnemies = preload("res://scripts/library_enemies.gd")

const DOMINO_SORTS := ["Name", "Type", "Energy cost", "Highest pip", "Lowest pip"]
const OTHER_SORTS := ["Name", "Rarity"]
const CARD := 220           # the narrowest a card of the list is
const COLUMN := 84          # width of a tick box column
const LEAD := 250           # columns mode: the room for the picture and the name, left of the columns
const WIDTH := BigWindow.SIZE.x
## The columns shown the first time ("c:" a category, "e:" an effect), a category next to the effect that goes with it.
const DEFAULT_COLUMNS := ["c:melee", "c:magic", "c:buff", "e:fury", "c:debuff", "e:damage", "e:shield", "e:draw", "e:discard",
		"e:thorns", "t:ephemeral", "t:condition"]
## The headings of the domino list when a class is picked, in order.
const GROUPS := ["Starter", "Sword", "Spear", "Axe", "Bow", "Common", "Uncommon", "Rare", "Legendary", "Token"]
## Each group is split: only this class, shared with another class, and (with "Show locked") not for this class.
const SPLIT := ["exclusive", "non-exclusive", "locked"]
const EXCLUSIVE_COLOR := Color(0.55, 1.0, 0.65)     # the name of what only the picked class can have
## Columns that are neither a category nor an effect.
const TRAITS := {"ephemeral": "Ephemeral", "condition": "Condition"}
const RARITIES := ["All rarities", "Common", "Uncommon", "Rare", "Legendary", "Weapon", "Token"]
## The rarities of the dominoes listed: the player's own, the ones weapons add and tokens.
const LISTED := ["c", "u", "r", "l", "w", "x"]

var tab_buttons := {}
var list: HFlowContainer       # cards side by side (one per line in the Tags tab)
var close_b: Button
var sort_b: OptionButton
var dir_b: Button
var type_b: OptionButton
var rarity_b: OptionButton
var category_b: OptionButton
var effect_b: OptionButton
var columns_b: Button         # the Tags tab button
var picker_b: MenuButton      # columns mode: which columns
var header: Control           # columns mode: the column headings
var header_row: HBoxContainer
var hbar: HScrollBar          # columns mode: scrolls the columns sideways
var columns: Array = DEFAULT_COLUMNS.duplicate()
var dialog: ConfirmationDialog
var _ask := {}                # the change the dialog is asking about
var file := DominoSchema.CATALOGUE_FILE   # (tests write to a copy)
var column_sort := ""         # the column whose ticked dominoes come first ("" = the Sort box)
var search_e: LineEdit
var count_l: Label
var panel = null              # the info panel (domino_info.gd) of the highlighted entry
var stats_l: Label
var edit_b: Button            # dominoes: opens the domino editor on the highlighted one
var reset_b: Button           # dominoes: puts the highlighted one back on the level of the top buttons
var level_box: HBoxContainer  # dominoes: the Level buttons at the top
var level_buttons: Array = [] # one per level 0 .. 4
var global_level := 1         # the level every domino shows unless it was clicked to another one
var _levels := {}             # domino name -> the level a click picked for it
var _current = null           # the row (of _rows) that is highlighted
var _pinned = null            # the row a click selected: hovering others does not change the card until it is let go
var _press = null             # where a press that may let the selection go began
var _side: Control            # the card and what is under it (a click there keeps the selection)
var _scroll: ScrollContainer  # the list
var _selected := ""           # the name of the highlighted domino
var kind := "domino"
var descending := false
var _game = null
var _rows: Array = []        # [{node, name, type, rarity, text, cost, high, low}]
var class_o: OptionButton      # whose things: "All classes" or one class
var class_ids: Array = [""]
var other_c: CheckButton       # with a class: also show (greyed out) what it cannot have
var class_id := ""             # "" = all classes
var filters_b: Button
var filter_row: HBoxContainer
var sort_row: HBoxContainer
var body: HBoxContainer        # the list and the side panel (the card tabs)
var stats_view: LibraryStats   # the Stats tab
var enemy_view: LibraryEnemies # the Enemies tab
var _tags := false             # the Tags tab: tick box columns
var _headings := {}           # section name -> its Label in the list


func _ready() -> void:
	visible = false
	custom_minimum_size = BigWindow.SIZE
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
	level_box = HBoxContainer.new()
	level_box.add_theme_constant_override("separation", 4)
	level_box.add_child(_label("Lv"))
	var level_group := ButtonGroup.new()
	for lv in 5:
		var lb := Button.new()
		lb.text = str(lv)
		lb.toggle_mode = true
		lb.button_group = level_group
		lb.custom_minimum_size = Vector2(32, 30)
		lb.tooltip_text = "Show every domino at level %d (as far as it goes)" % lv
		lb.pressed.connect(_set_global_level.bind(lv))
		level_box.add_child(lb)
		level_buttons.append(lb)
	level_buttons[1].set_pressed_no_signal(true)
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
	for k in [["domino", "Dominoes"], ["artifact", "Artifacts"], ["weapon", "Weapons"], ["enemy", "Enemies"], ["stats", "Stats"]]:
		var b := Button.new()
		b.text = k[1]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(110, 30)
		b.pressed.connect(_tab_pressed.bind(k[0]))
		tabs.add_child(b)
		tab_buttons[k[0]] = b
	columns_b = Button.new()
	columns_b.text = "Tags"
	columns_b.toggle_mode = true
	columns_b.button_group = group
	columns_b.custom_minimum_size = Vector2(110, 30)
	columns_b.tooltip_text = "Categories and effects of every domino as tick boxes (for developing)"
	columns_b.pressed.connect(_tags_pressed)
	tabs.add_child(columns_b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	class_o = OptionButton.new()
	class_o.custom_minimum_size = Vector2(150, 30)
	class_o.add_item("All classes")
	var ids := Characters.LIST.keys()
	ids.sort_custom(func(x, y): return Characters.hero(x).title < Characters.hero(y).title)
	for id in ids:
		class_ids.append(id)
		class_o.add_item(Characters.hero(id).title)
	class_o.item_selected.connect(func(i): show_class(class_ids[i]))
	tabs.add_child(class_o)
	sort_row = HBoxContainer.new()
	sort_row.add_theme_constant_override("separation", 6)
	box.add_child(sort_row)
	var sorting := sort_row
	filter_row = HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	filter_row.visible = false
	box.add_child(filter_row)
	var tools := filter_row
	search_e = LineEdit.new()
	search_e.placeholder_text = "Search: name, type, rarity, category ..."
	search_e.clear_button_enabled = true
	search_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_e.text_changed.connect(func(_t): _apply())
	sorting.add_child(search_e)
	sorting.add_child(_label("Sort"))
	sort_b = OptionButton.new()
	sort_b.item_selected.connect(func(_i): _apply())
	sorting.add_child(sort_b)
	dir_b = Button.new()
	dir_b.text = "Ascending"
	dir_b.custom_minimum_size = Vector2(110, 0)
	dir_b.pressed.connect(func():
		descending = not descending
		dir_b.text = "Descending" if descending else "Ascending"
		_apply())
	sorting.add_child(dir_b)
	filters_b = Button.new()
	filters_b.text = "Filters"
	filters_b.toggle_mode = true
	filters_b.custom_minimum_size = Vector2(100, 0)
	filters_b.toggled.connect(func(on): filter_row.visible = on)
	sorting.add_child(filters_b)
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
	category_b = OptionButton.new()
	category_b.add_item("All categories")
	for c in DominoSchema.CATEGORIES:
		var label: String = c.left(1).to_upper() + c.substr(1)
		if DominoSchema.SUB_CATEGORIES.values().any(func(subs): return subs.has(c)):
			label = "- " + label
		category_b.add_item(label)
	category_b.item_selected.connect(func(_i): _apply())
	tools.add_child(category_b)
	effect_b = OptionButton.new()
	effect_b.add_item("All effects")
	for t in EffectTags.TAGS:
		effect_b.add_item(t[1])
	effect_b.item_selected.connect(func(_i): _apply())
	tools.add_child(effect_b)
	picker_b = MenuButton.new()
	picker_b.text = "Pick columns"
	picker_b.flat = false
	_build_picker()
	sorting.add_child(picker_b)
	other_c = CheckButton.new()
	other_c.text = "Show locked"
	other_c.tooltip_text = "Also show, greyed out, what the class cannot have"
	other_c.toggled.connect(func(_on): _apply())
	tools.add_child(other_c)
	# the entries by name on the left, the info panel of the highlighted one (and how it has gone for you) on the right
	body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	box.add_child(body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	body.add_child(left)
	header = Control.new()
	header.custom_minimum_size = Vector2(0, 44)
	left.add_child(header)
	var head_clip := Control.new()
	head_clip.clip_contents = true
	head_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head_clip.offset_left = LEAD
	header.add_child(head_clip)
	header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 0)
	head_clip.add_child(header_row)
	head_clip.resized.connect(_size_columns)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(420, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	ScrollPager.attach(scroll)
	_scroll = scroll
	hbar = HScrollBar.new()
	hbar.custom_minimum_size = Vector2(0, 14)
	hbar.value_changed.connect(func(_v): _scroll_columns())
	left.add_child(hbar)
	header.visible = false
	hbar.visible = false
	list = HFlowContainer.new()
	list.add_theme_constant_override("h_separation", 4)
	list.add_theme_constant_override("v_separation", 4)
	list.resized.connect(_size_cards)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var side := ScrollContainer.new()
	side.custom_minimum_size = Vector2(230, 0)
	side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(side)
	ScrollPager.attach(side)
	_side = side
	var side_box := VBoxContainer.new()
	side_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_box.add_theme_constant_override("separation", 8)
	side.add_child(side_box)
	panel = InfoScene.instantiate()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_box.add_child(panel)
	# a click on the picture of the domino card cycles its level
	panel.flat.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.flat.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.flat.tooltip_text = "Click to change the level"
	panel.flat.gui_input.connect(_picture_input)
	side_box.add_child(level_box)
	stats_l = Label.new()
	stats_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_box.add_child(stats_l)
	reset_b = Button.new()
	reset_b.text = "Reset level"
	reset_b.custom_minimum_size = Vector2(0, 32)
	reset_b.visible = false
	reset_b.pressed.connect(_reset_pressed)
	side_box.add_child(reset_b)
	edit_b = Button.new()
	edit_b.text = "Edit this domino (dev)"
	edit_b.custom_minimum_size = Vector2(0, 32)
	edit_b.visible = false
	edit_b.pressed.connect(_edit_pressed)
	side_box.add_child(edit_b)
	stats_view = LibraryStats.new()
	stats_view.visible = false
	box.add_child(stats_view)
	enemy_view = LibraryEnemies.new()
	enemy_view.visible = false
	box.add_child(enemy_view)
	dialog = ConfirmationDialog.new()
	dialog.title = "Edit domino?"
	dialog.dialog_autowrap = true
	dialog.min_size = Vector2i(380, 150)
	dialog.confirmed.connect(_confirmed)
	add_child(dialog)


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func open(game) -> void:
	_game = game
	_levels.clear()
	global_level = 1
	level_buttons[1].set_pressed_no_signal(true)
	_tags = false
	filters_b.set_pressed_no_signal(false)
	filter_row.visible = false
	other_c.set_pressed_no_signal(false)
	class_id = ""
	class_o.select(0)
	show_tab("domino")
	visible = true


func close() -> void:
	visible = false
	closed.emit()


## Show one tab. The sort, filters and search start again.
func show_tab(which: String) -> void:
	kind = which
	_press_tab()
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	_rows.clear()
	_pinned = null
	_press = null
	sort_b.clear()
	_headings.clear()
	var dominoes: bool = which == "domino"
	for s in (DOMINO_SORTS if dominoes else OTHER_SORTS):
		sort_b.add_item(s)
	type_b.visible = dominoes
	rarity_b.set_item_disabled(RARITIES.find("Weapon"), not dominoes)
	rarity_b.set_item_disabled(RARITIES.find("Token"), not dominoes)
	var cards: bool = which != "stats" and which != "enemy"
	body.visible = cards
	stats_view.visible = which == "stats"
	enemy_view.visible = which == "enemy"
	sort_row.visible = cards
	filter_row.visible = cards and filters_b.button_pressed
	class_o.visible = which != "enemy"
	count_l.visible = which != "enemy"
	level_box.visible = dominoes
	category_b.select(0)
	effect_b.select(0)
	column_sort = ""
	_current = null
	type_b.select(0)
	rarity_b.select(0)
	search_e.text = ""
	descending = false
	dir_b.text = "Ascending"
	match which:
		"domino":
			if class_id == "":
				for base in _game.data:
					if LISTED.has(base.rarity) and not (base.rarity == "w" and base.retired):
						_add_domino(base)
			else:
				_add_class_rows()
		"artifact":
			for r in Relics.build():
				_add_relic(r, "artifact")
		"weapon":
			for r in Relics.build_weapons():
				_add_relic(r, "weapon")
		"stats":
			stats_view.show_stats(_game, class_id)
		"enemy":
			enemy_view.open(_game)
	_layout_columns()
	_apply()


## The things of one class ("" = all of them), on the tab that is open.
func show_class(id: String) -> void:
	class_id = id
	class_o.select(class_ids.find(id))
	show_tab(kind)


func _tab_pressed(which: String) -> void:
	_tags = false
	show_tab(which)


func _tags_pressed() -> void:
	show_tab("domino")
	set_columns_mode(true)


func _press_tab() -> void:
	var tags: bool = _tags and kind == "domino"
	for k in tab_buttons:          # (set_pressed_no_signal does not let go of the others in a button group)
		tab_buttons[k].set_pressed_no_signal(k == kind and not tags)
	columns_b.set_pressed_no_signal(tags)


func _add_relic(r, which: String) -> void:
	var info := _add_row(r, which, r.id, {"name": r.title, "type": which, "rarity": r.rarity_name(), "text": r.plain_text()})
	_set_open(info, class_id == "" or r.usable_by(class_id), _exclusive(func(id): return r.usable_by(id)))


## Can this class start with, be given or make this domino?
func _domino_open(base, id: String) -> bool:
	var hero = Characters.hero(id)
	var deck: Array = hero.deck_names()
	if base.rarity == "w" or base.rarity == "x":
		return Dominoes.can_offer(base.categories, hero.categories, "battle")
	if base.categories.has("starter") or deck.has(base.title):
		return deck.has(base.title) if not deck.is_empty() else Dominoes.can_offer(base.categories, hero.categories, "battle")
	return Dominoes.can_offer(base.categories, hero.categories, "event" if base.categories.has("event") else "reward")


## Only the picked class can have it.
func _exclusive(can: Callable) -> bool:
	return class_id != "" and can.call(class_id) and not Characters.LIST.keys().any(func(id): return id != class_id and can.call(id))


func _set_open(info: Dictionary, open: bool, exclusive: bool) -> void:
	info["open"] = open
	info["exclusive"] = exclusive
	if exclusive:
		info.label.add_theme_color_override("font_color", EXCLUSIVE_COLOR)
	info.node.modulate = Color.WHITE if open else Color(1, 1, 1, 0.4)


## Every domino the class can start with or be offered, under its section, and (marked not open) all the others.
## Weapon dominoes are under their weapon type. Tokens (made by other dominoes) are last. Junk is left out: enemies make it.
func _add_class_rows() -> void:
	var hero = Characters.hero(class_id)
	var deck: Array = hero.deck_names()
	for group in GROUPS:
		for split in SPLIT:
			var section := "%s (%s)" % [group, split]
			var h := Label.new()
			h.text = section.to_upper()
			h.theme_type_variation = &"HeadingText"
			list.add_child(h)
			_headings[section] = h
	for base in _game.data:
		if not LISTED.has(base.rarity) or base.retired:
			continue
		var group: String = {"c": "Common", "u": "Uncommon", "r": "Rare", "l": "Legendary", "x": "Token"}.get(base.rarity, "")
		if base.rarity == "w":          # under the weapon type its categories name
			for c in DominoSchema.GEAR_CATEGORIES:
				if base.categories.has(c):
					group = c.capitalize()
		elif base.rarity != "x" and (base.categories.has("starter") or deck.has(base.title)):
			group = "Starter"
		var open := _domino_open(base, class_id)
		var exclusive := _exclusive(func(id): return _domino_open(base, id))
		var info := _add_domino(base)
		info["section"] = "%s (%s)" % [group, "locked" if not open else ("exclusive" if exclusive else "non-exclusive")]
		_set_open(info, open, exclusive)


func _add_domino(base) -> Dictionary:
	var uid_was: int = _game.uid          # a picture for the list must not use up an id of the run
	var d = _game.make_domino(base.id)
	_game.uid = uid_was
	var span: Vector2i = d.total_span()
	return _add_row(d, "domino", base.title, {
		"name": base.title, "type": d.type(), "rarity": base.rarity_name(),
		"text": "ephemeral" if base.ephemeral else "", "categories": base.categories,
		"cost": (span.x + span.y) / 2.0,
		"high": maxi(d.specs[0].hi, d.specs[1].hi), "low": mini(d.specs[0].lo, d.specs[1].lo)})


func columns_mode() -> bool:
	return kind == "domino" and _tags


## Columns mode (the Tags tab) on or off. The category and effect filters are cleared: in columns mode nothing is hidden by them.
func set_columns_mode(on: bool) -> void:
	_tags = on
	_press_tab()
	category_b.select(0)
	effect_b.select(0)
	column_sort = ""
	_layout_columns()
	_apply()


## Which columns are shown ("c:aggressive", "e:draw"), in this order.
func set_columns(keys: Array) -> void:
	columns = keys.duplicate()
	if not columns.has(column_sort):
		column_sort = ""
	_sync_picker()
	_layout_columns()
	_apply()


static func column_title(key: String) -> String:
	var id := key.substr(2)
	if key.begins_with("t:"):
		return TRAITS[id]
	if key.begins_with("e:"):
		return EffectTags.label(id)
	return id.left(1).to_upper() + id.substr(1)


## Does the domino of a row, at the level shown, belong under this column?
func has_column(r: Dictionary, key: String) -> bool:
	if key == "t:ephemeral":
		return r.item.data.ephemeral
	if key == "t:condition":
		return r.item.data.condition != null
	if key.begins_with("e:"):
		return r.tags.has(key.substr(2))
	return r.categories.has(key.substr(2))


func _build_picker() -> void:
	var menu := picker_b.get_popup()
	menu.hide_on_checkable_item_selection = false
	menu.max_size = Vector2i(320, 420)
	menu.add_item("Show every column")
	menu.set_item_metadata(menu.item_count - 1, "all")
	menu.add_item("Clear columns")
	menu.set_item_metadata(menu.item_count - 1, "none")
	for group in [["Categories", "c:", DominoSchema.CATEGORIES], ["Effects", "e:", EffectTags.ids()],
			["Traits", "t:", TRAITS.keys()]]:
		menu.add_separator(group[0])
		for id in group[2]:
			var key: String = group[1] + id
			menu.add_check_item(column_title(key))
			menu.set_item_metadata(menu.item_count - 1, key)
	menu.index_pressed.connect(_picked)
	_sync_picker()


func _sync_picker() -> void:
	var menu := picker_b.get_popup()
	for i in menu.item_count:
		if menu.is_item_checkable(i):
			menu.set_item_checked(i, columns.has(menu.get_item_metadata(i)))


func _picked(index: int) -> void:
	var menu := picker_b.get_popup()
	var key: String = menu.get_item_metadata(index)
	var next := columns.duplicate()
	if key == "all":
		next = []
		for i in menu.item_count:
			if menu.is_item_checkable(i):
				next.append(menu.get_item_metadata(i))
	elif key == "none":
		next = []
	elif next.has(key):
		next.erase(key)
	else:
		next.append(key)
	set_columns(next)


## Headings, tick boxes and window width for the mode and the columns picked.
func _layout_columns() -> void:
	var on := columns_mode()
	category_b.visible = kind == "domino" and not on
	effect_b.visible = category_b.visible
	picker_b.visible = on
	header.visible = on
	hbar.visible = on
	custom_minimum_size.x = maxf(WIDTH, minf(get_viewport_rect().size.x - 24, 1280)) if on else float(WIDTH)
	for c in header_row.get_children():
		header_row.remove_child(c)
		c.queue_free()
	if on:
		for key in columns:
			var h := Button.new()
			h.text = column_title(key).replace(" ", "\n")
			h.tooltip_text = "%s: %s. Click to put the ticked ones first" % [{"c:": "Category", "e:": "Effect", "t:": "Trait"}[key.left(2)], column_title(key)]
			h.clip_text = true
			h.toggle_mode = true
			h.set_pressed_no_signal(key == column_sort)
			h.custom_minimum_size = Vector2(COLUMN, 44)
			h.add_theme_font_size_override("font_size", 11)
			# categories and effects in two colours: the same word can be both
			h.add_theme_color_override("font_color", {"c:": Color(1.0, 0.85, 0.5), "e:": Color(0.6, 0.85, 1.0), "t:": Color(0.65, 1.0, 0.65)}[key.left(2)])
			h.pressed.connect(sort_by_column.bind(key))
			header_row.add_child(h)
	for r in _rows:
		if r.which != "domino":
			continue
		r.cells.visible = on
		r.label.clip_text = true
		r.label.custom_minimum_size.x = 130 if on else 0
		_tick(r)
	_size_cards()
	_size_columns()


## As many cards side by side as fit (one in the Tags tab); a heading takes a whole line.
func _size_cards() -> void:
	var wide := list.size.x
	if wide <= 0:
		return
	var across := 1 if columns_mode() else maxi(1, int((wide + 4) / (CARD + 4)))
	var card := floorf((wide - 4 * (across - 1)) / across)
	for c in list.get_children():
		c.custom_minimum_size.x = wide if c is Label else card


## A tick box was clicked: ask before anything changes.
func ask_edit(r: Dictionary, key: String) -> void:
	_select(r)
	var title := column_title(key)
	var has := has_column(r, key)
	if key.begins_with("t:"):
		_ask = {"row": r}
		dialog.dialog_text = "%s %s: %s.\n\nOpen %s in the domino editor?" % [r.name, "has" if has else "does not have", title, r.name]
		dialog.ok_button_text = "Edit domino"
	elif key.begins_with("e:"):
		_ask = {"row": r}
		dialog.dialog_text = "%s %s the %s effect. Effects come from what the domino does.\n\nOpen %s in the domino editor?" \
				% [r.name, "has" if has else "does not have", title, r.name]
		dialog.ok_button_text = "Edit domino"
	else:
		_ask = {"row": r, "category": key.substr(2), "on": not has}
		dialog.dialog_text = "%s the category \"%s\" %s %s?\n\nThis changes data/dominoes.json." \
				% ["Remove" if has else "Add", title, "from" if has else "to", r.name]
		if key.substr(2) in ["contact", "non-contact"]:
			dialog.dialog_text += " An attack is always one of contact or non-contact."
		elif not DominoSchema.TRAIT_CATEGORIES.has(key.substr(2)):
			dialog.dialog_text += " This category changes where the domino can turn up."
		dialog.ok_button_text = "Yes"
	dialog.popup_centered()


func _confirmed() -> void:
	var r: Dictionary = _ask.row
	if not _ask.has("category"):
		_selected = r.name
		_edit_pressed()
		return
	var result := CategoryEdit.save(r.name, _ask.category, _ask.on, r.type == "attack", file)
	if result.has("error"):
		_ask = {}
		stats_l.text = result.error
		var note := AcceptDialog.new()
		note.dialog_text = result.error
		note.dialog_autowrap = true
		note.min_size = Vector2i(380, 120)
		note.visibility_changed.connect(func():
			if not note.visible:
				note.queue_free())
		add_child(note)
		note.popup_centered()
		return
	# show it at once; every level of the domino has the same categories
	var data = r.item.data.base if r.item.data.base != null else r.item.data
	data.categories.assign(result.categories)
	data.contact = result.categories.has("contact")
	data._levels.clear()
	r.categories = data.categories
	_show_level(r)
	_after_level_change()


## The ticked dominoes of this column first; a second click goes back to the Sort box.
func sort_by_column(key: String) -> void:
	column_sort = "" if column_sort == key else key
	for i in header_row.get_child_count():
		header_row.get_child(i).set_pressed_no_signal(columns[i] == column_sort)
	_apply()


func _tick(r: Dictionary) -> void:
	r.cells.ticks = columns.map(func(key): return has_column(r, key))
	r.cells.queue_redraw()


func _size_columns() -> void:
	if hbar == null or header_row.get_parent() == null:
		return
	var view: float = header_row.get_parent().size.x
	hbar.max_value = maxf(columns.size() * COLUMN, view)
	hbar.page = view
	hbar.value = minf(hbar.value, hbar.max_value - view)
	_scroll_columns()


func _scroll_columns() -> void:
	header_row.position.x = -hbar.value
	for r in _rows:
		if r.which == "domino":
			r.cells.offset = hbar.value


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


func _add_row(item, which: String, id: String, info: Dictionary) -> Dictionary:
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
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var flat = null
	if which == "domino":
		flat = FlatScene.instantiate()
		row.add_child(flat)
		flat.set_domino(item.a, item.b, 0.0, false, DominoArt.sides(item))
		l.text = item.display_name()
		DominoArt.tint_name(l, item)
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
	if which == "domino":
		var cells := Cells.new()
		cells.column = COLUMN
		cells.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cells.offset_left = LEAD
		cells.visible = false
		cells.box_clicked.connect(func(i: int): ask_edit(info, columns[i]))
		b.add_child(cells)
		info["cells"] = cells
	list.add_child(b)
	b.pressed.connect(_select.bind(info))
	if not DisplayServer.is_touchscreen_available():
		b.mouse_entered.connect(_hover.bind(info))
	b.focus_entered.connect(_hover.bind(info))
	info["node"] = b
	info["item"] = item
	info["which"] = which
	info["id"] = id
	info["label"] = l
	info["flat"] = flat
	if which == "domino":
		_show_level(info)
	_rows.append(info)
	return info


## The pointer or the keyboard is on an entry: show it, unless one is selected.
func _hover(r: Dictionary) -> void:
	if _pinned == null:
		_highlight(r)


## A click or tap on an entry: its card stays until something that is not an entry is clicked.
func _select(r: Dictionary) -> void:
	_pinned = r
	_highlight(r)


func deselect() -> void:
	_pinned = null
	if _current != null:
		_highlight(_current)


## Is this point of the screen part of the selection (an entry, the card's side, a scroll control)?
func _keeps_selection(at: Vector2) -> bool:
	if _side.get_parent().get_global_rect().has_point(at):
		return true
	var pager: Control = _scroll.get_parent()
	var bar := _scroll.get_v_scroll_bar()
	if bar.is_visible_in_tree() and bar.get_global_rect().has_point(at):
		return true
	if hbar.is_visible_in_tree() and hbar.get_global_rect().has_point(at):
		return true
	if pager.strip.is_visible_in_tree() and pager.strip.get_global_rect().has_point(at):
		return true
	return _scroll.get_global_rect().has_point(at) and _rows.any(func(r):
		return r.node.is_visible_in_tree() and r.node.get_global_rect().has_point(at))


## A click or tap on anything else lets the selection go. It is taken on release, so dragging the list does not count.
## (A tap on a touch screen arrives here as a mouse click too.)
func _input(event: InputEvent) -> void:
	if _pinned == null or not is_visible_in_tree() or not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if dialog.visible or DominoCreator.of(get_tree()).is_open():
		_press = null
		return
	if event.pressed:
		_press = event.position
	elif _press != null:
		if _press.distance_to(event.position) < 8 and not _keeps_selection(event.position):
			deselect()
		_press = null


## Show the info panel and the numbers of an entry (a row of _rows).
func _highlight(r: Dictionary) -> void:
	for x in _rows:
		x.node.self_modulate = Color.WHITE
		if x == r:
			x.node.self_modulate = Color(1.7, 1.5, 0.8) if x == _pinned else Color(1.25, 1.25, 1.4)
	panel.visible = true
	panel.show_item(_game, r.item)
	stats_l.text = stats_text(r.which, r.id)
	if r.which == "domino":
		var data = _game.data.filter(func(d): return d != null and d.title == r.name)[0]
		stats_l.text = "Complexity: %d\nCategories: %s\n%s" % [data.complexity,", ".join(PackedStringArray(r.categories)) if not r.categories.is_empty() else "none", stats_l.text]
	_current = r
	_selected = r.name if r.which == "domino" else ""
	edit_b.visible = _selected != ""
	reset_b.visible = _selected != ""
	reset_b.disabled = not _levels.has(r.name)


## The level a domino row shows: the one a click picked for it, else the one of the top buttons, as far as this kind goes.
func _level_of(r: Dictionary) -> int:
	var d = r.item
	var want: int = _levels.get(r.name, global_level)
	return clampi(want, d.data.lowest_level(), d.max_level())


## Put a domino row on its level (the domino, its picture and its name in the list).
func _show_level(r: Dictionary) -> void:
	var d = r.item
	d.set_level(_level_of(r))
	r.flat.set_domino(d.a, d.b, 0.0, false, DominoArt.sides(d))
	r.label.text = d.display_name()
	if not r.get("exclusive", false):              # a class-only name keeps the colour that says so
		DominoArt.tint_name(r.label, d)
	r["tags"] = EffectTags.of(d.data)
	_tick(r)


## The levels of a domino in the order a click goes: 1, 2 ... its highest, then 0 (when it can be downgraded).
static func level_cycle(d) -> Array:
	var order := range(1, d.max_level() + 1)
	if d.data.lowest_level() == 0:
		order.append(0)
	return order


## A click on the picture of the card: the highlighted domino goes to its next level.
func _picture_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		cycle_level()


func cycle_level() -> void:
	if _current == null or _current.which != "domino":
		return
	var order := level_cycle(_current.item)
	var at := order.find(_current.item.level())
	_levels[_current.name] = order[(at + 1) % order.size()]
	_show_level(_current)
	_after_level_change()


## The Reset level button: the highlighted domino goes back to the level of the top buttons.
func _reset_pressed() -> void:
	if _current == null or _current.which != "domino":
		return
	_levels.erase(_current.name)
	_show_level(_current)
	_after_level_change()


## A Level button at the top: every domino goes to that level (the ones picked by a click too).
func _set_global_level(lv: int) -> void:
	global_level = lv
	_levels.clear()
	for r in _rows:
		if r.which == "domino":
			_show_level(r)
	_after_level_change()


## Another level can have other effects: filter and sort again, and stay on the highlighted domino if it is still shown.
func _after_level_change() -> void:
	var was = _current
	_apply()
	if was != null and was.node.visible:
		_highlight(was)


## The Edit button: the domino editor opens on the highlighted domino (the library stays open under it).
func _edit_pressed() -> void:
	if _selected != "":
		DominoCreator.of(get_tree()).open(_game, _selected)


## Filter, search and sort the rows (they are built once per tab; this shows and orders them).
func _apply() -> void:
	var words := search_e.text.to_lower().strip_edges().split(" ", false)
	var type_f: String = ["", "attack", "skill"][type_b.selected] if kind == "domino" else ""
	var rarity_f: String = "" if rarity_b.selected == 0 else RARITIES[rarity_b.selected].to_lower()
	# (the category list is in the order of CATEGORIES; a search word that names a category must be one of the domino's)
	var category_f: String = DominoSchema.CATEGORIES[category_b.selected - 1] if category_b.visible and category_b.selected > 0 else ""
	var effect_f: String = EffectTags.TAGS[effect_b.selected - 1][0] if effect_b.visible and effect_b.selected > 0 else ""
	var keep := []
	for r in _rows:
		var ok := true
		if type_f != "" and r.type != type_f:
			ok = false
		# ("Common weapon" is a weapon domino, not a common one)
		var is_weapon: bool = kind == "domino" and r.rarity.ends_with("weapon")
		if rarity_f == "weapon":
			if not (is_weapon or kind == "weapon"):
				ok = false
		elif rarity_f != "" and (is_weapon or not r.rarity.to_lower().begins_with(rarity_f)):
			ok = false
		var hay: String = ("%s %s %s %s" % [r.name, r.type, r.rarity, r.text]).to_lower()
		if category_f != "" and not Dominoes.in_category(r.categories, category_f):
			ok = false
		if effect_f != "" and not r.tags.has(effect_f):
			ok = false
		for w in words:
			var is_category: bool = kind == "domino" and DominoSchema.CATEGORIES.has(w)
			if not (Dominoes.in_category(r.categories, w) if is_category else hay.contains(w)):
				ok = false
		if not r.get("open", true) and not other_c.button_pressed:
			ok = false
		r.node.visible = ok
		if ok:
			keep.append(r)
	var by: String = sort_b.get_item_text(sort_b.selected) if sort_b.item_count > 0 else "Name"
	keep.sort_custom(func(x, y): return _before(x, y, by))
	if descending:
		keep.reverse()
	if column_sort != "" and columns_mode():
		# (split, not sorted, so each half keeps the order of the Sort box)
		keep = keep.filter(func(r): return has_column(r, column_sort)) + keep.filter(func(r): return not has_column(r, column_sort))
	if not _headings.is_empty():
		var at := 0
		var grouped := []
		for section in _headings:
			var mine := keep.filter(func(r): return r.section == section)
			_headings[section].visible = not mine.is_empty()
			list.move_child(_headings[section], at)
			at += 1
			for r in mine:
				list.move_child(r.node, at)
				at += 1
			grouped.append_array(mine)
		keep = grouped
	else:
		for i in keep.size():
			list.move_child(keep[i].node, i)
	other_c.visible = class_id != ""
	var active := [type_b, rarity_b, category_b, effect_b].filter(func(o): return o.visible and o.selected > 0).size()
	filters_b.text = "Filters (%d)" % active if active > 0 else "Filters"
	count_l.text = "" if kind == "stats" else "%d shown" % keep.size()
	_size_cards()
	if keep.is_empty():
		_pinned = null
		panel.visible = false
		stats_l.text = ""
		_selected = ""
		_current = null
		edit_b.visible = false
		reset_b.visible = false
	else:
		if _pinned != null and not keep.has(_pinned):
			_pinned = null
		_highlight(_pinned if _pinned != null else keep[0])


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
