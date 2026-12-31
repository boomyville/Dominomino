extends Control
## Piano roll for one track. Rows are scale steps. Left drag: add a note. Right click: delete.

const Song = preload("res://scripts/music/song.gd")
const CELL := Vector2(14, 20)
const LEFT := 44

var player: Node
var track := 0
var _drawing: Dictionary = {}


func rows() -> int:
	return 3 if track == 3 else 15


func refresh() -> void:
	custom_minimum_size = Vector2(LEFT + CELL.x * Song.STEPS * player.song.bars, CELL.y * rows())
	queue_redraw()


func _process(_delta: float) -> void:
	if player.playing:
		queue_redraw()


func _draw() -> void:
	var song: Song = player.song
	var font := get_theme_default_font()
	for r in rows():
		var d := rows() - 1 - r
		var tonic: bool = track != 3 and posmod(d, Song.SCALES[song.scale].size()) == 0
		draw_rect(Rect2(LEFT, r * CELL.y, size.x, CELL.y - 1), Color(1, 1, 1, 0.14 if tonic else 0.06))
		var label: String = ["Kick", "Snare", "Hat"][d] if track == 3 else Song.KEYS[song.midi_note({"t": track, "d": d}) % 12]
		draw_string(font, Vector2(2, r * CELL.y + 15), label, HORIZONTAL_ALIGNMENT_LEFT, LEFT, 14)
	for s in song.bars * Song.STEPS + 1:
		if s % 4 == 0:
			draw_line(Vector2(LEFT + s * CELL.x, 0), Vector2(LEFT + s * CELL.x, size.y), Color(1, 1, 1, 0.5 if s % 16 == 0 else 0.15))
	for n in song.notes:
		if n.t == track and n.d >= 0 and n.d < rows() and n.s < song.bars * Song.STEPS:
			draw_rect(Rect2(LEFT + n.s * CELL.x + 1, (rows() - 1 - n.d) * CELL.y + 1, n.l * CELL.x - 2, CELL.y - 3), Color(0.95, 0.7, 0.25))
	if player.playing:
		var x: float = LEFT + player.position * CELL.x
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color.WHITE, 2)


func _gui_input(event: InputEvent) -> void:
	var song: Song = player.song
	if event is InputEventMouseButton or (event is InputEventMouseMotion and not _drawing.is_empty()):
		var s := int((event.position.x - LEFT) / CELL.x)
		var d := rows() - 1 - int(event.position.y / CELL.y)
		if event is InputEventMouseMotion:
			_drawing.l = clampi(s - _drawing.s + 1, 1, song.bars * Song.STEPS - _drawing.s)
		elif event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_drawing = {}
		elif event.pressed and event.position.x >= LEFT and s < song.bars * Song.STEPS and d >= 0:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				song.notes = song.notes.filter(func(n): return not (n.t == track and n.d == d and s >= n.s and s < n.s + n.l))
			elif event.button_index == MOUSE_BUTTON_LEFT:
				_drawing = {"t": track, "s": s, "l": 1, "d": d}
				song.notes.append(_drawing)
				player.sound(_drawing)
		queue_redraw()
