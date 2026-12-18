extends Control
## Short-lived messages stacked above the hint line (bottom left): "Pips must match", "Needs 2 energy", the newest line of the
## battle log ... The hint line itself stays (it says what to do next); these say what just happened.
## A toast slides in from the left and pushes the older ones up. It stays SHOW_SEC, then fades for FADE_SEC while it floats
## up by RISE px and the space it held closes.
##   crowded (CROWD_AT or more still showing): each stays only CROWDED_SEC, so the stack drains quickly
##   more than MAX_ITEMS: the oldest goes at once
##   the same text again: the toast already there starts over (with a count) instead of stacking a copy
## hud.gd puts this node on the top of the hint line every frame, so it follows the button bar when the hand is lowered.
## Kinds: "info" (blue), "warn" (orange: something was refused), "alert" (orange, stays longer).

const Settings = preload("res://scripts/settings.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")

const WIDTH := 300.0
const MAX_ITEMS := 10
const CROWD_AT := 5
const SHOW_SEC := 2.0
const CROWDED_SEC := 1.0
const ALERT_SEC := 3.0
const FADE_SEC := 1.0
const SLIDE_SEC := 0.18
const GAP := 3.0
const RISE := 18.0          # how far a toast floats up while it fades
const CLOSE_AT := 0.3       # its space closes over the last part of the fade (alpha below this)


class Item extends RefCounted:
	var wrap: Control
	var panel: PanelContainer
	var label: Label
	var text := ""
	var kind := "info"
	var count := 1
	var born := 0         # when it was shown (again) in ms
	var fade_t0 := -1     # when it started to fade (-1 = not yet); once it fades it never comes back, only a repeat revives it
	var slide_t0 := 0
	var rise := 0.0       # px it has floated up (0 until it fades)
	var close := 1.0      # how much of its height is still taken in the stack (1 shown, 0 gone)


var _items: Array = []   # Item, oldest first
var _styles := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	restyle()


## The ends of the blue and the orange come from the theme. Toasts already showing keep the old look until they are gone.
func restyle() -> void:
	var p := UiThemes.pal()
	_styles["info"] = _make_style(p.toast_info[0], p.toast_info[1])
	_styles["warn"] = _make_style(p.toast_warn[0], p.toast_warn[1])
	_styles["alert"] = _styles["warn"]


## A panel picture that is strong blue (or orange) on the left and clear on the right.
func _make_style(c0: Color, c1: Color) -> StyleBoxTexture:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(c0, 0.92), Color(c1, 0.5), Color(c1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 8
	t.fill = GradientTexture2D.FILL_LINEAR
	t.fill_from = Vector2(0.0, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.content_margin_left = 12.0
	sb.content_margin_right = 24.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


func push(text: String, kind: String = "info") -> void:
	if text == "":
		return
	var now := Time.get_ticks_msec()
	for it in _items:
		if it.text == text:
			it.count += 1
			it.born = now
			it.fade_t0 = -1
			it.rise = 0.0
			it.close = 1.0
			it.panel.modulate.a = 1.0
			it.label.text = _line(it)
			return
	while _items.size() >= MAX_ITEMS:
		_remove(_items[0])
	var it := Item.new()
	it.text = text
	it.kind = kind
	it.born = now
	it.slide_t0 = now
	it.panel = PanelContainer.new()
	it.panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	it.panel.add_theme_stylebox_override("panel", _styles.get(kind, _styles["info"]))
	it.panel.custom_minimum_size = Vector2(WIDTH, 0.0)
	it.label = Label.new()
	it.label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	it.label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	it.label.add_theme_font_size_override("font_size", 16)
	it.label.add_theme_color_override("font_color", Color.WHITE)
	it.label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	it.label.add_theme_constant_override("outline_size", 4)
	it.label.text = _line(it)
	it.panel.add_child(it.label)
	it.wrap = Control.new()
	it.wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	it.wrap.clip_contents = true
	it.wrap.add_child(it.panel)
	add_child(it.wrap)
	it.wrap.size = Vector2(WIDTH, 0.0)
	_items.append(it)


func _line(it: Item) -> String:
	return it.text if it.count <= 1 else "%s  x%d" % [it.text, it.count]


func clear() -> void:
	for it in _items.duplicate():
		_remove(it)


func _remove(it: Item) -> void:
	_items.erase(it)
	it.wrap.queue_free()


func _process(_delta: float) -> void:
	if _items.is_empty():
		return
	var now := Time.get_ticks_msec()
	var live := 0
	for it in _items:
		if it.fade_t0 < 0:
			live += 1
	var crowded := live >= CROWD_AT
	var speed := clampf(Settings.speed_scale(), 0.5, 1.5)
	for it in _items.duplicate():
		if it.fade_t0 < 0:
			var sec: float = (ALERT_SEC if it.kind == "alert" else SHOW_SEC) * speed
			if crowded:
				sec = minf(sec, CROWDED_SEC)
			if (now - it.born) / 1000.0 >= sec:
				it.fade_t0 = now
		if it.fade_t0 >= 0:
			var a: float = 1.0 - (now - it.fade_t0) / (FADE_SEC * 1000.0)
			if a <= 0.0:
				_remove(it)
				continue
			it.panel.modulate.a = a
			it.rise = RISE * (1.0 - a * a)          # fast at first, then it settles
			it.close = clampf(a / CLOSE_AT, 0.0, 1.0)
	# newest at the bottom; each one grows from nothing as it arrives, which pushes the older ones up
	var y := 0.0
	for i in range(_items.size() - 1, -1, -1):
		var it: Item = _items[i]
		var k := clampf((now - it.slide_t0) / (SLIDE_SEC * 1000.0), 0.0, 1.0)
		k = 1.0 - (1.0 - k) * (1.0 - k)
		var full: float = it.panel.get_combined_minimum_size().y
		var h := full * k * it.close
		it.panel.size = Vector2(WIDTH, full)
		it.panel.position = Vector2(-WIDTH * (1.0 - k), 0.0)
		it.wrap.size = Vector2(WIDTH, h)
		y += h
		it.wrap.position = Vector2(0.0, -y - it.rise)
		y += GAP * k * it.close
