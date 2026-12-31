extends VBoxContainer
## THE domino card, in its FULL size: the name, a big picture of the domino, then what it is (rarity, type, one line for
## each pip, what it does, the play condition) and, when Settings.show_status_cards is on, one card under it for every status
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
const UiThemes = preload("res://scripts/ui_themes.gd")
const DominoModal = preload("res://scripts/domino_modal.gd")

## Names of dominoes in the text (a weapon's) are links: a click opens a window with the cards of the dominoes the weapon adds
## (domino_modal.gd). Off inside such a window.
var links_open_popup := true
## Each effect of a domino is a link "fx:<index>" (the "Create a domino" window: a click changes its number).
var link_effects := false
## Cards shown side by side (the choice window) grow with the text of an artifact or weapon instead of scrolling it.
var fit_items := false
var _game = null
var _relic = null              # the weapon or artifact shown now (the links belong to it)

@onready var title: Label = %Title
@onready var pic_box: CenterContainer = %PicBox
@onready var flat = %Flat
@onready var text: RichTextLabel = %InfoText
@onready var cards: Container = %Cards
@onready var cost_l: Label = %Cost
@onready var card: PanelContainer = $Card

## The card's border: red for an attack, green for a skill, grey for a domino that does nothing (garbage).
const UNAFFORDABLE := Color(1.0, 0.35, 0.35)       # a price you cannot pay (the shop)
const TYPE_BORDER :={"attack": Color(0.9, 0.3, 0.3), "skill": Color(0.35, 0.8, 0.4), "none": Color(0.6, 0.6, 0.66)}


## The card is small and always the same size: TEXT_LINES lines of text, CARD_WIDTH wide. A domino that needs more than
## that to say what it does is too complicated.
const TEXT_LINES := 5
const BORDER_WIDTH := 3.0
const CARD_WIDTH := 190


## Where there is room (the shop), an artifact or weapon (no picture, no title) can have a taller text box: its height in
## pixels, or 0 to keep the usual TEXT_LINES. Set it before the first show_item().
var item_text_height := 0.0
## The HUD's card (set_compact): little padding, wide, one column of thin keyword cards without the category ones.
var compact := false
const COMPACT_WIDTH := 240
var _domino_text_h := 0.0
var border_color := Color.TRANSPARENT


func _ready() -> void:
	card.theme_type_variation = &"WindowPanel"
	card.draw.connect(_draw_border)
	DominoText.setup(text)
	text.fit_content = false                 # (setup makes it as tall as its text: the card must not change size)
	text.scroll_active = true
	var line_h := text.get_theme_font("normal_font").get_height(text.get_theme_font_size("normal_font_size")) + text.get_theme_constant("line_separation")
	_domino_text_h = TEXT_LINES * line_h + 4.0
	text.custom_minimum_size = Vector2(CARD_WIDTH, _domino_text_h)
	text.mouse_filter = Control.MOUSE_FILTER_PASS      # so the links can be hovered and clicked
	text.meta_hover_started.connect(func(_meta): text.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND)
	text.meta_hover_ended.connect(func(_meta): text.mouse_default_cursor_shape = Control.CURSOR_ARROW)
	text.meta_clicked.connect(_link_clicked)


## For the battle screen, where the card shares the left side with the board and the hand. Call once, after _ready().
func set_compact() -> void:
	compact = true
	title.custom_minimum_size.y = 0.0
	flat.custom_minimum_size.y = 24.0 * flat.zoom + 2.0      # (no empty strip above and below the picture)
	$Card/Box.add_theme_constant_override("separation", 4)
	add_theme_constant_override("separation", 2)
	cards.add_theme_constant_override("separation", 1)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	text.custom_minimum_size.x = COMPACT_WIDTH
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE      # (the card lies over the board: clicks go through)
	move_child(cards, 0)          # the keyword cards above, the domino card next to its domino


## A thin frame with hardly any padding, for the compact keyword cards.
func _thin_box() -> StyleBoxFlat:
	var p: Dictionary = UiThemes.pal()
	var sb := StyleBoxFlat.new()
	sb.bg_color = p.panel
	sb.border_color = p.border
	sb.set_border_width_all(1)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	return sb


## A name of a domino in a weapon's text was clicked: the window with the cards of the dominoes the weapon adds.
func _link_clicked(meta) -> void:
	if links_open_popup and _game != null:
		DominoModal.open_link(get_tree(), _game, str(meta), _relic)


## The domino as it would be after a change ("upgrade", "downgrade" or "uptick"): a copy, for the card shown next to the
## current one so the player sees what the change does.
static func after_change(d, change: String):
	var c = d.copy()
	match change:
		"upgrade":
			c.upgrade()
		"downgrade":
			c.downgrade()
		"uptick":
			c.uptick()
	return c


## index is the hand position of d (so "not met" can show), or -1 when d is not in the hand.
## compare is the same domino before a level change: what is different on d is tinted (green for a level up, red for down).
## cost >= 0 adds a line "Cost: N gems" (the shop).
func show_domino(game, d, index: int = -1, compare = null, cost: int = -1) -> void:
	_game = game
	_relic = null
	text.fit_content = compact
	text.scroll_active = not compact
	text.custom_minimum_size.y = 0.0 if compact else _domino_text_h
	title.visible = true
	title.text = d.display_name()
	DominoArt.tint_name(title, d)
	pic_box.visible = true
	_border("attack" if d.type() == "attack" else ("skill" if not d.data.effects.is_empty() else "none"))
	flat.set_domino(d.a, d.b, 0.0, false, DominoArt.sides(d))
	text.set_meta("icons", [])
	DominoText.fill(text, game, d, index, false, true, compare, link_effects)
	_cost(cost)
	_status_cards(Glossary.for_domino(d, _keywords()))


## A domino, an artifact or weapon, or a {text} dictionary.
func show_item(game, item, index: int = -1, compare = null, cost: int = -1) -> void:
	_game = game
	if not (item is Dictionary) and "specs" in item:
		show_domino(game, item, index, compare, cost)
		return
	_cost(cost)
	_border("")
	title.visible = false
	pic_box.visible = false
	text.custom_minimum_size.y = item_text_height if item_text_height > 0.0 else _domino_text_h
	text.fit_content = fit_items            # (the card is as tall as the text, whatever it says)
	text.scroll_active = not fit_items
	_relic = null
	if item is Dictionary:
		text.clear()
		text.append_text(str(item.get("text", "")))
	else:
		_relic = item
		text.set_meta("icons", [])
		DominoText.fill_relic(text, item)
	_status_cards(Glossary.for_relic(item, Glossary.keywords(DominoText.linked_text(item))) if _relic != null else [])


## Outline the card in the colour of its type ("" = no outline). The panel underneath stays the theme's own window.
func _border(kind: String) -> void:
	border_color = TYPE_BORDER.get(kind, Color.TRANSPARENT)
	card.queue_redraw()


func _draw_border() -> void:
	if border_color.a > 0.0:
		card.draw_rect(Rect2(Vector2.ZERO, card.size).grow(-BORDER_WIDTH / 2.0), border_color, false, BORDER_WIDTH)


func _cost(cost: int) -> void:
	cost_l.visible = cost >= 0
	cost_l.text = "Cost: %d gem%s" % [cost, "" if cost == 1 else "s"]
	cost_l.remove_theme_color_override("font_color")


## Tint the cost line red (the shop, when you cannot pay), or back to normal. Call after show_item()/show_domino().
func mark_cost_affordable(affordable: bool) -> void:
	if affordable:
		cost_l.remove_theme_color_override("font_color")
	else:
		cost_l.add_theme_color_override("font_color", UNAFFORDABLE)


## The keywords of what the text says now (Fury, Shield, Thorns ...): each gets a card.
func _keywords() -> Array:
	return Glossary.keywords(text.get_parsed_text(), text.get_meta("icons", []))


func _status_cards(ids: Array) -> void:
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	for id in ids:
		if compact and Glossary.CATEGORY_IDS.has(id):
			continue      # (contact, non-contact, melee: not worth the room in battle)
		if not Settings.show_status_cards and not Glossary.always(id):
			continue
		var card := PanelContainer.new()
		if compact:
			card.add_theme_stylebox_override("panel", _thin_box())
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rt := RichTextLabel.new()
		DominoText.setup(rt)
		rt.custom_minimum_size = Vector2(COMPACT_WIDTH if compact else CARD_WIDTH, 0)
		DominoText.fill_status(rt, id)
		card.add_child(rt)
		cards.add_child(card)
