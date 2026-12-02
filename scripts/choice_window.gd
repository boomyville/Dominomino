extends PanelContainer
## "Choose one" window: discard, reroll, upgrade, remove, find in the stack, the choice of dominoes, weapons or artifacts
## of a reward (with a Skip button when the player may decline).
## Left: a list with one row for each choice (a domino with its pips and its name, an artifact with its icon). Right:
## the info panel (domino_info.gd) of the highlighted row. The pointer over a row highlights it; a click on it chooses it.
## On a touch screen the first tap highlights and the second tap (or the Choose button) chooses.
## ask() waits for the player and returns the index chosen, or -1 for Skip.

signal chosen(index)

const FlatScene = preload("res://scenes/flat_domino.tscn")
const DominoArt = preload("res://scripts/domino_art.gd")
const Icons = preload("res://scripts/icons.gd")

@onready var title_l: Label = %Title
@onready var sub_l: Label = %Sub
@onready var list: VBoxContainer = %List
@onready var info = %Info
@onready var skip_b: Button = %Skip
@onready var choose_b: Button = %Choose

var highlighted := -1
var _game = null
var _items: Array = []
var _touch := false


func _ready() -> void:
	visible = false
	_touch = DisplayServer.is_touchscreen_available()
	skip_b.pressed.connect(_choose.bind(-1))
	choose_b.pressed.connect(func(): _choose(highlighted))


func ask(game, title: String, sub: String, items: Array, skip_text: String = "") -> int:
	_game = game
	_items = items
	title_l.text = title
	sub_l.text = sub
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for i in items.size():
		list.add_child(_row(i, items[i]))
	skip_b.visible = skip_text != ""
	skip_b.text = skip_text
	_select(0 if not items.is_empty() else -1)
	visible = true
	var r: int = await chosen
	visible = false
	return r


## One row: the picture (a flat domino, an artifact icon) and the name.
func _row(i: int, item) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(_pressed.bind(i))
	b.mouse_entered.connect(_hover.bind(i))
	b.focus_entered.connect(_select.bind(i))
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
		l.text = "%s  %s" % [item.display_name(), item.pips_text()]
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
	return b


func _pressed(i: int) -> void:
	if _touch and highlighted != i:
		_select(i)
	else:
		_choose(i)


func _hover(i: int) -> void:
	if not _touch:
		_select(i)


## Highlight row i: its info panel is shown (with the numbers of the hand when it is a domino of your hand).
func _select(i: int) -> void:
	highlighted = i
	choose_b.disabled = i < 0
	for j in list.get_child_count():
		list.get_child(j).self_modulate = Color(1.25, 1.25, 1.4) if j == i else Color.WHITE
	info.visible = i >= 0
	if i < 0 or i >= _items.size():
		return
	var item = _items[i]
	var in_hand: int = _game.hand.find(item) if not (item is Dictionary) and "specs" in item else -1
	info.show_item(_game, item, in_hand)


func _choose(index: int) -> void:
	chosen.emit(index)
