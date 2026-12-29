extends PanelContainer
## The little box over a character: name, HP bar, shield and statuses, and (for the enemy) its intents.

const DominoText = preload("res://scripts/domino_text.gd")
const StatusBadge = preload("res://scripts/status_badge.gd")

@onready var title_l: Label = %Title
@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_text: Label = %HpText
@onready var preview = %Preview
@onready var status: HBoxContainer = %Status
@onready var intent: RichTextLabel = %Intent


func _ready() -> void:
	DominoText.setup(intent)
	intent.autowrap_mode = TextServer.AUTOWRAP_OFF


var entries: Array = []      # the statuses shown now (the HUD makes their cards from these)


## statuses is [{id, k, text, name, num}] (shield first), shown as icons with a subscript number. intents is [{k, text}].
## loss is the HP this combatant is about to lose (shown as a dark block on the bar); note is
## shown after the HP when nothing would be lost (for example "blocked").
func show_combatant(title: String, hp: int, max_hp: int, statuses: Array, intents: Array = [], loss: int = 0, note: String = "") -> void:
	title_l.text = title
	title_l.visible = title != ""
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	hp_text.text = "HP %d/%d" % [hp, max_hp]
	if loss > 0:
		hp_text.text += "  -%d" % loss
	elif note != "":
		hp_text.text += "  " + note
	preview.set_preview(hp, max_hp, loss)
	entries = statuses
	for c in status.get_children():
		status.remove_child(c)
		c.queue_free()
	for e in statuses:
		var badge := StatusBadge.new()
		badge.setup(e.k, e.get("num", ""))
		status.add_child(badge)
	intent.clear()
	intent.visible = intents.size() > 0
	for it in intents:
		DominoText.icon_line(intent, it.k, it.text)
	# let the container shrink to fit the new text
	reset_size()
