extends RefCounted
## The look of the windows, buttons and panels. Five themes, picked in Settings ("Theme"), saved as Settings.ui_theme.
## A theme is only a palette (PALETTES) plus a few shape numbers: build() turns it into a Theme (a copy of themes/main_theme.tres, so
## the fonts and the text roles stay, with the boxes and colours replaced). The HUD puts that Theme on itself, so every window follows.
## Things drawn in code read pal() (round_button.gd, toast_stack.gd, stack_window.gd, hud.gd's hint line and tray).
## To add a theme: a row in PALETTES, its id in ORDER and a name in NAMES.

const BASE: Theme = preload("res://themes/main_theme.tres")

const ORDER := ["classic", "ebony", "felt", "walnut", "bone"]
const NAMES := {
	"classic": "Classic",
	"ebony": "Ebony",
	"felt": "Green felt",
	"walnut": "Walnut",
	"bone": "Bone",
}

## bg / hover / press / dis: a button's fill in each state. panel: windows. border / border_hi / border_dis: frames.
## text, text_press, text_dis: button and label text. heading: titles. fill / bar_bg: HP-style bars. clear: the screen behind the board.
## hint_bg / hint_bar / hint_text: the "what to do next" strip. toast_info / toast_warn: [strong, soft] ends of a toast.
## dim: the wash behind a window. round_*: optional, round picture buttons (the icons are white: a light theme needs dark buttons).
## cap_bg / cap_text: optional, a light label behind the captions under a domino (their icons are black) on a dark tray.
## radius / bw / pad: corner radius, border width, extra padding of the boxes.
const PALETTES := {
	"classic": {
		"bg": Color(0.23, 0.24, 0.27), "hover": Color(0.29, 0.32, 0.37), "press": Color(0.14, 0.3, 0.4), "dis": Color(0.2, 0.21, 0.23),
		"panel": Color(0.24, 0.25, 0.28), "field": Color(0.19, 0.2, 0.22),
		"border": Color(0.62, 0.66, 0.72), "border_hi": Color(0.62, 0.66, 0.72), "border_press": Color(0.22, 0.43, 0.54), "border_dis": Color(0.48, 0.5, 0.54),
		"text": Color(1, 1, 1), "text_press": Color(1, 1, 1), "text_dis": Color(1, 1, 1), "heading": Color(1, 1, 1),
		"fill": Color(0.2, 0.55, 0.72), "bar_bg": Color(0.19, 0.2, 0.22), "clear": Color(0.18, 0.19, 0.21),
		"hint_bg": Color(0.04, 0.06, 0.11, 0.80), "hint_bar": Color(1.0, 0.82, 0.30), "hint_text": Color(1, 1, 1),
		"toast_info": [Color(0.10, 0.40, 1.0), Color(0.25, 0.65, 1.0)], "toast_warn": [Color(1.0, 0.34, 0.08), Color(1.0, 0.62, 0.18)],
		"dim": Color(1, 1, 1, 0.8),
		"radius": 0, "bw": 2, "pad": 0, "shadow": 0,
	},
	# black tiles with ivory edges, red pips
	"ebony": {
		"bg": Color(0.10, 0.10, 0.11), "hover": Color(0.19, 0.18, 0.18), "press": Color(0.93, 0.90, 0.80), "dis": Color(0.08, 0.08, 0.09),
		"panel": Color(0.07, 0.07, 0.08), "field": Color(0.03, 0.03, 0.04),
		"border": Color(0.84, 0.81, 0.71), "border_hi": Color(1.0, 0.97, 0.88), "border_press": Color(1.0, 0.97, 0.88), "border_dis": Color(0.36, 0.35, 0.32),
		"text": Color(0.96, 0.94, 0.88), "text_press": Color(0.08, 0.08, 0.09), "text_dis": Color(0.5, 0.49, 0.46), "heading": Color(1.0, 0.97, 0.88),
		"fill": Color(0.82, 0.2, 0.2), "bar_bg": Color(0.03, 0.03, 0.04), "clear": Color(0.04, 0.04, 0.05),
		"hint_bg": Color(0.02, 0.02, 0.03, 0.88), "hint_bar": Color(0.86, 0.2, 0.2), "hint_text": Color(0.96, 0.94, 0.88),
		"toast_info": [Color(0.55, 0.52, 0.45), Color(0.93, 0.90, 0.80)], "toast_warn": [Color(0.78, 0.14, 0.14), Color(1.0, 0.42, 0.3)],
		"cap_bg": Color(0.93, 0.90, 0.80, 0.94), "cap_text": Color(0.1, 0.1, 0.12),
		"dim": Color(0, 0, 0, 0.72),
		"radius": 6, "bw": 3, "pad": 1, "shadow": 3,
	},
	# the baize of a card-room table, brass trim
	"felt": {
		"bg": Color(0.09, 0.33, 0.21), "hover": Color(0.13, 0.43, 0.27), "press": Color(0.04, 0.17, 0.11), "dis": Color(0.08, 0.21, 0.15),
		"panel": Color(0.06, 0.26, 0.17), "field": Color(0.03, 0.15, 0.10),
		"border": Color(0.84, 0.68, 0.32), "border_hi": Color(1.0, 0.86, 0.46), "border_press": Color(1.0, 0.86, 0.46), "border_dis": Color(0.34, 0.42, 0.3),
		"text": Color(0.98, 0.95, 0.84), "text_press": Color(1.0, 0.9, 0.55), "text_dis": Color(0.6, 0.68, 0.58), "heading": Color(1.0, 0.88, 0.5),
		"fill": Color(0.9, 0.72, 0.28), "bar_bg": Color(0.03, 0.15, 0.10), "clear": Color(0.035, 0.15, 0.10),
		"hint_bg": Color(0.02, 0.1, 0.07, 0.85), "hint_bar": Color(0.9, 0.72, 0.28), "hint_text": Color(0.98, 0.95, 0.84),
		"toast_info": [Color(0.07, 0.4, 0.26), Color(0.3, 0.7, 0.45)], "toast_warn": [Color(0.8, 0.28, 0.1), Color(0.95, 0.6, 0.2)],
		"cap_bg": Color(0.93, 0.90, 0.80, 0.94), "cap_text": Color(0.1, 0.1, 0.12),
		"dim": Color(0.01, 0.07, 0.04, 0.78),
		"radius": 9, "bw": 3, "pad": 1, "shadow": 2,
	},
	# the wooden domino box: dark wood, brass corners
	"walnut": {
		"bg": Color(0.34, 0.20, 0.11), "hover": Color(0.45, 0.28, 0.15), "press": Color(0.15, 0.08, 0.04), "dis": Color(0.2, 0.13, 0.08),
		"panel": Color(0.25, 0.14, 0.08), "field": Color(0.13, 0.07, 0.04),
		"border": Color(0.78, 0.58, 0.26), "border_hi": Color(0.96, 0.78, 0.4), "border_press": Color(0.96, 0.78, 0.4), "border_dis": Color(0.42, 0.32, 0.22),
		"text": Color(0.98, 0.91, 0.77), "text_press": Color(1.0, 0.86, 0.5), "text_dis": Color(0.6, 0.5, 0.4), "heading": Color(0.98, 0.8, 0.42),
		"fill": Color(0.8, 0.46, 0.16), "bar_bg": Color(0.13, 0.07, 0.04), "clear": Color(0.11, 0.065, 0.04),
		"hint_bg": Color(0.09, 0.05, 0.03, 0.86), "hint_bar": Color(0.96, 0.78, 0.4), "hint_text": Color(0.98, 0.91, 0.77),
		"toast_info": [Color(0.55, 0.33, 0.12), Color(0.85, 0.62, 0.3)], "toast_warn": [Color(0.8, 0.2, 0.08), Color(1.0, 0.55, 0.2)],
		"cap_bg": Color(0.93, 0.90, 0.80, 0.94), "cap_text": Color(0.1, 0.1, 0.12),
		"dim": Color(0.06, 0.03, 0.01, 0.78),
		"radius": 3, "bw": 3, "pad": 3, "shadow": 3,
	},
	# the light one: ivory tiles with black ink
	"bone": {
		"bg": Color(0.88, 0.84, 0.72), "hover": Color(0.97, 0.94, 0.84), "press": Color(0.12, 0.12, 0.13), "dis": Color(0.78, 0.75, 0.66),
		"panel": Color(0.93, 0.90, 0.80), "field": Color(0.99, 0.97, 0.9),
		"border": Color(0.12, 0.12, 0.13), "border_hi": Color(0.7, 0.14, 0.14), "border_press": Color(0.12, 0.12, 0.13), "border_dis": Color(0.55, 0.52, 0.45),
		"text": Color(0.1, 0.1, 0.12), "text_press": Color(0.96, 0.94, 0.86), "text_dis": Color(0.45, 0.42, 0.36), "heading": Color(0.1, 0.1, 0.12),
		"fill": Color(0.75, 0.16, 0.16), "bar_bg": Color(0.78, 0.75, 0.66), "clear": Color(0.1, 0.26, 0.18),
		"hint_bg": Color(0.07, 0.07, 0.08, 0.88), "hint_bar": Color(0.86, 0.2, 0.2), "hint_text": Color(0.96, 0.94, 0.86),
		"toast_info": [Color(0.12, 0.12, 0.13), Color(0.5, 0.48, 0.42)], "toast_warn": [Color(0.72, 0.12, 0.12), Color(1.0, 0.45, 0.3)],
		"round_bg": Color(0.12, 0.12, 0.13), "round_hover": Color(0.28, 0.28, 0.3), "round_press": Color(0.04, 0.04, 0.05), "round_dis": Color(0.3, 0.3, 0.32),
		"round_border": Color(0.93, 0.90, 0.80), "round_text": Color(0.96, 0.94, 0.86),
		"dim": Color(0.04, 0.10, 0.07, 0.75),
		"radius": 6, "bw": 3, "pad": 1, "shadow": 2,
	},
}

## The theme in use (Settings.load_settings / set_ui_theme keep it equal to Settings.ui_theme).
static var active := "classic"
static var _cache := {}


static func pal(id: String = "") -> Dictionary:
	var k := id if PALETTES.has(id) else active
	return PALETTES[k]


## A rounded (or square) box in this palette's shape. Content margins: 6 x 4 as in main_theme.tres, plus the palette's pad.
static func box(p: Dictionary, bg: Color, border: Color, radius_override := -1, shadow := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(int(p.bw))
	sb.set_corner_radius_all(int(p.radius) if radius_override < 0 else radius_override)
	sb.content_margin_left = 6.0 + p.pad
	sb.content_margin_right = 6.0 + p.pad
	sb.content_margin_top = 4.0 + p.pad
	sb.content_margin_bottom = 4.0 + p.pad
	if shadow and int(p.shadow) > 0:
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = int(p.shadow)
		sb.shadow_offset = Vector2(0, int(p.shadow) - 1)
	return sb


## The strip behind the hand.
static func tray_style(id: String = "") -> StyleBoxFlat:
	var p := pal(id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = p.panel
	sb.border_color = p.border
	sb.border_width_top = int(p.bw)
	return sb


## The hint line: a dark strip with a bar on the left.
static func hint_style(id: String = "") -> StyleBoxFlat:
	var p := pal(id)
	var sb := StyleBoxFlat.new()
	sb.bg_color = p.hint_bg
	sb.border_width_left = 4
	sb.border_color = p.hint_bar
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb


## The Theme for this id: main_theme.tres with the boxes and colours of the palette. Built once.
static func build(id: String = "") -> Theme:
	var k := id if PALETTES.has(id) else active
	if _cache.has(k):
		return _cache[k]
	var t: Theme = BASE.duplicate()
	if k != "classic":
		_style(t, PALETTES[k])
	_cache[k] = t
	return t


static func _style(t: Theme, p: Dictionary) -> void:
	var normal := box(p, p.bg, p.border)
	var hover := box(p, p.hover, p.border_hi)
	var pressed := box(p, p.press, p.border_press, -1, false)
	var disabled := box(p, p.dis, p.border_dis, -1, false)
	for type in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, normal)
		t.set_stylebox("hover", type, hover)
		t.set_stylebox("pressed", type, pressed)
		t.set_stylebox("hover_pressed", type, pressed)
		t.set_stylebox("disabled", type, disabled)
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, p.text)
		t.set_color("font_hover_color", type, p.text)
		t.set_color("font_focus_color", type, p.text)
		t.set_color("font_pressed_color", type, p.text_press)
		t.set_color("font_hover_pressed_color", type, p.text_press)
		t.set_color("font_disabled_color", type, p.text_dis)
	for type in ["CheckBox", "CheckButton"]:
		for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(c, type, p.text)
		t.set_color("font_disabled_color", type, p.text_dis)
		for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			t.set_stylebox(s, type, StyleBoxEmpty.new())
	var panel := box(p, p.panel, p.border)
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "PopupPanel", panel)
	t.set_stylebox("panel", "PopupMenu", panel)
	t.set_stylebox("hover", "PopupMenu", box(p, p.hover, p.border_hi, -1, false))
	t.set_stylebox("separator", "PopupMenu", _line(p.border, 1))
	for c in ["font_color", "font_hover_color", "font_accelerator_color"]:
		t.set_color(c, "PopupMenu", p.text)
	t.set_color("font_disabled_color", "PopupMenu", p.text_dis)
	t.set_stylebox("panel", "TooltipPanel", box(p, p.panel, p.border_hi, -1, false))
	t.set_color("font_color", "TooltipLabel", p.text)
	# text fields
	var field := box(p, p.field, p.border, -1, false)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", box(p, p.field, p.border_hi, -1, false))
	t.set_stylebox("read_only", "LineEdit", box(p, p.dis, p.border_dis, -1, false))
	t.set_color("font_color", "LineEdit", p.text)
	t.set_color("font_uneditable_color", "LineEdit", p.text_dis)
	t.set_color("font_placeholder_color", "LineEdit", Color(p.text, 0.45))
	t.set_color("caret_color", "LineEdit", p.text)
	t.set_color("selection_color", "LineEdit", Color(p.fill, 0.55))
	t.set_stylebox("normal", "TextEdit", field)
	t.set_stylebox("focus", "TextEdit", box(p, p.field, p.border_hi, -1, false))
	t.set_color("font_color", "TextEdit", p.text)
	# bars
	var bar_bg := box(p, p.bar_bg, p.border, -1, false)
	bar_bg.set_border_width_all(maxi(1, int(p.bw) - 1))
	bar_bg.content_margin_left = 0.0
	bar_bg.content_margin_right = 0.0
	bar_bg.content_margin_top = 0.0
	bar_bg.content_margin_bottom = 0.0
	var bar_fill := box(p, p.fill, p.fill, maxi(0, int(p.radius) - 2), false)
	bar_fill.set_border_width_all(0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", p.text)
	# scroll bars
	var track := StyleBoxFlat.new()
	track.bg_color = Color(p.field, 0.8)
	track.set_corner_radius_all(int(p.radius))
	var grab := StyleBoxFlat.new()
	grab.bg_color = p.border
	grab.set_corner_radius_all(int(p.radius))
	var grab_hi := grab.duplicate()
	grab_hi.bg_color = p.border_hi
	for type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, track)
		t.set_stylebox("scroll_focus", type, track)
		t.set_stylebox("grabber", type, grab)
		t.set_stylebox("grabber_highlight", type, grab_hi)
		t.set_stylebox("grabber_pressed", type, grab_hi)
	t.set_stylebox("separator", "HSeparator", _line(p.border, int(p.bw)))
	t.set_stylebox("separator", "VSeparator", _line(p.border, int(p.bw), true))
	# text
	t.set_color("font_color", "Label", p.text)
	t.set_color("default_color", "RichTextLabel", p.text)
	t.set_color("font_color", "ItemList", p.text)
	t.set_color("font_selected_color", "ItemList", p.text_press)
	t.set_stylebox("selected", "ItemList", box(p, p.press, p.border_press, -1, false))
	t.set_stylebox("selected_focus", "ItemList", box(p, p.press, p.border_press, -1, false))
	t.set_stylebox("panel", "ItemList", field)
	t.set_color("font_selected_color", "TabBar", p.text)
	t.set_color("font_unselected_color", "TabBar", p.text_dis)
	t.set_stylebox("tab_selected", "TabBar", box(p, p.panel, p.border_hi, -1, false))
	t.set_stylebox("tab_unselected", "TabBar", box(p, p.bg, p.border, -1, false))
	t.set_stylebox("tab_hovered", "TabBar", box(p, p.hover, p.border_hi, -1, false))
	for type in ["CounterText", "SmallHeadingText"]:
		t.set_color("font_color", type, p.text)
	for type in ["HeadingText", "DisplayHeading"]:
		t.set_color("font_color", type, p.heading)


static func _line(color: Color, thickness: int, vertical := false) -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = color
	l.thickness = maxi(1, thickness)
	l.vertical = vertical
	return l
