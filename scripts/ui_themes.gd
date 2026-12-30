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
## To add a skin: the PNG in images/window_skins, a row in SKINS, its id in SKIN_ORDER and a name in SKIN_NAMES.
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
const SKINS := {
	"walnut": {
		"file": "res://images/window_skins/walnut.png",
		"frame": Rect2i(96, 0, 96, 96), "margin": 8, "band": 8,
		"small": Rect2i(96, 0, 96, 96), "small_margin": 8, "small_band": 8,
		"swap": true, "tile": false,
	},
	"regal": {
		"file": "res://images/window_skins/regal.png",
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
		var ramp = PALETTES[scheme].get("skin_ramp") if s.swap else null
		for y in rect.size.y:
			for x in rect.size.x:
				var c := img.get_pixel(x, y)
				if c.a < 0.5:
					img.set_pixel(x, y, fill)
				elif ramp != null:
					var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
					var sw: Color = ramp[0].lerp(ramp[1], l * 2.0) if l < 0.5 else ramp[1].lerp(ramp[2], (l - 0.5) * 2.0)
					img.set_pixel(x, y, Color(sw, c.a))
		tex = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _skin_source(skin: String) -> Image:
	if _src_cache.has(skin):
		return _src_cache[skin]
	var path: String = SKINS[skin].file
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
	_src_cache[skin] = img
	return img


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
	t.set_stylebox("hover", "PopupMenu", box(p, p.hover, p.border_hi, -1, false))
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
	var field := box(p, p.field, p.border, -1, false)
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
	# sliders (volume): a groove, the part to the left of the knob in the bar colour, and a small knob
	var groove := box(p, p.bar_bg, p.border, 3, false)
	groove.set_border_width_all(1)
	var filled := box(p, p.fill, p.fill, 3, false)
	filled.set_border_width_all(1)
	for sb in [groove, filled]:
		sb.content_margin_left = 0.0
		sb.content_margin_right = 0.0
		sb.content_margin_top = 4.0
		sb.content_margin_bottom = 4.0
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", _knob(p, false))
	t.set_icon("grabber_highlight", "HSlider", _knob(p, true))
	t.set_icon("grabber_disabled", "HSlider", _knob(p, false))
	# scroll bars
	var track := StyleBoxFlat.new()
	track.bg_color = Color(p.field, 0.8)
	track.set_corner_radius_all(int(p.radius))
	track.set_content_margin_all(4.0)      # this is what gives the bar its width (8 px); with none it cannot be seen
	var grab := StyleBoxFlat.new()
	grab.bg_color = p.border
	grab.set_corner_radius_all(int(p.radius))
	grab.set_content_margin_all(4.0)       # ... and the handle a length you can see in a very long list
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


## The knob of a slider: 12 x 20, a dark edge, the border colour inside, two grip lines.
static func _knob(p: Dictionary, hot: bool) -> Texture2D:
	var w := 12
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fill: Color = p.border_hi if hot else p.border
	for y in h:
		for x in w:
			if (x == 0 or x == w - 1) and (y == 0 or y == h - 1):
				continue
			if x == 0 or y == 0 or x == w - 1 or y == h - 1:
				img.set_pixel(x, y, p.clear)
			elif (x == 4 or x == 7) and y >= 5 and y <= h - 6:
				img.set_pixel(x, y, Color(p.clear, 0.55))
			else:
				img.set_pixel(x, y, fill)
	return ImageTexture.create_from_image(img)


static func _line(color: Color, thickness: int, vertical := false) -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = color
	l.thickness = maxi(1, thickness)
	l.vertical = vertical
	return l
