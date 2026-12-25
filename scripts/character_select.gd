extends Control
## "New game": the busts of the classes side by side. The one under the pointer (or with focus) gets the glowing yellow
## outline of a playable domino and is named at the top; a click picks it. It only says what was picked.

signal chosen(id: String)
signal cancelled

const Characters = preload("res://scripts/characters.gd")
const Outline = preload("res://scripts/domino_outline.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const BUST_SIZE := Vector2(260, 340)

var heading: Label
var info: Label
var cards := {}           # id -> the Button
var outlines := {}        # id -> the outline behind it
var highlighted := ""
var bg: ColorRect


func _ready() -> void:
	# offsets too: with the anchors alone a control made in code stays 0 x 0, so nothing behind it is covered
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	bg = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	heading = _label(box, &"DisplayHeading")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	box.add_child(row)
	for id in Characters.LIST:
		_card(row, id)
	info = _label(box)
	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(160, 34)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func():
		visible = false
		cancelled.emit())
	box.add_child(back)
	visible = false


func _label(parent: Control, variation: StringName = &"") -> Label:
	var l := Label.new()
	l.theme_type_variation = variation
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _card(parent: Control, id: String) -> void:
	var hero = Characters.hero(id)
	var card := Button.new()
	card.flat = true
	card.custom_minimum_size = BUST_SIZE
	parent.add_child(card)
	var picture := TextureRect.new()
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(hero.bust_path()):
		picture.texture = load(hero.bust_path())
	card.add_child(picture)
	if picture.texture == null:        # no picture yet: the name stands in for it
		card.text = hero.title
	var outline = Outline.new()
	outline.visible = false
	card.add_child(outline)
	cards[id] = card
	outlines[id] = outline
	card.mouse_entered.connect(highlight.bind(id))
	card.focus_entered.connect(highlight.bind(id))
	card.mouse_exited.connect(func():
		if highlighted == id:
			highlight(""))
	card.pressed.connect(func():
		visible = false
		chosen.emit(id))


## "" = nobody is highlighted.
func highlight(id: String) -> void:
	highlighted = id
	for other in outlines:
		var card: Control = cards[other]
		var s: Vector2 = card.size
		var style: Dictionary = {}
		if other == id:
			style = Outline.PLAYABLE.duplicate()
			style["hollow"] = true
		outlines[other].show_outline(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), style)
	var hero = Characters.hero(id) if id != "" else null
	heading.text = hero.title if hero != null else "Choose your character"
	info.text = hero.blurb if hero != null else " "


func open() -> void:
	bg.color = UiThemes.pal().clear
	visible = true
	highlight("")
