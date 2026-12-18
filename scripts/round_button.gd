extends Button
## A round button with a picture on it. The picture is res://images/ui/<icon_name>.png (24 x 24 looks right; a missing file
## shows the first two letters of the name instead, so a button is never blank). The text of the button is not drawn: it is
## the tooltip, and the code may still read and write it (Stack 23 ...). badge is a small number on the lower right.

const UiThemes = preload("res://scripts/ui_themes.gd")

const ICON_DIR := "res://images/ui/"
const FONT_COLORS := ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]
static var _textures := {}

@export var icon_name := "":
	set(v):
		icon_name = v
		queue_redraw()
@export var diameter := 44.0

var badge := "":
	set(v):
		badge = v
		queue_redraw()


func _ready() -> void:
	clip_text = true
	custom_minimum_size = Vector2(diameter, diameter)
	# the filter comes from the window (Settings.apply_display): nearest, or linear when the picture is stretched smoothly
	for c in FONT_COLORS:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	restyle()


## The colours of the current theme (the HUD calls this again when the theme is changed).
func restyle() -> void:
	var p := UiThemes.pal()
	var r := int(diameter / 2.0)
	var classic: bool = UiThemes.active == "classic"
	var border: Color = p.get("round_border", p.border)
	var border_hi: Color = p.get("round_border", p.border_hi)
	add_theme_stylebox_override("normal", _style(Color(0.24, 0.25, 0.28) if classic else p.get("round_bg", p.bg), border, r))
	add_theme_stylebox_override("hover", _style(Color(0.32, 0.34, 0.39) if classic else p.get("round_hover", p.hover), Color(0.82, 0.86, 0.92) if classic else border_hi, r))
	add_theme_stylebox_override("pressed", _style(Color(0.16, 0.17, 0.2) if classic else p.get("round_press", p.press), Color(0.82, 0.86, 0.92) if classic else border_hi, r))
	add_theme_stylebox_override("disabled", _style(Color(0.2, 0.21, 0.24) if classic else p.get("round_dis", p.dis), Color(0.4, 0.42, 0.46) if classic else p.border_dis, r))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	queue_redraw()


func _style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	return sb


func _get_tooltip(_at: Vector2) -> String:
	return text


func _draw() -> void:
	var alpha := 0.4 if disabled else 1.0
	var tex := icon_texture(icon_name)
	if tex != null:
		draw_texture_rect(tex, Rect2(size * 0.2, size * 0.6), false, Color(1, 1, 1, alpha))
	else:
		var font := get_theme_font("font")
		var abbr := icon_name.left(2).to_upper()
		var w := font.get_string_size(abbr, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2((size.x - w) / 2.0, size.y / 2.0 + 4.0), abbr, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UiThemes.pal().get("round_text", UiThemes.pal().text), alpha))
	if badge != "":
		var font := get_theme_font("font")
		var w := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0
		var r := Rect2(size.x - w + 2.0, size.y - 15.0, w, 15.0)
		draw_rect(r, Color(0.1, 0.11, 0.14, 0.95))
		draw_rect(r, Color(0.62, 0.66, 0.72), false, 1.0)
		draw_string(font, Vector2(r.position.x + 4.0, r.position.y + 12.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)


## The picture of an icon name, or null if there is no file (yet). Looked up once.
static func icon_texture(name: String) -> Texture2D:
	if name == "":
		return null
	if _textures.has(name):
		return _textures[name]
	var path := ICON_DIR + name + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):          # not imported yet (the editor imports it when it is opened)
		var img := Image.load_from_file(path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	_textures[name] = tex
	return tex
