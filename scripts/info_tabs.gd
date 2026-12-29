extends HBoxContainer
## The tabs of the Info window: the stack, hint and inventory windows each carry a copy, so they act as one window.
## Hidden when a window is opened by itself (the map and the screen between battles).

signal picked(tab: String)

const TABS := {"draw": "Draw pile", "discard": "Discard pile", "hint": "Hint", "inventory": "Inventory"}

var buttons := {}


func _init() -> void:
	visible = false
	for id in TABS:
		var b := Button.new()
		b.text = TABS[id]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 28)
		b.pressed.connect(func(): picked.emit(id))
		add_child(b)
		buttons[id] = b


func show_tab(current: String, draw_count: int, discard_count: int, hint_ok: bool) -> void:
	visible = true
	buttons.draw.text = "%s (%d)" % [TABS.draw, draw_count]
	buttons.discard.text = "%s (%d)" % [TABS.discard, discard_count]
	buttons.hint.disabled = not hint_ok
	for id in buttons:
		buttons[id].set_pressed_no_signal(id == current)
