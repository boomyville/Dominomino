extends PanelContainer
## The shop: 5 different dominoes, 2 artifacts, 1 weapon and 1 upgrade for gems (game.shop). The things are listed on the
## left with their price; the one you hover or click shows its FULL card on the right, with its cost, and the Buy button
## under it (a click never buys). The upgrade is one of: pick a domino (5 gems), a random domino (3) or 2 random dominoes
## (6). Buying "pick" first lists the dominoes you can upgrade: the card shows the domino as it would be after the upgrade, with
## what changes tinted green.
## One shop in ten also offers to upgrade a weapon (6 gems): you choose which of your weapons.
## Leave shop closes it (Back, while you are choosing).

signal closed

const FlatScene = preload("res://scenes/flat_domino.tscn")
const ScrollPager = preload("res://scripts/scroll_pager.gd")
const DominoArt = preload("res://scripts/domino_art.gd")
const Icons = preload("res://scripts/icons.gd")
const InfoScript = preload("res://scripts/domino_info.gd")

const ITEM_TEXT_HEIGHT := 260.0   # text box of an artifact / weapon card (the Side column has ~300px above the Buy button)

@onready var gems_l: Label = %Gems
@onready var grid: VBoxContainer = %Grid
@onready var leave_b: Button = %Leave
@onready var info = %Info
@onready var info_after = %InfoAfter
@onready var list_scroll: ScrollContainer = %Scroll
@onready var info_scroll: ScrollContainer = %InfoScroll
@onready var buy_b: Button = %Buy

var _game = null
var _note_l: Label = null
var _picking := -1       # index of the upgrade being paid for while you choose a domino, else -1
var _pick_items: Array = []   # the dominoes (or weapons) you can choose from while _picking
var selected := -1       # the row whose card is shown


func _ready() -> void:
	visible = false
	ScrollPager.attach(list_scroll)
	ScrollPager.attach(info_scroll)
	# Artifacts and weapons have no picture or title, so their text can use the room (~300px) instead of the usual 5 lines.
	info.item_text_height = ITEM_TEXT_HEIGHT
	info_after.item_text_height = ITEM_TEXT_HEIGHT
	leave_b.pressed.connect(_on_leave)
	buy_b.pressed.connect(_on_buy)
	_note_l = Label.new()
	_note_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var box := gems_l.get_parent().get_parent()
	box.add_child(_note_l)
	box.move_child(_note_l, gems_l.get_parent().get_index() + 1)


func open(game) -> void:
	_game = game
	_picking = -1
	_rebuild()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _on_leave() -> void:
	if _picking >= 0:
		_picking = -1
		_rebuild()
	else:
		close()


func _clear() -> void:
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()


## One row of the list: a picture (flat domino or artifact icon), the name, and on the right the price.
func _row(i: int, item, name: String, price: String, faded: bool, unaffordable := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(select.bind(i))
	if not DisplayServer.is_touchscreen_available():
		b.mouse_entered.connect(select.bind(i))
	b.focus_entered.connect(select.bind(i))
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
	row.add_child(l)
	var p := Label.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.text = price
	if unaffordable:                          # still selectable (to read the card), but plainly not buyable
		p.add_theme_color_override("font_color", InfoScript.UNAFFORDABLE)
	row.add_child(p)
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
		grid.add_child(_row(i, e.item, "%s: %s" % [kind, nm] if e.kind == "upgrade" else nm, "sold" if e.sold else "%d gems" % g.shop_price(i), e.sold, poor))
	select(0 if g.shop.size() > 0 else -1)


## Show the card of row i (with its cost) and what the Buy button does for it.
func select(i: int) -> void:
	selected = i
	for j in grid.get_child_count():
		grid.get_child(j).self_modulate = Color(1.25, 1.25, 1.4) if j == i else Color.WHITE
	if i < 0 or i >= grid.get_child_count():
		info.visible = false
		buy_b.visible = false
		return
	info.visible = true
	buy_b.visible = true
	if _picking >= 0:
		_show_pick(i)
	else:
		_show_stock(i)


func _show_stock(i: int) -> void:
	_two_cards(false)
	var g = _game
	var e: Dictionary = g.shop[i]
	var price: int = g.shop_price(i)
	info.show_item(g, e.item, -1, null, -1 if e.sold else price)
	info.mark_cost_affordable(e.sold or g.gems >= price)
	var kind: String = {"domino": "Domino", "relic": "Artifact", "weapon": "Weapon", "upgrade": "Upgrade"}[e.kind]
	if e.sold:
		buy_b.text = "Sold"
		buy_b.disabled = true
		return
	buy_b.text = "%s: buy for %d" % [kind, price]
	if e.kind == "upgrade" and (e.mode == "pick" or e.mode == "weapon"):
		buy_b.text = "Upgrade: choose, %d" % price
	buy_b.disabled = not g.can_buy(i)
	if e.kind == "upgrade" and g.gems >= price and not g.can_buy(i):
		buy_b.text = "Nothing to upgrade"


## While choosing what to upgrade: the card of the domino now, and next to it the card as it would be (what changes is
## tinted, the cost is under the new one). A narrow list, so both cards fit.
func _two_cards(on: bool) -> void:
	info_after.visible = on
	list_scroll.custom_minimum_size.x = 250.0 if on else 440.0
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
	buy_b.text = "Upgrade for %d" % price
	buy_b.disabled = false


func _on_buy() -> void:
	var g = _game
	if _picking >= 0:
		if selected >= 0 and selected < _pick_items.size():
			_on_pick(_pick_items[selected])
		return
	if selected < 0 or selected >= g.shop.size():
		return
	var e: Dictionary = g.shop[selected]
	if e.kind == "upgrade" and (e.mode == "pick" or e.mode == "weapon"):
		_start_pick(selected)
		return
	g.buy(selected)
	_rebuild()


func _start_pick(i: int) -> void:
	_picking = i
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
		grid.add_child(_row(k, item, label, "", false))
	select(0 if _pick_items.size() > 0 else -1)


func _on_pick(d) -> void:
	_game.buy(_picking, d)
	_picking = -1
	_rebuild()
