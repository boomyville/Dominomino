extends RefCounted
## How a domino looks when it is lying flat (in the hand, in the pick window).
## The isometric board dominoes are drawn by main.gd.

## Pip layout of each number, as positions in a 3 x 3 grid (0 to 8, row by row).
const PIPS := [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]


## The ? (-1) and X (-2) halves, as 5 x 5 pixel glyphs. s is the size of one pixel.
const GLYPHS := {-1: [".###.", "#...#", "..##.", ".....", "..#.."], -2: ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"]}


static func glyph(ci: CanvasItem, centre: Vector2, n: int, col: Color, s: float = 2.0) -> void:
	var rows: Array = GLYPHS[n]
	var at := (centre - Vector2(2.5, 2.5) * s).round()
	for y in 5:
		for x in 5:
			if rows[y][x] == "#":
				ci.draw_rect(Rect2(at + Vector2(x, y) * s, Vector2(s, s)), col)


## One pip: a 2x2 texture (the black pixel image) or a plain rectangle if there is no texture.
static func dot(ci: CanvasItem, pos: Vector2, white: bool, dot_tex: Texture2D = null, kind: String = "") -> void:
	if kind != "":
		ci.draw_rect(Rect2(pos, Vector2(2, 2)), pip_color(kind, white))
	elif white or dot_tex == null:
		ci.draw_rect(Rect2(pos, Vector2(2, 2)), Color.WHITE if white else Color.BLACK)
	else:
		ci.draw_texture(dot_tex, pos)


## Pips that are not the natural ones: orange = changed for this battle only, green = changed for good (an event).
## kind is "t" or "p" (Domino.pip_kind). on_dark picks the lighter shade for a black body (the selected domino, a dark board).
const TEMP := Color(0.92, 0.42, 0.0)
const PERM := Color(0.0, 0.55, 0.16)
const TEMP_DARK := Color(1.0, 0.68, 0.2)
const PERM_DARK := Color(0.4, 1.0, 0.45)


static func pip_color(kind: String, on_dark: bool) -> Color:
	if kind == "t":
		return TEMP_DARK if on_dark else TEMP
	if kind == "p":
		return PERM_DARK if on_dark else PERM
	return Color.WHITE if on_dark else Color.BLACK


## The sand-timer mark of a domino that only exists for this battle: the second cue besides colour. c is its centre.
static func draw_hourglass(ci: CanvasItem, c: Vector2, s: float, col: Color = TEMP) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, -s * 1.4), c + Vector2(s, -s * 1.4), c]), col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s * 1.4), c + Vector2(s, s * 1.4), c]), col)
	ci.draw_rect(Rect2(c + Vector2(-s - 1, -s * 1.4 - 1), Vector2(2 * s + 2, 1)), col)
	ci.draw_rect(Rect2(c + Vector2(-s - 1, s * 1.4), Vector2(2 * s + 2, 1)), col)


## The outline of a domino shows its rarity: black for common, royal blue for uncommon, gold for rare (and legendary).
const BORDER_UNCOMMON := Color(0.16, 0.32, 0.88)
const BORDER_RARE := Color(0.92, 0.72, 0.1)
const Marks = preload("res://scripts/marks.gd")


static func border_of(d) -> Color:
	match d.data.rarity:
		"u":
			return BORDER_UNCOMMON
		"r", "l":
			return BORDER_RARE
	return Color.BLACK


## How a domino should be marked, for draw_flat: {halves: [{label, mark}, {label, mark}], tag, border}.
##   label  "1-6": the half has a range and no value yet (shop, rewards, your collection): the range is
##          written instead of pips. "" when the half shows pips.
##   mark   "u" for an unstable half (a small square in its corner) and "v" for a volatile half (a small
##          lightning bolt), "" for a stable half.
##   tag    the upgrade level above the top-right corner: "+", "++", "+++" (upgraded) or "-" (downgraded), then "T" for a domino
##          that always starts on top of the stack or "B" for the bottom (an event did that for good)
##   border the colour of the outline (border_of: the rarity)
static func sides(d) -> Dictionary:
	var out := []
	for i in 2:
		var spec = d.specs[i]
		var label := ""
		var mark := ""
		if spec.ranged():
			mark = "v" if spec.is_volatile() else "u"
			if d.unsettled():
				label = spec.text()
		out.append({"label": label, "mark": mark, "kind": d.pip_kind(i)})
	return {"halves": out, "tag": d.level_tag() + d.pin_tag(), "border": border_of(d), "mark": d.mark, "mark_n": d.mark_n,
			"tag_kind": d.level_kind(), "temp": d.is_temporary()}


## The number in a circle that shows a mark (see marks.gd): centred on c, in the colour of the mark.
static func draw_badge(ci: CanvasItem, c: Vector2, kind: String, n: int, radius: float) -> void:
	if not Marks.valid(kind) or n <= 0:
		return
	ci.draw_circle(c, radius, Marks.BADGE[kind])
	ci.draw_arc(c, radius, 0.0, TAU, 20, Color.BLACK, 1.0)
	var font: Font = ThemeDB.fallback_font       # (the board is a Node2D with no theme)
	var fs := maxi(8, roundi(radius * 1.3))
	var txt := str(n)
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string(font, Vector2(c.x - w / 2.0, c.y + fs * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


## The pixel art of the dominoes. Replace the PNGs to change the look. Big ones (hand, dragged, flying, info card):
##   border.png   48 x 48, nine 16 x 16 pieces: corners stay, edges and middle stretch (like an RPG Maker window skin)
##   pip.png      4 x 4
##   optional     border_selected.png, border_uncommon.png, border_rare.png (same layout)
## Small ones (shop, draw pile, library, pick windows) use the same names with _small: border_small.png (24 x 24,
## or 18 x 18 or 12 x 12: a piece is a third of the width) and pip_small.png (2 x 2).
const SKIN_DIR := "res://images/domino_skin/"
static var _skin_cache := {}


static func skin(name: String) -> Texture2D:
	if not _skin_cache.has(name):
		var path := SKIN_DIR + name + ".png"
		_skin_cache[name] = load(path) if ResourceLoader.exists(path) else null
	return _skin_cache[name]


## A copy of a skin picture made at run time: "inverted" (the selected domino) or "white" (a shape to tint).
static func _recoloured(name: String, how: String) -> Texture2D:
	var key := name + ":" + how
	if not _skin_cache.has(key):
		var img := skin(name).get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var p := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(1.0 - p.r, 1.0 - p.g, 1.0 - p.b, p.a) if how == "inverted" else Color(1, 1, 1, p.a))
		_skin_cache[key] = ImageTexture.create_from_image(img)
	return _skin_cache[key]


## Draw a square 3 x 3 skin into rect. Corners keep their size unless the rect is too small for two of them.
static func draw_nine(ci: CanvasItem, tex: Texture2D, rect: Rect2, tint: Color) -> void:
	var slice := floorf(tex.get_width() / 3.0)
	var cw := minf(slice, floorf(rect.size.x / 2.0))
	var ch := minf(slice, floorf(rect.size.y / 2.0))
	var xs := [rect.position.x, rect.position.x + cw, rect.end.x - cw, rect.end.x]
	var ys := [rect.position.y, rect.position.y + ch, rect.end.y - ch, rect.end.y]
	for row in 3:
		for col in 3:
			var dest := Rect2(xs[col], ys[row], xs[col + 1] - xs[col], ys[row + 1] - ys[row])
			if dest.size.x > 0.0 and dest.size.y > 0.0:
				ci.draw_texture_rect_region(tex, dest, Rect2(col * slice, row * slice, slice, slice), tint)


## The body of a domino (size is "" or "_small"), drawn in screen pixels so the art is never blurred by the zoom.
static func _skin_body(ci: CanvasItem, zoom: float, inverted: bool, tint: Color, edge: Color, size: String) -> void:
	var half := Vector2(roundf(24.0 * zoom), roundf(12.0 * zoom))
	var rect := Rect2(-half, half * 2.0)
	var special := "border_uncommon" if edge == BORDER_UNCOMMON else ("border_rare" if edge == BORDER_RARE else "")
	var tex := skin("border" + size)
	var outline := edge != Color.BLACK
	if inverted:
		tex = skin("border" + size + "_selected")
		if tex == null:
			tex = _recoloured("border" + size, "inverted")
	elif special != "" and skin(special.replace("border", "border" + size)) != null:
		tex = skin(special.replace("border", "border" + size))
		outline = false
	draw_nine(ci, tex, rect, Color.WHITE if inverted else tint)
	if outline:
		var width := 2.0 if size == "" else 1.0
		ci.draw_rect(rect.grow(-width / 2.0), edge, false, width)


## A flat 48 x 24 domino centred on c and turned by ang degrees.
## inverted = black body with white pips (selected / being dragged).
## look comes from sides(): a range written instead of pips, the unstable / volatile marks and the level tag.
## zoom draws it bigger (the info panel uses 2.5): 48 x 24 becomes 48 * zoom x 24 * zoom.
static func draw_flat(ci: CanvasItem, c: Vector2, ang: float, a: int, b: int, inverted: bool, dot_tex: Texture2D = null, look: Dictionary = {}, zoom: float = 1.0, use_skin: bool = false) -> void:
	var halves: Array = look.get("halves", [])
	ci.draw_set_transform(c, deg_to_rad(ang), Vector2(zoom, zoom))
	var mark: String = look.get("mark", "")
	var body: Color = Color.BLACK if inverted else (Marks.COLORS[mark] if Marks.valid(mark) else Color.WHITE)
	var ink := Color.WHITE if inverted else Color.BLACK
	var edge: Color = look.get("border", Color.BLACK)
	var size := "" if use_skin else "_small"
	var skinned := skin("border" + size) != null and skin("pip" + size) != null
	if skinned:
		ci.draw_set_transform(c, deg_to_rad(ang), Vector2.ONE)
		_skin_body(ci, zoom, inverted, body, edge, size)
		ci.draw_set_transform(c, deg_to_rad(ang), Vector2(zoom, zoom))
		ci.draw_line(Vector2(0, -10), Vector2(0, 10), ink, 1.0)
	else:
		ci.draw_rect(Rect2(-24, -12, 48, 24), body)
		ci.draw_rect(Rect2(-24, -12, 48, 24), edge, false, 1.0 if edge == Color.BLACK else 2.0)
		ci.draw_line(Vector2(0, -12), Vector2(0, 12), ink, 1.0)
	for i in 2:
		var x0 := -24.0 + 24.0 * i
		var n := a if i == 0 else b
		var half: Dictionary = halves[i] if halves.size() == 2 else {"label": "", "mark": ""}
		if half.label != "":
			var font: Font = ci.get_theme_font("font", "CounterText")
			ci.draw_string(font, Vector2(x0, 4), half.label, HORIZONTAL_ALIGNMENT_CENTER, 24, 11, ink)
		elif n < 0:
			glyph(ci, Vector2(x0 + 12, 0), n, ink)
		elif skinned:
			ci.draw_set_transform(c, deg_to_rad(ang), Vector2.ONE)
			_skin_pips(ci, x0, n, zoom, inverted, str(half.get("kind", "")), size)
			ci.draw_set_transform(c, deg_to_rad(ang), Vector2(zoom, zoom))
		else:
			_pips(ci, x0, n, inverted, dot_tex, str(half.get("kind", "")))
		_mark(ci, x0, half.mark, ink)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var box := (Vector2(12, 24) if posmod(roundi(ang / 90.0), 2) == 1 else Vector2(24, 12)) * zoom
	_decorate(ci, c, box, look, zoom)


## The mark badge, the sand timer and the level tag around a domino whose picture reaches `box` each way from c.
static func _decorate(ci: CanvasItem, c: Vector2, box: Vector2, look: Dictionary, zoom: float) -> void:
	var mark: String = look.get("mark", "")
	var edge: Color = look.get("border", Color.BLACK)
	if Marks.valid(mark):
		var hw := box
		var r := maxf(6.0, 5.0 * zoom)
		draw_badge(ci, c - hw + Vector2(r * 0.4, r * 0.4), mark, int(look.get("mark_n", 0)), r)
	var tag: String = look.get("tag", "")
	var tag_kind: String = look.get("tag_kind", "")
	if look.get("temp", false):
		var hh := box
		if zoom > 1.0:
			var bc := c + Vector2(-hh.x + 8.0 * zoom, hh.y - 5.0 * zoom)
			ci.draw_circle(bc, 5.5 * zoom, Color.WHITE)
			draw_hourglass(ci, bc, 2.0 * zoom)
		else:
			draw_hourglass(ci, c + Vector2(-hh.x + 5, -hh.y - 6), 2.0)
	if tag != "" and zoom > 1.0:
		# the big picture: a small white badge on the bottom-right corner (it needs no room above the domino)
		var font: Font = ci.get_theme_font("font", "CounterText")
		var fs := roundi(8 * zoom)
		var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0 * zoom
		var h := fs + 4.0 * zoom
		var half := box
		var r := Rect2(Vector2(c.x + half.x - w + 3.0 * zoom, c.y + half.y - h + 3.0 * zoom), Vector2(w, h))
		ci.draw_rect(r, Color.WHITE)
		ci.draw_rect(r, edge, false, 1.0)
		ci.draw_string(font, Vector2(r.position.x + 3.0 * zoom, r.position.y + h - 3.0 * zoom), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(0.7, 0.0, 0.0) if tag == "-" else pip_color(tag_kind, false))
	elif tag != "":
		var font: Font = ci.get_theme_font("font", "CounterText")
		var half_size := box
		var fs := roundi(11 * zoom)
		var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(font, Vector2(c.x + half_size.x - w, c.y - half_size.y - 5 * zoom), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(0.7, 0.0, 0.0) if tag == "-" else pip_color(tag_kind, false))


## A domino of the hand drawn slanted, the way it lies on the board (32 x 16 tiles and a 3 pixel lip, times zoom).
## Takes the same arguments as draw_flat; ang picks which of the four ways round it lies.
static func draw_slant(ci: CanvasItem, c: Vector2, ang: float, a: int, b: int, inverted: bool, look: Dictionary = {}, zoom: float = 2.0) -> void:
	var rot := posmod(roundi(ang / 90.0), 4)
	var span := Vector2(2, 1) if rot % 2 == 0 else Vector2(1, 2)      # tiles covered
	var lip := roundf(3.0 * zoom)
	# a point of the top face, from grid units measured from the domino's back corner
	var at := func(gx: float, gy: float) -> Vector2:
		var u := gx - span.x / 2.0
		var v := gy - span.y / 2.0
		return (c + Vector2((u - v) * 16.0 * zoom, (u + v) * 8.0 * zoom - lip / 2.0)).round()
	var mark: String = look.get("mark", "")
	var top_c: Color = Color(0.05, 0.05, 0.05) if inverted else (Marks.COLORS[mark] if Marks.valid(mark) else Color.WHITE)
	var left_c := Color(0.25, 0.25, 0.25) if inverted else top_c.darkened(0.2)
	var right_c := Color(0.4, 0.4, 0.4) if inverted else top_c.darkened(0.4)
	var ink := Color.WHITE if inverted else Color.BLACK
	var down := Vector2(0, lip)
	var back: Vector2 = at.call(0.0, 0.0)
	var east: Vector2 = at.call(span.x, 0.0)
	var front: Vector2 = at.call(span.x, span.y)
	var west: Vector2 = at.call(0.0, span.y)
	_face(ci, [west, front, front + down, west + down], left_c, Color.BLACK)
	_face(ci, [east, front, front + down, east + down], right_c, Color.BLACK)
	var edge: Color = look.get("border", Color.BLACK)
	_face(ci, [back, east, front, west], top_c, edge, 1.0 if edge == Color.BLACK else 2.0)
	if span.x == 2:
		ci.draw_line(at.call(1.0, 0.12), at.call(1.0, 0.88), ink, 1.0)
	else:
		ci.draw_line(at.call(0.12, 1.0), at.call(0.88, 1.0), ink, 1.0)
	# the cells of the two halves, in the order a, b (as Game.cells_of)
	var far := Vector2(1, 0) if rot % 2 == 0 else Vector2(0, 1)
	var cells := [Vector2.ZERO, far] if rot < 2 else [far, Vector2.ZERO]
	var halves: Array = look.get("halves", [])
	var size := "" if zoom > 1.0 else "_small"
	for i in 2:
		var cell: Vector2 = cells[i]
		var half: Dictionary = halves[i] if halves.size() == 2 else {"label": "", "mark": ""}
		var middle: Vector2 = at.call(cell.x + 0.5, cell.y + 0.5)
		if half.label != "":
			var font: Font = ci.get_theme_font("font", "CounterText")
			var fs := roundi(7 * zoom)
			ci.draw_string(font, middle + Vector2(-16.0 * zoom, fs * 0.35), half.label, HORIZONTAL_ALIGNMENT_CENTER, 32.0 * zoom, fs, ink)
		else:
			var kind := str(half.get("kind", ""))
			var tex := skin("pip" + size)
			var tint := Color.WHITE
			if tex != null and (kind != "" or inverted):
				tex = _recoloured("pip" + size, "white")
				tint = pip_color(kind, inverted)
			var value := a if i == 0 else b
			if value < 0:
				glyph(ci, middle, value, ink, maxf(1.0, roundf(zoom)))
			for idx in (PIPS[value] if value >= 0 else []):
				var p: Vector2 = at.call(cell.x + 0.27 + (idx % 3) * 0.23, cell.y + 0.27 + int(idx / 3.0) * 0.23)
				if tex != null:
					ci.draw_texture(tex, (p - tex.get_size() / 2.0).round(), tint)
				else:
					ci.draw_rect(Rect2(p - Vector2(zoom, zoom), Vector2(2, 2) * zoom), pip_color(kind, inverted))
		if half.mark != "":
			# the unstable / volatile mark, by the back corner of its half
			var spot: Vector2 = at.call(cell.x + 0.17, cell.y + 0.17)
			ci.draw_set_transform(spot - Vector2(20.5, -8), 0.0, Vector2.ONE)
			_mark(ci, 0.0, half.mark, ink)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_decorate(ci, c, Vector2(24.0, 17.0) * zoom, look, zoom)      # taller than the tile: the badges sit in its empty corners


static func _face(ci: CanvasItem, pts: Array, fill: Color, line: Color, width: float = 1.0) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), fill)
	ci.draw_polyline(PackedVector2Array(pts + [pts[0]]), line, width)


## The corners of a hand domino's picture (the same geometry as draw_flat and draw_slant), for its outline.
static func outline_points(c: Vector2, ang: float, zoom: float, slant: bool) -> PackedVector2Array:
	var upright := posmod(roundi(ang / 90.0), 2) == 1
	if not slant:
		var half := (Vector2(12, 24) if upright else Vector2(24, 12)) * zoom
		return PackedVector2Array([c - half, c + Vector2(half.x, -half.y), c + half, c + Vector2(-half.x, half.y)])
	var lip := roundf(3.0 * zoom)
	var span := Vector2(1, 2) if upright else Vector2(2, 1)
	var at := func(gx: float, gy: float) -> Vector2:
		var u := gx - span.x / 2.0
		var v := gy - span.y / 2.0
		return (c + Vector2((u - v) * 16.0 * zoom, (u + v) * 8.0 * zoom - lip / 2.0)).round()
	var down := Vector2(0, lip)
	var east: Vector2 = at.call(span.x, 0.0)
	var west: Vector2 = at.call(0.0, span.y)
	return PackedVector2Array([at.call(0.0, 0.0), east, east + down, at.call(span.x, span.y) + down, west + down, west])


## The corner mark of an unstable (square) or volatile (lightning bolt) half.
static func _mark(ci: CanvasItem, x0: float, mark: String, ink: Color) -> void:
	if mark == "u":
		ci.draw_rect(Rect2(x0 + 19, -11, 3, 3), ink, false, 1.0)
	elif mark == "v":
		ci.draw_polyline(PackedVector2Array([Vector2(x0 + 22, -11), Vector2(x0 + 19, -8), Vector2(x0 + 22, -8), Vector2(x0 + 19, -5)]), ink, 1.0)


## The pips move apart or together with the zoom, but keep their own pixel size.
static func _skin_pips(ci: CanvasItem, x0: float, n: int, zoom: float, inverted: bool, kind: String, size: String) -> void:
	var tex := skin("pip" + size)
	var tint := Color.WHITE
	if kind != "" or inverted:
		tex = _recoloured("pip" + size, "white")
		tint = pip_color(kind, inverted)
	var dot_size := tex.get_size()
	for idx in PIPS[n]:
		var centre := Vector2(x0 + 5 + (idx % 3) * 7, -7 + int(idx / 3.0) * 7) * zoom
		ci.draw_texture(tex, (centre - dot_size / 2.0).round(), tint)


static func _pips(ci: CanvasItem, x0: float, n: int, inverted: bool, dot_tex: Texture2D, kind: String = "") -> void:
	for idx in PIPS[n]:
		dot(ci, Vector2(x0 + 4 + (idx % 3) * 7, -12 + 4 + int(idx / 3.0) * 7), inverted, dot_tex, kind)
