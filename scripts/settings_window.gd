extends PanelContainer
## The Settings window: one toggle button per option in settings.gd. Changes are saved at once.

signal changed
signal closed
signal log_pressed
signal reset_pressed
signal menu_pressed
signal end_battle_pressed
signal create_domino_pressed
signal debug_add_pressed(type_id: int, level: int)      # debug: put a domino of this kind and level into the hand

const Settings = preload("res://scripts/settings.gd")
const Marks = preload("res://scripts/marks.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")

const LABELS := {
	"show_damage_taken": "Show estimated damage taken",
	"show_status_names": "Show status names next to their icons",
	"show_status_cards": "Show status cards under the domino info",
	"pan_on_action": "Pan the camera to the target of an attack or effect",
	"show_domino_names": "Show domino names in the hand",
}

@onready var list: VBoxContainer = %Options
@onready var close_b: Button = %Close
@onready var seed_edit: LineEdit = %Seed

var _buttons := {}
var _speed_buttons := {}
var _camera_buttons := {}
var _mode_buttons := {}
var _res_buttons := {}
var _theme_buttons := {}
var _last_window_size := Vector2i.ZERO
var display_box: VBoxContainer      # Window and Size rows (not on phones)
var res_row: HBoxContainer          # the Size row (not in a browser)
var pixel_b: Button                 # Pixel perfect: only counts when the picture scales to the window
var battle_l: Label                  # "Battle 2, turn 1": the HUD no longer shows it
var run_row: HBoxContainer          # Battle log, Reset game and Menu: only while a run is going on
var log_b: Button
var reset_b: Button
var menu_b: Button
var end_b: Button              # debug
var create_b: Button           # dev tool: it can always make an entry to copy, saving into dominoes.gd only works from the editor
var debug_row: HBoxContainer   # debug: add any domino of the library to the hand (only during a battle)
var debug_filter: LineEdit
var debug_pick: OptionButton
var debug_level: OptionButton
var mark_row: HBoxContainer      # debug: put a mark (marks.gd) on every unmarked domino in the hand
var mark_kind: OptionButton
var mark_n: SpinBox
var _debug_game = null


func _ready() -> void:
	visible = false
	battle_l = Label.new()
	battle_l.modulate.a = 0.75
	# on the seed's line, so the debug "Add to hand" row fits: the window must stay within the 540 high screen
	var seed_row := seed_edit.get_parent()
	seed_row.add_child(battle_l)
	seed_row.move_child(battle_l, 0)
	for key in Settings.KEYS:
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 28)      # (the window must stay within the 540 high screen)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggled.connect(_on_toggled.bind(key))
		list.add_child(b)
		_buttons[key] = b
	_build_speed_row()
	_build_camera_row()
	_build_theme_row()
	_build_display_rows()
	_build_run_row()
	close_b.pressed.connect(close)
	_last_window_size = get_window().size


## "Animation speed" and one button for each of Slow, Medium, Fast and Instant, under the toggles.
func _build_speed_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = "Animation speed"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var group := ButtonGroup.new()
	for id in Settings.SPEED_ORDER:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = id.capitalize()
		b.custom_minimum_size = Vector2(64, 32)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_speed.bind(id))
		row.add_child(b)
		_speed_buttons[id] = b
	var box := list.get_parent()
	box.add_child(row)
	box.move_child(row, list.get_index() + 1)


## "Camera recentres" and one button for each of the times (see Settings.CAMERA_MODES).
func _build_camera_row() -> void:
	var col := VBoxContainer.new()
	var l := Label.new()
	l.text = "Recentre the camera"
	col.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var group := ButtonGroup.new()
	for id in Settings.CAMERA_ORDER:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = Settings.CAMERA_MODES[id]
		b.custom_minimum_size = Vector2(64, 32)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_camera.bind(id))
		row.add_child(b)
		_camera_buttons[id] = b
	var box := list.get_parent()
	box.add_child(col)
	box.move_child(col, list.get_index() + 2)


## "Theme" and one button for each look (ui_themes.gd). The window changes as soon as one is pressed.
func _build_theme_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = "Theme"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var group := ButtonGroup.new()
	for id in UiThemes.ORDER:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = UiThemes.NAMES[id]
		b.custom_minimum_size = Vector2(56, 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_theme.bind(id))
		row.add_child(b)
		_theme_buttons[id] = b
	var box := list.get_parent()
	box.add_child(row)
	box.move_child(row, list.get_index() + 3)


func _on_theme(id: String) -> void:
	Settings.set_ui_theme(id)
	changed.emit()


## "Window" (Windowed, Fullscreen) and "Size" (1x, 2x, Custom, Pixel perfect). Two rows only: the screen is just 540 high.
func _build_display_rows() -> void:
	display_box = VBoxContainer.new()
	display_box.add_theme_constant_override("separation", 4)
	var mode_row := _display_row("Window", display_box)
	var group := ButtonGroup.new()
	for id in Settings.WINDOW_ORDER:
		_mode_buttons[id] = _display_button(mode_row, group, Settings.WINDOW_MODES[id], _on_window_mode.bind(id))
	res_row = _display_row("Size", display_box)
	group = ButtonGroup.new()
	for id in Settings.RESOLUTION_ORDER:
		_res_buttons[id] = _display_button(res_row, group, Settings.RESOLUTIONS[id], _on_resolution.bind(id))
	pixel_b = Button.new()
	pixel_b.toggle_mode = true
	pixel_b.custom_minimum_size = Vector2(120, 30)
	pixel_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pixel_b.tooltip_text = "Only whole-number sizes (2x, 3x ...), with black bars. Every pixel is the same size. Only when the picture scales to the window."
	pixel_b.toggled.connect(_on_pixel_perfect)
	res_row.add_child(pixel_b)
	var box := list.get_parent()
	box.add_child(display_box)
	box.move_child(display_box, list.get_index() + 4)


func _display_row(label: String, parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(64, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	parent.add_child(row)
	return row


func _display_button(row: HBoxContainer, group: ButtonGroup, text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = group
	b.text = text
	b.custom_minimum_size = Vector2(64, 30)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_pressed)
	row.add_child(b)
	return b


## Battle log, Reset game and Menu (they used to be buttons on the battle screen).
func _build_run_row() -> void:
	run_row = HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 6)
	log_b = _run_button("Battle log", log_pressed)
	reset_b = _run_button("Reset game", reset_pressed)
	menu_b = _run_button("Menu", menu_pressed)
	end_b = _run_button("End battle (debug)", end_battle_pressed)
	var box := list.get_parent()
	box.add_child(run_row)
	box.move_child(run_row, close_b.get_index())
	_build_debug_row(box)
	# Close and Create a domino share the last row, so the window is no taller than it was (the screen is only 540 high)
	var end_row := HBoxContainer.new()
	end_row.alignment = BoxContainer.ALIGNMENT_CENTER
	end_row.add_theme_constant_override("separation", 10)
	box.add_child(end_row)
	box.move_child(end_row, close_b.get_index())
	box.remove_child(close_b)
	end_row.add_child(close_b)
	create_b = Button.new()
	create_b.text = "Create (dev)"
	create_b.tooltip_text = "Create a domino"
	create_b.custom_minimum_size = Vector2(90, 32)
	create_b.pressed.connect(func(): create_domino_pressed.emit())
	end_row.add_child(create_b)
	end_row.add_child(mark_row)


## Debug: "filter", a drop-down of every domino in the library, its level and "Add to hand". Only shown during a battle.
func _build_debug_row(box: Control) -> void:
	debug_row = HBoxContainer.new()
	debug_row.add_theme_constant_override("separation", 6)
	debug_filter = LineEdit.new()
	debug_filter.placeholder_text = "filter"
	debug_filter.custom_minimum_size = Vector2(70, 30)
	debug_filter.text_changed.connect(func(_t): _fill_debug_list())
	debug_row.add_child(debug_filter)
	debug_pick = OptionButton.new()
	debug_pick.custom_minimum_size = Vector2(0, 30)
	debug_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	debug_pick.clip_text = true
	debug_pick.item_selected.connect(func(_i): _fill_debug_levels())
	debug_row.add_child(debug_pick)
	debug_level = OptionButton.new()
	debug_level.custom_minimum_size = Vector2(64, 30)
	debug_level.tooltip_text = "Level: 0 is the downgrade, 1 the normal domino, 2 and up the upgrades"
	debug_row.add_child(debug_level)
	var add_b := Button.new()
	add_b.text = "Add to hand (debug)"
	add_b.custom_minimum_size = Vector2(64, 30)
	add_b.pressed.connect(_on_debug_add)
	debug_row.add_child(add_b)
	box.add_child(debug_row)
	box.move_child(debug_row, run_row.get_index() + 1)
	mark_row = HBoxContainer.new()   # filled and placed beside Close (see _build_run_row) so the window stays short
	mark_row.add_theme_constant_override("separation", 6)
	mark_kind = OptionButton.new()
	mark_kind.custom_minimum_size = Vector2(90, 30)
	for k in Marks.KINDS:
		mark_kind.add_item(Marks.NAMES[k])
	mark_row.add_child(mark_kind)
	mark_n = SpinBox.new()
	mark_n.min_value = 1
	mark_n.max_value = 9
	mark_n.value = 3
	mark_n.custom_minimum_size = Vector2(56, 30)
	mark_row.add_child(mark_n)
	var mark_b := Button.new()
	mark_b.text = "Mark hand"
	mark_b.custom_minimum_size = Vector2(64, 30)
	mark_b.tooltip_text = "Put this mark and number on every unmarked domino in your hand"
	mark_b.pressed.connect(func():
		if _debug_game != null:
			_debug_game.debug_mark_hand(Marks.KINDS[mark_kind.selected], int(mark_n.value)))
	mark_row.add_child(mark_b)


## The library (the game's kinds of domino), A to Z, narrowed by the filter. Each item's id is the kind's position.
func _fill_debug_list() -> void:
	var keep := debug_pick.get_selected_id() if debug_pick.item_count > 0 else -1
	debug_pick.clear()
	if _debug_game == null:
		return
	var f := debug_filter.text.strip_edges().to_lower()
	var kinds: Array = _debug_game.data.duplicate()
	kinds.sort_custom(func(x, y): return x.title.naturalnocasecmp_to(y.title) < 0)
	for k in kinds:
		if f != "" and not k.title.to_lower().contains(f):
			continue
		debug_pick.add_item("%s (%s)" % [k.title, k.rarity_name()], k.id)
		if k.id == keep:
			debug_pick.select(debug_pick.item_count - 1)
	_fill_debug_levels()


func _fill_debug_levels() -> void:
	debug_level.clear()
	if _debug_game == null or debug_pick.item_count == 0 or debug_pick.selected < 0:
		return
	var kind = _debug_game.data[debug_pick.get_selected_id()]
	for lv in range(kind.lowest_level(), kind.max_level() + 1):
		debug_level.add_item("Lv %d" % lv, lv)
		if lv == 1:
			debug_level.select(debug_level.item_count - 1)


func _on_debug_add() -> void:
	if debug_pick.item_count == 0 or debug_pick.selected < 0:
		return
	var lv := debug_level.get_selected_id() if debug_level.item_count > 0 else 1
	debug_add_pressed.emit(debug_pick.get_selected_id(), lv)


func _run_button(label: String, sig: Signal) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(64, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): sig.emit())
	run_row.add_child(b)
	return b


## Watch the window's size. The window's size_changed signal is no use: it is about the game's own 960 x 540 picture, which does not
## change when the window is resized (the picture is only stretched).
func _process(_delta: float) -> void:
	var size := get_window().size
	if size != _last_window_size:
		_last_window_size = size
		_on_window_resized()


## The window was resized (by the player, or the game itself): 1x / 2x / Custom follow its size, and the buttons show it if this window is open.
func _on_window_resized() -> void:
	Settings.note_window_resized(get_window())
	if visible:
		_refresh_display()


func _on_window_mode(id: String) -> void:
	Settings.set_window_mode(id)
	_refresh_display()
	changed.emit()


func _on_resolution(id: String) -> void:
	Settings.set_resolution(id)
	_refresh_display()
	changed.emit()


func _on_pixel_perfect(on: bool) -> void:
	Settings.set_pixel_perfect(on)
	_refresh_display()
	changed.emit()


## Show what is set. The size buttons are greyed out in fullscreen (it always scales) and Pixel perfect when the size is fixed.
func _refresh_display() -> void:
	display_box.visible = Settings.display_supported()
	res_row.visible = Settings.size_supported()
	for id in _mode_buttons:
		_mode_buttons[id].set_pressed_no_signal(id == Settings.window_mode)
	var fullscreen := Settings.window_mode == "fullscreen"
	for id in _res_buttons:
		_res_buttons[id].set_pressed_no_signal(id == Settings.resolution and not fullscreen)
		_res_buttons[id].disabled = fullscreen
	pixel_b.set_pressed_no_signal(Settings.pixel_perfect)
	pixel_b.disabled = not Settings.is_scaling()
	pixel_b.text = "Pixel perfect: %s" % ("ON" if Settings.pixel_perfect else "OFF")


func _on_camera(id: String) -> void:
	Settings.set_camera(id)
	changed.emit()


func _on_speed(id: String) -> void:
	Settings.set_speed(id)
	changed.emit()


## in_run: a run is going on (so Battle log, Reset game and Menu make sense). The title screen opens it without.
func open(game = null, in_run: bool = true) -> void:
	seed_edit.text = str(game.seed_value) if game != null else ""
	battle_l.visible = game != null and in_run and game.in_battle
	if battle_l.visible:
		battle_l.text = "Battle %d, turn %d" % [game.battle_no, game.history.turn]
	seed_edit.get_parent().get_node("SeedLabel").text = "Seed:" if battle_l.visible else "Seed (this run, cannot be changed):"
	run_row.visible = game != null and in_run
	_debug_game = game
	debug_row.visible = game != null and in_run and game.in_battle
	mark_row.visible = debug_row.visible
	if debug_row.visible:
		_fill_debug_list()
	for id in _camera_buttons:
		_camera_buttons[id].set_pressed_no_signal(id == Settings.camera_recentre)
	for key in _buttons:
		_buttons[key].set_pressed_no_signal(Settings.get_value(key))
		_update_text(key)
	for id in _speed_buttons:
		_speed_buttons[id].set_pressed_no_signal(id == Settings.anim_speed)
	for id in _theme_buttons:
		_theme_buttons[id].set_pressed_no_signal(id == Settings.ui_theme)
	_refresh_display()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _on_toggled(on: bool, key: String) -> void:
	Settings.set_value(key, on)
	Settings.save()
	_update_text(key)
	changed.emit()


func _update_text(key: String) -> void:
	_buttons[key].text = "%s: %s" % [LABELS[key], "ON" if Settings.get_value(key) else "OFF"]
