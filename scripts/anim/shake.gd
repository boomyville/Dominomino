extends RefCounted
## One shake, of the screen or a character: a quick wobble that dies away. offset() is where it is now, in board pixels.

var t0 := 0
var length := 0.0              # real seconds
var power := 0.0               # board pixels at the start
var dir = "both"               # "x" | "y" | "both" | a number: degrees (0 = left-right, 90 = up-down)


func _init(seconds: float, strength: float, direction) -> void:
	t0 = Time.get_ticks_msec()
	length = maxf(seconds, 0.0)
	power = strength
	dir = direction


func done() -> bool:
	return float(Time.get_ticks_msec() - t0) / 1000.0 >= length


func offset() -> Vector2:
	return at(float(Time.get_ticks_msec() - t0) / 1000.0)


## The offset t seconds in.
func at(t: float) -> Vector2:
	if t < 0.0 or t >= length:
		return Vector2.ZERO
	var k := power * (1.0 - t / length)
	var wave := cos(t * TAU * 24.0)
	if dir is float or dir is int:
		return (Vector2.from_angle(deg_to_rad(float(dir))) * wave * k).round()
	match str(dir):
		"x":
			return Vector2(wave * k, 0.0).round()
		"y":
			return Vector2(0.0, wave * k).round()
	return Vector2(wave * k, cos(t * TAU * 17.0 + 1.3) * k).round()
