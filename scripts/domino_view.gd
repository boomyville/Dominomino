extends Control
## One domino in the hand tray. It draws itself (flat domino, effect icons with numbers underneath,
## an outline when it is selected or can be played) and turns mouse / touch into signals:
##   tapped          press and release without moving
##   drag_started    the pointer moved far enough to count as a drag
##   drag_moved      while dragging (global position)
##   drag_released   the drag ended (global position)
##   rotate_requested  right-click while dragging
## While locked (the domino is still flying into the hand) it draws nothing and ignores the mouse.
## The picture is drawn by a child (_art), so that an ephemeral domino can fade in and out while its name and icons stay.
## Godot keeps sending mouse events to this control until the button is released, so it can follow a
## drag all the way onto the board.

signal tapped(view)
signal drag_started(view)
signal drag_moved(view, pos)
signal drag_released(view, pos)
signal rotate_requested(view)

const UiThemes = preload("res://scripts/ui_themes.gd")
const DominoArt = preload("res://scripts/domino_art.gd")
const Marks = preload("res://scripts/marks.gd")
const Icons = preload("res://scripts/icons.gd")
const Settings = preload("res://scripts/settings.gd")
const DominoOutline = preload("res://scripts/domino_outline.gd")
const DRAG_DISTANCE := 8.0
## A finger is not a mouse: it wobbles a few pixels in any tap, so on a touch screen the pointer has to move further before
## it counts as a drag (otherwise most taps became tiny drags and never turned the domino).
const DRAG_DISTANCE_TOUCH := 22.0
const CAP_FONT_SIZE := 10
const NAME_LINE_H := 11.0        # one line of the domino's name (Settings.show_domino_names)
const NAME_LINES := 2
## An ephemeral domino (gone at the end of the turn) pulses between full and FADE_LOW, once every FADE_SEC.
const FADE_LOW := 0.6
const FADE_SEC := 1.8
## Slanted hand: how far (px) outside its picture a domino still takes the pointer (for fingers).
const HIT_MARGIN := 3.0

var domino = null              # the Domino shown
var index := 0                 # its position in the hand
var selected := false          # drawn black
var playable := false          # glowing outline
var free := false              # playable without paying energy: green instead of yellow
var outline := DominoOutline.new()
var chips: Array = []          # effect icons + numbers, from game.caps()
var ephemeral := false         # fades in and out
var _art := Control.new()      # draws the picture
var locked := false            # a flying copy is on its way (or away): draw nothing, take no input
var hidden_in_drag := false    # draws nothing while it is being dragged, but still gets the mouse events
var dot_tex: Texture2D = null
## How big the domino is drawn: 2 is the size of a domino on the board (the hud lowers it when the hand is long, see
## hud.hand_zoom). The tile is as wide as the domino and as tall as its upright size plus two rows of icons.
var zoom := 2.0:
	set(v):
		zoom = v
		_fit()
		queue_redraw()

## Slanted hand only, set by hud._layout_hand (0 = not set: the tile is as wide as its domino, the domino in its middle).
## The tiles are narrower than the dominoes then, so that the dominoes park close together: slot_w is the tile's width,
## slot_cx where the middle of the domino is in it, room_w how wide the name and icons under it may be, crowded
## tells the outline to glow less, so that it stays off the neighbours.
var slot_w := 0.0
var slot_cx := 0.0
var room_w := 0.0
var crowded := false

var _swallow_release := false
var _pressing := false
var _dragging := false
var _press_pos := Vector2.ZERO


## The tile: wide enough for the domino lying down, tall enough for it standing up (the icons stay in one place).
func _fit() -> void:
	custom_minimum_size = Vector2(slot_w if slot_w > 0.0 else 48.0 * zoom + 8.0, 48.0 * zoom + 48.0 + _name_height())


## Give the tile its place in an overlapping (slanted) hand, or take it away again (all zero / false).
func set_slot(w: float, cx: float, room: float, is_crowded: bool) -> void:
	if w == slot_w and cx == slot_cx and room == room_w and is_crowded == crowded:
		return
	slot_w = w
	slot_cx = cx
	room_w = room
	crowded = is_crowded
	_fit()
	queue_redraw()


## The middle of the domino's picture, in the tile.
func domino_center() -> Vector2:
	return Vector2(slot_cx if slot_w > 0.0 else size.x / 2.0, 24.0 * zoom + 4.0)


## In the slanted hand only the domino itself takes the mouse and the finger, not the square round it (the tiles overlap).
## Flat hand: the whole tile, as ever. (A drag that started here keeps coming here wherever it goes.)
func _has_point(point: Vector2) -> bool:
	if not Settings.slant_hand:
		return Rect2(Vector2.ZERO, size).has_point(point)
	if domino == null or locked:
		return false
	var shape := DominoArt.outline_points(domino_center(), domino.ang, zoom, true)
	if Geometry2D.is_point_in_polygon(point, shape):
		return true
	for grown in Geometry2D.offset_polygon(shape, HIT_MARGIN):
		if Geometry2D.is_point_in_polygon(point, grown):
			return true
	return false


## The room kept for the name: always both lines, so the icons of every domino line up.
func _name_height() -> float:
	return NAME_LINE_H * NAME_LINES if Settings.show_domino_names else 0.0


func _ready() -> void:
	_fit()
	mouse_filter = Control.MOUSE_FILTER_STOP
	outline.visible = false
	add_child(outline)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)
	set_process(false)


func update_view(d, i: int, is_selected: bool, can_play: bool, new_chips: Array, hide_it: bool, is_locked: bool = false,
		is_free: bool = false) -> void:
	domino = d
	locked = is_locked
	index = i
	selected = is_selected
	playable = can_play
	free = can_play and is_free
	chips = new_chips
	hidden_in_drag = hide_it
	_fit()                    # the name setting may have changed
	tooltip_text = Marks.tooltip_of(d) if d != null else ""
	ephemeral = d != null and (d.data.ephemeral or d.extra_ephemeral)
	set_process(ephemeral)
	_art.self_modulate.a = fade_alpha(Time.get_ticks_msec()) if ephemeral else 1.0
	queue_redraw()


## Show new numbers under the domino (only redraws when they changed).
func set_chips(new_chips: Array) -> void:
	if new_chips != chips:
		chips = new_chips
		queue_redraw()


## Hide the domino while its flying copy is on screen; a locked domino cannot be selected or dragged.
func set_locked(value: bool) -> void:
	locked = value
	_pressing = false
	_dragging = false
	queue_redraw()


## How solid an ephemeral domino is at this moment (all of them pulse together); with animations off it stays faded.
static func fade_alpha(msec: int) -> float:
	if Settings.speed_scale() <= 0.0:
		return FADE_LOW
	return lerpf(FADE_LOW, 1.0, 0.5 + 0.5 * cos(TAU * msec / (FADE_SEC * 1000.0)))


func _process(_delta: float) -> void:
	_art.self_modulate.a = fade_alpha(Time.get_ticks_msec())


func _gui_input(event: InputEvent) -> void:
	if locked:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressing = true
				_dragging = false
				_press_pos = event.global_position
				# Touch screens only: a double tap turns the domino at once (the second press), in case the release of a
				# finger tap is not read as a tap; the release that follows is then ignored. (With a mouse every click
				# already turns it, so a double click is simply two turns.)
				if event.double_click and DisplayServer.is_touchscreen_available():
					_swallow_release = true
					tapped.emit(self)
			else:
				if _swallow_release:
					_swallow_release = false
				elif _dragging:
					drag_released.emit(self, event.global_position)
				elif _pressing:
					tapped.emit(self)
				_pressing = false
				_dragging = false
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _dragging:
			rotate_requested.emit(self)
			accept_event()
	elif event is InputEventMouseMotion and _pressing:
		var threshold := DRAG_DISTANCE_TOUCH if DisplayServer.is_touchscreen_available() else DRAG_DISTANCE
		if not _dragging and event.global_position.distance_to(_press_pos) > threshold:
			_dragging = true
			drag_started.emit(self)
		if _dragging:
			drag_moved.emit(self, event.global_position)
		accept_event()


func _draw() -> void:
	_art.queue_redraw()
	if domino == null or hidden_in_drag or locked:
		outline.show_outline(PackedVector2Array(), {})
		return
	var c := domino_center()
	var style: Dictionary = DominoOutline.SELECTED if selected else (DominoOutline.FREE if free else (DominoOutline.PLAYABLE if playable else {}))
	if crowded and not style.is_empty() and style.glow > 2.0:
		style = style.merged({"glow": 2.0}, true)
	if ephemeral and not style.is_empty():
		style = style.merged({"hollow": true}, true)      # or the outline's colour shows through the faded picture
	outline.show_outline(DominoArt.outline_points(c, domino.ang, zoom, Settings.slant_hand), style)
	if Settings.show_domino_names:
		_draw_name(c.y + 24.0 * zoom + 5.0)
	_draw_caps(Vector2(c.x, c.y + 24.0 * zoom + 6.0 + Icons.SIZE / 2.0 + _name_height()))


## The picture of the domino (the child _art draws it).
func _draw_art() -> void:
	if domino == null or hidden_in_drag or locked:
		return
	var c := domino_center()
	if Settings.slant_hand:
		DominoArt.draw_slant(_art, c, domino.ang, domino.a, domino.b, selected, DominoArt.sides(domino), zoom)
	else:
		DominoArt.draw_flat(_art, c, domino.ang, domino.a, domino.b, selected, dot_tex, DominoArt.sides(domino), zoom, true)


## The colour of the name: the level's, so an upgrade or downgrade shows at a glance (red: downgraded, TEMP: raised for this battle,
## PERM: upgraded for good), the normal text colour otherwise. Lighter shades on a dark tray.
func name_color(normal: Color) -> Color:
	var dark := (UiThemes.pal().panel as Color).get_luminance() < 0.5
	if domino.level_tag() == "-":
		return Color(1.0, 0.45, 0.4) if dark else Color(0.7, 0.0, 0.0)
	var kind: String = domino.level_kind()
	return normal if kind == "" else DominoArt.pip_color(kind, dark)


## The name under the domino, centred, on up to NAME_LINES lines.
func _draw_name(top: float) -> void:
	var font: Font = get_theme_font("font", "CounterText")
	var color := name_color(get_theme_color("font_color", "CounterText"))
	var base := top + font.get_ascent(CAP_FONT_SIZE)
	var cx := domino_center().x
	for line in name_lines(domino.display_name(), font, _room() - 2.0):
		var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT_SIZE).x
		draw_string(font, Vector2(round(cx - w / 2.0), round(base)), line, HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT_SIZE, color)
		base += NAME_LINE_H


## How wide the text and icons under the domino may be.
func _room() -> float:
	return room_w if slot_w > 0.0 else size.x


## Break a name into at most NAME_LINES lines no wider than width. Two words or more always take two lines, broken where the
## longer line is shortest. Otherwise between words where it can, inside a word that is too long
## for a line of its own. What does not fit ends in "..".
static func name_lines(text: String, font: Font, width: float) -> Array:
	var fits := func(t: String) -> bool:
		return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT_SIZE).x <= width
	var words := text.split(" ", false)
	var best: Array = []
	var best_w := INF
	for i in range(1, words.size()):
		var pair := [" ".join(words.slice(0, i)), " ".join(words.slice(i))]
		if fits.call(pair[0]) and fits.call(pair[1]):
			var w := 0.0
			for part in pair:
				w = maxf(w, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT_SIZE).x)
			if w < best_w:
				best = pair
				best_w = w
	if not best.is_empty():
		return best
	var lines: Array = []
	var line := ""
	for word in words:
		var joined: String = word if line == "" else line + " " + word
		if fits.call(joined):
			line = joined
			continue
		if line != "":
			lines.append(line)
		line = word
		while line.length() > 1 and not fits.call(line):
			var n := line.length() - 1
			while n > 1 and not fits.call(line.left(n)):
				n -= 1
			lines.append(line.left(n))
			line = line.substr(n)
	if line != "":
		lines.append(line)
	if lines.size() > NAME_LINES:
		lines.resize(NAME_LINES)
		var last: String = lines[NAME_LINES - 1]
		while last.length() > 1 and not fits.call(last + ".."):
			last = last.left(last.length() - 1)
		lines[NAME_LINES - 1] = last + ".."
	return lines


## The short text under the domino: number, then its icon ("6 sword"), a marker such as "first" on its own.
## A red X means it cannot be played. Rows are as tall as a helper icon.
func _draw_caps(top_center: Vector2) -> void:
	var font: Font = get_theme_font("font", "CounterText")
	var color: Color = get_theme_color("font_color", "CounterText")
	var pill = UiThemes.pal().get("cap_bg")      # a light label behind the caption (dark themes: the icons are black)
	if pill != null:
		color = UiThemes.pal().cap_text
	var text_w := []
	var widths := []
	for ch in chips:
		var tw := 0.0
		if ch.num != "":
			tw = font.get_string_size(ch.num, HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT_SIZE).x
		text_w.append(tw)
		var w := tw
		if ch.k != "":
			w += (1.0 if ch.num != "" else 0.0) + Icons.SIZE
		widths.append(w)
	var row_h := Icons.SIZE + 1
	var base := (Icons.SIZE + font.get_ascent(CAP_FONT_SIZE) - font.get_descent(CAP_FONT_SIZE)) / 2.0
	var row_y := top_center.y
	var i := 0
	while i < chips.size():
		# as many chips on this row as fit under the domino
		var j := i
		var rw := 0.0
		while j < chips.size() and (j == i or rw + 4 + widths[j] <= (room_w - 6.0 if slot_w > 0.0 else size.x + 8)):
			rw += widths[j] + (4 if j > i else 0)
			j += 1
		var x := top_center.x - rw / 2.0
		if pill != null:
			var box := StyleBoxFlat.new()
			box.bg_color = pill
			box.set_corner_radius_all(3)
			draw_style_box(box, Rect2(round(x) - 3.0, row_y - 1.0, rw + 6.0, row_h + 1.0))
		for k in range(i, j):
			var cx: float = round(x)
			var ink := color
			if chips[k].get("up", false):      # raised by Enhance: black on a light blue patch
				draw_rect(Rect2(cx - 2.0, row_y - 1.0, widths[k] + 4.0, row_h + 1.0), Color(0.45, 0.88, 1.0))
				ink = Color.BLACK
			if chips[k].num != "":
				draw_string(font, Vector2(cx, round(row_y + base)), chips[k].num,
						HORIZONTAL_ALIGNMENT_LEFT, -1, CAP_FONT_SIZE, ink)
			if chips[k].k != "":
				var ix: float = cx + (text_w[k] + 1.0 if chips[k].num != "" else 0.0)
				Icons.draw(self, chips[k].k, Vector2(round(ix), round(row_y)), ink)
			x += widths[k] + 4
		row_y += row_h
		i = j
