extends CanvasLayer
## Keyboard and controller play (bindings: keybinds.gd). main.gd adds it. The left stick works as the four directions.
##   In a battle   a number picks a domino and puts a cursor on the board: arrows move it, Rotate turns it, OK places it, Cancel
##                 takes it back. Left / right walk through the hand, OK takes the highlighted domino to the board.
##                 Next pane goes to the buttons of the battle screen.
##   In a window   arrows walk the buttons of the window on top (a yellow frame), OK presses, Cancel closes, Next pane goes to the
##                 next scrolling list, page up / down scroll it.
## It works on whatever buttons a window has, so a new window needs nothing here.

const Keybinds = preload("res://scripts/keybinds.gd")
const Game = preload("res://scripts/game.gd")
const CLOSE_TEXTS := ["close", "back", "cancel", "no", "x"]      # Cancel presses these, never Skip or Leave (they cost something)
const DONE_TEXTS := ["continue", "ok"]                           # OK with nothing highlighted presses these
const REPEATS := ["up", "down", "left", "right", "page_up", "page_down"]     # a held key repeats these only
const STICK_ON := 0.6            # a stick or trigger counts as pressed past this ...
const STICK_OFF := 0.4           # ... and as let go under this
const REPEAT_WAIT := 0.4         # held on a controller: the first repeat, then one every REPEAT_STEP
const REPEAT_STEP := 0.12

class Frame extends Control:
	var rects: Array = []      # [[Rect2, Color]]

	func _draw() -> void:
		for r in rects:
			draw_rect(r[0].grow(2.0), r[1], false, 2.0)

var main
var current: Control = null      # the highlighted button, slider or field
var pane: Control = null         # the scrolling list page up / down move
var bar := false                 # in a battle: the arrows are on the screen's buttons
var _cursor_at := Vector2(-1, -1)
var _frame: Frame
var _axis_held := {}             # axis -> the direction it is pushed (-1, 1)
var _held := 0                   # the controller code being held, for repeats
var _wait := 0.0


func _ready() -> void:
	layer = 127
	_frame = Frame.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_frame)
	# Godot's own popups (the lists of an option button) listen to ui_accept / ui_cancel, which have no controller button
	for pair in [["ui_accept", "confirm"], ["ui_cancel", "cancel"]]:
		var e := InputEventJoypadButton.new()
		e.button_index = Keybinds.PAD_DEFAULTS[pair[1]] - Keybinds.PAD
		e.device = -1
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)


func _process(delta: float) -> void:
	if _held != 0:
		_wait -= delta
		if _wait <= 0.0:
			_wait = REPEAT_STEP
			handle(Keybinds.action_of(_held))
	var rects := []
	if current != null and is_instance_valid(current) and current.is_visible_in_tree():
		rects.append([_screen_rect(current), Color(1.0, 0.85, 0.2)])
	else:
		current = null
	if pane != null and is_instance_valid(pane) and pane.is_visible_in_tree():
		rects.append([_screen_rect(pane), Color(1.0, 0.85, 0.2, 0.45)])
	else:
		pane = null
	if rects != _frame.rects:
		_frame.rects = rects
		_frame.queue_redraw()


func _screen_rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)


func clear() -> void:
	current = null
	pane = null
	bar = false


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		clear()
		return
	if event is InputEventJoypadButton:
		var code: int = Keybinds.PAD + event.button_index
		if event.pressed:
			_pad_press(code)
		elif _held == code:
			_held = 0
		return
	if event is InputEventJoypadMotion:
		_stick(event)
		return
	if not (event is InputEventKey) or not event.pressed:
		return
	Keybinds.using_pad = false
	if Keybinds.capture.is_valid():
		if not event.echo:
			var waiting := Keybinds.capture
			Keybinds.capture = Callable()
			waiting.call(event.keycode)
		get_viewport().set_input_as_handled()
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:       # typing: only Escape is ours, it leaves the field
		if event.keycode == KEY_ESCAPE:
			focus.release_focus()
			get_viewport().set_input_as_handled()
		return
	var action := Keybinds.action_of(event.keycode)
	if action == "":
		return
	if event.echo and not REPEATS.has(action):
		get_viewport().set_input_as_handled()
		return
	if handle(action):
		get_viewport().set_input_as_handled()


func _pad_press(code: int) -> void:
	Keybinds.using_pad = true
	if Keybinds.capture.is_valid():
		var waiting := Keybinds.capture
		Keybinds.capture = Callable()
		waiting.call(code)
		get_viewport().set_input_as_handled()
		return
	var action := Keybinds.action_of(code)
	if action == "":
		return
	var focus := get_viewport().gui_get_focus_owner()
	if (focus is LineEdit or focus is TextEdit) and action == "cancel":
		focus.release_focus()
		get_viewport().set_input_as_handled()
		return
	if REPEATS.has(action):
		_held = code
		_wait = REPEAT_WAIT
	if handle(action):
		get_viewport().set_input_as_handled()


## The left stick is the four directions, the triggers are buttons.
func _stick(event: InputEventJoypadMotion) -> void:
	var axis: int = event.axis
	var trigger := axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT
	if not (trigger or axis == JOY_AXIS_LEFT_X or axis == JOY_AXIS_LEFT_Y):
		return
	get_viewport().set_input_as_handled()      # (or Godot's own focus moves as well)
	var side := int(signf(event.axis_value))
	var was: int = _axis_held.get(axis, 0)
	if was != 0 and (absf(event.axis_value) < STICK_OFF or side != was):
		_axis_held.erase(axis)
		if _held == _axis_code(axis, was):
			_held = 0
		was = 0
	if was == 0 and absf(event.axis_value) > STICK_ON:
		_axis_held[axis] = side
		_pad_press(_axis_code(axis, side))


## A stick direction acts as the D-pad button of that direction, so it follows its binding.
func _axis_code(axis: int, side: int) -> int:
	if axis == JOY_AXIS_LEFT_X:
		return Keybinds.PAD + (JOY_BUTTON_DPAD_LEFT if side < 0 else JOY_BUTTON_DPAD_RIGHT)
	if axis == JOY_AXIS_LEFT_Y:
		return Keybinds.PAD + (JOY_BUTTON_DPAD_UP if side < 0 else JOY_BUTTON_DPAD_DOWN)
	return Keybinds.PAD + Keybinds.AXIS + axis


## True when the key did something (else it goes on to whoever wants it).
func handle(action: String) -> bool:
	var top: Node = top_window()
	if action == "menu":
		var w = main.hud.settings_window
		if top == w:
			clear()
			w.close()
		elif top == null or top == main.hud.title_screen:
			if main.drag != null and main.drag.has("kb"):
				main.drag = null
				main._refresh_ui()
			clear()
			main.hud.open_settings()
		return true
	if top != null:
		bar = false
		return _menu(top, action)
	if not main.game.in_battle or main.game.ended or main.intro:
		return false
	if bar:
		if action == "next_pane" or action == "cancel":
			clear()
			return true
		return _menu(main.hud, action)
	return _battle(action)


# ---- which window is on top -----------------------------------------------

## The window that has the keyboard, null on the battle screen.
func top_window() -> Node:
	var tree := get_tree()
	for n in tree.get_nodes_in_group("keyboard_overlay"):
		if n.visible and n.get_parent().visible:
			return n
	# windows added to the root over the game: the creator, studios, editors, the card window
	var kids := tree.root.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var n: Node = kids[i]
		if n == main or n == tree.current_scene or not (n is CanvasLayer or n is Control):
			continue
		if "holder" in n:
			if n.holder.visible:
				for inner in ["rand_holder", "pop_holder", "sim_window"]:
					if inner in n and n.get(inner) != null and n.get(inner).visible:
						return n.get(inner)
				return n.holder
		elif n is CanvasLayer and n.get_child_count() > 0 and n.get_child(0) is Control:
			if n.visible and n.get_child(0).visible:
				return n.get_child(0)
	var hud = main.hud
	if hud.character_select.visible:
		return hud.character_select
	if hud.modal_layer.visible:
		var centred: Node = hud.modal_layer.get_node("Centered")
		for i in range(centred.get_child_count() - 1, -1, -1):
			if centred.get_child(i).visible:
				return centred.get_child(i)
		for w in [hud.map_window, hud.intermission_window]:
			if w.visible:
				return w
	if hud.title_screen.visible:
		return hud.title_screen
	for w in [hud.game_over, hud.reward_window, hud.pick_window, hud.event_window]:
		if w.visible:
			return w
	return null


# ---- windows ---------------------------------------------------------------

func _find(node: Node, out: Array, test: Callable) -> void:
	if (node is CanvasItem or node is CanvasLayer) and not node.visible:
		return
	if node is Window:
		return
	if test.call(node):
		out.append(node)
	for c in node.get_children():
		_find(c, out, test)


func _usable(n: Node) -> bool:
	if n is BaseButton:
		if n.disabled or n.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			return false
		# (a node of the map that cannot be walked to)
		return not (n is TextureButton and n.mouse_default_cursor_shape == Control.CURSOR_ARROW)
	return n is Slider or n is LineEdit or n is TextEdit


func targets(root: Node) -> Array:
	var out := []
	_find(root, out, _usable)
	return out


func panes(root: Node) -> Array:
	var out := []
	_find(root, out, func(n): return (n is ScrollContainer or (n is RichTextLabel and n.scroll_active)) and _overflows(n))
	return out


func _overflows(n: Control) -> bool:
	for b in [n.get_v_scroll_bar(), n.get_h_scroll_bar() if n is ScrollContainer else null]:
		if b != null and b.max_value - b.page > 1.0:
			return true
	return false


func _menu(root: Node, action: String) -> bool:
	if current != null and (not is_instance_valid(current) or not root.is_ancestor_of(current) or not current.is_visible_in_tree()):
		current = null
	if pane != null and (not is_instance_valid(pane) or not root.is_ancestor_of(pane)):
		pane = null
	match action:
		"up":
			_move(root, Vector2.UP)
		"down":
			_move(root, Vector2.DOWN)
		"left", "right":
			var dir := -1 if action == "left" else 1
			if current is Slider:
				current.value += dir * maxf(current.step, (current.max_value - current.min_value) / 20.0)
			else:
				_move(root, Vector2(dir, 0))
		"confirm":
			_press(root)
		"cancel":
			for b in targets(root):
				if b is Button and CLOSE_TEXTS.has(b.text.strip_edges().to_lower()):
					current = null
					b.pressed.emit()
					return true
			return false         # (windows with their own Escape handling still get the key)
		"next_pane":
			_next_pane(root)
		"page_up":
			_scroll(root, -1)
		"page_down":
			_scroll(root, 1)
		_:
			return false
	return true


func _highlight(c: Control) -> void:
	current = c
	if c == null:
		return
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			p.ensure_control_visible(c)
			pane = p if _overflows(p) else pane
			break
		p = p.get_parent()
	c.mouse_entered.emit()         # rows and cards show their info as they do under the pointer


func _move(root: Node, dir: Vector2) -> void:
	var list := targets(root)
	if list.is_empty():
		_scroll(root, int(dir.x + dir.y))
		return
	if current == null:
		_highlight(list[0])
		return
	var from := _screen_rect(current).get_center()
	var best: Control = null
	var best_score := INF
	var wrap: Control = null
	var wrap_score := INF
	for c in list:
		if c == current:
			continue
		var d: Vector2 = _screen_rect(c).get_center() - from
		var along := d.dot(dir)
		var across := absf(d.dot(dir.orthogonal()))
		if along > 1.0:
			if along + across * 3.0 < best_score:
				best_score = along + across * 3.0
				best = c
		elif along < -1.0 and along + across * 3.0 < wrap_score:        # nothing that way: round to the far end
			wrap_score = along + across * 3.0
			wrap = c
	if best != null:
		_highlight(best)
	elif wrap != null:
		_highlight(wrap)


func _press(root: Node) -> void:
	if current == null:
		var list := targets(root)
		var done := list.filter(func(b): return b is Button and DONE_TEXTS.has(b.text.strip_edges().to_lower()))
		if not done.is_empty():
			done[0].pressed.emit()
		elif not list.is_empty():
			_highlight(list[0])
		return
	var c := current
	if c is LineEdit or c is TextEdit:
		c.grab_focus()
		return
	if not (c is BaseButton):
		return
	if c is OptionButton or c is MenuButton:
		c.show_popup()
		return
	# slow select: OK on the choice already chosen confirms it
	if "confirming" in root and root.confirming and root.selected >= 0 and root.selected == root.highlighted \
			and c != root.choose_b and c != root.skip_b:
		root._confirm()
		return
	if c.toggle_mode:
		c.button_pressed = true if c.button_group != null else not c.button_pressed
	c.pressed.emit()


func _next_pane(root: Node) -> void:
	var list := panes(root)
	if list.is_empty():
		_move(root, Vector2.DOWN)
		return
	pane = list[(list.find(pane) + 1) % list.size()]
	var inside := targets(pane)
	if not inside.is_empty():
		_highlight(inside[0])
	else:
		current = null


func _scroll(root: Node, dir: int) -> void:
	var list := panes(root)
	if list.is_empty() or dir == 0:
		return
	if not list.has(pane):
		pane = list[0]
	var bar_v: ScrollBar = pane.get_v_scroll_bar()
	if bar_v.max_value - bar_v.page <= 1.0 and pane is ScrollContainer:
		bar_v = pane.get_h_scroll_bar()
	bar_v.value += dir * bar_v.page * 0.85
	current = null


# ---- the battle -------------------------------------------------------------

func _placing() -> bool:
	return main.drag != null and main.drag.has("kb")


func _battle(action: String) -> bool:
	var g = main.game
	if action == "end_turn":
		if main.hud.end_b.disabled and not _placing():
			return true
		if _placing():
			main.drag = null
		main._on_end_pressed()
		return true
	if action == "next_pane":
		if _placing():
			main.drag = null
			main._refresh_ui()
		bar = true
		var list := targets(main.hud)
		_highlight(list[0] if not list.is_empty() else null)
		return true
	if action == "cancel":
		if _placing():
			main.drag = null
			main._set_tile_info("")
			main._refresh_ui()
		elif main.pending != null:
			main._on_cancel_pressed()
		elif main.sel >= 0:
			main._deselect()
		else:
			return false
		return true
	if not g.can_queue():
		return false
	# a domino dropped with the mouse and waiting for OK
	if main.pending != null:
		if action == "confirm":
			main._commit_pending()
			return true
		if not ["up", "down", "left", "right", "rotate"].has(action):
			return false
		var p: Dictionary = main.pending.duplicate()
		main.pending = null
		p["on"] = true
		p["kb"] = true
		main.drag = p
	if action.begins_with("pick_"):
		var i := int(action.trim_prefix("pick_")) - 1
		if i < g.hand.size():
			_take(i)
		return true
	if _placing():
		match action:
			"up":
				_nudge(0, -1)
			"down":
				_nudge(0, 1)
			"left":
				_nudge(-1, 0)
			"right":
				_nudge(1, 0)
			"rotate":
				_turn()
			"confirm":
				_place()
			_:
				return false
		return true
	if main.drag != null:          # being dragged with the mouse
		if action == "rotate":
			main._rotate_drag()
			return true
		return false
	var n: int = g.hand.size()
	if n == 0:
		return false
	match action:
		"left", "right":
			var step := -1 if action == "left" else 1
			main.sel = posmod(main.sel + step, n) if main.sel >= 0 else (n - 1 if step < 0 else 0)
			main._refresh_ui()
		"confirm", "up":
			if main.sel < 0:
				main.sel = 0
				main._refresh_ui()
			else:
				_take(main.sel)
		"rotate":
			if main.sel >= 0:
				_take(main.sel)
				_turn()
		_:
			return false
	return true


## Put domino i of the hand on the board cursor.
func _take(i: int) -> void:
	var d = main.game.hand[i]
	var m := {"i": i, "x": 0, "y": 0, "rot": posmod(int(d.ang / 90.0), 4), "a": d.a, "b": d.b, "on": true, "kb": true}
	var at := _start_cell(m)
	m.x = int(at.x)
	m.y = int(at.y)
	Game.clamp_m(m)
	main.picked_cell = null
	main.pending = null
	main.sel = i
	main.drag = m
	_moved()


## Where the cursor was last, else the legal place nearest to you, else the middle.
func _start_cell(m: Dictionary) -> Vector2:
	var g = main.game
	if _cursor_at.x >= 0:
		var last := m.duplicate()
		last.x = int(_cursor_at.x)
		last.y = int(_cursor_at.y)
		Game.clamp_m(last)
		if g.check_p(last).ok:
			return Vector2(last.x, last.y)
	var me := Vector2(Game.N, Game.N) / 2.0
	for cell in g.chars:
		if g.chars[cell] == "p":
			me = cell
	var best := Vector2(Game.N, Game.N) / 2.0
	var best_d := INF
	var dims := Game.dims(m.rot)
	for x in Game.N - int(dims.x) + 1:
		for y in Game.N - int(dims.y) + 1:
			var t := m.duplicate()
			t.x = x
			t.y = y
			var dist := me.distance_squared_to(Vector2(x, y))
			if dist < best_d and g.check_p(t).ok:
				best_d = dist
				best = Vector2(x, y)
	return best


func _nudge(dx: int, dy: int) -> void:
	main.drag.x += dx
	main.drag.y += dy
	Game.clamp_m(main.drag)
	_moved()


func _turn() -> void:
	if not main.game.can_rotate():
		return
	main.drag.rot = (main.drag.rot + 1) % 4
	main.game.hand[main.drag.i].ang += 90
	Game.clamp_m(main.drag)
	_moved()


func _moved() -> void:
	_cursor_at = Vector2(main.drag.x, main.drag.y)
	main._set_tile_info(main._info_under(main.drag))
	main._refresh_ui()


func _place() -> void:
	var m: Dictionary = main.drag
	var res: Dictionary = main.game.check_p(m)
	if not res.ok:
		main.hud.toast(res.why, "warn")
		return
	main.drag = null
	main._set_tile_info("")
	main.pending = {"x": m.x, "y": m.y, "rot": m.rot, "a": m.a, "b": m.b, "i": m.i}
	main._commit_pending()
