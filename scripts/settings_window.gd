extends PanelContainer
## The Settings window: one toggle button per option in settings.gd. Changes are saved at once.

signal changed
signal closed
signal log_pressed
signal reset_pressed
signal menu_pressed
signal end_battle_pressed
signal create_domino_pressed

const Settings = preload("res://scripts/settings.gd")

const LABELS := {
	"show_damage_taken": "Show estimated damage taken",
	"show_status_names": "Show status names next to their icons",
	"show_status_info": "Show status effect info under the domino info",
	"pan_on_action": "Pan the camera to the target of an attack or effect",
}

@onready var list: VBoxContainer = %Options
@onready var close_b: Button = %Close
@onready var seed_edit: LineEdit = %Seed

var _buttons := {}
var _speed_buttons := {}
var _camera_buttons := {}
var _mode_buttons := {}
var _res_buttons := {}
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


func _ready() -> void:
	visible = false
	battle_l = Label.new()
	battle_l.modulate.a = 0.75
	list.get_parent().add_child(battle_l)
	list.get_parent().move_child(battle_l, list.get_index())
	for key in Settings.KEYS:
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 32)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggled.connect(_on_toggled.bind(key))
		list.add_child(b)
		_buttons[key] = b
	_build_speed_row()
	_build_camera_row()
	_build_display_rows()
	_build_run_row()
	close_b.pressed.connect(close)
	get_window().size_changed.connect(_on_window_resized)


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
	box.move_child(display_box, list.get_index() + 3)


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
	# Close and Create a domino share the last row, so the window is no taller than it was (the screen is only 540 high)
	var end_row := HBoxContainer.new()
	end_row.alignment = BoxContainer.ALIGNMENT_CENTER
	end_row.add_theme_constant_override("separation", 10)
	box.add_child(end_row)
	box.move_child(end_row, close_b.get_index())
	box.remove_child(close_b)
	end_row.add_child(close_b)
	create_b = Button.new()
	create_b.text = "Create a domino (dev)"
	create_b.custom_minimum_size = Vector2(120, 32)
	create_b.pressed.connect(func(): create_domino_pressed.emit())
	end_row.add_child(create_b)


func _run_button(label: String, sig: Signal) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(64, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): sig.emit())
	run_row.add_child(b)
	return b


## The player resized the window: 1x / 2x turn into Custom, and the buttons show it if this window is open.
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
	run_row.visible = game != null and in_run
	for id in _camera_buttons:
		_camera_buttons[id].set_pressed_no_signal(id == Settings.camera_recentre)
	for key in _buttons:
		_buttons[key].set_pressed_no_signal(Settings.get_value(key))
		_update_text(key)
	for id in _speed_buttons:
		_speed_buttons[id].set_pressed_no_signal(id == Settings.anim_speed)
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
