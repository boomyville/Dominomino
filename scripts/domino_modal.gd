extends CanvasLayer
## A modal window with the cards of the dominoes a weapon adds. The names of those dominoes in a weapon's text are links; a
## click on one opens this (in the reward window, the inventory, the shop... wherever a weapon is described). It shows the card of
## every domino the weapon adds, the one you clicked first, and closes with the Close button, a click outside the window or Escape.
##
## It is a CanvasLayer of its own above everything else, so no window of the HUD can cover it. One lives in the root of the scene
## tree (DominoModal.of(tree)).

const DominoText = preload("res://scripts/domino_text.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")

var holder: Control            # the whole screen while the modal is open: it blocks the clicks for what is below
var shade: ColorRect
var title_l: Label
var row: HBoxContainer         # the cards
var close_b: Button
var text_l: Label              # confirm(): the question
var yes_b: Button              # confirm(): does it
var _on_yes := Callable()


func _init() -> void:
	name = "DominoModal"
	layer = 120
	holder = Control.new()
	holder.theme = UiThemes.build()
	holder.visible = false
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	shade = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(_shade_input)
	holder.add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	title_l = Label.new()
	title_l.theme_type_variation = &"HeadingText"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title_l)
	row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	text_l = Label.new()
	text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text_l)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	close_b = Button.new()
	close_b.custom_minimum_size = Vector2(160, 40)
	close_b.pressed.connect(close)
	buttons.add_child(close_b)
	yes_b = Button.new()
	yes_b.custom_minimum_size = Vector2(160, 40)
	yes_b.pressed.connect(_yes)
	buttons.add_child(yes_b)


## The shared modal (made on first use).
static func of(tree: SceneTree):
	var m = tree.root.get_node_or_null("DominoModal")
	if m == null:
		m = load("res://scripts/domino_modal.gd").new()
		tree.root.add_child(m)
	return m


## A link of a weapon's text ("domino:Name:level", see DominoText.linked_text) was clicked. relic: the weapon the text belongs to.
static func open_link(tree: SceneTree, game, link: String, relic) -> bool:
	var parts := link.split(":")
	if game == null or parts.size() < 3 or parts[0] != "domino":
		return false
	return of(tree).open(game, DominoText.link_names(relic, parts[1]), int(parts[2]), DominoText.link_heading(relic))


## Show the cards of the dominoes called names, all at this level. heading is the title of the window.
func open(game, names: Array, level: int, heading: String = "") -> bool:
	_reset()
	var info_scene: PackedScene = load("res://scenes/domino_info.tscn")      # (not a preload: the card preloads this script)
	var count := 0
	for n in names:
		var d = game.make_named(str(n))
		if d == null:
			continue
		d.set_level(level)
		var info = info_scene.instantiate()
		info.links_open_popup = false          # no windows inside the window
		row.add_child(info)                    # (in the tree first: the card finds its labels when it is ready)
		info.show_domino(game, d)
		count += 1
	if count == 0:
		return false
	title_l.text = heading
	holder.visible = true
	close_b.grab_focus()
	return true


## A yes / cancel question (the shop's "Buy this?"). on_yes is called only when the yes button is pressed.
func confirm(heading: String, text: String, yes_text: String, on_yes: Callable) -> void:
	_reset()
	title_l.text = heading
	text_l.text = text
	text_l.visible = true
	yes_b.text = yes_text
	yes_b.visible = true
	close_b.text = "Cancel"
	_on_yes = on_yes
	holder.visible = true
	close_b.grab_focus()


## Add an empty card above the question of confirm() and return it, for show_item() / show_domino(). Only the card itself:
## no status cards under it (they could make the window taller than the screen) and no links (they would replace the question).
func add_card(item_text_height: float = 0.0):
	var info = load("res://scenes/domino_info.tscn").instantiate()
	info.links_open_popup = false
	info.item_text_height = item_text_height
	row.add_child(info)
	info.cards.visible = false
	return info


## Back to the plain window of cards.
func _reset() -> void:
	holder.theme = UiThemes.build()
	for c in row.get_children():
		row.remove_child(c)
		c.queue_free()
	text_l.visible = false
	yes_b.visible = false
	close_b.text = "Close"
	_on_yes = Callable()


func _yes() -> void:
	var act := _on_yes
	close()
	if act.is_valid():
		act.call()


func is_open() -> bool:
	return holder.visible


func close() -> void:
	holder.visible = false
	_on_yes = Callable()


func _shade_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		close()


func _input(event: InputEvent) -> void:
	if holder.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
