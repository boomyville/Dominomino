extends VBoxContainer
## Page up / page down buttons for a scrolling control, for phones where dragging a list is hard.
##   ScrollPager.attach(scroll)    wraps a ScrollContainer (or a RichTextLabel with scroll_active) in this box:
##                                 the control on top, a thin strip with "^" and "v" under it ("<" and ">" for a
##                                 sideways scroller). The strip only shows when the content does not fit.
## Two options in settings.gd drive it (Settings window, Game page): show_scroll_buttons and show_scrollbars.
## Any minimum height the control had moves to this box, so the strip takes its room from the control and the window
## does not grow. Changing an option calls ScrollPager.refresh_all(tree).

const Settings = preload("res://scripts/settings.gd")

const GROUP := "scroll_pager"
const ICON_DIR := "res://images/ui_buttons/"     # scroll_up / scroll_down / scroll_left / scroll_right .png; a missing one falls back to ^ v < >
const STRIP_H := 20.0
const BUTTON_W := 40.0
const PAGE_FRACTION := 0.85      # one press moves this much of what is on screen

var target: Control
var horizontal := false           # a sideways scroller: "<" ">" and the horizontal bar
var strip: HBoxContainer
var back_b: Button
var fwd_b: Button
var _bar: ScrollBar
var _v_mode := ScrollContainer.SCROLL_MODE_AUTO       # what the scene asked for, before "show scroll bars" is applied
var _h_mode := ScrollContainer.SCROLL_MODE_AUTO
var _tween: Tween


## Wrap target (it must already have a parent) and return the pager. A target that is already wrapped gets its pager back.
static func attach(target_ctl: Control) -> VBoxContainer:
	if target_ctl.get_parent() != null and target_ctl.get_parent().is_in_group(GROUP):
		return target_ctl.get_parent()
	var pager: VBoxContainer = load("res://scripts/scroll_pager.gd").new()
	pager._wrap(target_ctl)
	return pager


## Re-read the options (the Settings window calls this when one is changed).
static func refresh_all(tree: SceneTree) -> void:
	if tree != null:
		tree.call_group(GROUP, "refresh")


func _wrap(t: Control) -> void:
	target = t
	var parent := t.get_parent()
	var idx := t.get_index()
	add_to_group(GROUP)
	name = String(t.name) + "Pager"
	add_theme_constant_override("separation", 2)
	# the box takes the place (and the size flags and the minimum height) of the control
	size_flags_horizontal = t.size_flags_horizontal
	size_flags_vertical = t.size_flags_vertical
	size_flags_stretch_ratio = t.size_flags_stretch_ratio
	custom_minimum_size.y = t.custom_minimum_size.y
	t.custom_minimum_size.y = 0.0
	t.size_flags_horizontal = Control.SIZE_FILL | Control.SIZE_EXPAND
	t.size_flags_vertical = Control.SIZE_FILL | Control.SIZE_EXPAND
	if t is ScrollContainer:
		_v_mode = t.vertical_scroll_mode
		_h_mode = t.horizontal_scroll_mode
		horizontal = _v_mode == ScrollContainer.SCROLL_MODE_DISABLED and _h_mode != ScrollContainer.SCROLL_MODE_DISABLED
		_bar = t.get_h_scroll_bar() if horizontal else t.get_v_scroll_bar()
	else:
		_bar = t.get_v_scroll_bar()
	parent.add_child(self)
	parent.move_child(self, idx)
	t.reparent(self)          # keeps its owner, so a %UniqueName still finds it
	_build_strip()
	_bar.changed.connect(refresh)
	_bar.value_changed.connect(func(_v): _update_buttons())
	t.visibility_changed.connect(refresh)
	t.resized.connect(refresh)
	refresh()


func _build_strip() -> void:
	strip = HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_END
	strip.add_theme_constant_override("separation", 4)
	strip.custom_minimum_size = Vector2(0, STRIP_H)
	strip.visible = false
	add_child(strip)
	back_b = _make_button("left" if horizontal else "up", "<" if horizontal else "^")
	fwd_b = _make_button("right" if horizontal else "down", ">" if horizontal else "v")
	back_b.pressed.connect(_page.bind(-1))
	fwd_b.pressed.connect(_page.bind(1))


func _make_button(icon_name: String, fallback: String) -> Button:
	var b := Button.new()
	var path := ICON_DIR + "scroll_%s.png" % icon_name
	if ResourceLoader.exists(path):
		b.icon = load(path)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = icon_name.capitalize()
	else:
		b.text = fallback
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(BUTTON_W, STRIP_H)
	b.add_theme_font_size_override("font_size", 12)
	b.modulate.a = 0.8
	strip.add_child(b)
	return b


## True when there is more than fits.
func overflows() -> bool:
	return _bar != null and _bar.max_value - _bar.page > 1.0


## Show or hide the strip and the bar to match the options and the content.
func refresh() -> void:
	if target == null or not is_instance_valid(target):
		return
	visible = target.visible          # a hidden control takes no room, and neither do its buttons
	if target is ScrollContainer:
		var sc := target as ScrollContainer
		var bars := Settings.show_scrollbars
		var v_want: ScrollContainer.ScrollMode = _v_mode if bars else ScrollContainer.SCROLL_MODE_SHOW_NEVER
		var h_want: ScrollContainer.ScrollMode = _h_mode if bars else ScrollContainer.SCROLL_MODE_SHOW_NEVER
		if _v_mode != ScrollContainer.SCROLL_MODE_DISABLED and sc.vertical_scroll_mode != v_want:
			sc.vertical_scroll_mode = v_want
		if _h_mode != ScrollContainer.SCROLL_MODE_DISABLED and sc.horizontal_scroll_mode != h_want:
			sc.horizontal_scroll_mode = h_want
	else:
		_bar.modulate.a = 1.0 if Settings.show_scrollbars else 0.0      # a text label cannot hide its bar
	strip.visible = Settings.show_scroll_buttons and overflows()
	_update_buttons()


func _update_buttons() -> void:
	if back_b == null or _bar == null:
		return
	back_b.disabled = _bar.value <= 0.5
	fwd_b.disabled = _bar.value >= _bar.max_value - _bar.page - 0.5


## One page back (-1) or forward (1), a short slide unless the animation speed is Instant.
func _page(dir: int) -> void:
	var step := maxf(_bar.page, 1.0) * PAGE_FRACTION
	var goal := clampf(_bar.value + dir * step, 0.0, maxf(0.0, _bar.max_value - _bar.page))
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if Settings.speed_scale() <= 0.0 or not is_inside_tree():
		_bar.value = goal
		return
	_tween = create_tween()
	_tween.tween_property(_bar, "value", goal, 0.15 * Settings.speed_scale()).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
