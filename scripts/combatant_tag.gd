extends PanelContainer
## The little box over a character: name, HP bar, shield and statuses, and (for the enemy) its intents.

const DominoText = preload("res://scripts/domino_text.gd")
const Icons = preload("res://scripts/icons.gd")
const StatusPop = preload("res://scripts/status_pop.gd")
const Settings = preload("res://scripts/settings.gd")
const StatusBadge = preload("res://scripts/status_badge.gd")
const FONT = preload("res://fonts/White.fnt")
const ATTACK_COLOR := Color(1.0, 0.4, 0.35)
const HP_SAFE := Color(0.45, 1.0, 0.5)          # HP text: nothing gets through
const HP_HURT := Color(1.0, 0.92, 0.25)         # your shield stops some of it
const HP_OPEN := Color(1.0, 0.3, 0.3)           # nothing of it is stopped
const HP_SHIELDED := Color(0.72, 0.72, 0.76)    # the enemy has shield
const HP_PLAIN := Color.BLACK                   # the enemy has none
const BLOCKED_COLOR := Color(1.0, 0.86, 0.3)      # an attack your shield stops completely

@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_text: Label = %HpText
@onready var preview = %Preview
@onready var status: GridContainer = %Status      # 8 to a row
@onready var intent: RichTextLabel = %Intent


func _ready() -> void:
	hp_text.add_theme_font_override("font", FONT)
	hp_text.add_theme_font_size_override("font_size", 31)
	hp_text.add_theme_constant_override("shadow_offset_x", 2)
	hp_text.add_theme_constant_override("shadow_offset_y", 2)
	tint_hp(Color.WHITE)
	DominoText.setup(intent)
	intent.autowrap_mode = TextServer.AUTOWRAP_OFF
	intent.add_theme_font_override("normal_font", FONT)
	intent.add_theme_font_size_override("normal_font_size", 31)


var entries: Array = []      # the statuses shown now (the HUD makes their cards from these)
var intent_entries: Array = []      # what the enemy will do (cards too)
var _seen = null                    # ids of the statuses last shown; null: nothing to compare with yet


## A new fight: what it starts with does not flash.
func reset_pops() -> void:
	_seen = null


## The cards a click on this tag opens: what is coming first, then the statuses.
func card_entries() -> Array:
	return intent_entries + entries


## Flashes for statuses that came or went since the last time (call before the old icons are thrown away).
func _pop_changes(statuses: Array) -> void:
	var now := statuses.map(func(e): return e.id)
	var before = _seen
	_seen = now
	if before == null or not is_visible_in_tree() or Settings.anim_speed == "instant":
		return
	var badges := status.get_children()
	for i in mini(entries.size(), badges.size()):
		if not now.has(entries[i].id):
			_pop(badges[i], false)
	var added := now.filter(func(id): return not before.has(id))
	if not added.is_empty():
		_pop_added.call_deferred(added)


## (Two frames later: the row is laid out, then the HUD moves it, so only then has a new icon its place.)
func _pop_added(added: Array) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var badges := status.get_children()
	for i in mini(entries.size(), badges.size()):
		if added.has(entries[i].id):
			_pop(badges[i], true)


func _pop(badge: Control, gained: bool) -> void:
	var fx := StatusPop.new()
	fx.setup(gained)
	status.get_parent().add_child(fx)
	fx.global_position = badge.global_position + Vector2(Icons.SIZE, Icons.SIZE) / 2.0


## The colour of the HP numbers, with a shadow that sets them off the bar (light under black text, dark under the rest).
func tint_hp(color: Color) -> void:
	hp_text.add_theme_color_override("font_color", color)
	hp_text.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.5) if color == HP_PLAIN else Color.BLACK)


## statuses is [{id, k, text, name, num}] (shield first), shown as icons with a subscript number. intents is [{parts}] (see
## Game.preview_intents), shown side by side as number and icon.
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
	_pop_changes(statuses)
	entries = statuses
	# one card for the whole plan, names only: the numbers are already on the tag
	intent_entries = []
	if not intents.is_empty():
		intent_entries = [{"id": "intent", "k": intents[0].k, "text": ", ".join(intents.map(func(it): return it.name))}]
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
			# number, then icon, as under your dominoes
			if part.num != "":
				var attack: bool = part.k == "atk" or part.k == "lifeatk"
				if attack:
					intent.push_color(BLOCKED_COLOR if part.blocked else ATTACK_COLOR)
				intent.append_text(part.num + " ")
				if attack:
					intent.pop()
			intent.add_image(Icons.texture(part.k), Icons.size_of(part.k), Icons.size_of(part.k), Color.WHITE, INLINE_ALIGNMENT_CENTER)
	# let the container shrink to fit the new text
	reset_size()
