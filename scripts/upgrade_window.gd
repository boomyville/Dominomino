extends PanelContainer
## Shows what was upgraded (or downgraded, rerolled or LOST, see the heading): the old card and the new card side by side, with
## everything that changed tinted (green for a level up, red for a level down), and an OK button.
## open(game, items) takes a list of {d: the domino or weapon after the change, before: its old name, was: a copy of the
## domino before the change (optional: without it only the new card is shown)}.
## With more than one item the entries are listed on the left (hover or click shows its two cards): all of them are on
## one screen, so there is no clicking through.

signal closed

const BigWindow = preload("res://scripts/big_window.gd")
const FlatScene = preload("res://scenes/flat_domino.tscn")
const ScrollPager = preload("res://scripts/scroll_pager.gd")
const InfoScene = preload("res://scenes/domino_info.tscn")
const DominoArt = preload("res://scripts/domino_art.gd")
const Icons = preload("res://scripts/icons.gd")

## Headings whose cards are labelled BEFORE and AFTER (the others say NOW).
const AFTER_HEADINGS := ["UPGRADED", "REROLLED"]

var list: VBoxContainer
var ok_b: Button
var title_l: Label
var before_box: VBoxContainer
var before_panel = null
var after_panel = null
var arrow_l: Label
var after_l: Label
var list_scroll: ScrollContainer
var _game = null
var _items: Array = []
var _heading := "UPGRADED"
var shown_index := -1


func _ready() -> void:
	visible = false
	custom_minimum_size = BigWindow.SIZE
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	title_l = Label.new()
	title_l.text = "UPGRADED"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.theme_type_variation = &"HeadingText"
	box.add_child(title_l)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	list_scroll = ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(240, 300)
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(list_scroll)
	ScrollPager.attach(list_scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	list_scroll.add_child(list)
	before_box = _side(body, "BEFORE")
	before_panel = before_box.get_child(1).get_child(0).get_child(0)      # box > pager > scroll > panel
	arrow_l = Label.new()
	arrow_l.text = ">"
	arrow_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(arrow_l)
	var after_box := _side(body, "AFTER")
	after_l = after_box.get_child(0)
	after_panel = after_box.get_child(1).get_child(0).get_child(0)      # box > pager > scroll > panel
	ok_b = Button.new()
	ok_b.text = "OK"
	ok_b.custom_minimum_size = Vector2(120, 32)
	ok_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_b.pressed.connect(close)
	box.add_child(ok_b)


## A heading with a scrolling info panel under it.
func _side(parent: Control, heading: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	var l := Label.new()
	l.text = heading
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(230, 300)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	ScrollPager.attach(scroll)
	var panel = InfoScene.instantiate()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel)
	return col


func open(game, items: Array, heading: String = "UPGRADED") -> void:
	_game = game
	_items = items
	_heading = heading
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	title_l.text = "%s (%d)" % [heading, items.size()]
	after_l.text = "LOST" if heading == "LOST" else ("AFTER" if AFTER_HEADINGS.has(heading) else "NOW")
	for i in items.size():
		list.add_child(_row(i, items[i]))
	list_scroll.visible = items.size() > 1
	visible = true
	_show(0)


func _row(i: int, it: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 44)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(_show.bind(i))
	if not DisplayServer.is_touchscreen_available():
		b.mouse_entered.connect(_show.bind(i))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	if "specs" in it.d:
		var flat = FlatScene.instantiate()
		row.add_child(flat)
		flat.set_domino(it.d.a, it.d.b, 0.0, false, DominoArt.sides(it.d))
	else:
		var icon := TextureRect.new()
		icon.texture = Icons.relic_texture(it.d)
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.text = str(it.label) if it.has("label") else "%s to %s" % [it.before, it.d.display_name()]
	row.add_child(l)
	return b


## Show the old and the new card of entry i.
func _show(i: int) -> void:
	if i < 0 or i >= _items.size():
		return
	shown_index = i
	for j in list.get_child_count():
		list.get_child(j).self_modulate = Color(1.25, 1.25, 1.4) if j == i else Color.WHITE
	var it: Dictionary = _items[i]
	var was = it.get("was", null)
	before_box.visible = was != null
	arrow_l.visible = was != null
	if was != null:
		before_panel.show_item(_game, was)
	after_panel.show_item(_game, it.d, -1, was)


func close() -> void:
	visible = false
	closed.emit()
