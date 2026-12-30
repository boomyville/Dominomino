extends RefCounted
## The look of the windows, buttons and panels, in two parts picked in Settings: the colours ("Theme": green felt, walnut) and the
## border art ("Border": a window skin in the RPG Maker way, images/window_skins/<name>.png). Saved as Settings.ui_theme / ui_skin.
##
## Colours: a palette (PALETTES). Border: a skin (SKINS). build() turns the pair into a Theme, a copy of themes/main_theme.tres (so the
## fonts and text roles stay) with the boxes and colours replaced. The HUD puts that Theme on itself, so every window follows.
## Things drawn in code read pal() (round_button.gd, toast_stack.gd, stack_window.gd, domino_view.gd, hud.gd's hint line and tray).
##
## A skin PNG is a sheet like the RPG Maker windowskin: only the frame is used (the picture inside is transparent). The frame is cut
## in 9 and every transparent pixel of it gets the fill colour of the box (panel, button, hovered button ...), so one skin works with
## every palette. A skin can also be colour swapped (the palette has "skin_ramp": dark, middle, light) to match the scheme.
## Small parts (check boxes, switches, drop-down and spin arrows, lists, tabs, scroll bars, sliders) are made from a second,
## small sheet: images/window_skins/<name>_small.png, 16 x 16, a frame 3 pixels wide (CONTROL_MARGIN), transparent inside.
## Draw over it to change them all. It follows the same rules (the inside takes the box's colour, "swap" recolours it).
## To add a skin: the PNG and its _small PNG in images/window_skins, a row in SKINS, its id in SKIN_ORDER and a name in
## SKIN_NAMES.
## To add a colour scheme: a row in PALETTES, its id in ORDER and a name in NAMES.

const BASE: Theme = preload("res://themes/main_theme.tres")

const ORDER := ["felt", "walnut"]
const NAMES := {
	"felt": "Green felt",
	"walnut": "Walnut",
}

const SKIN_ORDER := ["walnut", "regal"]
const SKIN_NAMES := {
	"walnut": "Walnut",
	"regal": "Regal",
}

## file: the PNG. frame / margin / band: the window frame (a rectangle of the PNG, the size of its corners, the width of its line).
## small / small_margin / small_band: the same for buttons, text fields and small panels. swap: use the palette's skin_ramp.
## tile: repeat the edges of the frame (they have a pattern) instead of stretching them.
const CONTROL_MARGIN := 3       # the width of the frame of a _small sheet

const SKINS := {
	"walnut": {
		"file": "res://images/window_skins/walnut.png",
		"control": "res://images/window_skins/walnut_small.png",
		"frame": Rect2i(96, 0, 96, 96), "margin": 8, "band": 8,
		"small": Rect2i(96, 0, 96, 96), "small_margin": 8, "small_band": 8,
		"swap": true, "tile": false,
	},
	"regal": {
		"file": "res://images/window_skins/regal.png",
		"control": "res://images/window_skins/regal_small.png",
		"frame": Rect2i(96, 0, 96, 96), "margin": 32, "band": 9,
		"small": Rect2i(96, 96, 48, 48), "small_margin": 10, "small_band": 6,
		"swap": false, "tile": true,
	},
}

## bg / hover / press / dis: a button's fill in each state. panel: windows. field: text fields. border / border_hi / border_dis: frames
## when there is no skin. text, text_press, text_dis: button and label text. heading: titles. fill / bar_bg: HP-style bars.
## clear: the screen behind the board. dim: the wash behind a window.
## hint_bg / hint_bar / hint_text: the "what to do next" strip. toast_info / toast_warn: [strong, soft] ends of a toast.
## cap_bg / cap_text: a light label behind the captions under a domino (their icons are black). skin_ramp: see above.
## radius / bw / pad / shadow: shape of the boxes without a skin.
const PALETTES := {
	"felt": {
		"bg": Color(0.09, 0.33, 0.21), "hover": Color(0.13, 0.43, 0.27), "press": Color(0.04, 0.17, 0.11), "dis": Color(0.08, 0.21, 0.15),
		"panel": Color(0.06, 0.26, 0.17), "field": Color(0.03, 0.15, 0.10),
		"border": Color(0.84, 0.68, 0.32), "border_hi": Color(1.0, 0.86, 0.46), "border_press": Color(1.0, 0.86, 0.46), "border_dis": Color(0.34, 0.42, 0.3),
		"text": Color(0.98, 0.95, 0.84), "text_press": Color(1.0, 0.9, 0.55), "text_dis": Color(0.6, 0.68, 0.58), "heading": Color(1.0, 0.88, 0.5),
		"fill": Color(0.9, 0.72, 0.28), "bar_bg": Color(0.03, 0.15, 0.10), "clear": Color(0.035, 0.15, 0.10),
		"hint_bg": Color(0.02, 0.1, 0.07, 0.85), "hint_bar": Color(0.9, 0.72, 0.28), "hint_text": Color(0.98, 0.95, 0.84),
		"toast_info": [Color(0.07, 0.4, 0.26), Color(0.3, 0.7, 0.45)], "toast_warn": [Color(0.8, 0.28, 0.1), Color(0.95, 0.6, 0.2)],
		"cap_bg": Color(0.93, 0.90, 0.80, 0.94), "cap_text": Color(0.1, 0.1, 0.12),
		"skin_ramp": [Color(0.03, 0.09, 0.05), Color(0.6, 0.44, 0.14), Color(1.0, 0.93, 0.62)],
		"dim": Color(0.01, 0.07, 0.04, 0.78),
		"radius": 9, "bw": 3, "pad": 1, "shadow": 2,
	},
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
}

## The colours and the border in use (Settings.load_settings / set_ui_theme / set_ui_skin keep them equal to the saved ones).
static var active := "felt"
static var active_skin := "walnut"
static var _cache := {}
static var _tex_cache := {}
static var _src_cache := {}


static func pal(id: String = "") -> Dictionary:
	var k := id if PALETTES.has(id) else active
	return PALETTES[k]


## A rounded (or square) flat box in this palette's shape. Content margins: 6 x 4 as in main_theme.tres, plus the palette's pad.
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


## The Theme for this colour scheme and this border. Built once.
static func build(id: String = "", skin: String = "") -> Theme:
	var k := id if PALETTES.has(id) else active
	var s := skin if SKINS.has(skin) else active_skin
	var key := k + "/" + s
	if _cache.has(key):
		return _cache[key]
	var t: Theme = BASE.duplicate()
	_style(t, PALETTES[k], k, s)
	_cache[key] = t
	return t


## A box with the border art when the skin can be read (small: for buttons and small panels), else a flat one.
## bright: the hovered look. fill: the colour inside the frame.
static func _mk(p: Dictionary, scheme: String, skin: String, small: bool, fill: Color, border: Color, bright := 1.0, shadow := true) -> StyleBox:
	var tex := _skin_texture(skin, scheme, small, fill)
	if tex == null:
		return box(p, fill, border, -1, shadow)
	var s: Dictionary = SKINS[skin]
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	var m: int = s.small_margin if small else s.margin
	sb.set_texture_margin_all(m)
	if s.tile:
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.modulate_color = Color(bright, bright, bright, 1.0)
	var band: int = s.small_band if small else s.band
	# the text may touch the inner line of a small frame (a button is only about 30 high); windows get some air
	sb.content_margin_left = band + (3.0 if small else 2.0)
	sb.content_margin_right = band + (3.0 if small else 2.0)
	sb.content_margin_top = band - 3.0 if small else float(band)
	sb.content_margin_bottom = band - 3.0 if small else float(band)
	return sb


## The frame of a skin with its transparent pixels filled (and its colours swapped for a scheme that has a skin_ramp), as a texture.
static func _skin_texture(skin: String, scheme: String, small: bool, fill: Color) -> Texture2D:
	var s: Dictionary = SKINS[skin]
	var key := "%s|%s|%s|%s" % [skin, scheme if s.swap else "", small, fill.to_html()]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var src := _skin_source(skin)
	var tex: Texture2D = null
	if src != null:
		var rect: Rect2i = s.small if small else s.frame
		var img := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
		img.blit_rect(src, rect, Vector2i.ZERO)
		_paint(img, scheme if s.swap else "", fill)
		tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


## Fill the transparent pixels of a frame, and swap its colours for a scheme that has a skin_ramp ("" = keep them).
static func _paint(img: Image, scheme: String, fill: Color) -> void:
	var ramp = PALETTES[scheme].get("skin_ramp") if scheme != "" else null
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				img.set_pixel(x, y, fill)
			elif ramp != null:
				var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var sw: Color = ramp[0].lerp(ramp[1], l * 2.0) if l < 0.5 else ramp[1].lerp(ramp[2], (l - 0.5) * 2.0)
				img.set_pixel(x, y, Color(sw, c.a))


static func _skin_source(skin: String) -> Image:
	return _sheet(SKINS[skin].file)


## A skin PNG as an image (null when it cannot be read), read once.
static func _sheet(path: String) -> Image:
	if _src_cache.has(path):
		return _src_cache[path]
	var img: Image = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			img = res.get_image()
	elif FileAccess.file_exists(path):
		# not imported yet (running from the project folder): read the file directly
		img = Image.load_from_file(path)
	if img != null and not img.is_empty():
		img.convert(Image.FORMAT_RGBA8)
	else:
		img = null
	_src_cache[path] = img
	return img


# ---------- small parts, from the _small sheet ----------------------------

## The small frame at w x h with fill inside (corners as drawn, edges and middle stretched). A plain box without the sheet.
static func _small_image(scheme: String, skin: String, fill: Color, w: int, h: int) -> Image:
	var s: Dictionary = SKINS[skin]
	var src := _sheet(s.control)
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	if src == null:
		out.fill(PALETTES[scheme].border)
		out.fill_rect(Rect2i(2, 2, w - 4, h - 4), fill)
		return out
	var sheet: Image = src.duplicate()
	_paint(sheet, scheme if s.swap else "", fill)
	var m := CONTROL_MARGIN
	for y in h:
		for x in w:
			var from_x := x if x < m else (sheet.get_width() - (w - x) if x >= w - m else clampi(x, m, sheet.get_width() - m - 1))
			var from_y := y if y < m else (sheet.get_height() - (h - y) if y >= h - m else clampi(y, m, sheet.get_height() - m - 1))
			out.set_pixel(x, y, sheet.get_pixel(from_x, from_y))
	return out


## A stretchable box of the small frame. pad: the space inside, left / right and top / bottom.
static func _small_box(scheme: String, skin: String, fill: Color, pad := Vector2(6, 4), bright := 1.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(_small_image(scheme, skin, fill, 16, 16))
	sb.set_texture_margin_all(CONTROL_MARGIN)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	sb.modulate_color = Color(bright, bright, bright, 1.0)
	return sb


## The image as an icon; dim: the greyed look of a disabled one.
static func _icon(img: Image, dim := false) -> ImageTexture:
	if dim:
		img = img.duplicate()
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * 0.45))
	return ImageTexture.create_from_image(img)


static func _check_image(p: Dictionary, scheme: String, skin: String, on: bool) -> Image:
	var img := _small_image(scheme, skin, p.field, 16, 16)
	if on:      # a tick, 3 pixels thick
		var at := [Vector2i(4, 7), Vector2i(5, 8), Vector2i(6, 9), Vector2i(7, 8), Vector2i(8, 7), Vector2i(9, 6), Vector2i(10, 5), Vector2i(11, 4)]
		for point in at:
			for down in 3:
				img.set_pixel(point.x, point.y + down, p.text)
	return img


static func _radio_image(p: Dictionary, scheme: String, skin: String, on: bool) -> Image:
	var img := _small_image(scheme, skin, p.field, 16, 16)
	for y in 16:      # cut the corners off: a diamond-like round
		for x in 16:
			if mini(x, 15 - x) + mini(y, 15 - y) < 4:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif mini(x, 15 - x) + mini(y, 15 - y) == 4:
				img.set_pixel(x, y, p.border)
	if on:
		img.fill_rect(Rect2i(5, 5, 6, 6), p.text)
	return img


static func _switch_image(p: Dictionary, scheme: String, skin: String, on: bool, mirrored := false) -> Image:
	var img := _small_image(scheme, skin, p.fill if on else p.field, 30, 16)
	var knob := _small_image(scheme, skin, p.text if on else p.border, 12, 12)
	img.blit_rect(knob, Rect2i(0, 0, 12, 12), Vector2i(16 if on != mirrored else 2, 2))
	return img


## A solid triangle, w wide (odd) pointing down, or up.
static func _arrow_image(color: Color, w: int, up := false) -> Image:
	var h := (w + 1) / 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var row := h - 1 - y if up else y
		for x in range(y, w - y):
			img.set_pixel(x, row, color)
	return img


static func _style_small(t: Theme, p: Dictionary, scheme: String, skin: String) -> void:
	for on in [true, false]:
		var check := _check_image(p, scheme, skin, on)
		var radio := _radio_image(p, scheme, skin, on)
		var state := "checked" if on else "unchecked"
		for type in ["CheckBox", "PopupMenu"]:
			t.set_icon(state, type, _icon(check))
			t.set_icon(state + "_disabled", type, _icon(check, true))
			t.set_icon("radio_" + state, type, _icon(radio))
			t.set_icon("radio_" + state + "_disabled", type, _icon(radio, true))
		for mirrored in [false, true]:
			var switch := _switch_image(p, scheme, skin, on, mirrored)
			var name := state + ("_mirrored" if mirrored else "")
			t.set_icon(name, "CheckButton", _icon(switch))
			t.set_icon(state + "_disabled" + ("_mirrored" if mirrored else ""), "CheckButton", _icon(switch, true))
	t.set_icon("arrow", "OptionButton", _icon(_arrow_image(p.border_hi, 11)))
	for way in ["up", "down"]:
		var arrow := _arrow_image(p.border_hi, 9, way == "up")
		t.set_icon(way, "SpinBox", _icon(arrow))
		t.set_icon(way + "_hover", "SpinBox", _icon(_arrow_image(p.text, 9, way == "up")))
		t.set_icon(way + "_pressed", "SpinBox", _icon(_arrow_image(p.text, 9, way == "up")))
		t.set_icon(way + "_disabled", "SpinBox", _icon(arrow, true))
		t.set_stylebox(way + "_background", "SpinBox", _small_box(scheme, skin, p.bg, Vector2.ZERO))
		t.set_stylebox(way + "_background_hovered", "SpinBox", _small_box(scheme, skin, p.hover, Vector2.ZERO, 1.2))
		t.set_stylebox(way + "_background_pressed", "SpinBox", _small_box(scheme, skin, p.press, Vector2.ZERO, 0.9))
		t.set_stylebox(way + "_background_disabled", "SpinBox", _small_box(scheme, skin, p.dis, Vector2.ZERO, 0.6))
	t.set_stylebox("field_and_buttons_separator", "SpinBox", StyleBoxEmpty.new())
	t.set_stylebox("up_down_buttons_separator", "SpinBox", StyleBoxEmpty.new())


static func _style(t: Theme, p: Dictionary, scheme: String, skin: String) -> void:
	var normal := _mk(p, scheme, skin, true, p.bg, p.border)
	var hover := _mk(p, scheme, skin, true, p.hover, p.border_hi, 1.2)
	var pressed := _mk(p, scheme, skin, true, p.press, p.border_press, 0.9, false)
	var disabled := _mk(p, scheme, skin, true, p.dis, p.border_dis, 0.6, false)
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
	# windows: the scenes' root PanelContainers have the variation WindowPanel (big frame); any other panel gets the small one
	var panel := _mk(p, scheme, skin, true, p.panel, p.border)
	var window := _mk(p, scheme, skin, false, p.panel, p.border)
	t.set_stylebox("panel", "Panel", panel)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_type_variation("WindowPanel", "PanelContainer")
	t.set_stylebox("panel", "WindowPanel", window)
	t.set_stylebox("panel", "PopupPanel", panel)
	t.set_stylebox("panel", "PopupMenu", panel)
	t.set_stylebox("hover", "PopupMenu", _small_box(scheme, skin, p.hover))
	t.set_stylebox("separator", "PopupMenu", _line(p.border, 1))
	for c in ["font_color", "font_hover_color", "font_accelerator_color"]:
		t.set_color(c, "PopupMenu", p.text)
	t.set_color("font_disabled_color", "PopupMenu", p.text_dis)
	t.set_stylebox("panel", "TooltipPanel", _mk(p, scheme, skin, true, p.panel, p.border_hi, 1.0, false))
	t.set_color("font_color", "TooltipLabel", p.text)
	# text fields
	t.set_stylebox("normal", "LineEdit", _mk(p, scheme, skin, true, p.field, p.border, 1.0, false))
	t.set_stylebox("focus", "LineEdit", _mk(p, scheme, skin, true, p.field, p.border_hi, 1.2, false))
	t.set_stylebox("read_only", "LineEdit", _mk(p, scheme, skin, true, p.dis, p.border_dis, 0.6, false))
	t.set_color("font_color", "LineEdit", p.text)
	t.set_color("font_uneditable_color", "LineEdit", p.text_dis)
	t.set_color("font_placeholder_color", "LineEdit", Color(p.text, 0.45))
	t.set_color("caret_color", "LineEdit", p.text)
	t.set_color("selection_color", "LineEdit", Color(p.fill, 0.55))
	var field := _small_box(scheme, skin, p.field)
	t.set_stylebox("normal", "TextEdit", field)
	t.set_stylebox("focus", "TextEdit", _small_box(scheme, skin, p.field, Vector2(6, 4), 1.2))
	t.set_stylebox("read_only", "TextEdit", _small_box(scheme, skin, p.dis, Vector2(6, 4), 0.6))
	t.set_color("font_color", "TextEdit", p.text)
	# bars
	t.set_stylebox("background", "ProgressBar", _small_box(scheme, skin, p.bar_bg, Vector2.ZERO))
	t.set_stylebox("fill", "ProgressBar", _small_box(scheme, skin, p.fill, Vector2.ZERO))
	t.set_color("font_color", "ProgressBar", p.text)
	# sliders (volume): a groove, the part to the left of the knob in the bar colour, and a small knob
	var groove := _small_box(scheme, skin, p.bar_bg, Vector2(0, 4))
	var filled := _small_box(scheme, skin, p.fill, Vector2(0, 4))
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", _knob(p, scheme, skin, false))
	t.set_icon("grabber_highlight", "HSlider", _knob(p, scheme, skin, true))
	t.set_icon("grabber_disabled", "HSlider", _knob(p, scheme, skin, false))
	# scroll bars (the content margins give the bar its width, 8 px, and the handle a length you can see)
	var track := _small_box(scheme, skin, p.field, Vector2(4, 4))
	var grab := _small_box(scheme, skin, p.border, Vector2(4, 4))
	var grab_hi := _small_box(scheme, skin, p.border_hi, Vector2(4, 4), 1.2)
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
	t.set_stylebox("selected", "ItemList", _small_box(scheme, skin, p.press))
	t.set_stylebox("selected_focus", "ItemList", _small_box(scheme, skin, p.press, Vector2(6, 4), 1.2))
	t.set_stylebox("panel", "ItemList", field)
	t.set_color("font_selected_color", "TabBar", p.text)
	t.set_color("font_unselected_color", "TabBar", p.text_dis)
	for type in ["TabBar", "TabContainer"]:
		t.set_stylebox("tab_selected", type, _small_box(scheme, skin, p.panel, Vector2(8, 5), 1.2))
		t.set_stylebox("tab_unselected", type, _small_box(scheme, skin, p.bg, Vector2(8, 5)))
		t.set_stylebox("tab_hovered", type, _small_box(scheme, skin, p.hover, Vector2(8, 5), 1.2))
	for type in ["CounterText", "SmallHeadingText"]:
		t.set_color("font_color", type, p.text)
	for type in ["HeadingText", "DisplayHeading"]:
		t.set_color("font_color", type, p.heading)
	_style_small(t, p, scheme, skin)


## The knob of a slider: 12 x 20, the small frame filled with the border colour, two grip lines.
static func _knob(p: Dictionary, scheme: String, skin: String, hot: bool) -> Texture2D:
	var img := _small_image(scheme, skin, p.border_hi if hot else p.border, 12, 20)
	for x in [4, 7]:
		img.fill_rect(Rect2i(x, 5, 1, 10), p.clear)
	return ImageTexture.create_from_image(img)


static func _line(color: Color, thickness: int, vertical := false) -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = color
	l.thickness = maxi(1, thickness)
	l.vertical = vertical
	return l
