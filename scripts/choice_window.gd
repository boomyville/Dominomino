extends PanelContainer
## "Choose one" window: discard, reroll, upgrade, remove, find in the stack, the choice of dominoes, weapons or artifacts
## of a reward (with a Skip button when the player may decline).
## With 4 choices or fewer (dominoes, weapons, artifacts) every choice is shown as a whole card side by side, so they can be
## compared at a glance, and a click on a card chooses it. With more choices, or the text slots of a reward: a list.
## Left: a list with one row for each choice (a domino with its pips and its name, an artifact with its icon). Right:
## the info panel (domino_info.gd) of the highlighted row.
## ask() waits for the player and returns the index chosen, or -1 for Skip. Picking one has two ways (Settings.quick_select):
##   off (default)  a click highlights a choice, the Confirm button (next to Skip) takes it. Confirm is off until one is clicked.
##   on             no Confirm: the pointer over a row highlights it and a click chooses it (on a touch screen the second tap).
## With ask_many() a click ticks / unticks a card or a row, and Choose confirms the ones ticked, whatever the setting.

signal chosen(index)

const BigWindow = preload("res://scripts/big_window.gd")
const FlatScene = preload("res://scenes/flat_domino.tscn")
const ScrollPager = preload("res://scripts/scroll_pager.gd")
const DominoArt = preload("res://scripts/domino_art.gd")
const Icons = preload("res://scripts/icons.gd")
const Settings = preload("res://scripts/settings.gd")

@onready var title_l: Label = %Title
@onready var sub_l: Label = %Sub
@onready var list: VBoxContainer = %List
@onready var body: HBoxContainer = $Margin/Box/Body
@onready var card_row: HBoxContainer = %CardRow
@onready var info = %Info
@onready var info_after = %InfoAfter
@onready var list_scroll: ScrollContainer = %Scroll
@onready var info_scroll: ScrollContainer = %InfoScroll
@onready var skip_b: Button = %Skip
@onready var choose_b: Button = %Choose

const MAX_CARDS := 4
const InfoScene = preload("res://scenes/domino_info.tscn")
const InfoScript = preload("res://scripts/domino_info.gd")

var cards_mode := false
var change := ""          # "upgrade", "downgrade" or "uptick": a domino is about to change, so a second card shows it after
var highlighted := -1
var selected := -1        # slow select: the choice clicked, which Confirm takes (-1: none yet)
var confirming := false   # slow select: this window picks one and waits for Confirm
var multi := false        # choosing several (ask_many): a click ticks a row, Choose confirms the ticked ones
var multi_max := 0
var multi_min := 0        # at least this many must be ticked (0: you may take none, with the Skip button)
var picked: Array = []    # the rows ticked (ask_many)
var multi_verb := "Choose"
var _game = null
var _items: Array = []
var _touch := false
var card_scroll: ScrollContainer     # holds the card row: tall cards scroll, the window keeps its size


func _ready() -> void:
	visible = false
	custom_minimum_size = BigWindow.SIZE
	_touch = DisplayServer.is_touchscreen_available()
	ScrollPager.attach(list_scroll)
	ScrollPager.attach(info_scroll)
	card_scroll = ScrollContainer.new()
	card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box := card_row.get_parent()
	box.add_child(card_scroll)
	box.move_child(card_scroll, card_row.get_index())
	card_row.reparent(card_scroll)
	card_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ScrollPager.attach(card_scroll)
	skip_b.pressed.connect(_choose.bind(-1))
	choose_b.pressed.connect(_confirm)
	choose_b.visible = false


## change ("upgrade", "downgrade", "uptick") is for choosing a domino that is about to change: the list is narrow and next
## to it are the card of the domino now and the card of the domino after the change (what changes is tinted).
func ask(game, title: String, sub: String, items: Array, skip_text: String = "", what: String = "") -> int:
	_game = game
	_items = items
	change = what
	list_scroll.custom_minimum_size.x = 250.0 if change != "" else 380.0
	info_scroll.custom_minimum_size.x = 430.0 if change != "" else 230.0
	info_after.visible = false
	title_l.text = title
	sub_l.text = sub
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for c in card_row.get_children():
		card_row.remove_child(c)
		c.queue_free()
	cards_mode = items.size() >= 1 and items.size() <= MAX_CARDS and change == ""
	for it in items:
		if it is Dictionary:
			cards_mode = false
	body.visible = not cards_mode
	card_row.visible = cards_mode
	card_scroll.visible = cards_mode
	card_scroll.scroll_vertical = 0
	card_scroll.scroll_horizontal = 0
	for i in items.size():
		if cards_mode:
			_card(i, items[i])
		else:
			list.add_child(_row(i, items[i]))
	skip_b.visible = skip_text != ""
	skip_b.text = skip_text
	selected = -1
	confirming = not Settings.quick_select
	choose_b.visible = confirming
	choose_b.text = "Confirm"
	choose_b.disabled = true
	_select(0 if not items.is_empty() else -1)     # the info panel starts on the first row (not tinted until clicked)
	visible = true
	var r: int = await chosen
	visible = false
	return r


## Ask by a spec (see options.gd): one choice is ask(), several are ask_many(). Returns the indexes chosen, [] for Skip.
func ask_spec(game, spec: Dictionary) -> Array:
	var most := int(spec.get("max", 1))
	var least := int(spec.get("min", 1))
	var what := str(spec.get("change", ""))
	if most <= 1:
		var skip_text := str(spec.get("skip", ""))
		if least <= 0 and skip_text == "":
			skip_text = "Skip"
		var r: int = await ask(game, str(spec.title), str(spec.sub), spec.items, skip_text, what)
		return [] if r < 0 else [r]
	var many: Array = await ask_many(game, str(spec.title), str(spec.sub), spec.items, most, what, least, str(spec.get("verb", "")), str(spec.get("skip", "")))
	return many


## Choose several, between min_count and max_count (Ascendency, the dominoes of an event). 4 choices or fewer (and no change
## shown) are cards side by side, more are a list; a click ticks or unticks one, and Choose confirms. The card of the domino now
## and after the change (change: "upgrade" ...) is shown next to a list. With min_count 0 there is a Skip button (take none);
## with more there is not: Choose waits until enough are ticked. Returns the indexes ticked in the order they were ticked, [] for Skip.
func ask_many(game, title: String, sub: String, items: Array, max_count: int, what: String = "", min_count: int = 0, verb: String = "", skip_text: String = "") -> Array:
	_game = game
	_items = items
	change = what
	multi = true
	confirming = false
	selected = -1
	multi_max = mini(max_count, items.size())
	multi_min = mini(min_count, multi_max)
	picked = []
	multi_verb = verb if verb != "" else (what.capitalize() if what != "" else "Choose")
	list_scroll.custom_minimum_size.x = 250.0 if change != "" else 380.0
	info_scroll.custom_minimum_size.x = 430.0 if change != "" else 230.0
	info_after.visible = false
	title_l.text = title
	sub_l.text = sub
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for c in card_row.get_children():
		card_row.remove_child(c)
		c.queue_free()
	cards_mode = items.size() >= 1 and items.size() <= MAX_CARDS and change == ""
	for it in items:
		if it is Dictionary:
			cards_mode = false
	body.visible = not cards_mode
	card_row.visible = cards_mode
	card_scroll.visible = cards_mode
	card_scroll.scroll_vertical = 0
	card_scroll.scroll_horizontal = 0
	for i in items.size():
		if cards_mode:
			_card(i, items[i])
		else:
			list.add_child(_row(i, items[i]))
	skip_b.visible = multi_min == 0
	skip_b.text = skip_text if skip_text != "" else "Skip"
	choose_b.visible = true
	_select(0 if not items.is_empty() else -1)
	_update_multi()
	visible = true
	var r = await chosen
	visible = false
	multi = false
	multi_min = 0
	choose_b.visible = false
	return r if r is Array else []


## The rows show a tick, and Choose says how many are ticked (and is off until enough are).
func _update_multi() -> void:
	for j in list.get_child_count():
		var b: Button = list.get_child(j)
		var l: Label = b.get_meta("label")
		l.text = ("[x] " if picked.has(j) else "[ ] ") + str(b.get_meta("name"))
	choose_b.text = "%s (%d/%d)" % [multi_verb, picked.size(), multi_max]
	choose_b.disabled = picked.size() < maxi(multi_min, 1)
	_tint()


## The highlighted row or card is lighter, the ticked ones green.
func _tint() -> void:
	for j in list.get_child_count():
		list.get_child(j).self_modulate = _shade(j)
	for j in card_row.get_child_count():       # only the frame of the card (not the status cards under it) lights up
		card_row.get_child(j).get_child(0).card.self_modulate = _shade(j)


func _shade(j: int) -> Color:
	if confirming:
		return Color(0.9, 1.45, 0.95) if j == selected else Color.WHITE
	if multi and picked.has(j):
		return Color(0.75, 1.3, 0.8) if j != highlighted else Color(0.9, 1.45, 0.95)
	return Color(1.25, 1.25, 1.4) if j == highlighted else Color.WHITE


func _toggle(i: int) -> void:
	if picked.has(i):
		picked.erase(i)
	elif picked.size() < multi_max:
		picked.append(i)
	_update_multi()


## One row: the picture (a flat domino, an artifact icon) and the name.
func _row(i: int, item) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(_pressed.bind(i))
	b.mouse_entered.connect(_hover.bind(i))
	b.focus_entered.connect(_focus.bind(i))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not (item is Dictionary) and "specs" in item:
		var flat = FlatScene.instantiate()
		row.add_child(flat)
		flat.set_domino(item.a, item.b, 0.0, false, DominoArt.sides(item))
		l.text = item.display_name()
		DominoArt.tint_name(l, item)
	elif not (item is Dictionary):
		var icon := TextureRect.new()
		icon.texture = Icons.relic_texture(item)
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
		l.text = item.display_name()
	else:
		l.text = str(item.get("text", "")).split("\n")[0].replace("[b]", "").replace("[/b]", "")
	row.add_child(l)
	b.set_meta("label", l)
	b.set_meta("name", l.text)
	return b


## One card of the row: the whole info card of the choice, which is a button (it is added to the row here, the card
## inside it needs to be in the tree before it can show anything).
func _card(i: int, item) -> Button:
	var b := Button.new()
	for style in ["normal", "hover", "pressed", "disabled", "focus"]:      # the button draws nothing: the card's frame is the highlight
		b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	b.pressed.connect(_pressed.bind(i))
	b.mouse_entered.connect(_hover.bind(i))
	b.focus_entered.connect(_focus.bind(i))
	card_row.add_child(b)
	var card = InfoScene.instantiate()
	card.fit_items = true          # a weapon's card is as tall as its text, it does not scroll
	b.add_child(card)
	var in_hand: int = _game.hand.find(item) if "specs" in item else -1
	card.show_item(_game, item, in_hand)
	b.custom_minimum_size = card.get_combined_minimum_size()
	card.minimum_size_changed.connect(func(): b.custom_minimum_size = card.get_combined_minimum_size())
	return b


func _pressed(i: int) -> void:
	if multi:
		_select(i)
		_toggle(i)
		return
	if confirming:
		selected = i
		choose_b.disabled = false
		_select(i)
		return
	if _touch and highlighted != i:
		_select(i)
	else:
		_choose(i)


func _hover(i: int) -> void:
	if not _touch and not confirming:
		_select(i)


## Keyboard focus moves the highlight, except in slow select, where only a click does.
func _focus(i: int) -> void:
	if not confirming:
		_select(i)


## Highlight row i: its info panel is shown (with the numbers of the hand when it is a domino of your hand).
func _select(i: int) -> void:
	highlighted = i
	_tint()
	if cards_mode:
		return
	info.visible = i >= 0
	if i < 0 or i >= _items.size():
		return
	var item = _items[i]
	var in_hand: int = _game.hand.find(item) if not (item is Dictionary) and "specs" in item else -1
	info.show_item(_game, item, in_hand)
	info_after.visible = change != "" and not (item is Dictionary) and "specs" in item
	if info_after.visible:
		info_after.show_domino(_game, InfoScript.after_change(item, change), in_hand, item)


## The Choose / Confirm button.
func _confirm() -> void:
	_choose(selected if confirming else highlighted)


func _choose(index: int) -> void:
	if multi:                                        # Choose: the ticked ones, Skip: none
		chosen.emit(picked.duplicate() if index != -1 else [])
		return
	chosen.emit(index)
