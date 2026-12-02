extends VBoxContainer
## THE domino card, in its FULL size: the name, a big picture of the domino, then what it is (rarity, type, one line for
## each pip, what it does, the play condition) and, when Settings.show_status_info is on, one card under it for every status
## the domino uses. Used wherever a domino is described: the HUD (the selected or hovered domino of your hand), the stack
## window, the library and the choice window (discard, reroll, upgrade, remove, rewards).
##
## The numbers come from the game: in a battle (index = the hand position) they include your statuses and the target's;
## outside a battle there are none, so the default values show. show_item() also takes an artifact or weapon and a
## {text} dictionary (a reward slot), which have no picture.

const DominoArt = preload("res://scripts/domino_art.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Glossary = preload("res://scripts/glossary.gd")
const Settings = preload("res://scripts/settings.gd")

@onready var title: Label = %Title
@onready var pic_box: CenterContainer = %PicBox
@onready var flat = %Flat
@onready var text: RichTextLabel = %InfoText
@onready var cards: VBoxContainer = %Cards
@onready var cost_l: Label = %Cost


func _ready() -> void:
	DominoText.setup(text)


## index is the hand position of d (so "not met" can show), or -1 when d is not in the hand.
## compare is the same domino before a level change: what is different on d is tinted (green for a level up, red for down).
## cost >= 0 adds a line "Cost: N gems" (the shop).
func show_domino(game, d, index: int = -1, compare = null, cost: int = -1) -> void:
	title.visible = true
	title.text = d.display_name()
	title.remove_theme_color_override("font_color")
	if compare != null and compare.display_name() != d.display_name():
		title.add_theme_color_override("font_color", DominoText.UP_TINT if d.level() >= compare.level() else DominoText.DOWN_TINT)
	pic_box.visible = true
	flat.set_domino(d.a, d.b, 0.0, false, DominoArt.sides(d))
	DominoText.fill(text, game, d, index, false, true, compare)
	_cost(cost)
	_status_cards(Glossary.for_domino(d))


## A domino, an artifact or weapon, or a {text} dictionary.
func show_item(game, item, index: int = -1, compare = null, cost: int = -1) -> void:
	if not (item is Dictionary) and "specs" in item:
		show_domino(game, item, index, compare, cost)
		return
	_cost(cost)
	title.visible = false
	pic_box.visible = false
	if item is Dictionary:
		text.clear()
		text.append_text(str(item.get("text", "")))
	else:
		DominoText.fill_relic(text, item)
	_status_cards([])


func _cost(cost: int) -> void:
	cost_l.visible = cost >= 0
	cost_l.text = "Cost: %d gem%s" % [cost, "" if cost == 1 else "s"]


func _status_cards(ids: Array) -> void:
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	if not Settings.show_status_info:
		return
	for id in ids:
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rt := RichTextLabel.new()
		DominoText.setup(rt)
		rt.custom_minimum_size = Vector2(250, 0)
		DominoText.fill_status(rt, id)
		card.add_child(rt)
		cards.add_child(card)
