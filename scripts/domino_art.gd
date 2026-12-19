extends RefCounted
## How a domino looks when it is lying flat (in the hand, in the pick window).
## The isometric board dominoes are drawn by main.gd.

## Pip layout of each number, as positions in a 3 x 3 grid (0 to 8, row by row).
const PIPS := [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]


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


## A flat 48 x 24 domino centred on c and turned by ang degrees.
## inverted = black body with white pips (selected / being dragged).
## look comes from sides(): a range written instead of pips, the unstable / volatile marks and the level tag.
## zoom draws it bigger (the info panel uses 2.5): 48 x 24 becomes 48 * zoom x 24 * zoom.
static func draw_flat(ci: CanvasItem, c: Vector2, ang: float, a: int, b: int, inverted: bool, dot_tex: Texture2D = null, look: Dictionary = {}, zoom: float = 1.0) -> void:
	var halves: Array = look.get("halves", [])
	ci.draw_set_transform(c, deg_to_rad(ang), Vector2(zoom, zoom))
	var mark: String = look.get("mark", "")
	var body: Color = Color.BLACK if inverted else (Marks.COLORS[mark] if Marks.valid(mark) else Color.WHITE)
	var ink := Color.WHITE if inverted else Color.BLACK
	ci.draw_rect(Rect2(-24, -12, 48, 24), body)
	var edge: Color = look.get("border", Color.BLACK)
	ci.draw_rect(Rect2(-24, -12, 48, 24), edge, false, 1.0 if edge == Color.BLACK else 2.0)
	ci.draw_line(Vector2(0, -12), Vector2(0, 12), ink, 1.0)
	for i in 2:
		var x0 := -24.0 + 24.0 * i
		var n := a if i == 0 else b
		var half: Dictionary = halves[i] if halves.size() == 2 else {"label": "", "mark": ""}
		if half.label != "":
			var font: Font = ci.get_theme_font("font", "CounterText")
			ci.draw_string(font, Vector2(x0, 4), half.label, HORIZONTAL_ALIGNMENT_CENTER, 24, 11, ink)
		else:
			_pips(ci, x0, n, inverted, dot_tex, str(half.get("kind", "")))
		_mark(ci, x0, half.mark, ink)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if Marks.valid(mark):
		var hw := (Vector2(12, 24) if posmod(roundi(ang / 90.0), 2) == 1 else Vector2(24, 12)) * zoom
		var r := maxf(6.0, 5.0 * zoom)
		draw_badge(ci, c - hw + Vector2(r * 0.4, r * 0.4), mark, int(look.get("mark_n", 0)), r)
	var tag: String = look.get("tag", "")
	var tag_kind: String = look.get("tag_kind", "")
	if look.get("temp", false):
		var hh := (Vector2(12, 24) if posmod(roundi(ang / 90.0), 2) == 1 else Vector2(24, 12)) * zoom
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
		var half := (Vector2(12, 24) if posmod(roundi(ang / 90.0), 2) == 1 else Vector2(24, 12)) * zoom
		var r := Rect2(Vector2(c.x + half.x - w + 3.0 * zoom, c.y + half.y - h + 3.0 * zoom), Vector2(w, h))
		ci.draw_rect(r, Color.WHITE)
		ci.draw_rect(r, edge, false, 1.0)
		ci.draw_string(font, Vector2(r.position.x + 3.0 * zoom, r.position.y + h - 3.0 * zoom), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(0.7, 0.0, 0.0) if tag == "-" else pip_color(tag_kind, false))
	elif tag != "":
		var font: Font = ci.get_theme_font("font", "CounterText")
		var half_size := (Vector2(12, 24) if posmod(roundi(ang / 90.0), 2) == 1 else Vector2(24, 12)) * zoom
		var fs := roundi(11 * zoom)
		var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(font, Vector2(c.x + half_size.x - w, c.y - half_size.y - 5 * zoom), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(0.7, 0.0, 0.0) if tag == "-" else pip_color(tag_kind, false))


## The corner mark of an unstable (square) or volatile (lightning bolt) half.
static func _mark(ci: CanvasItem, x0: float, mark: String, ink: Color) -> void:
	if mark == "u":
		ci.draw_rect(Rect2(x0 + 19, -11, 3, 3), ink, false, 1.0)
	elif mark == "v":
		ci.draw_polyline(PackedVector2Array([Vector2(x0 + 22, -11), Vector2(x0 + 19, -8), Vector2(x0 + 22, -8), Vector2(x0 + 19, -5)]), ink, 1.0)


static func _pips(ci: CanvasItem, x0: float, n: int, inverted: bool, dot_tex: Texture2D, kind: String = "") -> void:
	for idx in PIPS[n]:
		dot(ci, Vector2(x0 + 4 + (idx % 3) * 7, -12 + 4 + int(idx / 3.0) * 7), inverted, dot_tex, kind)
