extends PanelContainer
## Shows what was upgraded (or downgraded, see the heading): each domino (or weapon) as it is now, with "Slash to Slash+" beside it, and an OK button.
## open(game, items) takes a list of {d: the domino or weapon after the upgrade, before: its old name}.

signal closed

const CardScene = preload("res://scenes/domino_card.tscn")

var list: VBoxContainer
var ok_b: Button
var title_l: Label


func _ready() -> void:
	visible = false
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
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	box.add_child(list)
	ok_b = Button.new()
	ok_b.text = "OK"
	ok_b.custom_minimum_size = Vector2(120, 32)
	ok_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_b.pressed.connect(close)
	box.add_child(ok_b)


func open(game, items: Array, heading: String = "UPGRADED") -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	title_l.text = "%s (%d)" % [heading, items.size()]
	for it in items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		list.add_child(row)
		var card = CardScene.instantiate()
		card.custom_minimum_size = Vector2(340, 130)
		row.add_child(card)
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.show_item(game, it.d)
		var l := Label.new()
		l.text = "%s\nto\n%s" % [it.before, it.d.display_name()]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
	visible = true


func close() -> void:
	visible = false
	closed.emit()
