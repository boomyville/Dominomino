extends Control
## Your lives, drawn like the hearts in Zelda: one heart for each life up to MAX_HEARTS. With more lives than that
## there is a single heart with the number of lives next to it.

const MAX_HEARTS := 5
const PX := 3                  # screen pixels for each pixel of the heart
const GAP := 3
const HEART := [
	".##..##.",
	"#XX##XX#",
	"#XXXXXX#",
	"#XXXXXX#",
	".#XXXX#.",
	"..#XX#..",
	"...##...",
]
const FILL := Color(0.88, 0.2, 0.25)
const EDGE := Color(0.42, 0.05, 0.1)

var lives := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## How many hearts are drawn, and whether the number of lives is written next to the first one.
func hearts() -> int:
	return clampi(lives, 0, MAX_HEARTS) if lives <= MAX_HEARTS else 1


func shows_number() -> bool:
	return lives > MAX_HEARTS


func set_lives(n: int) -> void:
	if n == lives and size != Vector2.ZERO:
		return
	lives = n
	custom_minimum_size = _wanted_size()
	size = custom_minimum_size
	queue_redraw()


func _number_text() -> String:
	return "x%d" % lives


func _wanted_size() -> Vector2:
	var h := hearts()
	var w := h * (HEART[0].length() * PX) + maxi(h - 1, 0) * GAP
	var height: float = HEART.size() * PX
	if shows_number():
		var font := get_theme_default_font()
		var fs := get_theme_default_font_size()
		var ts := font.get_string_size(_number_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		w += GAP * 2 + ts.x
		height = maxf(height, font.get_height(fs))
	return Vector2(w, height)


func _draw() -> void:
	var top := (size.y - HEART.size() * PX) / 2.0
	for i in hearts():
		var x0: float = i * (HEART[0].length() * PX + GAP)
		for row in HEART.size():
			for col in HEART[row].length():
				var ch: String = HEART[row][col]
				if ch != ".":
					draw_rect(Rect2(x0 + col * PX, top + row * PX, PX, PX), FILL if ch == "X" else EDGE)
	if shows_number():
		var font := get_theme_default_font()
		var fs := get_theme_default_font_size()
		var x := HEART[0].length() * PX + GAP * 2
		var y := (size.y - font.get_height(fs)) / 2.0 + font.get_ascent(fs)
		draw_string(font, Vector2(x, y), _number_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
