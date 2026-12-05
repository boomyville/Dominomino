extends RefCounted
## The same interface as FxCursor (fx_cursor.gd), for one enemy action. The action is a single piece of code (a Callable
## from game.gd) that runs once, whichever step of the sequence asks for it first.

var _act: Callable
var _done := false


func _init(act: Callable) -> void:
	_act = act


func finished() -> bool:
	return _done


func run_attack() -> void:
	_go()


func run_rest() -> void:
	_go()


func _go() -> void:
	if _done:
		return
	_done = true
	_act.call()
