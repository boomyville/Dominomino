extends PanelContainer
## The little box over a character: name, HP bar, shield and statuses, and (for the enemy) its intents.

const DominoText = preload("res://scripts/domino_text.gd")
const Icons = preload("res://scripts/icons.gd")
const StatusBadge = preload("res://scripts/status_badge.gd")
const FONT = preload("res://fonts/White.fnt")
const ATTACK_COLOR := Color(1.0, 0.4, 0.35)
const BLOCKED_COLOR := Color(1.0, 0.86, 0.3)      # an attack your shield stops completely

@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_text: Label = %HpText
@onready var preview = %Preview
@onready var status: GridContainer = %Status      # 8 to a row
@onready var intent: RichTextLabel = %Intent


func _ready() -> void:
	DominoText.setup(intent)
	intent.autowrap_mode = TextServer.AUTOWRAP_OFF
	intent.add_theme_font_override("normal_font", FONT)
	intent.add_theme_font_size_override("normal_font_size", 31)


var entries: Array = []      # the statuses shown now (the HUD makes their cards from these)


## statuses is [{id, k, text, name, num}] (shield first), shown as icons with a subscript number. intents is [{parts}] (see
## Game.preview_intents), shown side by side as icon and number.
## loss is the HP this combatant is about to lose (shown as a dark block on the bar); note is
## shown after the HP when nothing would be lost (for example "blocked").
func show_combatant(hp: int, max_hp: int, statuses: Array, intents: Array = [], loss: int = 0, note: String = "") -> void:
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
	var first := true
	for it in intents:
		for part in it.parts:
			if not first:
				intent.append_text("   ")
			first = false
			intent.add_image(Icons.texture(part.k), Icons.size_of(part.k), Icons.size_of(part.k), Color.WHITE, INLINE_ALIGNMENT_CENTER)
			if part.num == "":
				continue
			var attack: bool = part.k == "atk" or part.k == "lifeatk"
			if attack:
				intent.push_color(BLOCKED_COLOR if part.blocked else ATTACK_COLOR)
			intent.append_text(" " + part.num)
			if attack:
				intent.pop()
	# let the container shrink to fit the new text
	reset_size()
