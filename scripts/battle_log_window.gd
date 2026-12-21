extends PanelContainer
## The whole battle log (battle_log.gd), scrollable: this battle, or every battle of the run (a toggle). Opened from the
## Settings window.

signal closed

const BattleLog = preload("res://scripts/battle_log.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")

var text_l: RichTextLabel
var all_b: Button
var close_b: Button
var _game = null


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(640, 0)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var title := Label.new()
	title.text = "BATTLE LOG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = &"HeadingText"
	box.add_child(title)
	all_b = Button.new()
	all_b.toggle_mode = true
	all_b.text = "Show every battle of this run"
	all_b.toggled.connect(func(_on): _fill())
	box.add_child(all_b)
	text_l = RichTextLabel.new()
	text_l.bbcode_enabled = true
	text_l.scroll_active = true
	text_l.scroll_following = true
	text_l.custom_minimum_size = Vector2(600, 340)
	box.add_child(text_l)
	ScrollPager.attach(text_l)
	close_b = Button.new()
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(120, 32)
	close_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_b.pressed.connect(close)
	box.add_child(close_b)


func open(game) -> void:
	_game = game
	all_b.set_pressed_no_signal(false)
	_fill()
	visible = true


func _fill() -> void:
	text_l.clear()
	var battle: int = 0 if all_b.button_pressed else _game.battle_no
	var body := BattleLog.bbcode(_game.battle_log, battle)
	text_l.append_text(body if body != "" else "[i]Nothing has happened yet.[/i]")


func close() -> void:
	visible = false
	closed.emit()
