extends ScrollContainer
## The cards of a combatant's intents and statuses, like the ones under a domino card. Opened by clicking their tag.
## One column; past MAX_HEIGHT it scrolls.

const DominoText = preload("res://scripts/domino_text.gd")
const Glossary = preload("res://scripts/glossary.gd")
const WIDTH := 190
const MAX_HEIGHT := 300.0        # game px (600 on a 1080p screen)
## Statuses the glossary has no entry for (an entry there would also turn their names into keywords in every description).
const OWN := {
	"fidgety": "Cannot play two dominoes of the same kind in one turn",
	"restraint": "Can only play this many attacks in a turn",
	"quiver": "A Phantom Arrow goes into the hand each turn for every stack",
}

## What each kind of intent does (Game.intent_text).
const INTENTS := {
	"atk": "Attacks you. Your shield takes the damage first",
	"lifeatk": "Attacks you. You lose a life if any of it gets through your shield",
	"blk": "Gains this much shield",
	"discH": "You discard a domino from your hand",
	"mill": "You discard the top of your stack and get a Garbage",
	"junk": "Garbage dominoes go into your stack",
	"draw": "It draws dominoes",
	"drawattack": "It draws attack dominoes",
	"drawUntil": "It draws until it holds this many",
	"tutor": "It picks dominoes out of its stack",
	"lookPick": "It looks at the top of its stack and draws from it",
	"gain": "It gains energy",
	"maxs": "Its max shield goes up",
	"heal": "It heals",
}

var list := VBoxContainer.new()
var _key := []


func _init() -> void:
	visible = false
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(list)


## As tall as the cards, up to MAX_HEIGHT. (Card heights are only known after layout, so the HUD calls this while open.)
func fit() -> void:
	var need := list.get_combined_minimum_size()
	var scrolls := need.y > MAX_HEIGHT
	size = Vector2(need.x + (get_v_scroll_bar().get_combined_minimum_size().x if scrolls else 0.0), minf(need.y, MAX_HEIGHT))


## entries as on the tag (see combatant_tag.gd).
func show_entries(entries: Array) -> void:
	var key := entries.map(func(e): return [e.id, e.get("num", ""), e.get("text", "")])
	if key == _key and visible:
		return
	_key = key
	scroll_vertical = 0
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for e in entries:
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_PASS      # (dragging a card scrolls the list)
		var rt := RichTextLabel.new()
		DominoText.setup(rt)
		rt.mouse_filter = Control.MOUSE_FILTER_PASS
		rt.custom_minimum_size = Vector2(WIDTH, 0)
		if e.id == "intent":
			rt.add_theme_font_override("normal_font", DominoText.GLOSSARY_FONT)
			DominoText.add_icon(rt, e.k)
			rt.append_text(" [color=%s]Next: %s[/color]\n%s" % [Glossary.KEYWORD_COLOR, e.text, INTENTS.get(e.k, "")])
		elif Glossary.ENTRIES.has(e.id):
			DominoText.fill_status(rt, e.id)
		else:
			rt.add_theme_font_override("normal_font", DominoText.GLOSSARY_FONT)
			DominoText.add_icon(rt, e.k)
			rt.append_text(" [color=%s]%s[/color] - %s" % [Glossary.KEYWORD_COLOR, str(e.id).capitalize(), OWN.get(e.id, "")])
		if e.id != "intent" and e.get("num", "") != "":
			rt.append_text("\nNow: %s" % e.num)
		card.add_child(rt)
		list.add_child(card)
	visible = true
	fit()
