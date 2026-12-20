extends SceneTree
## The part every headless test shares. A test file extends this, calls expect() for each check and ends with finish():
##   godot --headless -s tests/test_rules.gd
## (tests/run_all.sh runs every test). The exit code is the number of failed checks.

const _TileGame = preload("res://scripts/game.gd")

var fails := 0
var checks := 0


const _Dominoes = preload("res://scripts/dominoes.gd")
const _Schema = preload("res://scripts/domino_schema.gd")
const _Removed = preload("res://tests/fixtures/removed_dominoes.gd")


## Test dominoes that are not in the game: "Test Shiv", a plain attack that deals pips + 2 damage (3|4 = 9, 6|6 = 14), and the dominoes
## that were deleted from the game (tests/fixtures/removed_dominoes.gd: Scout, Mend, Whirlwind...), so the tests keep covering their effects
## (heal, find, conditions) without depending on the real balance. They are tokens added after Garbage: never rolled, never rewarded.
func install_test_dominoes() -> void:
	if _Dominoes.has_name("Test Shiv"):
		return
	_Dominoes.TY.append(_Schema.to_row({"name": "Test Shiv", "rarity": "token", "pips": [1, 1],
			"effects": [{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2}]}))
	for row in _Removed.ROWS:
		_Dominoes.TY.append(_Schema.to_row(row))


## The board tiles (conditional and effect tiles) are random: off by default so they cannot get in the way of a test.
func _init() -> void:
	_TileGame.board_tiles = false
	_TileGame.custom_foes = false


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
