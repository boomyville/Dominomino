extends Node
## Autoload. Does the wheel scrolling of every list and text box itself, so one notch moves a fixed number of pixels times
## Settings.scroll_speed. Godot's own step is a share of the page for EVERY wheel event, and some mice and browsers send a
## burst of events for one notch, which threw a list pages down. A burst counts as one notch here.
## It listens to gui_input, which comes before a control's own handling, and accepts the event so that handling is skipped.
## A drop-down list (PopupMenu: "Pick columns", the filters) is its own window and its controls do not see the wheel
## that way, so it is taken from the window's input.
## Dragging with a finger is left alone.

const Settings = preload("res://scripts/settings.gd")

const STEP := 60.0       # pixels for one notch at 100%
const WINDOW_MS := 8      # events closer than this are one notch sent twice; a fast spin is slower than it

var _used := {}          # scroll bar id -> [start of its window (msec), share of a notch used, direction]


func _ready() -> void:
	get_tree().node_added.connect(_hook)


func _hook(node: Node) -> void:
	if node is PopupMenu:
		var on_popup := _on_popup_input.bind(node)
		if not node.window_input.is_connected(on_popup):
			node.window_input.connect(on_popup)
	elif node is ScrollContainer or node is RichTextLabel or node is ScrollBar:
		var on := _on_input.bind(node)
		if not node.gui_input.is_connected(on):      # (a node moved to another parent is "added" again)
			node.gui_input.connect(on)


func _input(event: InputEvent) -> void:
	if event is InputEventPanGesture:      # (touchpads that send swipes instead of wheel notches)
		event.delta *= Settings.scroll_speed


func _on_input(event: InputEvent, node: Control) -> void:
	if _turn(event, node):
		node.accept_event()


func _on_popup_input(event: InputEvent, menu: PopupMenu) -> void:
	var scroller := _popup_scroller(menu)
	if scroller != null and _turn(event, scroller):
		menu.set_input_as_handled()


## The list inside a drop-down (it is not a child the scripts can name).
func _popup_scroller(node: Node) -> ScrollContainer:
	for c in node.get_children(true):
		if c is ScrollContainer:
			return c
		var found := _popup_scroller(c)
		if found != null:
			return found
	return null


## Scroll `node` for a wheel event. True if the event was used.
func _turn(event: InputEvent, node: Control) -> bool:
	if not (event is InputEventMouseButton and event.pressed):
		return false
	var b: int = event.button_index
	if b < MOUSE_BUTTON_WHEEL_UP or b > MOUSE_BUTTON_WHEEL_RIGHT:
		return false
	var sideways: bool = b >= MOUSE_BUTTON_WHEEL_LEFT or event.shift_pressed
	var bar := _bar_of(node, sideways)
	if bar == null or bar.max_value - bar.page <= 0.5:
		return false                       # nothing to scroll here: let it go on to the control behind
	var dir := -1.0 if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_LEFT else 1.0
	if (dir < 0 and bar.value <= bar.min_value) or (dir > 0 and bar.value >= bar.max_value - bar.page):
		return false
	var now := Time.get_ticks_msec()
	var id := bar.get_instance_id()
	var slot: Array = _used.get(id, [0, 0.0, 0.0])
	if now - slot[0] >= WINDOW_MS or slot[2] != dir:
		slot = [now, 0.0, dir]
	var notch: float = event.factor if event.factor > 0.0 else 1.0     # (some platforms send 0 for "one notch")
	var take := minf(notch, 1.0 - slot[1])
	slot[1] += take
	_used[id] = slot
	bar.value += dir * take * STEP * Settings.scroll_speed
	return true


## The bar a wheel turn moves: the other way round when only that one can scroll.
func _bar_of(node: Control, sideways: bool) -> ScrollBar:
	if node is ScrollBar:
		return node
	if node is RichTextLabel:
		return node.get_v_scroll_bar() if node.scroll_active else null
	var v: ScrollBar = node.get_v_scroll_bar() if node.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED else null
	var h: ScrollBar = node.get_h_scroll_bar() if node.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED else null
	var first := h if sideways else v
	var second := v if sideways else h
	if first != null and first.max_value - first.page > 0.5:
		return first
	return second
