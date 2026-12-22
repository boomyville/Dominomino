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

## The deck most tests are written for (20 dominoes), whatever the game's starter dominoes are now.
const TEST_DECK := ["Twin Strike", "Triple Attack", "Guard", "Fortify", "Brace", "Surveillance", "Reckless Strike", "Gambit",
		"War Cry", "Sharpen", "Chaotic Force", "Reroll", "Battle Trance", "Barge", "Enrage", "Cripple", "Ward", "Vengeance",
		"Opening Guard", "Desperate Attack"]


func install_test_dominoes() -> void:
	if _Dominoes.has_name("Test Shiv"):
		return
	_Dominoes.TY.append(_Schema.to_row({"name": "Test Shiv", "rarity": "token", "pips": [1, 1],
			"effects": [{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2}]}))
	# the lower pip raises the max shield, the higher one is the shield gained
	_Dominoes.TY.append(_Schema.to_row({"name": "Test Bulwark", "rarity": "token", "pips": [1, 1], "effects": [
			{"type": "max_shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "lowest"},
			{"type": "shield", "scaling": "linear", "per_pip": 1, "plus": 0, "pips_used": "highest"}]}))
	# a skill whose text names three keywords: Lives, Fury and Power
	_Dominoes.TY.append(_Schema.to_row({"name": "Test Ritual", "rarity": "token", "pips": [3, 3], "effects": [
			{"type": "pay_life", "scaling": "fixed", "amount": 1}, {"type": "fury", "scaling": "fixed", "amount": 2},
			{"type": "power", "scaling": "fixed", "amount": 1}]}))
	for row in _Removed.ROWS:
		_Dominoes.TY.append(_Schema.to_row(row))


## The board tiles (conditional and effect tiles) are random: off by default so they cannot get in the way of a test.
func _init() -> void:
	_TileGame.starter_names = TEST_DECK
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
