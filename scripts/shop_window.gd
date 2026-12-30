extends PanelContainer
## The shop: 5 different dominoes, 2 artifacts, 1 weapon and 1 upgrade for gems (game.shop). The things are listed on the
## left, each row with its own "Buy for N gems" button. A click (or tap) on a row shows its FULL card on the right, with its
## cost; a second click hides it again. Hovering does nothing. Only the button buys: with Settings.quick_select off (the
## default) it asks first, showing the card of what you are buying. The upgrade is one of: pick a domino (5 gems), a random domino (3) or 2 random dominoes
## (6). Buying "pick" first lists the dominoes you can upgrade: the card shows the domino as it would be after the upgrade, with
## what changes tinted green.
## One shop in ten also offers to upgrade a weapon (6 gems): you choose which of your weapons.
## Leave shop closes it (Back, while you are choosing).

signal closed

const BigWindow = preload("res://scripts/big_window.gd")
const FlatScene = preload("res://scenes/flat_domino.tscn")
const ScrollPager = preload("res://scripts/scroll_pager.gd")
const DominoArt = preload("res://scripts/domino_art.gd")
const Icons = preload("res://scripts/icons.gd")
const InfoScript = preload("res://scripts/domino_info.gd")
const DominoModal = preload("res://scripts/domino_modal.gd")
const Settings = preload("res://scripts/settings.gd")

const ITEM_TEXT_HEIGHT := 260.0   # text box of an artifact / weapon card (the Side column has ~340px)

@onready var gems_l: Label = %Gems
@onready var grid: VBoxContainer = %Grid
@onready var leave_b: Button = %Leave
@onready var info = %Info
@onready var info_after = %InfoAfter
@onready var list_scroll: ScrollContainer = %Scroll
@onready var info_scroll: ScrollContainer = %InfoScroll

var _game = null
var _note_l: Label = null
var _picking := -1       # index of the upgrade being paid for while you choose a domino, else -1
var _pick_items: Array = []   # the dominoes (or weapons) you can choose from while _picking
var selected := -1       # the row whose card is shown, or -1 for none


func _ready() -> void:
	visible = false
	custom_minimum_size = BigWindow.SIZE
	ScrollPager.attach(list_scroll)
	ScrollPager.attach(info_scroll)
	# Artifacts and weapons have no picture or title, so their text can use the room (~300px) instead of the usual 5 lines.
	info.item_text_height = ITEM_TEXT_HEIGHT
	info_after.item_text_height = ITEM_TEXT_HEIGHT
	leave_b.pressed.connect(_on_leave)
	_note_l = Label.new()
	_note_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var box := gems_l.get_parent().get_parent()
	box.add_child(_note_l)
	box.move_child(_note_l, gems_l.get_parent().get_index() + 1)


func open(game) -> void:
	_game = game
	_picking = -1
	selected = -1
	_rebuild()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _on_leave() -> void:
	if _picking >= 0:
		_picking = -1
		selected = -1
		_rebuild()
	else:
		close()


func _clear() -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()


## One row of the list: a picture (flat domino or artifact icon), the name, and on the right its Buy button.
func _row(i: int, item, name: String, buy_text: String, can_buy: bool, faded: bool, unaffordable := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(_row_pressed.bind(i))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	if not (item is Dictionary) and "specs" in item:
		var flat = FlatScene.instantiate()
		row.add_child(flat)
		flat.set_domino(item.a, item.b, 0.0, false, DominoArt.sides(item))
	elif not (item is Dictionary):
		var icon := TextureRect.new()
		icon.texture = Icons.relic_texture(item)
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.text = name
	if not (item is Dictionary) and "specs" in item:
		DominoArt.tint_name(l, item)
	row.add_child(l)
	var p := Button.new()
	p.custom_minimum_size = Vector2(120, 34)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.focus_mode = Control.FOCUS_NONE
	p.text = buy_text
	p.disabled = not can_buy
	p.pressed.connect(_buy_row.bind(i))
	if unaffordable:                          # the row still shows its card, but plainly not buyable
		p.add_theme_color_override("font_disabled_color", InfoScript.UNAFFORDABLE)
	row.add_child(p)
	b.set_meta("buy", p)
	if faded:
		b.modulate.a = 0.5
	return b


func _name_of(item) -> String:
	if item is Dictionary:
		return str(item.get("text", "")).split("\n")[0].replace("[b]", "").replace("[/b]", "")
	if "specs" in item:
		return item.display_name()
	return item.display_name()


func _rebuild() -> void:
	var g = _game
	gems_l.text = "Gems: %d" % g.gems
	_note_l.text = g.shop_note
	_note_l.visible = g.shop_note != ""
	leave_b.text = "Leave shop"
	_pick_items = []
	_clear()
	for i in g.shop.size():
		var e: Dictionary = g.shop[i]
		var kind: String = {"domino": "Domino", "relic": "Artifact", "weapon": "Weapon", "upgrade": "Upgrade"}[e.kind]
		var nm: String = _name_of(e.item)
		var poor: bool = not e.sold and g.gems < g.shop_price(i)
		var buy_text: String = "Buy for %d gems" % g.shop_price(i)
		if e.sold:
			buy_text = "Sold"
		elif e.kind == "upgrade" and not poor and not g.can_buy(i):
			buy_text = "Nothing to upgrade"
		grid.add_child(_row(i, e.item, "%s: %s" % [kind, nm] if e.kind == "upgrade" else nm, buy_text, not e.sold and g.can_buy(i), e.sold, poor))
	select(selected)


## Show the card of row i (with its cost), or no card when i is -1.
func select(i: int) -> void:
	selected = i
	for j in grid.get_child_count():
		grid.get_child(j).self_modulate = Color(1.25, 1.25, 1.4) if j == i else Color.WHITE
	if i < 0 or i >= grid.get_child_count():
		selected = -1
		info.visible = false
		_two_cards(false)
		return
	info.visible = true
	if _picking >= 0:
		_show_pick(i)
	else:
		_show_stock(i)


## The Buy button of row i.
func buy_button(i: int) -> Button:
	return grid.get_child(i).get_meta("buy")


## A click on the row itself shows its card, or hides it if it is the one shown. It never buys.
func _row_pressed(i: int) -> void:
	select(-1 if selected == i else i)


## Buy row i (or upgrade it, while choosing). Choosing what to upgrade costs nothing, so it never asks.
func _buy_row(i: int) -> void:
	if buy_button(i).disabled:
		return
	var g = _game
	if _picking < 0:
		var e: Dictionary = g.shop[i]
		if e.kind == "upgrade" and (e.mode == "pick" or e.mode == "weapon"):
			_start_pick(i)
			return
	if Settings.quick_select:
		_on_buy(i)
		return
	var upgrading := _picking >= 0
	var price: int = g.shop_price(_picking if upgrading else i)
	var nm: String = _name_of(_pick_items[i] if upgrading else g.shop[i].item)
	var verb := "Upgrade" if upgrading else "Buy"
	var modal = DominoModal.of(get_tree())
	modal.confirm("%s %s?" % [verb, nm], "It costs %d gems. You have %d." % [price, g.gems], verb, _on_buy.bind(i))
	_confirm_cards(modal, i)


## The card of what row i buys, in the "Buy?" window. An upgrade you choose shows the domino now and as it would be.
func _confirm_cards(modal, i: int) -> void:
	var g = _game
	var item = _pick_items[i] if _picking >= 0 else g.shop[i].item
	var card = modal.add_card(ITEM_TEXT_HEIGHT)
	card.show_item(g, item)
	if _picking >= 0 and "specs" in item:
		modal.add_card(ITEM_TEXT_HEIGHT).show_domino(g, InfoScript.after_change(item, "upgrade"), -1, item)


func _show_stock(i: int) -> void:
	_two_cards(false)
	var g = _game
	var e: Dictionary = g.shop[i]
	var price: int = g.shop_price(i)
	info.show_item(g, e.item, -1, null, -1 if e.sold else price)
	info.mark_cost_affordable(e.sold or g.gems >= price)


## While choosing what to upgrade: the card of the domino now, and next to it the card as it would be (what changes is
## tinted, the cost is under the new one). A narrow list, so both cards fit.
func _two_cards(on: bool) -> void:
	info_after.visible = on
	list_scroll.custom_minimum_size.x = 290.0 if on else 440.0
	info_scroll.custom_minimum_size.x = 430.0 if on else 230.0


func _show_pick(i: int) -> void:
	var g = _game
	var price: int = g.shop_price(_picking)
	var item = _pick_items[i]
	_two_cards("specs" in item)
	if "specs" in item:
		info.show_domino(g, item)
		info_after.show_domino(g, InfoScript.after_change(item, "upgrade"), -1, item, price)
	else:
		info.show_item(g, item, -1, null, price)


func _on_buy(i: int) -> void:
	var g = _game
	if _picking >= 0:
		if i >= 0 and i < _pick_items.size():
			_on_pick(_pick_items[i])
		return
	if i < 0 or i >= g.shop.size():
		return
	g.buy(i)
	_rebuild()


func _start_pick(i: int) -> void:
	_picking = i
	selected = -1
	_rebuild_picker()


## The dominoes you can upgrade (or your weapons), listed; each card is shown as it would be after the upgrade.
func _rebuild_picker() -> void:
	var g = _game
	var weapons: bool = g.shop[_picking].mode == "weapon"
	gems_l.text = "Choose a %s to upgrade (%d gems)" % ["weapon" if weapons else "domino", g.shop_price(_picking)]
	_note_l.visible = false
	leave_b.text = "Back"
	_clear()
	_pick_items = g.upgradable_weapons() if weapons else g.upgradable_dominoes()
	for k in _pick_items.size():
		var item = _pick_items[k]
		var label := ""
		if weapons:
			label = "%s: level %d to %d" % [item.title, item.level, item.level + 1]
		else:
			label = item.display_name()                  # the cards next to the list say what the upgrade does
		grid.add_child(_row(k, item, label, "Buy for %d gems" % g.shop_price(_picking), true, false))
	select(-1)


func _on_pick(d) -> void:
	_game.buy(_picking, d)
	_picking = -1
	selected = -1
	_rebuild()
