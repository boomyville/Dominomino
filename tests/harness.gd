extends SceneTree
## The part every headless test shares. A test file extends this, calls expect() for each check and ends with finish():
##   godot --headless -s tests/test_rules.gd
## (tests/run_all.sh runs every test). The exit code is the number of failed checks.

const _TileGame = preload("res://scripts/game.gd")

var fails := 0
var checks := 0


## The random board tiles are off by default so that they cannot get in the way of a test (see Game.board_tiles).
func _init() -> void:
	_TileGame.board_tiles = false


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


## Print the totals and quit. The exit code is the number of failures, so a script can tell.
func finish() -> void:
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)
