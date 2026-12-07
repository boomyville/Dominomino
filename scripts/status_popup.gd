extends Control
## A gain ("Fury +2", "+5 Shield"): its icon and text appear above a character, rise straight up and fade out.
## The HUD queues them (Hud.queue_status) and shows one at a time. It lays itself out (no container, no deferred font), so it
## looks the same the moment it appears.

const Icons = preload("res://scripts/icons.gd")
const Settings = preload("res://scripts/settings.gd")
const FONT_THEME: Theme = preload("res://themes/main_theme.tres")

const FONT_SIZE := 12
const GAP := 4.0               # between the icon and the text
const RISE := 34.0             # how far it floats up


var follow := Callable()      # see FloatingText.track
var _follow0 := Vector2.ZERO
var _origin := Vector2.ZERO
var _anim := Vector2.ZERO


func track(f: Callable) -> void:
	follow = f
	_follow0 = f.call()


func _process(_delta: float) -> void:
	var cam := Vector2.ZERO
	if follow.is_valid():
		cam = follow.call() - _follow0
	position = _origin + _anim + cam


func start(icon_kind: String, txt: String, pos: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font: Font = FONT_THEME.get_font("font", "SmallHeadingText")
	var text_w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var has_icon := icon_kind != "" and Icons.exists(icon_kind)
	var icon_w := float(Icons.SIZE) + GAP if has_icon else 0.0
	var h := float(maxi(Icons.SIZE, FONT_SIZE + 4))
	var w := icon_w + text_w
	size = Vector2(w, h)
	custom_minimum_size = size
	if has_icon:
		var icon := TextureRect.new()
		icon.texture = Icons.texture(icon_kind, Color.WHITE)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(0, (h - Icons.SIZE) / 2.0)
		icon.size = Vector2(Icons.SIZE, Icons.SIZE)
		add_child(icon)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(icon_w, (h - FONT_SIZE - 4.0) / 2.0)
	l.size = Vector2(text_w + 2.0, FONT_SIZE + 4.0)
	add_child(l)
	var start_pos := pos - Vector2(w / 2.0, h)       # pos is where the bottom middle of the popup starts
	_origin = start_pos
	position = start_pos
	var dur := 1.3 * clampf(Settings.speed_scale(), 0.5, 1.75)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_anim:y", -RISE, dur)
	tw.tween_property(self, "modulate:a", 0.0, 0.5 * dur).set_delay(0.5 * dur).set_ease(Tween.EASE_IN)
	tw.finished.connect(queue_free)
