extends CanvasLayer
## Effects on the whole screen for the "shake" and "flash_screen" steps (actions.gd). The Choreographer makes one and owns it.
## The shake moves the viewport's global canvas transform, so the board and the windows on their own layers move together.

const FxLibrary = preload("res://scripts/anim/fx_library.gd")
const Shake = preload("res://scripts/anim/shake.gd")

var rect := ColorRect.new()
var shake = null                 # the Shake running, or null
var _flash_t0 := 0
var _flash_len := 0.0
var _flash_color := Color.WHITE
var _fade := "out"
var _base = null                 # the transform before the shake


func _init() -> void:
	layer = 125                  # above the developer windows
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(0, 0, 0, 0)
	rect.position = Vector2(-64, -64)
	rect.size = Vector2(4096, 4096)
	add_child(rect)


func start_shake(new_shake) -> void:
	shake = new_shake
	if _base == null and is_inside_tree():
		_base = get_viewport().global_canvas_transform


## fade: "out" starts at the colour and fades away, "in" builds up to it and then ends, "inout" both.
func start_flash(color: Color, seconds: float, fade: String) -> void:
	_flash_color = color
	_flash_len = maxf(seconds, 0.0)
	_fade = fade
	_flash_t0 = Time.get_ticks_msec()
	rect.color = Color(color, color.a * strength(fade, 0.0))     # from this frame on


## How strong the flash is at p (0..1 through it), 0..1 of the colour's alpha.
static func strength(fade: String, p: float) -> float:
	if p >= 1.0 or p < 0.0:
		return 0.0
	match fade:
		"in":
			return p
		"inout":
			return 1.0 - absf(p * 2.0 - 1.0)
	return 1.0 - p


func _process(_delta: float) -> void:
	var p := float(Time.get_ticks_msec() - _flash_t0) / 1000.0 / _flash_len if _flash_len > 0.0 else 1.0
	rect.color = Color(_flash_color, _flash_color.a * strength(_fade, p))
	if shake != null and _base != null:
		var moved: Transform2D = _base
		moved.origin += shake.offset() * 2.0          # board pixels: the board is drawn at 2x
		get_viewport().global_canvas_transform = moved
		if shake.done():
			stop_shake()


func stop_shake() -> void:
	shake = null
	if _base != null and is_inside_tree():
		get_viewport().global_canvas_transform = _base
	_base = null


func stop() -> void:
	stop_shake()
	_flash_len = 0.0
	rect.color.a = 0.0


func _exit_tree() -> void:
	stop_shake()
