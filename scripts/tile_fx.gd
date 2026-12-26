extends RefCounted
## What shows on an effect tile of the board (special_tiles.gd). For each kind, the first of these that exists in DIR:
##   <kind>.tres   a SpriteFrames resource: its first animation, at its own speed
##   <kind>.png    a strip of square frames side by side, played at PNG_FPS
## and otherwise small round dots in the kind's colour that rise and fade out.

const DIR := "res://images/tile_effects/"
const PNG_FPS := 8.0
const DOTS := 7

static var _cache := {}      # kind -> SpriteFrames, Texture2D or false


static func _art(kind: String):
	if not _cache.has(kind):
		var art = false
		for ext in [".tres", ".png"]:
			var path: String = DIR + kind + ext
			if ResourceLoader.exists(path):
				art = load(path)
				break
		_cache[kind] = art
	return _cache[kind]


## centre: the middle of the tile, in board pixels (a tile is 32 x 16). time: seconds. seed_n: differs per cell, so that
## tiles do not move in step.
static func draw(ci: CanvasItem, kind: String, centre: Vector2, color: Color, time: float, seed_n: int, alpha: float = 1.0) -> void:
	var art = _art(kind)
	var foot := centre + Vector2(0, 6)       # a sprite stands with the middle of its bottom edge here
	if art is SpriteFrames:
		var anim: StringName = art.get_animation_names()[0]
		var count: int = art.get_frame_count(anim)
		if count > 0:
			var tex: Texture2D = art.get_frame_texture(anim, int(time * art.get_animation_speed(anim) + seed_n) % count)
			ci.draw_texture(tex, (foot - Vector2(tex.get_width() / 2.0, tex.get_height())).round(), Color(1, 1, 1, alpha))
			return
	elif art is Texture2D:
		var side: int = art.get_height()
		var count := maxi(1, art.get_width() / side)
		var frame := int(time * PNG_FPS + seed_n) % count
		var at := (foot - Vector2(side / 2.0, side)).round()
		ci.draw_texture_rect_region(art, Rect2(at, Vector2(side, side)), Rect2(frame * side, 0, side, side), Color(1, 1, 1, alpha))
		return
	var rng := RandomNumberGenerator.new()
	for i in DOTS:
		rng.seed = seed_n * 97 + i          # the same dot every frame: only the time moves it
		var start := Vector2(rng.randf_range(-9.0, 9.0), rng.randf_range(-3.0, 4.0))
		var speed := rng.randf_range(0.35, 0.8)      # rises per second
		var rise := rng.randf_range(9.0, 16.0)
		var t := fposmod(time * speed + rng.randf(), 1.0)
		var dot_alpha := minf(1.0, t * 5.0) * (1.0 - t) * alpha
		ci.draw_circle(centre + start + Vector2(0, -rise * t), rng.randf_range(0.9, 1.6), Color(color, dot_alpha))
