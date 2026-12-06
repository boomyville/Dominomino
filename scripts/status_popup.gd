extends HBoxContainer
## An effect gained or lost ("Boost +2"): its icon and a short text that pop up above a character, rise a little and fade.
## The HUD queues them (Hud.queue_status) and shows one at a time.

const Icons = preload("res://scripts/icons.gd")
const Settings = preload("res://scripts/settings.gd")

const BOX_W := 140.0           # the popup is centred in this width


func start(icon_kind: String, txt: String, pos: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 4)
	custom_minimum_size = Vector2(BOX_W, 0)
	size = Vector2(BOX_W, 18)
	if icon_kind != "" and Icons.exists(icon_kind):
		var icon := TextureRect.new()
		icon.texture = Icons.texture(icon_kind, Color.WHITE)
		icon.custom_minimum_size = Vector2(Icons.SIZE, Icons.SIZE)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
	var l := Label.new()
	l.text = txt
	l.theme_type_variation = &"SmallHeadingText"
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	position = pos - Vector2(BOX_W / 2.0, 8.0)
	pivot_offset = Vector2(BOX_W / 2.0, 8.0)
	scale = Vector2(0.5, 0.5)
	var dur := 1.3 * clampf(Settings.speed_scale(), 0.5, 1.75)
	var pop := create_tween()
	pop.tween_property(self, "scale", Vector2.ONE, 0.12 * dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position:y", position.y - 30.0, dur)
	tw.tween_property(self, "modulate:a", 0.0, 0.45 * dur).set_delay(0.55 * dur).set_ease(Tween.EASE_IN)
	tw.finished.connect(queue_free)
