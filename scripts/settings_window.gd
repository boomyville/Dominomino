extends PanelContainer
## The Settings window: six folder tabs (General, Game, Graphics, Keys, Run, Debug), one page each. Changes are saved at once.
##   General   volume (Master, Music, Effects), animation speed
##   Game      one toggle per option in settings.gd that changes how a battle looks and plays, the camera
##   Graphics  window mode and size, the colours and the border of the windows (ui_themes.gd)
##   Keys      keyboard and controller bindings (keybinds.gd): click one, then press the new key or button
##   Run       seed, battle log, reset game, menu: only while a run is going on
##   Debug     end the battle, add any domino to the hand, mark the hand, create a domino

signal changed
signal closed
signal log_pressed
signal reset_pressed
signal menu_pressed
signal end_battle_pressed
signal create_domino_pressed
signal debug_add_pressed(type_id: int, level: int)      # debug: put a domino of this kind and level into the hand

const Settings = preload("res://scripts/settings.gd")
const Keybinds = preload("res://scripts/keybinds.gd")
const Marks = preload("res://scripts/marks.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")

const LABELS := {
	"show_damage_taken": "Show estimated damage taken",
	"show_status_cards": "Show status cards under the domino info",
	"pan_on_action": "Pan the camera to the target of an attack or effect",
	"show_domino_names": "Show domino names in the hand",
	"slant_hand": "Slanted dominoes in the hand",
	"quick_select": "Quick select (a click takes or buys, no Confirm)",
	"show_scroll_buttons": "Show page up / down buttons on long lists",
	"show_scrollbars": "Show scroll bars",
	"show_fps": "Show FPS counter",
	"skip_battle_intro": "Skip the battle intro",
}

## id, text of the tab. The pages are the nodes of the same name in the scene.
const TABS := [["general", "General"], ["game", "Game"], ["graphics", "Graphics"], ["keys", "Keys"], ["run", "Run"], ["debug", "Debug"]]

@onready var list: VBoxContainer = %Options      # the toggles of the Game page: nothing else is in it
@onready var close_b: Button = %Close
@onready var seed_edit: LineEdit = %Seed
@onready var tabs_row: HBoxContainer = %Tabs
@onready var body: PanelContainer = %Body
@onready var run_note: Label = %RunNote
@onready var seed_row: HBoxContainer = %SeedRow

var _pages := {}
var _tab_buttons := {}
var _tab := "general"
var _buttons := {}
var _speed_buttons := {}
var _camera_buttons := {}
var _mode_buttons := {}
var _res_buttons := {}
var _theme_buttons := {}
var _key_buttons := {}           # action id -> [Button per key slot, then the controller's]
var _waiting: Array = []         # [id, slot] while a new key is awaited
var _skin_buttons := {}
var _volume_sliders := {}
var _volume_labels := {}
var scroll_slider: HSlider
var time_l: Label                    # Game page: how long this run has been played
var _timed_game = null
var scroll_label: Label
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
var debug_note: Label          # debug: why the rows below are not there
var debug_row: HBoxContainer   # debug: add any domino of the library to the hand (only during a battle)
var debug_filter: LineEdit
var debug_pick: OptionButton
var debug_level: OptionButton
var mark_row: HBoxContainer      # debug: put a mark (marks.gd) on every unmarked domino in the hand
var mark_kind: OptionButton
var mark_n: SpinBox
var _debug_game = null

const SIZE := Vector2(620, 520)      # the tallest tab (Game) and the widest (Debug, in a battle) fit


func _ready() -> void:
	visible = false
	custom_minimum_size = SIZE
	_pages = {"general": %General, "game": %Game, "graphics": %Graphics, "run": %Run, "debug": %Debug}
	battle_l = Label.new()
	battle_l.modulate.a = 0.75
	seed_row.add_child(battle_l)
	seed_row.move_child(battle_l, 0)
	for key in Settings.KEYS:
		var b := Button.new()
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 26)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggled.connect(_on_toggled.bind(key))
		list.add_child(b)
		_buttons[key] = b
	_build_volume_rows(_pages["general"])
	_build_speed_row(_pages["general"])
	_build_scroll_row(_pages["general"])
	_build_camera_row(_pages["game"])
	_build_display_rows(_pages["graphics"])
	_build_theme_rows(_pages["graphics"])
	_build_keys_page()
	_build_run_row(_pages["run"])
	_build_debug_page(_pages["debug"])
	_build_page_scroll()
	_build_tabs()
	close_b.pressed.connect(close)
	_last_window_size = get_window().size


## The window has one size whatever tab is open: the page fills the room between the tabs and Close, and scrolls.
func _build_page_scroll() -> void:
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pages: Control = _pages["general"].get_parent()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := pages.get_parent()
	margin.add_child(scroll)
	pages.reparent(scroll)
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ScrollPager.attach(scroll)


# ---- the keys ----

## The Keys page is made here, between Graphics and Run.
func _build_keys_page() -> void:
	var page := VBoxContainer.new()
	page.name = "Keys"
	var pages: Node = _pages["graphics"].get_parent()
	pages.add_child(page)
	pages.move_child(page, _pages["graphics"].get_index() + 1)
	_pages["keys"] = page
	var scroll := ScrollContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 260)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	ScrollPager.attach(scroll)
	for a in Keybinds.ACTIONS:
		var row := HBoxContainer.new()
		rows.add_child(row)
		var l := Label.new()
		l.text = a[1]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		_key_buttons[a[0]] = []
		for slot in Keybinds.SLOTS + 1:      # the last one is the controller
			var b := Button.new()
			b.custom_minimum_size = Vector2(90, 26)
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(_wait_for_key.bind(a[0], slot))
			row.add_child(b)
			_key_buttons[a[0]].append(b)
	var reset := Button.new()
	reset.text = "Reset controls to default"
	reset.pressed.connect(func():
		_stop_waiting()
		Keybinds.reset()
		Settings.save()
		_show_keys())
	page.add_child(reset)
	_show_keys()


func _show_keys() -> void:
	for id in _key_buttons:
		for slot in Keybinds.SLOTS + 1:
			var is_pad := slot == Keybinds.SLOTS
			var text := Keybinds.pad_name(id) if is_pad else Keybinds.key_name(id, slot)
			if is_pad:
				text = "Pad: " + text
			_key_buttons[id][slot].text = ("Press button" if is_pad else "Press a key") if _waiting == [id, slot] else text


func _wait_for_key(id: String, slot: int) -> void:
	_waiting = [id, slot]
	Keybinds.capture = _on_key
	_show_keys()


## Escape gives up, except when the key being set is Cancel's. A key slot only takes a key and the controller slot only a
## controller button: the other kind gives up too.
func _on_key(code: int) -> void:
	if not _waiting.is_empty() and (code >= Keybinds.PAD) == (_waiting[1] == Keybinds.SLOTS) \
			and (code != KEY_ESCAPE or _waiting[0] == "cancel"):
		Keybinds.bind(_waiting[0], _waiting[1], code)
		Settings.save()
	_waiting = []
	_show_keys()


func _stop_waiting() -> void:
	if _waiting.is_empty():
		return
	_waiting = []
	Keybinds.capture = Callable()
	_show_keys()


# ---- the tabs ----

## The folder tabs: a row of toggle buttons (one is always down) above the page. They are drawn by _style_tabs in the colours of the
## theme: the open tab has the colour of the page and no line under it, the others are darker and a little lower.
func _build_tabs() -> void:
	var group := ButtonGroup.new()
	for t in TABS:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = t[1]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		b.pressed.connect(_select_tab.bind(t[0]))
		tabs_row.add_child(b)
		_tab_buttons[t[0]] = b
	_select_tab(_tab)


func _select_tab(id: String) -> void:
	if not _pages.has(id):
		return
	_stop_waiting()
	_tab = id
	for k in _pages:
		_pages[k].visible = k == id
	_style_tabs()


func _style_tabs() -> void:
	var p := UiThemes.pal()
	var bw := 2
	var page_fill: Color = p.panel.lerp(p.field, 0.55)
	var page := StyleBoxFlat.new()
	page.bg_color = page_fill
	page.border_color = p.border
	page.set_border_width_all(bw)
	page.corner_radius_top_right = 8
	page.corner_radius_bottom_left = 8
	page.corner_radius_bottom_right = 8
	body.add_theme_stylebox_override("panel", page)
	for id in _tab_buttons:
		var b: Button = _tab_buttons[id]
		var open_tab: bool = id == _tab
		b.set_pressed_no_signal(open_tab)
		var box := _tab_box(page_fill if open_tab else p.dis, p.border if open_tab else p.border_dis, open_tab, bw)
		for st in ["normal", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, box)
		b.add_theme_stylebox_override("hover", box if open_tab else _tab_box(p.hover, p.border, false, bw))
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var c: Color = p.heading if open_tab else p.text_dis
		for col in ["font_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
			b.add_theme_color_override(col, c)
		b.add_theme_color_override("font_hover_color", p.heading if open_tab else p.text)
		b.custom_minimum_size = Vector2(92, 34 if open_tab else 28)
		b.z_index = 1 if open_tab else 0      # the open tab is drawn over the top line of the page


func _tab_box(fill: Color, edge: Color, open_tab: bool, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = 0 if open_tab else bw
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.expand_margin_bottom = float(bw) if open_tab else 0.0      # over the page's top line
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


# ---- General ----

## "Master volume", "Music" and "Effects": a slider each (Settings.VOLUMES). They work at once.
func _build_volume_rows(page: Control) -> void:
	for id in Settings.VOLUME_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var l := Label.new()
		l.text = Settings.VOLUMES[id]
		l.custom_minimum_size = Vector2(120, 0)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 100
		sl.step = 5
		sl.custom_minimum_size = Vector2(0, 26)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sl)
		var pct := Label.new()
		pct.custom_minimum_size = Vector2(46, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pct)
		sl.value_changed.connect(_on_volume.bind(id))
		page.add_child(row)
		_volume_sliders[id] = sl
		_volume_labels[id] = pct


## "Scroll speed": how far the wheel or a touchpad scrolls.
func _build_scroll_row(page: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = "Scroll speed"
	l.custom_minimum_size = Vector2(120, 0)
	row.add_child(l)
	scroll_slider = HSlider.new()
	scroll_slider.min_value = 10
	scroll_slider.max_value = 150
	scroll_slider.step = 10
	scroll_slider.scrollable = false     # (the wheel must not move it while you scroll the page)
	scroll_slider.custom_minimum_size = Vector2(0, 26)
	scroll_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(scroll_slider)
	scroll_label = Label.new()
	scroll_label.custom_minimum_size = Vector2(46, 0)
	scroll_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(scroll_label)
	scroll_slider.value_changed.connect(func(v: float):
		scroll_label.text = "%d%%" % int(v)
		Settings.set_scroll_speed(v / 100.0))
	page.add_child(row)


func _on_volume(value: float, id: String) -> void:
	_volume_labels[id].text = "%d%%" % int(value)
	Settings.set_volume(id, value / 100.0)


## "Animation speed" and one button for each of Slow, Medium, Fast and Instant.
func _build_speed_row(page: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = "Animation speed"
	l.custom_minimum_size = Vector2(120, 0)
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
	page.add_child(row)


# ---- Game ----

## "Recentre the camera" and one button for each of the times (see Settings.CAMERA_MODES).
func _build_camera_row(page: Control) -> void:
	var col := VBoxContainer.new()
	var l := Label.new()
	l.text = "Recentre the camera"
	# the time played shares this line: the page has no height to spare
	var head := HBoxContainer.new()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	time_l = Label.new()
	head.add_child(time_l)
	col.add_child(head)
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
	page.add_child(col)


# ---- Graphics ----

## "Colours" (UiThemes.NAMES) and "Border" (UiThemes.SKIN_NAMES) with a button for each. The windows change as soon as one is pressed.
func _build_theme_rows(page: Control) -> void:
	var row := _display_row("Colours", page)
	var group := ButtonGroup.new()
	for id in UiThemes.ORDER:
		_theme_buttons[id] = _display_button(row, group, UiThemes.NAMES[id], _on_theme.bind(id))
	row = _display_row("Border", page)
	group = ButtonGroup.new()
	for id in UiThemes.SKIN_ORDER:
		_skin_buttons[id] = _display_button(row, group, UiThemes.SKIN_NAMES[id], _on_skin.bind(id))


func _on_theme(id: String) -> void:
	Settings.set_ui_theme(id)
	changed.emit()
	_style_tabs()


func _on_skin(id: String) -> void:
	Settings.set_ui_skin(id)
	changed.emit()
	_style_tabs()


## "Window" (Windowed, Fullscreen) and "Size" (1x, 2x, Custom, Pixel perfect).
func _build_display_rows(page: Control) -> void:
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
	page.add_child(display_box)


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
func _build_run_row(page: Control) -> void:
	run_row = HBoxContainer.new()
	run_row.add_theme_constant_override("separation", 6)
	log_b = _run_button("Battle log", log_pressed)
	reset_b = _run_button("Reset game", reset_pressed)
	menu_b = _run_button("Menu", menu_pressed)
	page.add_child(run_row)


## The Debug page: End battle and Create a domino, then (during a battle) "filter", a drop-down of every domino in the library, its level
## and "Add to hand", and the mark row.
func _build_debug_page(page: Control) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	end_b = Button.new()
	end_b.text = "End battle (debug)"
	end_b.custom_minimum_size = Vector2(64, 32)
	end_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end_b.pressed.connect(func(): end_battle_pressed.emit())
	top.add_child(end_b)
	create_b = Button.new()
	create_b.text = "Create a domino (dev)"
	create_b.tooltip_text = "Create a domino"
	create_b.custom_minimum_size = Vector2(64, 32)
	create_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_b.pressed.connect(func(): create_domino_pressed.emit())
	top.add_child(create_b)
	page.add_child(top)
	debug_note = Label.new()
	debug_note.text = "Start a battle to add dominoes to the hand or to mark them."
	page.add_child(debug_note)
	_build_debug_row(page)


## Debug: "filter", a drop-down of every domino in the library, its level and "Add to hand". Only shown during a battle.
func _build_debug_row(page: Control) -> void:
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
	add_b.text = "Add to hand"
	add_b.custom_minimum_size = Vector2(64, 30)
	add_b.pressed.connect(_on_debug_add)
	debug_row.add_child(add_b)
	page.add_child(debug_row)
	mark_row = HBoxContainer.new()
	mark_row.add_theme_constant_override("separation", 6)
	mark_kind = OptionButton.new()
	mark_kind.custom_minimum_size = Vector2(110, 30)
	for k in Marks.KINDS:
		mark_kind.add_item(Marks.NAMES[k])
	mark_row.add_child(mark_kind)
	mark_n = SpinBox.new()
	mark_n.min_value = 1
	mark_n.max_value = 9
	mark_n.value = 3
	mark_n.custom_minimum_size = Vector2(70, 30)
	mark_row.add_child(mark_n)
	var mark_b := Button.new()
	mark_b.text = "Mark hand"
	mark_b.custom_minimum_size = Vector2(64, 30)
	mark_b.tooltip_text = "Put this mark and number on every unmarked domino in your hand"
	mark_b.pressed.connect(func():
		if _debug_game != null:
			_record_mark(Marks.KINDS[mark_kind.selected], int(mark_n.value))
			_debug_game.debug_mark_hand(Marks.KINDS[mark_kind.selected], int(mark_n.value)))
	mark_row.add_child(mark_b)
	page.add_child(mark_row)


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
	if visible and time_l != null:
		_show_time()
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


## Show what is set. 1x and 2x are greyed out in fullscreen (they are window sizes) and Pixel perfect when the size is fixed.
func _refresh_display() -> void:
	display_box.visible = Settings.display_supported()
	res_row.visible = Settings.size_supported()
	for id in _mode_buttons:
		_mode_buttons[id].set_pressed_no_signal(id == Settings.window_mode)
	var fullscreen := Settings.window_mode == "fullscreen"
	for id in _res_buttons:
		# fullscreen always fills the screen: by scaling the picture (Custom) or by showing more of it (1x Scalable)
		var shown: String = Settings.resolution
		if fullscreen and shown != "scalable":
			shown = "scale"
		_res_buttons[id].set_pressed_no_signal(id == shown)
		_res_buttons[id].disabled = fullscreen and id != "scalable" and id != "scale"
	var no_2x: bool = not fullscreen and not Settings.fits_2x()
	if no_2x:
		_res_buttons["2x"].disabled = true
	_res_buttons["2x"].tooltip_text = "A 1920 x 1080 window does not fit on this screen. Fullscreen fills it." if no_2x else ""
	pixel_b.set_pressed_no_signal(Settings.pixel_perfect)
	pixel_b.disabled = not Settings.is_scaling()
	pixel_b.text = "Pixel perfect: %s" % ("ON" if Settings.pixel_perfect else "OFF")


func _on_camera(id: String) -> void:
	Settings.set_camera(id)
	changed.emit()


func _on_speed(id: String) -> void:
	Settings.set_speed(id)
	changed.emit()


## in_run: a run is going on (so the Run tab and End battle make sense). The title screen opens it without.
func open(game = null, in_run: bool = true) -> void:
	var running: bool = game != null and in_run
	_timed_game = game if running else null
	_show_time()
	seed_edit.text = str(game.seed_value) if game != null else ""
	battle_l.visible = running and game.in_battle
	if battle_l.visible:
		battle_l.text = "Battle %d, turn %d" % [game.battle_no, game.history.turn]
	seed_row.get_node("SeedLabel").text = "Seed:" if battle_l.visible else "Seed (this run, cannot be changed):"
	run_note.visible = not running
	seed_row.visible = running
	run_row.visible = running
	end_b.visible = running
	_debug_game = game
	debug_row.visible = battle_l.visible
	mark_row.visible = debug_row.visible
	debug_note.visible = not debug_row.visible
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
	for id in _skin_buttons:
		_skin_buttons[id].set_pressed_no_signal(id == Settings.ui_skin)
	for id in _volume_sliders:
		var v := int(round(float(Settings.volume[id]) * 100.0))
		_volume_sliders[id].set_value_no_signal(v)
		_volume_labels[id].text = "%d%%" % v
	scroll_slider.set_value_no_signal(roundi(Settings.scroll_speed * 100.0))
	scroll_label.text = "%d%%" % roundi(Settings.scroll_speed * 100.0)
	_refresh_display()
	_show_keys()
	_select_tab(_tab)
	visible = true


func _show_time() -> void:
	time_l.visible = _timed_game != null
	if time_l.visible:
		time_l.text = "Time played: " + time_text(_timed_game.play_time)


## 3725.9 -> "1:02:05"
static func time_text(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]


func close() -> void:
	_stop_waiting()
	visible = false
	closed.emit()


func _on_toggled(on: bool, key: String) -> void:
	Settings.set_value(key, on)
	Settings.save()
	_update_text(key)
	if key == "show_scroll_buttons" or key == "show_scrollbars":
		ScrollPager.refresh_all(get_tree())
	changed.emit()


func _update_text(key: String) -> void:
	_buttons[key].text = "%s: %s" % [LABELS[key], "ON" if Settings.get_value(key) else "OFF"]


func _record_mark(kind: String, n: int) -> void:
	if _debug_game.recorder != null:
		_debug_game.recorder.add({"t": "debug_mark", "kind": kind, "n": n})
