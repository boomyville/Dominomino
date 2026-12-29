extends GridContainer
## The cards of a combatant's statuses, like the ones under a domino card. Opened by clicking their tag.

const DominoText = preload("res://scripts/domino_text.gd")
const Glossary = preload("res://scripts/glossary.gd")
const WIDTH := 190
## Statuses the glossary has no entry for (an entry there would also turn their names into keywords in every description).
const OWN := {
	"fidgety": "Cannot play two dominoes of the same kind in one turn",
	"restraint": "Can only play this many attacks in a turn",
	"quiver": "A Phantom Arrow goes into the hand each turn for every stack",
}

var _key := []


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## entries as on the tag (see combatant_tag.gd).
func show_entries(entries: Array) -> void:
	var key := entries.map(func(e): return [e.id, e.get("num", "")])
	if key == _key and visible:
		return
	_key = key
	for c in get_children():
		remove_child(c)
		c.queue_free()
	columns = 2 if entries.size() > 4 else 1
	for e in entries:
		var card := PanelContainer.new()
		var rt := RichTextLabel.new()
		DominoText.setup(rt)
		rt.custom_minimum_size = Vector2(WIDTH, 0)
		if Glossary.ENTRIES.has(e.id):
			DominoText.fill_status(rt, e.id)
		else:
			rt.add_theme_font_override("normal_font", DominoText.GLOSSARY_FONT)
			DominoText.add_icon(rt, e.k)
			rt.append_text(" [color=%s]%s[/color] - %s" % [Glossary.KEYWORD_COLOR, str(e.id).capitalize(), OWN.get(e.id, "")])
		if e.get("num", "") != "":
			rt.append_text("\nNow: %s" % e.num)
		card.add_child(rt)
		add_child(card)
	visible = true
	reset_size()
